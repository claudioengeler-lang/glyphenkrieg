class_name Unit
extends Entity
## Bewegliche Einheit: Befehle, Wegfindung, Kampf, Sammeln, Faehigkeiten.
##
## Befehle sind Dictionaries: {t = Art, p = Zielpunkt, e = Zielobjekt}
## Arten: idle move amove attack hold harvest enter guard cast

const COOLDOWN := {"granate": 14.0, "mine": 12.0, "bruecke": 5.0, "sprung": 11.0}
const CAST_RANGE := {"granate": 24.0, "mine": 3.0, "bruecke": 16.0, "sprung": 40.0}

var order := {"t": "idle"}
var orders: Array = []             # mit Umschalttaste angehaengte Befehle
var path := PackedVector3Array()
var wp := 0
var waiting_path := false
var stance := false                # Amboss-Stellung
var burrowed := false
var inside: Building = null        # sitzt in einer Ruine
var cargo := 0.0
var growth := 0.0
var temp := 0.0                    # Abbild: verbleibende Sekunden
var ability_cd := 0.0
var scripted := false             # gehoert zu einem Missions-Ueberfall, die KI laesst sie in Ruhe
var slow := 0.0                    # Restzeit der Taktgeber-Bremse
var kills := 0
var group := -1

var _scan := 0.0
var _home := Vector3.ZERO
var _repath := 0.0
var _chase_pos := Vector3.ZERO
var _stuck_t := 0.0
var _stuck_pos := Vector3.ZERO
var _stuck_n := 0
var _crystal := -1
var _special := 0.0
var _bob := randf() * TAU
var _speed_now := 0.0
var _unloading := false

func setup(g: Game, k: String, own: int, p: Vector3) -> void:
	game = g
	key = k
	owner_id = own
	def = Defs.UNITS[k]
	max_hp = def.hp
	hp = max_hp
	radius = def.radius
	sight = def.sight
	position = p
	_home = p
	_scan = randf() * 0.4
	_build_model()
	apply_mods()
	_place_y(1.0)
	if def.has("harvest"):
		order = {"t": "harvest"}

func apply_mods() -> void:
	var was := max_shield
	max_shield = max_hp * player().mods.shield
	if max_shield > was: shield = max_shield

func move_type() -> String:
	return "dig" if burrowed else def.move

func incoming_factor() -> float:
	return super() * (0.6 if stance else 1.0)

func visible_in_world() -> bool:
	return inside == null

func is_combat() -> bool:
	return def.has("w") and not def.has("harvest")

# ------------------------------------------------------------ Befehle

func command(o: Dictionary, queue := false) -> void:
	if queue and order.t != "idle":
		orders.append(o)
		return
	orders.clear()
	_start(o)

func _start(o: Dictionary) -> void:
	order = o
	path = PackedVector3Array()
	wp = 0
	_stuck_n = 0
	_stuck_t = 0.0
	target = null
	_unloading = false
	if stance and o.t != "idle" and o.t != "hold" and o.t != "attack":
		stance = false
	match o.t:
		"idle", "hold": _home = position
		"move", "amove", "cast": request_path(o.p)
		"harvest": _crystal = o.get("c", -1)
		"attack": target = o.e

func _next_order() -> void:
	if orders.is_empty():
		_start({"t": "harvest"} if def.has("harvest") and order.t == "enter" else {"t": "idle"})
	else:
		_start(orders.pop_front())

func request_path(p: Vector3) -> void:
	waiting_path = true
	game.queue_path(self, p)

func set_path(pts: PackedVector3Array) -> void:
	waiting_path = false
	path = pts
	wp = 0

func busy_moving() -> bool:
	return waiting_path or wp < path.size()

func stop_moving() -> void:
	path = PackedVector3Array()
	wp = 0

# ------------------------------------------------------------ Takt

func tick(delta: float) -> void:
	if dead: return
	if temp > 0.0:
		temp -= delta
		if temp <= 0.0:
			dead = true
			die(-1)
			return
	cool_weapons(delta)
	ability_cd = maxf(ability_cd - delta, 0.0)
	slow = maxf(slow - delta, 0.0)
	_repath -= delta
	_scan -= delta
	_regenerate(delta)
	if inside:
		_tick_inside(delta)
		return
	if _scan <= 0.0:
		_scan = randf_range(0.3, 0.45)
		_look_around()
	_specials(delta)
	match order.t:
		"idle": _do_idle(delta)
		"hold": _do_hold(delta)
		"move": _do_move(delta)
		"amove": _do_amove(delta)
		"attack": _do_attack(delta)
		"harvest": _do_harvest(delta)
		"enter": _do_enter(delta)
		"guard": _do_guard(delta)
		"cast": _do_cast(delta)
	_move(delta)
	aim_turret(delta)
	spin_parts(delta)

