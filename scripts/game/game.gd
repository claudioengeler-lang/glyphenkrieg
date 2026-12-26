class_name Game
extends Node3D
## Spielleitung eines Gefechts oder einer Mission: Spieler, Takt, Schaden, Sicht, Sieg.
##
## config = {map, credits, supers, mission, players: [{faction, human, level, team, start}]}

signal finished(won: bool)

const HASH := 8.0

var config := {}
var world: World
var fx: Fx
var rig: RtsCamera
var hud: Hud
var controls: Controls
var mission: Mission
var players: Array[PlayerState] = []
var human: PlayerState
var units: Array[Unit] = []
var buildings: Array[Building] = []
var time := 0.0
var over := false
var halted := false
var ascii_mat: ShaderMaterial
var powers_running: Array = []     # laufende Superkraefte

var fog_seen := PackedByteArray()
var fog_now := PackedByteArray()
var fog_tex: ImageTexture
var _fog_img: Image
var _fog_t := 0.0
var _discs := {}
var _hash := {}
var _close := {}
var _tick_n := 0
var _path_queue: Array = []
var _check_t := 2.0
var _under_attack_t := -99.0

# ------------------------------------------------------------ Aufbau

func _ready() -> void:
	seed(int(config.get("seed", Time.get_ticks_usec())))
	world = World.new()
	add_child(world)
	world.setup(config.map)
	_environment()
	_make_players()
	fx = Fx.new()
	fx.game = self
	add_child(fx)
	_camera_and_shader()
	_fog_setup()
	if config.get("mission", "") != "":
		mission = Mission.create(config.mission)
		mission.game = self
	_place_neutrals()
	_place_starts()
	var layer := CanvasLayer.new()
	add_child(layer)
	controls = Controls.new()
	controls.game = self
	layer.add_child(controls)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	for p in players:
		if not p.human:
			p.ai = AiPlayer.new()
			p.ai.setup(self, p)
	if mission: mission.setup()
	_rebuild_hash()
	_update_fog()

func _make_players() -> void:
	var used := []
	for i in config.players.size():
		var c: Dictionary = config.players[i]
		var p := PlayerState.new()
		p.game = self
		p.id = i
		p.team = c.get("team", i)
		p.faction = c.faction
		p.human = c.get("human", false)
		p.credits = config.get("credits", 6000)
		p.allow_super = config.get("supers", true)
		p.color = Defs.FACTIONS[c.faction].color
		if used.has(p.color):
			for s in Defs.SPARE_COLORS:
				if not used.has(s):
					p.color = s
					break
		used.append(p.color)
		p.name = c.get("name", "Du" if p.human else Defs.FACTIONS[c.faction].name)
		players.append(p)
		if p.human: human = p

func start_of(i: int) -> Vector2:
	return World.START[config.players[i].get("start", i)]

func _place_starts() -> void:
	for i in players.size():
		if config.players[i].get("empty", false): continue
		var s := start_of(i)
		var hq := Defs.building_for(players[i].faction, "hq")
		var c: Vector2i = world.cell_of(s.x, s.y) - (Defs.BUILDINGS[hq].size as Vector2i) / 2
		place_building(hq, i, c, true)
		var to_mid := -s.normalized() * 22.0
		var first := ["grenadier", "streuner", "drohnen"][players[i].faction] as String
		for k in 4:
			var o := Vector2(to_mid.x, to_mid.y).rotated((k - 1.5) * 0.22)
			spawn_unit(first, i, Vector3(s.x + o.x, 0, s.y + o.y))

func _place_neutrals() -> void:
	if mission and not mission.neutrals: return
	for n in world.neutral_spots:
		var c: Vector2i = world.cell_of(n[1].x, n[1].y) - (Defs.BUILDINGS[n[0]].size as Vector2i) / 2
		if can_place(n[0], c, null, true):
			place_building(n[0], -1, c, true)

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.45, 0.6)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 170.0
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(35), 0)
	add_child(sun)

