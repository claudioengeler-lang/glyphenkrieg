class_name AiPlayer
extends RefCounted
## Computergegner: baut eine Basis auf, sammelt, stimmt seine Truppen auf den Gegner ab,
## erobert Quellen, verteidigt sich und greift in wachsenden Wellen an.

const LEVELS := [
	{"think": 1.6, "income": 0.8, "first": 460.0, "every": 200.0, "wave": 1700.0, "grow": 500.0, "defs": 2, "power": 40.0},
	{"think": 0.9, "income": 1.0, "first": 300.0, "every": 140.0, "wave": 3000.0, "grow": 1000.0, "defs": 4, "power": 15.0},
	{"think": 0.5, "income": 1.3, "first": 200.0, "every": 100.0, "wave": 4000.0, "grow": 1700.0, "defs": 7, "power": 3.0},
]

var game: Game
var me: PlayerState
var cfg := {}
var passive := false               # von Missionen: baut und verteidigt, greift aber nicht an
var hold_at := Vector3.INF         # Sammelpunkt der Truppen, sonst vor der eigenen Basis
var frozen := false                # von Missionen: tut gar nichts
var attackers: Array[Unit] = []
var waves := 0
var _t := 0.0
var _next_wave := 0.0
var _goal := Vector3.INF
var _power_wait := 0.0
var _retry := 0.0
var _no_room := 0

func setup(g: Game, p: PlayerState) -> void:
	game = g
	me = p
	cfg = LEVELS[clampi(g.config.players[p.id].get("level", 1), 0, 2)]
	me.income_factor = cfg.income
	_t = randf()
	_next_wave = cfg.first * randf_range(0.9, 1.15)

func tick(delta: float) -> void:
	if frozen: return
	_t -= delta
	_retry -= delta
	if _t > 0.0: return
	_t = cfg.think
	_ensure_base()
	_economy()
	_construct()
	_train()
	_engineers()
	_fight()
	_super(cfg.think)
	for b in me.buildings:
		if b.hp < b.max_hp * 0.75 and me.credits > 400 and b.def.role != "wall": b.repairing = true

func _ensure_base() -> void:
	if me.count_role("hq") > 0: return
	for u in me.units:
		if u.def.has("deploys"):
			if not u.busy_moving(): u.use_ability()
			return
	if me.count_role("factory") > 0 and me.queued(Defs.mcv(me.faction)) == 0:
		me.enqueue(Defs.mcv(me.faction))

# ------------------------------------------------------------ Wirtschaft und Bau

func _harvesters() -> int:
	var n := 0
	for u in me.units:
		if u.def.has("harvest"): n += 1
	return n

func _economy() -> void:
	var h := Defs.harvester(me.faction)
	var want := mini(me.count_role("refinery") * 2 + 1, 7)
	if _harvesters() + me.queued(h) < want and me.queued(h) == 0:
		if me.why_not(h) == "":
			me.queues.veh.push_front({"key": h, "paid": 0.0})

func _key(role: String) -> String:
	return Defs.building_for(me.faction, role)

func _def_key(kind: String) -> String:
	return {"inf": ["e_mg", "s_spike", "n_need"], "veh": ["e_tow", "s_tow", "n_tow"], "air": ["e_aa", "s_aa", "n_aa"]}[kind][me.faction]

func _next_building() -> String:
	var splitter := me.faction == Defs.Faction.SPLITTER
	if not splitter and me.power_make - me.power_use < 25 and me.count_role("refinery") + me.count_role("power") > 0 or \
			(not splitter and me.count_role("power") == 0):
		return _key("power")
	var refs := me.count_role("refinery")
	if refs == 0: return _key("refinery")
	if me.count_role("barracks") == 0: return _key("barracks")
	if splitter and (_no_room > 0 or me.count_role("growth") * 4 < me.buildings.size() - 5): return _key("growth")
	if me.count_role("factory") == 0: return _key("factory")
	if refs < 2: return _key("refinery")
	if me.count_role("radar") == 0: return _key("radar")
	if refs < 3 and game.time > 240.0: return _key("refinery")
	if me.count_role("lab") == 0 and me.credits > 900: return _key("lab")
	if me.count_role("factory") < 2 and me.credits > 2500: return _key("factory")
	if me.allow_super and me.tech_limit >= 3 and me.count_role("lab") > 0 and me.count_role("super") == 0 and me.credits > 1300: return _key("super")
	if me.count_role("barracks") < 2 and me.credits > 4000: return _key("barracks")
	if me.count_role("factory") < 3 and me.credits > 6000: return _key("factory")
	return ""

