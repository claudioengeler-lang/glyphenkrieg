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
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = c * 0.7
	body_mat.emission_enabled = true
	body_mat.emission = c
	body_mat.emission_energy_multiplier = 0.9
	body_mat.roughness = 0.5

	var hull := MeshInstance3D.new()
	var hull_mesh := BoxMesh.new()
	if faction == Faction.EISENBUND:
		hull_mesh.size = Vector3(2.6, 1.1, 3.6)   # breit und schwer
	else:
		hull_mesh.size = Vector3(2.0, 0.8, 3.2)   # flach und schnell
	hull.mesh = hull_mesh
	hull.material_override = body_mat
	hull.position.y = hull_mesh.size.y * 0.5 + 0.2
	add_child(hull)

	_turret = Node3D.new()
	_turret.position.y = hull_mesh.size.y + 0.45
	add_child(_turret)
	var dome := MeshInstance3D.new()
	var dome_mesh := CylinderMesh.new()
	dome_mesh.top_radius = 0.7
	dome_mesh.bottom_radius = 0.9
	dome_mesh.height = 0.6
	dome.mesh = dome_mesh
	dome.material_override = body_mat
	_turret.add_child(dome)
	var barrel := MeshInstance3D.new()
	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.top_radius = 0.15
	barrel_mesh.bottom_radius = 0.18
	barrel_mesh.height = 2.4
	barrel.mesh = barrel_mesh
	barrel.material_override = body_mat
	barrel.rotation.x = deg_to_rad(90)
	barrel.position = Vector3(0, 0.05, -1.4)
	_turret.add_child(barrel)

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