func _camera_and_shader() -> void:
	rig = RtsCamera.new()
	rig.bounds = World.HALF - 14.0
	rig.ground_fn = world.height_at
	if human:
		rig.side_panel = Hud.WIDTH
		var s := start_of(human.id)
		rig.position = Vector3(s.x, 0, s.y + 6)
	add_child(rig)
	var atlas := GlyphAtlas.new()
	add_child(atlas)
	ascii_mat = ShaderMaterial.new()
	ascii_mat.shader = load("res://shaders/ascii_post.gdshader")
	ascii_mat.set_shader_parameter("glyph_atlas", atlas.get_texture())
	ascii_mat.set_shader_parameter("ramp_count", GlyphAtlas.ramp_count())
	ascii_mat.set_shader_parameter("glyph_count", GlyphAtlas.glyph_string().length())
	ascii_mat.set_shader_parameter("opengl_depth", 1.0 if RenderingServer.get_rendering_device() == null else 0.0)
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	quad.mesh = qm
	quad.material_override = ascii_mat
	quad.extra_cull_margin = 16384.0
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.camera.add_child(quad)

# ------------------------------------------------------------ Takt

func _physics_process(delta: float) -> void:
	if halted: return
	time += delta
	_tick_n += 1
	_rebuild_hash()
	_serve_paths()
	for p in players: p.tick(delta)
	for i in range(units.size() - 1, -1, -1):
		if i < units.size(): units[i].tick(delta)
	for i in range(buildings.size() - 1, -1, -1):
		if i < buildings.size(): buildings[i].tick(delta)
	fx.tick(delta)
	world.tick(delta)
	_tick_powers(delta)
	for p in players:
		if p.ai and not p.defeated: p.ai.tick(delta)
	_fog_t -= delta
	if _fog_t <= 0.0:
		_fog_t = 0.25
		_update_fog()
	if mission and not over: mission.tick(delta)
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 1.0
		_check_defeat()

func queue_path(u: Unit, p: Vector3) -> void:
	_path_queue.append([u, p])

func _serve_paths() -> void:
	var t0 := Time.get_ticks_usec()
	var n := 0
	while not _path_queue.is_empty() and n < 24:
		var q: Array = _path_queue.pop_front()
		if is_instance_valid(q[0]) and not q[0].dead:
			q[0].set_path(world.find_path(q[0].position, q[1], q[0].move_type()))
			n += 1
		if n >= 3 and Time.get_ticks_usec() - t0 > 5000: break

# ------------------------------------------------------------ Umkreissuche

func _rebuild_hash() -> void:
	_hash.clear()
	_close.clear()
	for u in units:
		if u.inside: continue
		var c := Vector2i(floori(u.position.x / HASH), floori(u.position.z / HASH))
		if _hash.has(c): _hash[c].append(u)
		else: _hash[c] = [u]

func units_close(p: Vector3) -> Array:
	var c := Vector2i(floori(p.x / HASH), floori(p.z / HASH))
	if _close.has(c): return _close[c]
	var out := []
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var l = _hash.get(c + Vector2i(dx, dz))
			if l: out.append_array(l)
	_close[c] = out
	return out

func units_near(p: Vector3, r: float) -> Array:
	var out := []
	var a := Vector2i(floori((p.x - r) / HASH), floori((p.z - r) / HASH))
	var b := Vector2i(floori((p.x + r) / HASH), floori((p.z + r) / HASH))
	for cx in range(a.x, b.x + 1):
		for cz in range(a.y, b.y + 1):
			var l = _hash.get(Vector2i(cx, cz))
			if l == null: continue
			for u in l:
				if is_instance_valid(u) and not u.dead and Vector2(u.position.x - p.x, u.position.z - p.z).length() - u.radius <= r:
					out.append(u)
	return out

func enemies_near(who: Entity, p: Vector3, r: float, layers: String) -> Array:
	var out := []
	for u in units_near(p, r):
		if who.is_enemy(u) and who.valid_target(u) and u.layer() in layers: out.append(u)
	if "g" in layers:
		for b in buildings:
			if who.is_enemy(b) and who.valid_target(b) and Vector2(b.position.x - p.x, b.position.z - p.z).length() - b.radius <= r: out.append(b)
	return out

## Lohnendstes Ziel im Umkreis: nah, von der eigenen Waffe gut zu treffen und gefaehrlich.
func find_target(who: Entity, r: float) -> Entity:
	var best: Entity = null
	var bs := INF
	var need_seen := who.owner_id >= 0 and players[who.owner_id].human
	for e in enemies_near(who, who.position, r, "ga"):
		var w: Dictionary = who.weapon_for(e)
		if w.is_empty(): continue
		if need_seen and not e.seen: continue
		var d := who.edge_dist(e)
		if d < w.get("min", 0.0): continue
		var s: float = (d + 6.0) / (0.35 + Defs.DAMAGE[w.type][e.armor_type()])
		if e.is_building:
			s *= 1.0 if e.def.has("w") else (7.0 if e.def.role == "wall" else 2.4)
		elif not e.is_combat():
			s *= 1.4
		if s < bs:
			bs = s
			best = e
	return best