func _regenerate(delta: float) -> void:
	var r := 0.0
	var pl := player()
	if rank >= 2: r += 0.012
	r += pl.mods.regen
	if game.time - last_hit > 4.0:
		if max_shield > 0.0: shield = minf(shield + max_shield * 0.08 * delta, max_shield)
		if def.f == Defs.Faction.SPLITTER and game.on_growth(pl, position): r += 0.02
	if r > 0.0 and hp < max_hp: heal(max_hp * r * delta)

func _look_around() -> void:
	if burrowed or not def.has("w"):
		return
	if order.t == "attack":
		return
	if valid_target(target) and edge_dist(target) <= max_range() * 1.15 and can_hit(target):
		return
	target = game.find_target(self, maxf(max_range(), sight * 0.8) if order.t in ["idle", "amove", "guard"] else max_range())

func _engage(delta: float, chase: bool, leash := 0.0) -> void:
	var w := weapon_for(target)
	if w.is_empty():
		target = null
		return
	var d := edge_dist(target)
	var r := weapon_range(w)
	if d <= r and d >= w.get("min", 0.0):
		stop_moving()
		_face(target.position, delta)
		try_fire(target)
	elif chase and d > r:
		if leash > 0.0 and position.distance_to(_home) > leash:
			target = null
			request_path(_home)
			return
		if (_repath <= 0.0 and not waiting_path) and (not busy_moving() or target.position.distance_to(_chase_pos) > 5.0):
			_repath = 0.8
			_chase_pos = target.position
			request_path(target.position)

func _do_idle(delta: float) -> void:
	if valid_target(target):
		_engage(delta, is_combat() and not stance, 26.0)
	elif not busy_moving() and position.distance_to(_home) > 9.0 and _repath <= 0.0 and is_combat():
		_repath = 2.0
		request_path(_home)

func _do_hold(delta: float) -> void:
	stop_moving()
	if valid_target(target): _engage(delta, false)

func _do_move(_delta: float) -> void:
	if valid_target(target) and (turret or def.move != "ground"): try_fire(target)
	if not busy_moving(): _next_order()

func _do_amove(delta: float) -> void:
	if valid_target(target):
		_engage(delta, true)
		if target: return
	if not busy_moving():
		if Vector2(position.x - order.p.x, position.z - order.p.z).length() < 10.0 or _stuck_n >= 3:
			_next_order()
		elif _repath <= 0.0:
			_repath = 1.0
			_stuck_n += 1
			request_path(order.p)

func _do_attack(delta: float) -> void:
	if not valid_target(order.e) or not can_hit(order.e):
		_next_order()
		return
	target = order.e
	_engage(delta, true)

func _do_guard(delta: float) -> void:
	var e = order.e
	if e == null or not is_instance_valid(e) or e.dead:
		_next_order()
		return
	if valid_target(target) and position.distance_to(e.position) < 26.0:
		_engage(delta, true)
	elif position.distance_to(e.position) > 9.0 + e.radius and _repath <= 0.0:
		_repath = 0.9
		request_path(e.position)

# ------------------------------------------------------------ Sammeln

func _do_harvest(delta: float) -> void:
	if valid_target(target): try_fire(target)
	var pl := player()
	var cap: float = def.harvest
	if _unloading or cargo >= cap or (cargo > cap * 0.3 and _crystal < 0):
		var ref := pl.nearest_building("refinery", position)
		if ref == null:
			_unloading = false
			return
		var beam: float = def.get("beam_unload", 0.0)
		var near: bool = edge_dist(ref) < beam if beam > 0.0 else position.distance_to(ref.dock()) < 7.5
		if near:
			stop_moving()
			_unloading = true
			var v := minf(cargo, 200.0 * delta)
			cargo -= v
			var gain: float = v * (1.0 + pl.mods.income) * pl.income_factor
			pl.credits += gain
			pl.stats.mined += gain
			if beam > 0.0 and randf() < delta * 8.0:
				game.fx.beam(position + Vector3(0, 3.2, 0), ref.position + Vector3(0, 5.5, 0), Color(0.9, 0.35, 1.0), 0.16, 0.12)
			if cargo <= 0.0:
				_unloading = false
				if pl.human: game.fx.float_text(ref.position + Vector3(0, 8, 0), "+", Color(0.9, 0.5, 1.0))
		elif not busy_moving() and _repath <= 0.0:
			_repath = 1.2
			request_path(ref.dock() if beam <= 0.0 else ref.position)
		return
	var w := game.world
	if _crystal < 0 or w.c_amt[_crystal] < 5.0:
		_release_crystal()
		if _repath > 0.0: return
		_repath = 0.7
		var from := position
		var home := pl.nearest_building("refinery", position)
		# Volle Umwege vermeiden: lieber Kristalle nahe der Raffinerie
		if home and cargo < 1.0 and position.distance_to(home.position) < 60.0: from = home.position.lerp(position, 0.4)
		_crystal = w.nearest_crystal(from, def.get("scrap", false), self)
		if _crystal < 0: return
		w.c_claim[_crystal] = self
		stop_moving()
	var cp := w.c_pos[_crystal]
	if Vector2(cp.x - position.x, cp.z - position.z).length() < 4.0:
		stop_moving()
		cargo = minf(cargo + w.gather(_crystal, def.gather * delta), cap)
		_face(cp, delta)
	elif not busy_moving() and _repath <= 0.0:
		_repath = 1.2
		_stuck_n += 1
		if _stuck_n > 5:          # unerreichbar, anderen Kristall suchen
			_stuck_n = 0
			w.c_amt[_crystal] = minf(w.c_amt[_crystal], 4.0)
			_release_crystal()
			return
		request_path(cp)

