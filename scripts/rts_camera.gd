class_name RtsCamera
extends Node3D
## Strategie-Kamera: verschieben (WASD / Pfeile / Bildschirmrand),
## drehen (Q / E oder mittlere Maustaste), zoomen (Mausrad).

@export var pan_speed := 40.0
@export var rotate_speed := 1.6
@export var zoom_min := 18.0
@export var zoom_max := 120.0
@export var edge_margin := 12
@export var bounds := 95.0

## Liefert die Gelaendehoehe, damit die Kamera ueber Huegel mitgeht.
var ground_fn := Callable()

## Breite der Seitenleiste in Pixeln: die Bildmitte rueckt um die Haelfte nach rechts.
var side_panel := 0.0

var zoom := 55.0
var _target_zoom := 55.0
var _pitch := deg_to_rad(-52.0)
var _dragging_rotate := false
var camera: Camera3D

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.far = 600.0
	add_child(camera)
	_update_camera()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_target_zoom = clampf(_target_zoom * 0.9, zoom_min, zoom_max)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_target_zoom = clampf(_target_zoom * 1.1, zoom_min, zoom_max)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging_rotate = event.pressed
	elif event is InputEventMouseMotion and _dragging_rotate:
		rotate_y(-event.relative.x * 0.005)
		_pitch = clampf(_pitch - event.relative.y * 0.004, deg_to_rad(-80), deg_to_rad(-25))

func _process(delta: float) -> void:
	# Kamera laeuft unabhaengig vom Spieltempo
	delta = minf(delta / maxf(Engine.time_scale, 0.01), 0.1)
	var dir := Vector2(
		Input.get_axis("cam_left", "cam_right"),
		Input.get_axis("cam_forward", "cam_back"))
	var vp := get_viewport()
	if vp and DisplayServer.window_is_focused():
		var m := vp.get_mouse_position()
		var s := vp.get_visible_rect().size
		if m.x >= 0 and m.y >= 0 and m.x <= s.x and m.y <= s.y:
			if m.x < edge_margin: dir.x -= 1
			elif m.x > s.x - edge_margin: dir.x += 1
			if m.y < edge_margin: dir.y -= 1
			elif m.y > s.y - edge_margin: dir.y += 1
	if dir != Vector2.ZERO:
		dir = dir.limit_length(1.0)
		var move := (basis.x * dir.x + basis.z * dir.y) * pan_speed * (zoom / 55.0) * delta
		position += Vector3(move.x, 0, move.z)
		position.x = clampf(position.x, -bounds, bounds)
		position.z = clampf(position.z, -bounds, bounds)
	var rot := Input.get_axis("cam_rot_left", "cam_rot_right")
	if rot != 0.0:
		rotate_y(-rot * rotate_speed * delta)
	if ground_fn.is_valid():
		position.y = lerpf(position.y, maxf(ground_fn.call(position.x, position.z), 0.0), clampf(delta * 3.0, 0.0, 1.0))
	zoom = lerpf(zoom, _target_zoom, clampf(delta * 8.0, 0.0, 1.0))
	_update_camera()

func _update_camera() -> void:
	if camera == null:
		return
	camera.position = Vector3(0, -sin(_pitch), cos(_pitch)) * zoom
	camera.rotation = Vector3(_pitch, 0, 0)
	if side_panel > 0.0 and is_inside_tree():
		camera.h_offset = side_panel * tan(deg_to_rad(camera.fov * 0.5)) * zoom / get_viewport().get_visible_rect().size.y