func crush_under(u: Unit) -> void:
	for o: Unit in units_close(u.position):
		if o != u and not o.dead and o.def.cat == "inf" and o.def.move == "ground" and u.is_enemy(o) and o.inside == null \
				and Vector2(o.position.x - u.position.x, o.position.z - u.position.z).length() < u.radius * 0.8:
			o.hurt(9999.0, u, u.owner_id)

func on_growth(p: PlayerState, pos: Vector3) -> bool:
	for b in p.buildings:
		if b.def.has("growth") and Vector2(b.position.x - pos.x, b.position.z - pos.z).length() < b.def.growth:
			return true
	return false

# ------------------------------------------------------------ Schuss und Schaden

func shoot(src: Entity, e: Entity, w: Dictionary, dmg: float, from: Vector3) -> void:
	var c: Color = src.player().color
	var to := e.position + Vector3(0, 3.0 if e.is_building else 1.3, 0)
	var own := src.owner_id
	match w.fx:
		"bullet":
			fx.beam(from, to + Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.4), randf_range(-0.6, 0.6)), Color(1.0, 0.85, 0.4), 0.1, 0.07)
			fx.sound("mg", from, 0.45)
			_hit(src, own, e, w, dmg)
		"beam":
			fx.beam(from, to, c, 0.2 if dmg < 40 else 0.42, 0.18)
			fx.sound("laser", from, 0.4 if dmg < 40 else 0.7)
			_hit(src, own, e, w, dmg)
		"arc":
			fx.sound("blitz", from, 0.8)
			var at := from
			var done := [e]
			var cur := e
			for i in w.get("chain", 0) + 1:
				var p := cur.position + Vector3(0, 1.4, 0)
				fx.beam(at, p, c, 0.45, 0.25)
				_hit(src, own, cur, w, dmg * pow(0.7, i))
				at = p
				var next: Entity = null
				for o in enemies_near(src, p, 11.0, w.t):
					if not done.has(o):
						next = o
						break
				if next == null: break
				done.append(next)
				cur = next
		"melee":
			fx.sound("biss", from, 0.7)
			fx.ring(e.position, 2.0, c)
			_hit(src, own, e, w, dmg)
		"bell":
			fx.sound("glocke", from, 0.9)
			var g := Vector3(src.position.x, world.height_at(src.position.x, src.position.z), src.position.z)
			fx.ring(g, w.splash * 1.3, Color(1, 0.85, 0.4))
			blast(own, src, g, dmg, w.type, w.splash)
		_:
			var speed: float = {"shell": 95.0, "rocket": 48.0, "acid": 34.0, "mortar": 30.0}[w.fx]
			var d := from.distance_to(to)
			var arc: float = {"shell": 0.0, "rocket": d * 0.08, "acid": d * 0.22, "mortar": d * 0.4}[w.fx]
			var col: Color = {"shell": Color(1, 0.9, 0.5), "rocket": Color(1, 0.6, 0.25), "acid": Color(0.6, 1, 0.2), "mortar": Color(1, 0.8, 0.5)}[w.fx]
			fx.sound({"shell": "kanone", "rocket": "rakete", "acid": "saeure", "mortar": "kanone"}[w.fx], from, 0.7)
			if w.fx == "shell": fx.explosion(from, 0.7, c)
			var homing: Entity = e if w.fx in ["shell", "rocket"] else null
			var follows := homing != null
			var src_ref = weakref(src)
			var e_ref = weakref(e)
			fx.shot(from, to, d / speed, arc, col, 0.3 if dmg < 60 else 0.45, func():
				var s = src_ref.get_ref()
				var t = e_ref.get_ref()
				if w.has("splash"):
					var at: Vector3 = t.position if t and follows else to
					fx.explosion(at, 1.6, c)
					blast(own, s, at, dmg, w.type, w.splash)
				elif t and not t.dead:
					fx.explosion(t.position + Vector3(0, 1.4, 0), 0.9, c)
					_hit(s, own, t, w, dmg), homing)