func _next_defense() -> String:
	var have := {"inf": 0, "veh": 0, "air": 0}
	for b in me.buildings:
		for k in have:
			if b.key == _def_key(k): have[k] += 1
	var total: int = have.inf + have.veh + have.air
	var limit: int = int(cfg.defs + game.time / 240.0)
	if total >= limit or me.credits < 700: return ""
	var air := 0
	for u in game.units:
		if u.owner_id != me.id and players_hostile(u.owner_id) and u.def.move == "air": air += 1
	if have.air < mini(1 + air / 2, 4) and (air > 0 or game.time > 420.0): return _def_key("air")
	return _def_key("inf") if have.inf <= have.veh else _def_key("veh")

func players_hostile(id: int) -> bool:
	return id >= 0 and game.players[id].team != me.team

func _construct() -> void:
	for tab in ["build", "def"]:
		if me.ready[tab] != "":
			if _retry <= 0.0: _place(tab)
		elif me.queues[tab].is_empty():
			var k := _next_building() if tab == "build" else _next_defense()
			if k != "" and me.why_not(k) == "": me.enqueue(k)
	if me.count_role("lab") > 0 and me.queues.tech.is_empty() and me.credits > 2600:
		for k in Defs.upgrade_keys(me.faction):
			if me.why_not(k) == "":
				me.enqueue(k)
				break

func _place(tab: String) -> void:
	var k: String = me.ready[tab]
	var cell := find_spot(k)
	if cell.x < 0:
		_retry = 4.0
		_no_room += 1
		if _no_room > 3:                       # kein Platz: Geld zurueck, spaeter neu entscheiden
			_no_room = 1
			me.cancel(k)
		return
	me.ready[tab] = ""
	if k == _key("growth") or tab == "build": _no_room = 0
	game.place_building(k, me.id, cell, false)

func enemy_dir() -> Vector3:
	var e := _enemy_base()
	var d := e - me.base_pos()
	d.y = 0
	return d.normalized() if d.length() > 1.0 else Vector3(0, 0, -1)

func _enemy_base() -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	for p in game.players:
		if p.team == me.team or p.defeated: continue
		var d := p.base_pos().distance_to(me.base_pos())
		if d < bd:
			bd = d
			best = p.base_pos()
	return best

## Sucht einen Bauplatz mit einer Zelle Abstand zu anderen Gebaeuden.
func find_spot(k: String) -> Vector2i:
	var d: Dictionary = Defs.BUILDINGS[k]
	var size: Vector2i = d.size
	var base := me.base_pos()
	var center := base
	match d.role:
		"def": center = base + enemy_dir().rotated(Vector3.UP, randf_range(-0.7, 0.7)) * 30.0
		"refinery":
			var c := game.world.nearest_crystal(base, false, null, 130.0)
			if c >= 0: center = base.lerp(game.world.c_pos[c], 0.6)
		"growth": center = base + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 36.0
		"super", "lab": center = base - enemy_dir() * 24.0
	var cc := game.world.cell_of(center.x, center.z) - size / 2
	var m := 0 if d.role == "def" else 1
	for r in range(0, 17):
		var cand := []
		for i in range(-r, r + 1):
			cand.append_array([Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)] if r > 0 else [Vector2i.ZERO])
		cand.shuffle()
		for o in cand:
			var c: Vector2i = cc + o
			if game.can_place(k, c, me) and _margin_free(c, size, m): return c
	return Vector2i(-1, -1)

func _margin_free(c: Vector2i, size: Vector2i, m: int) -> bool:
	if m == 0: return true
	var south := 2                              # Platz vor dem Tor freihalten
	for z in range(-m, size.y + m + south):
		for x in range(-m, size.x + m):
			var q := c + Vector2i(x, z)
			if q.x < 0 or q.y < 0 or q.x >= World.N or q.y >= World.N: return false
			if game.world.blocked[q.y * World.N + q.x] > 0: return false
	return true

# ------------------------------------------------------------ Truppen

func _enemy_mix() -> Dictionary:
	var mix := {"inf": 1.0, "leicht": 1.0, "schwer": 1.0, "luft": 0.0, "bau": 1.5}
	for u in game.units:
		if players_hostile(u.owner_id) and u.is_combat(): mix[u.def.armor] += u.def.cost / 400.0
	return mix

func _value(k: String, mix: Dictionary) -> float:
	var d: Dictionary = Defs.UNITS[k]
	if not d.has("w") or d.has("harvest"): return 0.0
	var v := 0.0
	for a in mix:
		var best := 0.0
		for w in d.w:
			if ("a" if a == "luft" else "g") in w.t:
				best = maxf(best, w.dmg / w.rate * Defs.DAMAGE[w.type][a] * (1.0 + w.get("splash", 0.0) * 0.12) * (0.7 + w.range / 80.0))
		v += best * mix[a]
	return sqrt(v * d.hp) / pow(d.cost, 0.85) * randf_range(0.6, 1.4)

