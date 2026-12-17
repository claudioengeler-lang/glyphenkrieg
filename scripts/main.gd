extends Node3D
## GLYPHENKRIEG – Grafik-Test
## Baut eine kleine Karte mit Gelaende, Fluss, Glyphit-Feldern, zwei Basen
## und Panzern beider Fraktionen. Alles wird als 3D gerendert und dann
## vom ASCII-Shader in Zeichen umgewandelt.
##
## Steuerung: Linksklick / Rahmen ziehen = auswaehlen, Rechtsklick = fahren,
## WASD / Pfeile = Kamera, Q / E = drehen, Mausrad = zoomen, F1 = ASCII an/aus.

const MAP_SIZE := 200.0
const MAP_RES := 160
const WATER_LEVEL := -4.5
const BASE_A := Vector2(-58, 55)   # Eisenbund
const BASE_B := Vector2(58, -55)   # Splitter

var noise := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var rig: RtsCamera
var ascii_mat: ShaderMaterial
var units: Array[Unit] = []
var hud_label: Label
var select_box: Panel
var _drag_start := Vector2.ZERO
var _dragging := false
var _floaters: Array[Node3D] = []
var _time := 0.0

# Screenshot-Modus fuer automatische Tests: --screenshot=pfad.png [--raw] [--select]
var _shot_path := ""
var _shot_frames := 0

func _ready() -> void:
	noise.seed = 2071
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	detail.seed = 7
	detail.frequency = 0.08

	_build_environment()
	_build_terrain()
	_build_water()
	_build_glyphit_fields()
	_build_ruins()
	_build_bases()
	_spawn_units()
	_build_camera_and_ascii()
	_build_hud()
	_parse_args()

# ---------------------------------------------------------------- Welt

func height_at(x: float, z: float) -> float:
	var h := 3.0 + noise.get_noise_2d(x, z) * 16.0 + detail.get_noise_2d(x, z) * 0.6
	# Fluss quer ueber die Karte
	var river_z := 22.0 * sin(x * 0.028) + 6.0 * sin(x * 0.07)
	var d := absf(z - river_z)
	if d < 11.0:
		var t := 1.0 - d / 11.0
		h = lerpf(h, -8.0, t * t * (3.0 - 2.0 * t))
	# Flache Bauplaetze fuer die Basen
	for b in [BASE_A, BASE_B]:
		var bd := Vector2(x, z).distance_to(b)
		if bd < 30.0:
			var k := clampf((bd - 18.0) / 12.0, 0.0, 1.0)
			h = lerpf(2.0, h, k * k)
	# Rand der Karte steigt zu Bergen an
	var edge := maxf(absf(x), absf(z)) - MAP_SIZE * 0.42
	if edge > 0.0:
		h += edge * edge * 0.08
	return h

func _terrain_color(h: float, slope: float) -> Color:
	var sand := Color(0.55, 0.48, 0.32)
	var grass := Color(0.22, 0.32, 0.2)
	var rock := Color(0.42, 0.42, 0.46)
	var snow := Color(0.85, 0.88, 0.95)
	var c := grass
	if h < WATER_LEVEL + 1.2:
		c = sand
	elif h > 14.0:
		c = rock.lerp(snow, clampf((h - 14.0) / 8.0, 0.0, 1.0))
	elif h > 7.0:
		c = grass.lerp(rock, (h - 7.0) / 7.0)
	if slope > 0.45:
		c = c.lerp(rock, clampf((slope - 0.45) * 2.5, 0.0, 1.0))
	return c

func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := MAP_SIZE / MAP_RES
	var half := MAP_SIZE * 0.5
	for iz in MAP_RES:
		for ix in MAP_RES:
			var x0 := -half + ix * step
			var z0 := -half + iz * step
			var quad := [
				Vector3(x0, 0, z0), Vector3(x0 + step, 0, z0),
				Vector3(x0, 0, z0 + step), Vector3(x0 + step, 0, z0 + step)]
			for i in 4:
				quad[i].y = height_at(quad[i].x, quad[i].z)
			for tri in [[0, 1, 2], [1, 3, 2]]:
				var a: Vector3 = quad[tri[0]]
				var b: Vector3 = quad[tri[1]]
				var c: Vector3 = quad[tri[2]]
				var n := (b - a).cross(c - a).normalized()
				if n.y < 0: n = -n
				var slope := 1.0 - n.y
				for v in [a, b, c]:
					st.set_color(_terrain_color(v.y, slope))
					st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mi.material_override = mat
	mi.name = "Terrain"
	add_child(mi)