func _hit(src, own: int, e: Entity, w: Dictionary, dmg: float) -> void:
	if w.has("splash") and w.fx != "bell":
		blast(own, src, e.position, dmg, w.type, w.splash)
	else:
		e.hurt(dmg * Defs.DAMAGE[w.type][e.armor_type()], src, own)

func blast(own: int, src, p: Vector3, dmg: float, type: String, r: float) -> void:
	var list := []
	for u in units_near(p, r):
		if u.burrowed or u.inside: continue
		if u.owner_id != own and players[u.owner_id].team != players[own].team: list.append(u)
	for b in buildings:
		if b.dead or b.owner_id == own: continue
		if b.owner_id >= 0 and players[b.owner_id].team == players[own].team: continue
		if Vector2(b.position.x - p.x, b.position.z - p.z).length() - b.radius <= r: list.append(b)
	for e in list:
		var mult: float = Defs.DAMAGE[type][e.armor_type()]
		if mult <= 0.0: continue
		var d := maxf(Vector2(e.position.x - p.x, e.position.z - p.z).length() - e.radius, 0.0)
		e.hurt(dmg * mult * lerpf(1.0, 0.35, clampf(d / r, 0.0, 1.0)), src if src and is_instance_valid(src) else null, own)

func on_hurt(e: Entity) -> void:
	var p := players[e.owner_id]
	if time - p.last_attack.time > 1.0:
		p.last_attack = {"pos": e.position, "time": time}
	if p.human and (e.is_building or e.def.has("harvest")) and time - _under_attack_t > 14.0:
		_under_attack_t = time
		announce(p, "Basis wird angegriffen!" if e.is_building else "Sammler wird angegriffen!", "warnung", e.position)

# ------------------------------------------------------------ Einheiten und Gebaeude

func spawn_unit(key: String, own: int, p: Vector3) -> Unit:
	var u := Unit.new()
	var mv: String = Defs.UNITS[key].move
	if mv != "air" and not world.is_free(p, mv):
		var c := world.cell_center(world.nearest_free(world.cell_of(p.x, p.z), mv))
		p = Vector3(c.x, p.y, c.z)
	add_child(u)
	u.setup(self, key, own, p)
	u.reset_physics_interpolation()
	units.append(u)
	players[own].units.append(u)
	u.seen = human == null or own == human.id or fog_visible(p)
	u.visible = u.seen
	return u

func producer(p: PlayerState, key: String) -> Building:
	var role := "barracks" if Defs.UNITS[key].cat == "inf" else "factory"
	var pick: Building = null
	for b in p.buildings:
		if not b.dead and b.def.role == role and b.def.f == Defs.UNITS[key].f and b.rising <= 0.0:
			if pick == null or b.has_meta("primary"): pick = b
	return pick

func spawn_from_factory(p: PlayerState, key: String) -> bool:
	var b := producer(p, key)
	if b == null: return false
	var at := b.dock()
	var u := spawn_unit(key, p.id, at + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)))
	u.rotation.y = PI
	u.reset_physics_interpolation()
	p.stats.built += 1
	if b.rally != Vector3.INF:
		if not u.def.has("harvest"): u.command({"t": "move", "p": b.rally})
	elif not u.def.has("harvest"):
		u.command({"t": "move", "p": at + Vector3(randf_range(-7, 7), 0, randf_range(4, 9))})
	if p.human: fx.sound("fertig", Vector3.INF, 0.35)
	if u.def.get("super", false):
		for q in players: announce(q, "%s ist einsatzbereit: %s" % [u.def.name, p.name], "super" if q != p else "gut")
	return true

func remove_unit(u: Unit) -> void:
	units.erase(u)
	if u.owner_id >= 0: players[u.owner_id].units.erase(u)
	if u.inside: u.inside.inside.erase(u)
	if controls: controls.forget(u)
	u.queue_free()

