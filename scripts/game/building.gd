class_name Building
extends Entity
## Gebaeude: Bauanimation, Verteidigung, Reparatur, Wucherboden, Besatzung in Ruinen.
## Gebaeude zeigen mit der Vorderseite zur Kamera (+Z). Dort kommen auch die Einheiten heraus.

const RISE_TIME := 1.6

var origin := Vector2i.ZERO
var size := Vector2i.ONE
var rising := 0.0                  # Restzeit der Bauanimation
var rally := Vector3.INF
var repairing := false
var inside: Array[Unit] = []
var patch: MeshInstance3D
var _t := randf()
var _smoke := 0.0

func setup(g: Game, k: String, own: int, cell: Vector2i, instant: bool) -> void:
	game = g
	key = k
	owner_id = own
	is_building = true
	def = Defs.BUILDINGS[k]
	max_hp = def.hp
	hp = max_hp
	size = def.size
	origin = cell
	sight = def.sight
	radius = (size.x + size.y) * 0.25 * World.CELL
	var c := game.world
	position = Vector3(-World.HALF + (origin.x + size.x * 0.5) * World.CELL, 0, -World.HALF + (origin.y + size.y * 0.5) * World.CELL)
	position.y = c.height_at(position.x, position.z)
	rotation.y = PI
	hidden = def.role == "mine"
	rising = 0.0 if instant else RISE_TIME
	_build_model()
	if def.role != "mine":
		c.set_blocked(origin, size, true)
	_make_patch()
	_apply_rise()

func _make_patch() -> void:
	if def.has("growth"):
		patch = game.world.make_patch(position, def.growth, _patch_material())

func _patch_material() -> StandardMaterial3D:
	var m := Models.mat(player().color.lerp(Color(0.12, 0.16, 0.08), 0.72), 0.12, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _apply_rise() -> void:
	var f := 1.0 - rising / RISE_TIME
	model.scale = Vector3(1, maxf(f, 0.04), 1)

## Punkt vor dem Tor: hier laden Sammler ab und erscheinen neue Einheiten.
func dock() -> Vector3:
	var p := position + Vector3(0, 0, size.y * 0.5 * World.CELL + 3.0)
	if not game.world.is_free(p, "ground"):
		p = game.world.cell_center(game.world.nearest_free(game.world.cell_of(p.x, p.z), "ground"))
	return p

func powered() -> bool:
	return owner_id < 0 or def.power >= 0 or not player().low_power()

func can_be_captured() -> bool:
	if owner_id < 0: return def.get("capture", false)
	return def.role != "wall" and def.role != "mine" and def.role != "def" and inside.is_empty()

func can_enter(u: Unit) -> bool:
	if u.def.cat != "inf" or not u.def.has("w") or u.def.move != "ground": return false
	if inside.size() >= def.garrison: return false
	return inside.is_empty() or inside[0].owner_id == u.owner_id

func add_inside(u: Unit) -> void:
	inside.append(u)
	u.inside = self
	u.visible = false
	u.selected = false
	u.stop_moving()
	u.position = position + Vector3(0, 7, 0)
	if owner_id != u.owner_id:
		game.change_owner(self, u.owner_id)

func evacuate(hurt_them := false) -> void:
	for u in inside:
		u.inside = null
		u.visible = true
		var p := game.world.cell_center(game.world.nearest_free(game.world.cell_of(position.x + randf_range(-4, 4), position.z + size.y * 1.5 + 2.0), "ground"))
		u.position = p
		u.reset_physics_interpolation()
		u.command({"t": "idle"})
		if hurt_them: u.hp *= 0.5
	inside.clear()
	if not dead and def.has("garrison"):
		game.change_owner(self, -1)

func tick(delta: float) -> void:
	if dead: return
	if rising > 0.0:
		rising = maxf(rising - delta, 0.0)
		_apply_rise()
		return
	_t -= delta
	cool_weapons(delta)
	if _t <= 0.0:
		_t = randf_range(0.35, 0.5)
		_slow_tick()
	if def.has("w") and powered():
		if valid_target(target) and edge_dist(target) <= max_range():
			try_fire(target)
		aim_turret(delta)
	if powered():
		spin_parts(delta)
	if repairing: _repair(delta)
	if hp < max_hp * 0.45:
		_smoke -= delta
		if _smoke <= 0.0:
			_smoke = 0.7
			game.fx.smoke(position + Vector3(randf_range(-1, 1) * radius * 0.5, 4, randf_range(-1, 1) * radius * 0.5))

func _slow_tick() -> void:
	if def.has("w") and powered() and not valid_target(target):
		target = null
	if def.has("w") and powered():
		if target == null or edge_dist(target) > max_range():
			target = game.find_target(self, max_range())
	if owner_id < 0: return
	if def.has("income"):
		player().credits += def.income * 0.425
	if def.has("shield"):
		for u in game.units_near(position, def.shield):
			if u.owner_id == owner_id:
				u.max_shield = maxf(u.max_shield, u.max_hp * 0.2)
				u.shield = minf(u.shield + u.max_shield * 0.06, u.max_shield)
	if def.has("heals"):
		for u in game.units_near(position, def.heals):
			if u.owner_id == owner_id and u.def.cat == "veh": u.heal(u.max_hp * 0.02)
	if def.role == "mine":
		for u in game.units_near(position, 2.8):
			if is_enemy(u) and u.layer() == "g" and u.def.move != "air" and not u.burrowed:
				dead = true
				game.blast(owner_id, null, position, 240.0, "spreng", 5.5)
				game.fx.explosion(position, 3.0, player().color)
				game.remove_building(self)
				return

func _repair(delta: float) -> void:
	if hp >= max_hp:
		repairing = false
		return
	var part := delta / 18.0                   # volle Reparatur in 18 Sekunden
	var cost: float = def.cost * Defs.REPAIR_COST * part
	if player().credits < cost: return
	player().credits -= cost
	heal(max_hp * part)

func die(by: int) -> void:
	evacuate(true)
	if owner_id >= 0: player().stats.lost += 1
	for i in 1 + size.x:
		game.fx.explosion(position + Vector3(randf_range(-1, 1) * radius * 0.7, 1.5, randf_range(-1, 1) * radius * 0.7), 2.5 + size.x * 0.7,
			player().color if owner_id >= 0 else Color(0.7, 0.85, 1.0))
	game.fx.shatter(position + Vector3(0, 3, 0), 20 + size.x * size.y * 3, player().color if owner_id >= 0 else Color(0.7, 0.85, 1.0))
	if def.role != "wall" and def.role != "mine":
		for i in 2:
			game.world.add_crystal(position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), def.cost * 0.08, World.Crystal.SCHROTT)
	game.remove_building(self)
	game.on_building_lost(self, by)