func _release_crystal() -> void:
	if _crystal >= 0 and game.world.c_claim.get(_crystal) == self:
		game.world.c_claim.erase(_crystal)
	_crystal = -1

# ------------------------------------------------------------ Gebaeude betreten

func _do_enter(_delta: float) -> void:
	var b: Building = order.e if is_instance_valid(order.e) else null
	if b == null or b.dead:
		_next_order()
		return
	if edge_dist(b) < 4.5:
		var mine := b.owner_id >= 0 and not is_enemy(b)
		if def.get("engineer", false) and mine and b.def.role != "neutral" and b.hp < b.max_hp:
			b.heal(b.max_hp * 0.6)
			game.fx.float_text(b.position + Vector3(0, 6, 0), "REPARIERT", Color(0.6, 1, 0.6))
			remove_quietly()
		elif def.get("engineer", false) and not mine and b.can_be_captured():
			game.capture(b, owner_id)
			remove_quietly()
		elif b.def.has("garrison") and b.can_enter(self):
			b.add_inside(self)
			orders.clear()
			order = {"t": "idle"}
		else:
			_next_order()
	elif not busy_moving() and _repath <= 0.0:
		_repath = 1.0
		_stuck_n += 1
		if _stuck_n > 8:
			_next_order()
			return
		request_path(b.position)

func _tick_inside(_delta: float) -> void:
	if _scan <= 0.0:
		_scan = 0.4
		if not (valid_target(target) and edge_dist(target) <= max_range() + 7.0):
			target = game.find_target(self, max_range() + 7.0)
	if valid_target(target): try_fire(target, 7.0)

## Verschwindet ohne Explosion (Pionier im Gebaeude, Fahrzeug wird zum Bau).
func remove_quietly() -> void:
	dead = true
	_release_crystal()
	game.remove_unit(self)

# ------------------------------------------------------------ Faehigkeiten

func ability_ready() -> bool:
	return def.has("ability") and ability_cd <= 0.0 and inside == null

## Faehigkeiten, die einen Zielpunkt brauchen
func ability_needs_point() -> bool:
	return def.get("ability", "") in ["granate", "bruecke", "sprung"]

func use_ability(p := Vector3.INF) -> void:
	if not ability_ready(): return
	match def.ability:
		"stellung":
			stance = not stance
			stop_moving()
			order = {"t": "hold"} if stance else {"t": "idle"}
			_home = position
			game.fx.ring(position, 4.0, player().color)
		"graben":
			if burrowed:
				_surface()
			else:
				burrowed = true
				hidden = true
				ability_cd = 1.5
				stop_moving()
				order = {"t": "idle"}
				game.fx.dust(position, 3.0)
		"aufbau":
			game.deploy(self)
		"mine":
			if player().credits >= 100 and game.can_place("s_mine", game.world.cell_of(position.x, position.z), player(), true):
				player().credits -= 100
				game.place_building("s_mine", owner_id, game.world.cell_of(position.x, position.z), false)
				ability_cd = COOLDOWN.mine
		"granate", "bruecke", "sprung":
			if p != Vector3.INF:
				command({"t": "cast", "p": p})

func _surface() -> void:
	var free := game.world.nearest_free(game.world.cell_of(position.x, position.z), "ground")
	if not game.world.is_free(position, "ground"):
		position = game.world.cell_center(free)
	burrowed = false
	hidden = false
	ability_cd = 2.5
	_home = position
	game.fx.dust(position, 4.0)