func can_place(key: String, cell: Vector2i, p: PlayerState, anywhere := false) -> bool:
	var d: Dictionary = Defs.BUILDINGS[key]
	var size: Vector2i = d.size
	for z in size.y:
		for x in size.x:
			var c := cell + Vector2i(x, z)
			if c.x < 4 or c.y < 4 or c.x >= World.N - 4 or c.y >= World.N - 4: return false
			var i := c.y * World.N + c.x
			if world.blocked[i] > 0 or world.base_ground[i] > 0: return false
	var mid := Vector3(-World.HALF + (cell.x + size.x * 0.5) * World.CELL, 0, -World.HALF + (cell.y + size.y * 0.5) * World.CELL)
	var half := Vector2(size) * World.CELL * 0.5 + Vector2.ONE
	for i in world.c_pos.size():
		if world.c_amt[i] > 4.0 and world.c_kind[i] != World.Crystal.SCHROTT \
				and absf(world.c_pos[i].x - mid.x) < half.x and absf(world.c_pos[i].z - mid.z) < half.y: return false
	for b in buildings:
		if b.def.role == "mine" and absf(b.position.x - mid.x) < half.x and absf(b.position.z - mid.z) < half.y: return false
	if human and p == human and fog_seen[world.cell_of(mid.x, mid.z).y * World.N + world.cell_of(mid.x, mid.z).x] == 0: return false
	if anywhere or p == null: return true
	if d.f == Defs.Faction.SPLITTER:
		return on_growth(p, mid)
	for b in p.buildings:
		if b.def.role in ["mine", "neutral"]: continue
		if Vector2(b.position.x - mid.x, b.position.z - mid.z).length() < b.radius + size.x * 1.5 + 20.0: return true
	return false

func place_building(key: String, own: int, cell: Vector2i, instant: bool) -> Building:
	var b := Building.new()
	add_child(b)
	b.setup(self, key, own, cell, instant)
	b.reset_physics_interpolation()
	buildings.append(b)
	if own >= 0: players[own].buildings.append(b)
	b.seen = human == null or own == human.id or fog_visible(b.position)
	b.visible = b.seen
	# Einheiten aus dem Bauplatz schieben
	if b.def.role != "mine":
		for u in units_near(b.position, b.radius + 2.0):
			if u.def.move != "air" and not u.burrowed and not world.is_free(u.position, u.def.move):
				var c := world.cell_center(world.nearest_free(world.cell_of(u.position.x, u.position.z), u.def.move))
				u.position = Vector3(c.x, u.position.y, c.z)
	if own >= 0 and not instant:
		players[own].stats.built += 1
		fx.sound("bau", b.position)
	if own >= 0 and b.def.role == "refinery" and not instant:
		spawn_unit(Defs.harvester(b.def.f), own, b.dock())
	if own >= 0 and b.def.role == "super":
		for q in players:
			if q.id != own: announce(q, "Warnung: %s errichtet %s!" % [players[own].name, b.def.name], "super")
	return b

func remove_building(b: Building) -> void:
	buildings.erase(b)
	if b.owner_id >= 0: players[b.owner_id].buildings.erase(b)
	if b.def.role != "mine": world.set_blocked(b.origin, b.size, false)
	if b.patch: b.patch.queue_free()
	if controls: controls.forget(b)
	b.queue_free()

func change_owner(b: Building, own: int) -> void:
	if b.owner_id >= 0: players[b.owner_id].buildings.erase(b)
	b.owner_id = own
	if own >= 0: players[own].buildings.append(b)
	b.target = null
	b.repairing = false
	b.rally = Vector3.INF
	b._build_model()
	if b.patch and own >= 0: b.patch.material_override = b._patch_material()
	if controls: controls.forget(b)

func capture(b: Building, own: int) -> void:
	var was := b.owner_id
	change_owner(b, own)
	fx.ring(b.position, b.radius * 1.6, players[own].color)
	announce(players[own], "%s erobert" % b.def.name, "gut", b.position)
	if was >= 0: announce(players[was], "%s verloren!" % b.def.name, "warnung", b.position)
	if mission: mission.on_capture(b)

func sell(b: Building) -> void:
	if b.dead or b.rising > 0.0 or b.def.role == "neutral": return
	b.evacuate()
	b.dead = true
	b.player().credits += b.def.cost * Defs.SELL_REFUND * b.hp / b.max_hp
	fx.shatter(b.position + Vector3(0, 2, 0), 24, b.player().color)
	fx.sound("bau", b.position)
	remove_building(b)

## Mobile Basis wird zum Hauptgebaeude.
func deploy(u: Unit) -> void:
	var k: String = u.def.deploys
	var c := world.cell_of(u.position.x, u.position.z) - (Defs.BUILDINGS[k].size as Vector2i) / 2
	for r in 9:
		for o in [Vector2i.ZERO, Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r), Vector2i(r, r), Vector2i(-r, -r)]:
			if can_place(k, c + o, u.player(), true):
				var f := u.hp / u.max_hp
				var own := u.owner_id
				u.remove_quietly()
				var b := place_building(k, own, c + o, false)
				b.hp = b.max_hp * f
				return
	announce(u.player(), "Hier ist kein Platz zum Aufbauen", "nein")