func _build_water() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(MAP_SIZE, MAP_SIZE)
	mi.mesh = pm
	mi.position.y = WATER_LEVEL
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.3, 0.75)
	mat.emission_enabled = true
	mat.emission = Color(0.05, 0.25, 0.7)
	mat.emission_energy_multiplier = 0.5
	mat.metallic = 0.3
	mat.roughness = 0.15
	mi.material_override = mat
	mi.name = "Water"
	add_child(mi)

func _build_glyphit_fields() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.2, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.85, 0.2, 1.0)
	mat.emission_energy_multiplier = 2.2
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var fields := [Vector2(-30, 40), Vector2(-62, 20), Vector2(30, -40), Vector2(62, -20), Vector2(0, -5)]
	for f in fields:
		for i in 14:
			var p: Vector2 = f + Vector2(rng.randf_range(-7, 7), rng.randf_range(-7, 7))
			var shard := MeshInstance3D.new()
			var prism := PrismMesh.new()
			var s := rng.randf_range(0.6, 1.4)
			prism.size = Vector3(0.8 * s, 2.6 * s, 0.8 * s)
			shard.mesh = prism
			shard.material_override = mat
			shard.position = Vector3(p.x, height_at(p.x, p.y) + prism.size.y * 0.4, p.y)
			shard.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
			add_child(shard)

func _build_ruins() -> void:
	# Rasterfall-Truemmer: zerbrochene Tuerme und schwebende Bloecke
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.58, 0.62)
	mat.roughness = 0.8
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.6, 0.9, 1.0)
	glow.emission_enabled = true
	glow.emission = Color(0.4, 0.8, 1.0)
	glow.emission_energy_multiplier = 1.2
	var rng := RandomNumberGenerator.new()
	rng.seed = 1984
	for i in 18:
		var p := Vector2(rng.randf_range(-80, 80), rng.randf_range(-80, 80))
		if p.distance_to(BASE_A) < 28 or p.distance_to(BASE_B) < 28:
			continue
		var h := height_at(p.x, p.y)
		if h < WATER_LEVEL + 0.5:
			continue
		var tower := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rng.randf_range(3, 6), rng.randf_range(6, 16), rng.randf_range(3, 6))
		tower.mesh = bm
		tower.material_override = mat
		tower.position = Vector3(p.x, h + bm.size.y * 0.5 - 1.0, p.y)
		tower.rotation = Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12))
		add_child(tower)
		for k in rng.randi_range(1, 3):
			var block := MeshInstance3D.new()
			var cm := BoxMesh.new()
			var s := rng.randf_range(0.8, 2.0)
			cm.size = Vector3(s, s, s)
			block.mesh = cm
			block.material_override = glow if rng.randf() < 0.4 else mat
			block.position = tower.position + Vector3(rng.randf_range(-4, 4), bm.size.y * 0.5 + rng.randf_range(2, 7), rng.randf_range(-4, 4))
			block.set_meta("base_y", block.position.y)
			block.set_meta("phase", rng.randf() * TAU)
			add_child(block)
			_floaters.append(block)