func _do_cast(_delta: float) -> void:
	var r: float = CAST_RANGE[def.ability]
	var d := Vector2(position.x - order.p.x, position.z - order.p.z).length()
	if d <= r:
		stop_moving()
		if ability_cd > 0.0: return
		ability_cd = COOLDOWN[def.ability]
		var p: Vector3 = order.p
		var c := player().color
		match def.ability:
			"granate":
				game.fx.lob(position + Vector3(0, 2, 0), p, 0.7, Color(1, 0.8, 0.4), func(): game.blast(owner_id, self, p, 95.0 * damage_factor(), "spreng", 6.0))
			"bruecke":
				if game.world.write_bridge(p, c):
					game.fx.ring(p, 5.0, c)
				else:
					ability_cd = 0.3
			"sprung":
				var cell := game.world.nearest_free(game.world.cell_of(p.x, p.z), "ground", 5)
				if game.world.nav_ground.is_point_solid(cell):
					ability_cd = 0.3
				else:
					game.fx.ring(position, 2.5, c)
					game.fx.beam(position + Vector3(0, 1.5, 0), game.world.cell_center(cell) + Vector3(0, 1.5, 0), c, 0.35, 0.3)
					position = game.world.cell_center(cell)
					reset_physics_interpolation()
					game.fx.ring(position, 2.5, c)
		_next_order()
	elif not busy_moving() and _repath <= 0.0:
		_repath = 1.0
		_stuck_n += 1
		if _stuck_n > 6:
			_next_order()
			return
		request_path(order.p)

func _specials(delta: float) -> void:
	if burrowed: return
	if def.has("aura"):
		_special -= delta
		if _special <= 0.0:
			_special = 0.4
			for e in game.enemies_near(self, position, def.aura, "ga"):
				if e is Unit: e.slow = 0.7
	if def.has("spawns"):
		_special -= delta
		if _special <= 0.0 and valid_target(target) and player().army_size() < Defs.UNIT_LIMIT:
			_special = 14.0
			for i in 2:
				var u := game.spawn_unit(def.spawns, owner_id, position + Vector3(i * 2.0 - 1.0, 0, 1))
				if u: u.command({"t": "amove", "p": target.position})
	if def.get("copies", false):
		_special -= delta
		if _special <= 0.0:
			_special = 1.0
			var copies := 0
			for u in player().units:
				if u.temp > 0.0: copies += 1
			if copies < 5:
				for e in game.enemies_near(self, position, 34.0, "ga"):
					if e is Unit and not e.def.get("super", false) and e.is_combat():
						_special = 8.0
						var u := game.spawn_unit(e.key, owner_id, position + (e.position - position).normalized() * 6.0)
						if u:
							u.temp = 25.0
							u.hp = u.max_hp * 0.6
							u.command({"t": "attack", "e": e})
							game.fx.beam(e.position + Vector3(0, 2, 0), u.position + Vector3(0, 2, 0), player().color, 0.3, 0.6)
						break

func gain_xp(v: float) -> void:
	kills += 1
	super(v)
	if def.get("grows", false):
		growth = minf(growth + 0.03, 0.8)
		max_hp = def.hp * (1.0 + growth)
		heal(v * 0.5 + 60.0)
		model.scale = Vector3.ONE * (1.0 + growth * 0.6)

# ------------------------------------------------------------ Bewegung

func _face(p: Vector3, delta: float) -> void:
	if turret and def.cat == "veh": return
	var d := p - position
	if d.x * d.x + d.z * d.z < 0.01: return
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), clampf(delta * 8.0, 0.0, 1.0))

func current_speed() -> float:
	var s: float = def.speed * (1.0 + player().mods.speed)
	if slow > 0.0: s *= 0.55
	if burrowed: s *= 0.8
	return s

func _move(delta: float) -> void:
	if stance: 
		_place_y(delta)
		return
	var vel := Vector3.ZERO
	var spd := current_speed()
	var moving := wp < path.size()
	if moving:
		var g := path[wp]
		var to := Vector3(g.x - position.x, 0, g.z - position.z)
		var dist := to.length()
		var last := wp == path.size() - 1
		if dist < (0.7 if last else 2.2):
			wp += 1
			moving = wp < path.size()
		if dist > 0.05:
			var dir := to / dist
			if def.cat == "inf" or def.move != "ground":
				rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 7.0, 0.0, 1.0))
				_speed_now = move_toward(_speed_now, spd, spd * 4.0 * delta)
			else:
				rotation.y = rotate_toward(rotation.y, atan2(-dir.x, -dir.z), 3.6 * delta)
				var facing := Vector3(-sin(rotation.y), 0, -cos(rotation.y))
				var align := clampf((facing.dot(dir) - 0.25) / 0.75, 0.0, 1.0)
				_speed_now = move_toward(_speed_now, spd * align, spd * 3.0 * delta)
			vel = dir * minf(_speed_now, dist / delta)
		_check_stuck(delta)
	else:
		_speed_now = 0.0
	if not burrowed:
		vel += _separation(moving, spd)
	if vel != Vector3.ZERO:
		_try_step(vel * delta)
	if def.get("crush", false) and moving and _speed_now > 1.0:
		game.crush_under(self)
	_place_y(delta)