## Nova-Kern loest sich und wird wieder beweglich.
func pack(b: Building) -> void:
	if not b.def.has("packs") or b.rising > 0.0: return
	var f := b.hp / b.max_hp
	var own := b.owner_id
	var p := b.position
	b.dead = true
	remove_building(b)
	var u := spawn_unit(b.def.packs, own, p)
	u.hp = u.max_hp * f

# ------------------------------------------------------------ Superkraefte

func on_power_ready(p: PlayerState) -> void:
	announce(p, p.power_def().name + " ist bereit", "super")
	for q in players:
		if q != p: announce(q, "Warnung: %s von %s ist bereit!" % [p.power_def().name, p.name], "warnung")

func use_power(p: PlayerState, at: Vector3) -> void:
	if not p.power_ready(): return
	p.charge = 0.0
	var k: String = Defs.FACTIONS[p.faction].power
	at.y = world.height_at(at.x, at.z)
	for q in players: announce(q, "%s: %s!" % [p.name, Defs.POWERS[k].name], "super", at if q != p else Vector3.INF)
	powers_running.append({"k": k, "p": p, "at": at, "t": 0.0, "n": 0})

func _tick_powers(delta: float) -> void:
	for i in range(powers_running.size() - 1, -1, -1):
		var w: Dictionary = powers_running[i]
		w.t += delta
		var r: float = Defs.POWERS[w.k].radius
		match w.k:
			"trommelfeuer":
				while w.n < 24 and w.t > 1.5 + w.n * 0.25:
					w.n += 1
					var q: Vector3 = w.at + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * r * 0.75
					q.y = world.height_at(q.x, q.z)
					var own: int = w.p.id
					fx.shot(q + Vector3(randf_range(-20, 20), 90, 30), q, 0.8, 0.0, Color(1, 0.8, 0.4), 0.9, func():
						fx.explosion(q, 4.5, Color(1, 0.7, 0.3))
						blast(own, null, q, 330.0, "spreng", 8.0))
				if w.n >= 24: powers_running.remove_at(i)
			"wildwuchs":
				if w.n == 0 or w.t > w.n * 0.5:
					w.n += 1
					fx.ring(w.at, r * minf(w.n / 6.0, 1.0), w.p.color)
					fx.sound("saeure", w.at)
					fx.shatter(w.at + Vector3(randf_range(-r, r), 1, randf_range(-r, r)), 14, w.p.color)
					blast(w.p.id, null, w.at, 135.0, "saeure", r)
					if w.n == 6:
						for j in 8:
							var a := j * TAU / 8.0
							var u := spawn_unit("streuner", w.p.id, w.at + Vector3(cos(a), 0, sin(a)) * r * 0.5)
							u.command({"t": "amove", "p": w.at})
				if w.n >= 12: powers_running.remove_at(i)
			"rasterspeer":
				if w.t > 1.2 + w.n * 0.2:
					w.n += 1
					var a: float = w.n * 0.55
					var q: Vector3 = w.at + Vector3(cos(a), 0, sin(a)) * r * w.n / 26.0
					q.y = world.height_at(q.x, q.z)
					fx.beam(q + Vector3(0, 110, 0), q, w.p.color, 2.6, 0.3)
					fx.explosion(q, 3.0, w.p.color)
					fx.sound("laser", q)
					blast(w.p.id, null, q, 260.0, "energie", 6.5)
				if w.n >= 26: powers_running.remove_at(i)

# ------------------------------------------------------------ Sicht

func _fog_setup() -> void:
	fog_seen.resize(World.N * World.N)
	fog_now.resize(World.N * World.N)
	_fog_img = Image.create(World.N, World.N, false, Image.FORMAT_L8)
	_fog_img.fill(Color.WHITE)
	fog_tex = ImageTexture.create_from_image(_fog_img)
	ascii_mat.set_shader_parameter("fog_tex", fog_tex)
	ascii_mat.set_shader_parameter("map_half", World.HALF)