func _faction_mat(c: Color, glow := 0.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 0.6
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = glow
	return m

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

func _build_bases() -> void:
	var amber: Color = Unit.FACTION_COLORS[Unit.Faction.EISENBUND]
	var green: Color = Unit.FACTION_COLORS[Unit.Faction.SPLITTER]
	# Eisenbund: Gebaeude um die Kommandozentrale, Waende und Tuerme am Rand
	var iron := _base_node(BASE_A, -20.0)
	Models.iron_command_center(_part(iron, Vector3(0, 0, 0), 0), amber)
	Models.iron_reactor(_part(iron, Vector3(-13, 0, 6), 0), amber)
	Models.iron_refinery(_part(iron, Vector3(12, 0, 5), -90), amber)
	Models.iron_factory(_part(iron, Vector3(-2, 0, 15), 180), amber)
	for t in [Vector3(14, 0, -12), Vector3(-14, 0, -12), Vector3(20, 0, 14)]:
		Models.iron_tower(_part(iron, t, 0), amber)
	Models.iron_wall(_part(iron, Vector3(0, 0, -13), 0), 24.0)
	Models.iron_wall(_part(iron, Vector3(20, 0, 1), 90), 22.0)

	# Splitter: Nest, Schrottplatz, Wucherungen, Stacheltuerme
	var nest := _base_node(BASE_B, 150.0)
	Models.splitter_nest(_part(nest, Vector3(0, 0, 0), 0), green)
	Models.splitter_scrapyard(_part(nest, Vector3(13, 0, 6), 30), green)
	for i in 4:
		Models.splitter_growth(_part(nest, Vector3(cos(i * 1.7) * 13, 0, sin(i * 1.7) * 13), 0), green, i + 3)
	for t in [Vector3(-14, 0, -10), Vector3(8, 0, -15), Vector3(-16, 0, 8)]:
		Models.splitter_spike_tower(_part(nest, t, 0), green)

func _base_node(center: Vector2, yaw_deg: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(center.x, height_at(center.x, center.y), center.y)
	n.rotation.y = deg_to_rad(yaw_deg)
	add_child(n)
	return n

func _part(base: Node3D, pos: Vector3, yaw_deg: float) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = deg_to_rad(yaw_deg)
	base.add_child(n)
	return n

func _spawn_units() -> void:
	var spots_a := [Vector2(-40, 38), Vector2(-36, 44), Vector2(-44, 32), Vector2(-32, 36), Vector2(-46, 42)]
	var spots_b := [Vector2(40, -38), Vector2(36, -44), Vector2(44, -32), Vector2(32, -36)]
	for p in spots_a:
		_spawn(Unit.Faction.EISENBUND, p, deg_to_rad(-135))
	for p in spots_b:
		_spawn(Unit.Faction.SPLITTER, p, deg_to_rad(45))

func _spawn(f: Unit.Faction, p: Vector2, yaw: float) -> void:
	var u := Unit.new()
	u.faction = f
	u.speed = 9.0 if f == Unit.Faction.EISENBUND else 14.0
	u.height_fn = height_at
	u.position = Vector3(p.x, height_at(p.x, p.y), p.y)
	u.rotation.y = yaw
	add_child(u)
	units.append(u)

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.4, 0.55)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.07, 0.1)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(35), 0)
	add_child(sun)

func _build_camera_and_ascii() -> void:
	rig = RtsCamera.new()
	rig.position = Vector3(-30, 0, 30)
	rig.rotation.y = deg_to_rad(-20)
	add_child(rig)

	var atlas := GlyphAtlas.new()
	add_child(atlas)

	ascii_mat = ShaderMaterial.new()
	ascii_mat.shader = load("res://shaders/ascii_post.gdshader")
	ascii_mat.set_shader_parameter("glyph_atlas", atlas.get_texture())
	ascii_mat.set_shader_parameter("ramp_count", GlyphAtlas.ramp_count())
	ascii_mat.set_shader_parameter("glyph_count", GlyphAtlas.glyph_string().length())
	var gl: bool = RenderingServer.get_rendering_device() == null
	ascii_mat.set_shader_parameter("opengl_depth", 1.0 if gl else 0.0)

	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	quad.mesh = qm
	quad.material_override = ascii_mat
	quad.extra_cull_margin = 16384.0
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.name = "AsciiPost"
	rig.camera.add_child(quad)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_label = Label.new()
	hud_label.position = Vector2(16, 12)
	hud_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
	hud_label.add_theme_font_size_override("font_size", 15)
	hud_label.text = "GLYPHENKRIEG · Grafik-Test\n" \
		+ "Linksklick / Rahmen: auswählen   Rechtsklick: fahren\n" \
		+ "WASD: Kamera   Q/E: drehen   Mausrad: zoomen   F1: ASCII an/aus"
	layer.add_child(hud_label)
	select_box = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.border_color = Color(1, 1, 1, 0.8)
	sb.set_border_width_all(1)
	select_box.add_theme_stylebox_override("panel", sb)
	select_box.visible = false
	select_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(select_box)