func _try_step(step: Vector3) -> void:
	var mt := move_type()
	var lim := World.HALF - World.EDGE
	if mt == "air" or mt == "dig":
		position.x = clampf(position.x + step.x, -lim, lim)
		position.z = clampf(position.z + step.z, -lim, lim)
		return
	var w := game.world
	var here_ok := w.is_free(position, mt)
	for s in [step, Vector3(step.x, 0, 0), Vector3(0, 0, step.z)]:
		if not here_ok or w.is_free(position + s, mt):
			position += s
			return
	# Weg ist versperrt, etwa durch ein neues Gebaeude
	if wp < path.size() and _repath <= 0.0 and not waiting_path:
		_repath = 0.9
		request_path(path[path.size() - 1])

func _separation(moving: bool, spd: float) -> Vector3:
	if _unloading or (order.t == "harvest" and not moving): return Vector3.ZERO
	var push := Vector3.ZERO
	var lay := layer()
	for o: Unit in game.units_close(position):
		if o == self or o.layer() != lay or o.burrowed or o.inside: continue
		var d := position - o.position
		d.y = 0
		var need := radius + o.radius
		var l2 := d.length_squared()
		if l2 >= need * need: continue
		var l := sqrt(l2)
		if l < 0.05:
			d = Vector3(sin(get_instance_id() * 1.7), 0, cos(get_instance_id() * 1.7))
			l = 1.0
		# Schwere Einheiten schieben leichte, nicht umgekehrt
		var share := clampf(o.radius / radius, 0.3, 1.5)
		var over := (need - l) / need
		var away := d / l
		push += away * over * share
		if moving: push += Vector3(-away.z, 0, away.x) * over * 0.5
	if push == Vector3.ZERO: return push
	if not moving and push.length() < 0.12: return Vector3.ZERO
	return push.limit_length(1.0) * spd * (0.9 if moving else 0.6)

func _check_stuck(delta: float) -> void:
	_stuck_t += delta
	if _stuck_t < 1.0: return
	_stuck_t = 0.0
	var moved := Vector2(position.x - _stuck_pos.x, position.z - _stuck_pos.z).length()
	_stuck_pos = position
	if moved > current_speed() * 0.2:
		_stuck_n = maxi(_stuck_n - 1, 0)
		return
	_stuck_n += 1
	var goal := path[path.size() - 1]
	if Vector2(position.x - goal.x, position.z - goal.z).length() < 7.0 or _stuck_n >= 5:
		stop_moving()
	elif _stuck_n >= 2 and not waiting_path:
		request_path(goal)

func _place_y(delta: float) -> void:
	var y := 0.0
	match def.move:
		"air":
			_bob += delta
			y = maxf(game.world.hover_height(position.x, position.z), 1.0) + def.alt + sin(_bob) * 0.4
			position.y = lerpf(position.y, y, clampf(delta * 1.5, 0.0, 1.0))
			return
		"hover":
			_bob += delta * 2.0
			y = game.world.hover_height(position.x, position.z) + 0.35 + sin(_bob) * 0.12
		_:
			y = game.world.height_at(position.x, position.z)
	if burrowed: y -= 1.0
	position.y = lerpf(position.y, y, clampf(delta * 14.0, 0.0, 1.0))

func die(_by: int) -> void:
	_release_crystal()
	var big: bool = def.cat == "veh"
	if temp <= 0.0 and owner_id >= 0:
		player().stats.lost += 1
	game.fx.explosion(position + Vector3(0, 1, 0), (radius * 1.5) if big else 1.2, player().color)
	game.fx.shatter(position + Vector3(0, 1.5, 0), 26 if big else 9, player().color)
	if big and temp <= 0.0 and game.world.terrain_height(position.x, position.z) > World.WATER:
		game.world.add_crystal(Vector3(position.x, game.world.height_at(position.x, position.z), position.z), def.cost * 0.22, World.Crystal.SCHROTT)
	game.remove_unit(self)