func _disc(r: int) -> Array:
	# Zeilenweise Spannen eines Kreises: [dz, halbe Breite]
	if not _discs.has(r):
		var a := []
		for z in range(-r, r + 1):
			a.append([z, int(sqrt(r * r - z * z + 0.5))])
		_discs[r] = a
	return _discs[r]

func _reveal(p: Vector3, sight: float) -> void:
	var c := world.cell_of(p.x, p.z)
	for s in _disc(maxi(int(sight / World.CELL), 1)):
		var z: int = c.y + s[0]
		if z < 0 or z >= World.N: continue
		for x in range(maxi(c.x - s[1], 0), mini(c.x + s[1], World.N - 1) + 1):
			fog_now[z * World.N + x] = 255

func _update_fog() -> void:
	if human == null: return
	fog_now.fill(0)
	for p in players:
		if p.team != human.team: continue
		for u in p.units: _reveal(u.position, u.sight)
		for b in p.buildings: _reveal(b.position, b.sight + b.radius)
	for w in powers_running: _reveal(w.at, 24.0)
	var img := PackedByteArray()
	img.resize(fog_now.size())
	for i in fog_now.size():
		if fog_now[i]:
			fog_seen[i] = 1
			img[i] = 255
		elif fog_seen[i]:
			img[i] = 105
	_fog_img.set_data(World.N, World.N, false, Image.FORMAT_L8, img)
	fog_tex.update(_fog_img)
	for u in units:
		if u.owner_id == human.id or players[u.owner_id].team == human.team: continue
		u.seen = fog_visible(u.position) and not u.hidden and u.inside == null
		u.visible = u.seen
	for b in buildings:
		if b.owner_id == human.id: continue
		if fog_visible(b.position) or (b.size.x > 2 and _any_visible(b)):
			b.seen = not b.hidden
		b.visible = b.seen

func _any_visible(b: Building) -> bool:
	for o in [Vector2i.ZERO, Vector2i(b.size.x - 1, 0), Vector2i(0, b.size.y - 1), b.size - Vector2i.ONE]:
		var c: Vector2i = b.origin + o
		if fog_now[c.y * World.N + c.x]: return true
	return false

func fog_visible(p: Vector3) -> bool:
	if human == null or fog_now.is_empty(): return true
	var c := world.cell_of(p.x, p.z)
	return fog_now[c.y * World.N + c.x] > 0

## Ist das ein Gegner des menschlichen Spielers?
func hostile(e: Entity) -> bool:
	return human != null and e.owner_id >= 0 and players[e.owner_id].team != human.team

# ------------------------------------------------------------ Meldungen und Ende

func announce(p: PlayerState, text: String, kind := "info", at := Vector3.INF) -> void:
	if p != human or hud == null: return
	hud.message(text, kind, at)
	match kind:
		"warnung", "super", "nein": fx.sound(kind, Vector3.INF, 0.5)
		"gut": fx.sound("fertig", Vector3.INF, 0.4)

func on_building_ready(p: PlayerState, key: String) -> void:
	announce(p, Defs.BUILDINGS[key].name + " fertig, Bauplatz wählen", "gut")

func on_building_lost(b: Building, _by: int) -> void:
	if b.owner_id >= 0: announce(players[b.owner_id], b.def.name + " zerstört!", "warnung", b.position)
	if mission: mission.on_destroyed(b)

func _alive(p: PlayerState) -> bool:
	for b in p.buildings:
		if not b.def.role in ["mine", "wall", "neutral", "def", "growth"]: return true
	for u in p.units:
		if u.def.has("deploys"): return true
	return false

func _check_defeat() -> void:
	if over: return
	for p in players:
		if p.defeated or (mission and mission.keep_alive(p)): continue
		if not _alive(p):
			p.defeated = true
			for u in p.units.duplicate(): u.hurt(99999.0, null, -1)
			for b in p.buildings.duplicate():
				if b.def.role != "neutral": b.hurt(99999.0, null, -1)
			if p != human: announce(human, p.name + " ist besiegt", "gut")
	if mission or human == null:
		if human and human.defeated: end(false)
		return
	if human.defeated:
		end(false)
		return
	for p in players:
		if p.team != human.team and not p.defeated: return
	end(true)

func end(won: bool) -> void:
	if over: return
	over = true
	fx.sound("sieg" if won else "pleite", Vector3.INF, 0.7)
	hud.show_result(won)
	finished.emit(won)
