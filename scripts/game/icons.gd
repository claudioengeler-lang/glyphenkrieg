class_name Icons
extends SubViewport
## Fotografiert jedes Modell einmal fuer die Bauleiste. Pro Bild ein Motiv, damit nichts stockt.

var textures := {}
var _todo: Array = []
var _model: Node3D
var _wait := 0
var _now := ""
var _color := Color.WHITE
var _cam: Camera3D

func start(keys: Array, color: Color) -> void:
	_color = color
	for k in keys:
		if not textures.has(k) and not _todo.has(k): _todo.append(k)

func _ready() -> void:
	size = Vector2i(132, 104)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam = Camera3D.new()
	_cam.fov = 32
	add_child(_cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.light_energy = 1.7
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.9)
	env.ambient_light_energy = 0.9
	_cam.environment = env

func _process(_d: float) -> void:
	if DisplayServer.get_name() == "headless": return
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			textures[_now] = ImageTexture.create_from_image(get_texture().get_image())
			_model.queue_free()
			_model = null
		return
	if _todo.is_empty():
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_now = _todo.pop_front()
	_model = ModelFactory.build(_now, _color)
	add_child(_model)
	var d := Defs.get_def(_now)
	var box := _bounds(_model)
	var r := box.size.length() * 0.5
	var dir := Vector3(0.62, 0.5, -0.75) if not Defs.BUILDINGS.has(_now) else Vector3(0.5, 0.55, -0.8)
	_cam.position = box.get_center() + dir.normalized() * r * (3.7 if d.get("cat", "") == "inf" else 3.45)
	_cam.look_at(box.get_center())
	_wait = 3

func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var q: Node = c
		while q != n:
			t = (q as Node3D).transform * t
			q = q.get_parent()
		var b: AABB = t * (c as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out