func _train() -> void:
	if me.credits < 250 or me.count_role("refinery") == 0: return
	if passive and army().size() > 22: return
	var saving := me.count_role("factory") == 0
	var mix := _enemy_mix()
	for tab in ["veh", "inf"]:
		if tab == "inf" and saving and me.army_size() > 9: continue
		if me.queues[tab].size() >= (2 if me.credits > 2500 else 1): continue
		var best := ""
		var bv := 0.0
		for k in me.options(tab):
			if me.why_not(k) != "": continue
			var v := _value(k, mix)
			if Defs.UNITS[k].get("super", false): v = 99.0 if me.credits > 1800 else 0.0
			if v > bv:
				bv = v
				best = k
		if best != "": me.enqueue(best)

func _engineers() -> void:
	if game.time < 100.0 or me.count_role("barracks") == 0: return
	var key: String = ["sappeur", "pluenderer", "programmierer"][me.faction]
	var goal: Building = null
	var bd := 170.0
	for b in game.buildings:
		if b.owner_id == me.id or not b.def.get("capture", false) or not b.def.has("income") : continue
		if b.owner_id >= 0 and not players_hostile(b.owner_id): continue
		var d := b.position.distance_to(me.base_pos())
		if d < bd:
			bd = d
			goal = b
	if goal == null: return
	var have := false
	for u in me.units:
		if u.key == key:
			have = true
			if u.order.t == "idle": u.command({"t": "enter", "e": goal})
	if not have and me.queued(key) == 0 and me.credits > 900: me.enqueue(key)

func army() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in me.units:
		if u.is_combat() and not u.scripted and u.temp <= 0.0 and u.inside == null: out.append(u)
	return out

func _fight() -> void:
	attackers = attackers.filter(func(u): return is_instance_valid(u) and not u.dead)
	var home: Array[Unit] = []
	var value := 0.0
	for u in army():
		if not attackers.has(u):
			home.append(u)
			value += u.def.cost
	# Verteidigung geht vor
	if game.time - me.last_attack.time < 5.0 and me.last_attack.pos.distance_to(me.base_pos()) < 75.0:
		for u in home:
			if u.order.t == "idle" or u.order.t == "move": u.command({"t": "amove", "p": me.last_attack.pos})
	else:
		var rally := hold_at if hold_at != Vector3.INF else me.base_pos() + enemy_dir() * 40.0
		for u in home:
			if u.order.t == "idle" and u.position.distance_to(rally) > 24.0 and not u.busy_moving():
				u.command({"t": "move", "p": rally + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))})
	# Je laenger die letzte Welle her ist, desto weniger Truppen genuegen
	var need: float = minf(cfg.wave + waves * cfg.grow, 11000.0) * clampf(1.0 - (game.time - _next_wave) / 260.0, 0.3, 1.0)
	if not passive and game.time > _next_wave and value >= need or (not passive and home.size() > 45):
		_next_wave = game.time + cfg.every
		waves += 1
		_goal = _pick_goal()
		for u in home:
			attackers.append(u)
			_send(u)
	elif not attackers.is_empty():
		var idle := attackers.filter(func(u): return u.order.t == "idle" and not u.valid_target(u.target))
		if idle.size() > attackers.size() / 2:
			_goal = _pick_goal()
			for u in idle: _send(u)
		if attackers.size() <= 2 and waves > 0:            # Reste sammeln sich neu
			for u in attackers: u.command({"t": "move", "p": me.base_pos() + enemy_dir() * 30.0})
			attackers.clear()
	for u in attackers:
		if u.burrowed and u.position.distance_to(_goal) < 13.0: u.use_ability()

func _send(u: Unit) -> void:
	if u.key == "kriecher" and not u.burrowed:
		u.use_ability()
		u.command({"t": "move", "p": _goal})
		return
	u.command({"t": "amove", "p": _goal + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))})

func _pick_goal() -> Vector3:
	var best := _enemy_base()
	var bs := INF
	var from := me.base_pos()
	if not attackers.is_empty(): from = attackers[0].position
	for b in game.buildings:
		if not players_hostile(b.owner_id) or b.def.role in ["wall", "mine", "neutral"]: continue
		var s := b.position.distance_to(from)
		s *= {"refinery": 0.8, "power": 0.85, "factory": 0.85, "hq": 0.9, "super": 0.7}.get(b.def.role, 1.0) * randf_range(0.85, 1.15)
		if s < bs:
			bs = s
			best = b.position
	return best

func _super(dt: float) -> void:
	if not me.power_ready():
		_power_wait = cfg.power
		return
	_power_wait -= dt
	if _power_wait > 0.0: return
	var best := Vector3.INF
	var bv := 0.0
	for b in game.buildings:
		if not players_hostile(b.owner_id) or b.def.role == "mine": continue
		var v := 0.0
		for o in game.buildings:
			if players_hostile(o.owner_id) and o.position.distance_to(b.position) < 16.0: v += o.def.cost
		if v > bv:
			bv = v
			best = b.position
	if best != Vector3.INF: game.use_power(me, best)
