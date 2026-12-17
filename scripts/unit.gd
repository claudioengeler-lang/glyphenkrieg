class_name Unit
extends Node3D
## Eine einfache Bodeneinheit (Panzer). Faehrt zum Zielpunkt und folgt dem Gelaende.

enum Faction { EISENBUND, SPLITTER }

const FACTION_COLORS := {
	Faction.EISENBUND: Color(1.0, 0.62, 0.15),   # Bernstein
	Faction.SPLITTER: Color(0.35, 1.0, 0.3),     # Gift-Gruen
}

@export var faction: Faction = Faction.EISENBUND
@export var speed := 9.0
@export var turn_speed := 4.0

var selected := false: set = set_selected
var target := Vector3.ZERO
var moving := false
var height_fn: Callable

var _ring: MeshInstance3D
var _turret: Node3D

func _ready() -> void:
	_build_mesh()
	set_selected(false)

func _build_mesh() -> void:
	var c: Color = FACTION_COLORS[faction]
	if faction == Faction.EISENBUND:
		_turret = Models.iron_tank(self, c)
	else:
		_turret = Models.splitter_buggy(self, c)

	_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.4
	ring_mesh.outer_radius = 2.7
	_ring.mesh = ring_mesh
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1, 1, 1)
	_ring.material_override = ring_mat
	_ring.position.y = 0.25
	add_child(_ring)

func set_selected(v: bool) -> void:
	selected = v
	if _ring:
		_ring.visible = v

func move_to(p: Vector3) -> void:
	target = p
	moving = true

func _process(delta: float) -> void:
	if not moving:
		return
	var to := Vector3(target.x - position.x, 0, target.z - position.z)
	var dist := to.length()
	if dist < 0.4:
		moving = false
		return
	var desired_yaw := atan2(-to.x, -to.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(turn_speed * delta, 0.0, 1.0))
	var facing := -global_basis.z
	var aligned := clampf(facing.dot(to / dist), 0.0, 1.0)
	var step := minf(dist, speed * delta * (0.25 + 0.75 * aligned))
	position += to / dist * step
	if height_fn.is_valid():
		position.y = height_fn.call(position.x, position.z)