# ---------------------------------------------------------------- Eingabe

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_ascii"):
		var on: float = ascii_mat.get_shader_parameter("enabled")
		ascii_mat.set_shader_parameter("enabled", 0.0 if on > 0.5 else 1.0)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_drag_start = event.position
				_dragging = true
			elif _dragging:
				_dragging = false
				select_box.visible = false
				_finish_selection(event.position, event.shift_pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			var hit = _ground_point(event.position)
			if hit != null:
				_command_move(hit)
	elif event is InputEventMouseMotion and _dragging:
		var r := Rect2(_drag_start, event.position - _drag_start).abs()
		select_box.visible = r.size.length() > 6
		select_box.position = r.position
		select_box.size = r.size

func _finish_selection(end: Vector2, additive: bool) -> void:
	var cam := rig.camera
	var rect := Rect2(_drag_start, end - _drag_start).abs()
	if not additive:
		for u in units:
			u.selected = false
	if rect.size.length() < 6:
		var best: Unit = null
		var best_d := 40.0
		for u in units:
			if cam.is_position_behind(u.global_position):
				continue
			var d := cam.unproject_position(u.global_position + Vector3.UP).distance_to(end)
			if d < best_d:
				best_d = d
				best = u
		if best:
			best.selected = true
	else:
		for u in units:
			if not cam.is_position_behind(u.global_position) \
					and rect.has_point(cam.unproject_position(u.global_position)):
				u.selected = true

func _ground_point(screen: Vector2):
	# Strahl in die Szene schicken und den Schnittpunkt mit dem Gelaende suchen
	var cam := rig.camera
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	var t := 0.0
	var prev := from
	while t < 500.0:
		t += 1.0
		var p := from + dir * t
		if p.y <= height_at(p.x, p.z):
			# fein nachsuchen
			var lo := t - 1.0
			var hi := t
			for i in 12:
				var mid := (lo + hi) * 0.5
				var q := from + dir * mid
				if q.y <= height_at(q.x, q.z): hi = mid
				else: lo = mid
			var hit := from + dir * hi
			return Vector3(hit.x, height_at(hit.x, hit.z), hit.z)
		prev = p
	return null

func _command_move(p: Vector3) -> void:
	var sel := units.filter(func(u): return u.selected)
	if sel.is_empty():
		return
	var cols := ceili(sqrt(sel.size()))
	for i in sel.size():
		var off := Vector3((i % cols - (cols - 1) * 0.5) * 5.0, 0, (i / cols) * 5.0)
		sel[i].move_to(p + off)

# ---------------------------------------------------------------- Ablauf

func _process(delta: float) -> void:
	_time += delta
	for r in find_children("Radar", "Node3D", true, false):
		r.rotate_y(delta * r.get_meta("spin", 0.5))
	for b in _floaters:
		b.position.y = b.get_meta("base_y") + sin(_time * 0.8 + b.get_meta("phase")) * 0.6
		b.rotate_y(delta * 0.3)
	if _shot_path != "":
		_shot_frames += 1
		if _shot_frames == 50:
			var img := get_viewport().get_texture().get_image()
			img.save_png(_shot_path)
			print("Screenshot gespeichert: ", _shot_path)
			get_tree().quit()

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screenshot="):
			_shot_path = a.trim_prefix("--screenshot=")
		elif a == "--raw":
			ascii_mat.set_shader_parameter("enabled", 0.0)
		elif a == "--select":
			for i in 3:
				units[i].selected = true
		elif a == "--base":
			rig.position = Vector3(BASE_A.x + 6, 0, BASE_A.y - 8)
			rig.rotation.y = deg_to_rad(-30)
			rig.zoom = 48.0
			rig._target_zoom = 48.0
		elif a == "--nest":
			rig.position = Vector3(BASE_B.x - 4, 0, BASE_B.y + 6)
			rig.rotation.y = deg_to_rad(160)
			rig.zoom = 46.0
			rig._target_zoom = 46.0
		elif a == "--tanks":
			rig.position = Vector3(-39, 0, 38)
			rig.rotation.y = deg_to_rad(-40)
			rig.zoom = 18.0
			rig._target_zoom = 18.0
		elif a == "--close":
			rig.position = Vector3(-38, 0, 30)
			rig.zoom = 26.0
			rig._target_zoom = 26.0
