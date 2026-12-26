class_name Minimap
extends Control
## Uebersichtskarte. Braucht wie im Feld ein Radargebaeude mit Strom.

var game: Game
var _ground: ImageTexture
var _pings: Array = []
var _drag := false
var _t := 0.0
var _map: TextureRect
var _dots: Control

const FOG_SHADER := "shader_type canvas_item;
uniform sampler2D fog : filter_linear;
void fragment() { COLOR = vec4(texture(TEXTURE, UV).rgb * (0.12 + texture(fog, UV).r) * step(0.02, texture(fog, UV).r), 1.0); }"

func _ready() -> void:
	clip_contents = true
	var img := Image.create(World.N, World.N, false, Image.FORMAT_RGB8)
	var w := game.world
	for z in World.N:
		for x in World.N:
			var h := w.heights[(z * 2 + 1) * World.HN + x * 2 + 1]
			var c := Color(0.2, 0.28, 0.17).lightened(clampf((h - 2.0) * 0.03, 0.0, 0.25))
			if h < World.WATER: c = Color(0.08, 0.2, 0.5)
			elif w.base_ground[z * World.N + x]: c = Color(0.36, 0.36, 0.4)
			img.set_pixel(x, z, c)
	_ground = ImageTexture.create_from_image(img)
	_map = TextureRect.new()
	_map.texture = _ground
	_map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = FOG_SHADER
	m.set_shader_parameter("fog", game.fog_tex)
	_map.material = m
	_dots = Control.new()
	_dots.draw.connect(_draw_dots)
	for c in [_map, _dots]:
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(c)

func online() -> bool:
	var p := game.human
	return p.count_role("radar") > 0 and not p.low_power() or game.config.get("reveal", false)

func ping(p: Vector3) -> void:
	_pings.append({"p": p, "t": 2.5})

func _process(delta: float) -> void:
	_t -= delta
	for i in range(_pings.size() - 1, -1, -1):
		_pings[i].t -= delta
		if _pings[i].t <= 0: _pings.remove_at(i)
	if _t <= 0.0 or not _pings.is_empty():
		_t = 0.12
		_map.visible = online()
		_dots.queue_redraw()

func _to_map(p: Vector3) -> Vector2:
	return Vector2((p.x + World.HALF) / (2 * World.HALF), (p.z + World.HALF) / (2 * World.HALF)) * size

func _to_world(p: Vector2) -> Vector3:
	return Vector3(p.x / size.x * 2 * World.HALF - World.HALF, 0, p.y / size.y * 2 * World.HALF - World.HALF)

func _gui_input(ev: InputEvent) -> void:
	accept_event()
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed and game.controls.mode == Controls.Mode.POWER and online():
				game.use_power(game.human, _to_world(ev.position))
				game.controls.set_mode(Controls.Mode.NORMAL)
				return
			if ev.pressed and game.controls.mode == Controls.Mode.ATTACK and online():
				game.controls.order_move(_to_world(ev.position), "amove", ev.shift_pressed)
				game.controls.set_mode(Controls.Mode.NORMAL)
				return
			_drag = ev.pressed
			if _drag: game.controls.jump_to(_to_world(ev.position))
		elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed and online():
			var p := _to_world(ev.position)
			p.y = game.world.height_at(p.x, p.z)
			game.controls.smart_order(p, null, ev.shift_pressed)
	elif ev is InputEventMouseMotion and _drag:
		game.controls.jump_to(_to_world(ev.position))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.03))

func _draw_dots() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if not online():
		var why := "ENERGIEMANGEL" if game.human.count_role("radar") > 0 else "KEIN RADAR"
		for i in 60:
			var q := Vector2(fmod(i * 73.0 + game.time * 40.0, size.x), fmod(i * 41.0, size.y))
			_dots.draw_string(UiKit.font(), q, "#%+:=."[i % 6], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.09))
		_dots.draw_string(UiKit.font(), Vector2(0, size.y * 0.52), why, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, UiKit.DIM)
	else:
		var w := game.world
		for i in w.c_pos.size():
			if w.c_amt[i] > 30.0 and w.c_kind[i] != World.Crystal.SCHROTT and game.fog_seen[w.cell_of(w.c_pos[i].x, w.c_pos[i].z).y * World.N + w.cell_of(w.c_pos[i].x, w.c_pos[i].z).x]: _dots.draw_rect(Rect2(_to_map(w.c_pos[i]), Vector2(2, 2)), Color(0.9, 0.4, 1))
		for b in game.buildings:
			if not b.seen or b.def.role == "mine": continue
			var c: Color = Color(0.8, 0.8, 0.85) if b.owner_id < 0 else game.players[b.owner_id].color
			var s := Vector2(b.size) * size / float(World.N)
			_dots.draw_rect(Rect2(_to_map(b.position) - s * 0.5, s.max(Vector2(3, 3))), c)
		for u in game.units:
			if u.visible or u.owner_id == game.human.id: _dots.draw_rect(Rect2(_to_map(u.position) - Vector2(1.5, 1.5), Vector2(3, 3)), game.players[u.owner_id].color.lightened(0.25))
	for p in _pings:
		_dots.draw_arc(_to_map(p.p), 4.0 + fmod(p.t, 0.8) * 26.0, 0, TAU, 20, Color(1, 0.3, 0.2), 2.0)
	# Bildausschnitt
	var v := get_viewport_rect().size
	var pts := PackedVector2Array()
	for q in [Vector2(0, 0), Vector2(v.x, 0), v, Vector2(0, v.y), Vector2(0, 0)]:
		var from := game.rig.camera.project_ray_origin(q)
		var dir := game.rig.camera.project_ray_normal(q)
		if dir.y > -0.05: dir.y = -0.05
		pts.append(_to_map(from + dir * (from.y / -dir.y)))
	_dots.draw_polyline(pts, Color(1, 1, 1, 0.8), 1.5)
	_dots.draw_rect(r, UiKit.LINE, false, 2.0)
