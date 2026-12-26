class_name FilmBuehne
extends Node3D
## Die Schauplaetze der Filmsequenzen, aus den Grundformen von Models gebaut.
## Figuren stehen um den Ursprung, die Hauptkulisse liegt bei -Z.
## "ort" ist der Name des Schauplatzes, nach einem Doppelpunkt folgt die Variante.

var weit: Array = []             # Kameras "total:n":  [von, nach, Bildwinkel]
var nah: Array = []              # Kameras "detail:n"
var licht_haupt := Color(1.0, 0.85, 0.7)
var licht_kante := Color(0.5, 0.7, 1.0)
var licht_staerke := 1.0
var regen_farbe := Color(0.6, 0.9, 1.0)
var regen_feld := Rect2(-9, -15, 18, 20.5)      # x und z
var regen_gross := 1.0
var regen_hoch := 9.0
var umgebung := Environment.new()

var _t := 0.0
var _schwebend: Array[Node3D] = []
var _drehend: Array[Node3D] = []
var _flackernd: Array[Light3D] = []
var _rng := RandomNumberGenerator.new()
var _regen: MultiMeshInstance3D
var _riss: Node3D
var zeichen: Texture2D

func bauen(ort: String, atlas: Texture2D) -> void:
	zeichen = atlas
	_rng.seed = ort.hash()
	var teile := ort.split(":")
	var art := teile[1] if teile.size() > 1 else ""
	umgebung.background_mode = Environment.BG_COLOR
	umgebung.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	umgebung.tonemap_mode = Environment.TONE_MAPPER_AGX
	umgebung.tonemap_exposure = 1.15
	umgebung.ssao_enabled = true
	umgebung.ssao_intensity = 2.4
	umgebung.ssil_enabled = false
	umgebung.ssr_enabled = teile[0] in ["labor", "spiegelstadt", "kern"]
	umgebung.glow_enabled = true
	umgebung.glow_intensity = 0.7
	umgebung.glow_bloom = 0.04
	umgebung.fog_enabled = true
	umgebung.adjustment_enabled = true
	umgebung.adjustment_contrast = 1.08
	umgebung.adjustment_saturation = 1.08
	match teile[0]:
		"bunker": _bunker()
		"bruecke": _bruecke(art)
		"zelle": _zelle()
		"labor": _labor(art)
		"wildnis": _wildnis(art)
		"nest": _nest()
		"spiegelstadt": _spiegelstadt()
		"kern": _kern()

func _luft(himmel: Color, raum: Color, raum_kraft: float, nebel: Color, dichte: float) -> void:
	umgebung.background_color = himmel
	umgebung.ambient_light_color = raum
	umgebung.ambient_light_energy = raum_kraft
	umgebung.fog_light_color = nebel
	umgebung.fog_density = dichte

func _punkt(ort: Vector3, farbe: Color, kraft: float, weite: float, schatten := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = ort
	l.light_color = farbe
	l.light_energy = kraft
	l.omni_range = weite
	l.shadow_enabled = schatten
	add_child(l)
	return l

func _strahler(von: Vector3, nach: Vector3, farbe: Color, kraft: float, winkel: float) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = farbe
	l.light_energy = kraft
	l.spot_range = von.distance_to(nach) * 2.2
	l.spot_angle = winkel
	l.shadow_enabled = true
	add_child(l)
	l.look_at_from_position(von, nach, Vector3.UP if absf((nach - von).normalized().y) < 0.98 else Vector3.FORWARD)
	return l

## Flaeche mit wandernden Leuchtzeichen: Bildschirme, Hologramme, Schriftwaende
func _schirm(groesse: Vector2, ort: Vector3, drehung: Vector3, farbe: Color, spalten := 28, licht := 1.4, grund := 0.05) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = groesse
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/cinema/schirm.gdshader")
	m.set_shader_parameter("zeichen", zeichen)
	m.set_shader_parameter("farbe", farbe)
	m.set_shader_parameter("licht", licht)
	m.set_shader_parameter("grund", grund)
	m.set_shader_parameter("felder", Vector2(spalten, round(spalten * groesse.y / groesse.x * 0.6)))
	m.set_shader_parameter("versatz", _rng.randf() * 50.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = ort
	mi.rotation_degrees = drehung
	add_child(mi)
	return mi

func _beton(c := Color(0.34, 0.33, 0.32), kachel := 0.35) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var n := FastNoiseLite.new()
	n.frequency = 0.02
	n.fractal_octaves = 5
	var nt := NoiseTexture2D.new()
	nt.noise = n
	nt.seamless = true
	nt.width = 512
	nt.height = 512
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.55, 0.55))
	g.set_color(1, Color(1, 1, 1))
	nt.color_ramp = g
	var nn := NoiseTexture2D.new()
	nn.noise = n
	nn.seamless = true
	nn.as_normal_map = true
	nn.bump_strength = 5.0
	m.albedo_color = c
	m.albedo_texture = nt
	m.normal_enabled = true
	m.normal_texture = nn
	m.normal_scale = 0.7
	m.roughness = 0.85
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * kachel
	return m

func _text(text: String, ort: Vector3, drehung: Vector3, farbe: Color, hoehe: float) -> void:
	var l := Label3D.new()
	var s := SystemFont.new()
	s.font_names = PackedStringArray(["DejaVu Sans Mono", "Consolas", "Courier New", "monospace"])
	s.font_weight = 700
	l.font = s
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = hoehe / 96.0
	l.text = text
	l.modulate = farbe
	l.position = ort
	l.rotation_degrees = drehung
	add_child(l)

func _kristall(p: Node3D, ort: Vector3, s: float, m: Material) -> void:
	for i in 3:
		var h := s * _rng.randf_range(0.6, 1.3)
		Models.cyl(p, 0.0, h * 0.2, h, ort + Vector3(_rng.randf_range(-.3, .3), 0.45, _rng.randf_range(-.3, .3)) * s, m,
			Vector3(_rng.randf_range(-22, 22), _rng.randf() * 90, _rng.randf_range(-22, 22)), 6)

# ---------------------------------------------------------------- Eisenbund

func _bunker() -> void:
	_luft(Color(0.01, 0.01, 0.012), Color(0.6, 0.55, 0.55), 0.30, Color(0.10, 0.065, 0.035), 0.03)
	licht_haupt = Color(1.0, 0.76, 0.5)
	licht_kante = Color(0.55, 0.72, 1.0)
	var beton := _beton()
	var dunkel := _beton(Color(0.17, 0.17, 0.175), 0.6)
	var stahl := Models.mat(Color(0.12, 0.12, 0.13), 0.0, 0.45, 0.7)
	var bern := FilmFigur.BERNSTEIN
	var licht := Models.mat(bern, 2.5)
	Models.box(self, Vector3(11, 0.2, 11), Vector3(0, -0.1, 0), dunkel)
	Models.box(self, Vector3(11, 0.3, 11), Vector3(0, 3.65, 0), beton)
	for s: float in [-1.0, 1.0]:
		Models.box(self, Vector3(0.4, 3.6, 11), Vector3(5.4 * s, 1.75, 0), beton)
		Models.box(self, Vector3(11, 3.6, 0.4), Vector3(0, 1.75, 5.4 * s), beton)
		for i in 4:
			var z := -4.6 + i * 3.0
			Models.box(self, Vector3(0.55, 3.6, 0.6), Vector3(4.95 * s, 1.75, z), beton)
			Models.box(self, Vector3(0.05, 1.7, 0.07), Vector3(4.65 * s, 1.7, z), licht)
			Models.box(self, Vector3(1.0, 0.5, 0.35), Vector3(4.7 * s, 3.3, z), beton, Vector3(0, 0, 38 * s))
		for i in 3:
			Models.cyl(self, 0.06, 0.06, 11, Vector3((4.2 + i * 0.2) * s, 3.36, 0), stahl, Vector3(90, 0, 0), 10)
	for i in 4:
		Models.box(self, Vector3(11, 0.35, 0.4), Vector3(0, 3.4, -4.6 + i * 3.0), beton)
	# Lagewand mit Karten und Zahlen
	Models.box(self, Vector3(5.4, 2.1, 0.12), Vector3(0, 1.95, -5.12), stahl)
	_schirm(Vector2(2.3, 1.75), Vector3(0, 2.0, -5.04), Vector3.ZERO, bern, 64, 1.3)
	_schirm(Vector2(1.25, 0.82), Vector3(-1.9, 2.46, -5.04), Vector3.ZERO, bern, 30, 0.9)
	_schirm(Vector2(1.25, 0.82), Vector3(-1.9, 1.54, -5.04), Vector3.ZERO, Color(0.9, 0.3, 1.0), 30, 0.8)
	_schirm(Vector2(1.25, 0.82), Vector3(1.9, 2.46, -5.04), Vector3.ZERO, bern, 26, 0.8)
	_schirm(Vector2(1.25, 0.82), Vector3(1.9, 1.54, -5.04), Vector3.ZERO, Color(1.0, 0.35, 0.15), 34, 1.0)
	for s: float in [-1.0, 1.0]:
		# Banner mit dem Zeichen des Eisenbunds
		Models.box(self, Vector3(0.95, 2.5, 0.03), Vector3(3.6 * s, 2.0, -5.1), Models.mat(Color(0.32, 0.13, 0.03), 0.0, 0.95))
		_text("[#]", Vector3(3.6 * s, 2.35, -5.07), Vector3.ZERO, Color(1.0, 0.66, 0.2), 0.46)
		_text("=====", Vector3(3.6 * s, 1.75, -5.07), Vector3.ZERO, Color(1.0, 0.66, 0.2), 0.2)
		# Pulte an der Wand
		for i in 2:
			Models.box(self, Vector3(1.3, 0.85, 0.6), Vector3((1.0 + i * 1.6) * s, 0.42, -4.5), stahl)
			Models.box(self, Vector3(1.2, 0.05, 0.5), Vector3((1.0 + i * 1.6) * s, 0.9, -4.42), dunkel, Vector3(14, 0, 0))
			for k in 7:
				Models.box(self, Vector3(0.05, 0.02, 0.03), Vector3((1.0 + i * 1.6) * s - 0.45 + k * 0.15, 0.95, -4.36), licht if (k + i) % 3 else Models.mat(Color(1, 0.2, 0.1), 2.5))
	# hintere Wand: Stahltor
	Models.box(self, Vector3(2.4, 2.7, 0.2), Vector3(0, 1.35, 5.15), stahl)
	for i in 6:
		Models.box(self, Vector3(0.24, 2.6, 0.03), Vector3(-1.0 + i * 0.4, 1.35, 5.03), Models.mat(Color(0.5, 0.28, 0.05), 0.0, 0.8), Vector3(0, 0, 24))
	# Kartentisch mit Hologramm des Tals
	Models.box(self, Vector3(1.25, 0.72, 0.85), Vector3(0, 0.36, 0.3), stahl)
	Models.box(self, Vector3(1.5, 0.09, 1.1), Vector3(0, 0.77, 0.3), Models.mat(Color(0.09, 0.09, 0.1), 0.0, 0.3, 0.6))
	Models.box(self, Vector3(1.52, 0.015, 1.12), Vector3(0, 0.75, 0.3), licht)
	var rausch := FastNoiseLite.new()
	rausch.seed = 5
	rausch.frequency = 1.3
	var gelaende := Models.mat(Color(1.0, 0.5, 0.12), 0.3)
	var lila := Models.mat(Color(0.85, 0.2, 1.0), 3.0)
	for ix in 34:
		for iz in 24:
			var x := (ix - 16.5) * 0.04
			var z := (iz - 11.5) * 0.04
			var fluss := absf(z - 0.12 * sin(x * 7.0))
			if fluss < 0.05:
				continue
			var h := maxf(0.008, (rausch.get_noise_2d(x * 1.4, z * 1.4) + 0.25) * 0.3 * smoothstep(0.05, 0.3, fluss))
			if (ix + iz) % 2 == 0 or h > 0.05:
				Models.box(self, Vector3(0.026, h, 0.026), Vector3(x, 0.82 + h * 0.5, z + 0.3), gelaende)
	for i in 9:
		_kristall(self, Vector3(_rng.randf_range(-.5, .5), 0.86, 0.3 + _rng.randf_range(-.34, .34)), 0.075, lila)
	_punkt(Vector3(0, 1.25, 0.3), bern, 1.1, 3.2)
	_punkt(Vector3(0, 2.2, -3.9), bern, 1.6, 5.0)
	_strahler(Vector3(0, 3.4, 0.3), Vector3(0, 0, 0.3), Color(1.0, 0.85, 0.65), 5.0, 38)
	_punkt(Vector3(-4.0, 2.4, 2.6), Color(0.5, 0.65, 1.0), 2.2, 6.0)
	_punkt(Vector3(4.0, 2.4, 3.0), bern, 2.0, 6.0)
	for s: float in [-1.0, 1.0]:
		_punkt(Vector3(3.6 * s, 2.9, -2.4), Color(1.0, 0.8, 0.6), 1.8, 5.0)
	weit = [[Vector3(0.9, 1.75, 4.7), Vector3(0, 1.3, -0.6), 48], [Vector3(-3.6, 2.7, 3.9), Vector3(0.1, 1.0, -0.4), 46]]
	nah = [[Vector3(0.75, 1.35, 1.35), Vector3(0, 0.84, 0.28), 34]]

func _turm(ort: Vector3, b: float, h: float, wand: Material, fenster: Material) -> void:
	Models.box(self, Vector3(b, h, b), ort + Vector3(0, h * 0.5, 0), wand)
	for k in int(h * b * 0.35):
		var y := _rng.randf_range(1.0, h - 1.0)
		Models.box(self, Vector3(0.5, 0.35, 0.05), ort + Vector3(_rng.randf_range(-.42, .42) * b, y, b * 0.5 + 0.02), fenster)
	# oben zerfaellt der Turm in schwebende Bloecke
	for k in 9:
		var s := _rng.randf_range(0.25, 0.9)
		var c := Models.box(self, Vector3.ONE * s, ort + Vector3(_rng.randf_range(-.6, .6) * b, h + _rng.randf_range(0.2, 6.0), _rng.randf_range(-.6, .6) * b), wand if k % 3 else fenster,
			Vector3(_rng.randf() * 90, _rng.randf() * 90, 0))
		_schweben(c)

func _schweben(n: Node3D) -> void:
	n.set_meta("y", n.position.y)
	n.set_meta("p", _rng.randf() * TAU)
	_schwebend.append(n)

func _bruecke(art: String) -> void:
	var nacht := art == "stadt"
	_luft(Color(0.035, 0.05, 0.085), Color(0.4, 0.5, 0.75), 0.35, Color(0.10, 0.13, 0.19), 0.013)
	licht_haupt = Color(1.0, 0.8, 0.6)
	licht_kante = Color(0.45, 0.65, 1.0)
	regen_farbe = Color(0.55, 0.85, 1.0)
	var beton := _beton(Color(0.26, 0.26, 0.27))
	var stahl := Models.mat(Color(0.13, 0.14, 0.16), 0.0, 0.5, 0.6)
	var fenster := Models.mat(Color(1.0, 0.72, 0.35), 1.6)
	var mond := DirectionalLight3D.new()
	mond.light_color = Color(0.55, 0.7, 1.0)
	mond.light_energy = 0.55
	mond.shadow_enabled = true
	mond.rotation_degrees = Vector3(-32, 150, 0)
	add_child(mond)
	# Ufer, Fluss, Bruecke
	Models.box(self, Vector3(120, 1, 26), Vector3(0, -0.5, 8), beton)
	var wasser := Models.mat(Color(0.02, 0.05, 0.09), 0.0, 0.08, 0.3)
	Models.box(self, Vector3(160, 0.2, 60), Vector3(0, -3.2, -34), wasser)
	Models.box(self, Vector3(120, 1, 40), Vector3(0, -0.9, -84), beton)
	Models.box(self, Vector3(9, 0.7, 62), Vector3(0, -0.36, -34), beton)
	for s: float in [-1.0, 1.0]:
		for i in 11:
			var z := -6.0 - i * 5.6
			Models.box(self, Vector3(0.35, 5.0, 0.35), Vector3(4.6 * s, 2.3, z), stahl)
			Models.box(self, Vector3(0.22, 7.3, 0.22), Vector3(4.6 * s, 2.3, z - 2.8), stahl, Vector3(49 if i % 2 else -49, 0, 0))
			if i % 2 == 0:
				Models.sphere(self, 0.13, Vector3(4.4 * s, 4.95, z), Models.mat(Color(1.0, 0.75, 0.4), 5.0))
		Models.box(self, Vector3(0.4, 0.4, 62), Vector3(4.6 * s, 4.9, -34), stahl)
		Models.box(self, Vector3(0.12, 0.12, 62), Vector3(4.6 * s, 0.95, -34), stahl)
		_punkt(Vector3(4.0 * s, 4.4, -6), Color(1.0, 0.72, 0.4), 3.0, 9)
	for i in 5:
		Models.box(self, Vector3(9.4, 0.3, 0.3), Vector3(0, 4.9, -6.0 - i * 11.2), stahl)
		Models.box(self, Vector3(1.8, 7, 1.8), Vector3(0, -3.6, -9 - i * 13), beton)
	# Stadt auf beiden Seiten
	for i in 26:
		var x := _rng.randf_range(-62, 62)
		_turm(Vector3(x, -0.4, _rng.randf_range(-100, -70)), _rng.randf_range(4, 8), _rng.randf_range(8, 30) * (1.4 if nacht else 1.0), beton, fenster if _rng.randf() < 0.75 or nacht else Models.mat(FilmFigur.GRUEN, 1.3))
	if nacht:
		umgebung.ambient_light_energy = 0.9
		umgebung.background_color = Color(0.07, 0.10, 0.17)
		mond.light_energy = 1.3
		regen_feld = Rect2(-38, -62, 58, 44)
		regen_gross = 5.0
		regen_hoch = 30.0
		weit = [[Vector3(-6, 7, 6), Vector3(0, 6, -60), 50], [Vector3(3, 2, 4), Vector3(0, 4, -50), 50], [Vector3(14, 5.0, -12), Vector3(-6, 14, -84), 52]]
		return
	# Panzer sichern die Zufahrt, am anderen Ufer gruene Lichter
	for d: Array in [[Vector3(-3.4, 0, -3.8), 8.0], [Vector3(3.6, 0, -4.6), -6.0], [Vector3(-7.4, 0, 1.5), 24.0], [Vector3(7.6, 0, 2.0), -20.0]]:
		var p := Node3D.new()
		add_child(p)
		p.position = d[0]
		p.rotation_degrees.y = d[1]
		Models.iron_tank(p, FilmFigur.BERNSTEIN * 0.2)
	for i in 14:
		var p := Node3D.new()
		add_child(p)
		p.position = Vector3(_rng.randf_range(-3.2, 3.2) if i < 8 else _rng.randf_range(-22, 22), -0.02 if i < 8 else -0.4, -44 - i * 3.0 if i < 8 else -68.0)
		p.rotation_degrees.y = 180 + _rng.randf_range(-12, 12)
		Models.splitter_buggy(p, FilmFigur.GRUEN)
		Models.sphere(p, 0.16, Vector3(0.6, 1.1, -2.2), Models.mat(FilmFigur.GRUEN, 6.0))
		Models.sphere(p, 0.16, Vector3(-0.6, 1.1, -2.2), Models.mat(FilmFigur.GRUEN, 6.0))
	# Sandsaecke, Kisten und Zelte der Fluechtlinge im Ruecken
	for i in 16:
		Models.sphere(self, 0.34, Vector3(-3.0 + (i % 8) * 0.62 + (0.3 if i > 7 else 0.0), 0.16 + (0.27 if i > 7 else 0.0), -2.4), _beton(Color(0.33, 0.29, 0.21)), 0.36, 10).scale = Vector3(1.05, 1, 0.8)
	for i in 9:
		var zelt := Vector3(_rng.randf_range(-22, 22), 0.9, _rng.randf_range(9, 19))
		Models.prism(self, Vector3(2.6, 1.9, 3.2), zelt, Models.mat(Color(0.23, 0.22, 0.17), 0.0, 0.95), Vector3(0, _rng.randf() * 60, 0))
		_punkt(zelt + Vector3(0, 0.6, -2.2), Color(1.0, 0.6, 0.25), 1.6, 5)
		Models.sphere(self, 0.1, zelt + Vector3(0, 0.5, -2.2), Models.mat(Color(1.0, 0.65, 0.3), 5.0))
	_punkt(Vector3(0, 1.5, -52), FilmFigur.GRUEN, 6.0, 26)
	weit = [[Vector3(-3.4, 1.55, 5.6), Vector3(0.5, 1.5, -6), 50], [Vector3(1.9, 1.3, -3.2), Vector3(-0.6, 1.5, -40), 36], [Vector3(14, 5, -12), Vector3(-6, 14, -84), 52]]

func _zelle() -> void:
	_luft(Color(0.005, 0.005, 0.006), Color(0.6, 0.6, 0.62), 0.5, Color(0.05, 0.05, 0.05), 0.03)
	licht_haupt = Color(1.0, 0.88, 0.7)
	licht_kante = Color(0.45, 0.6, 0.9)
	var beton := _beton(Color(0.30, 0.30, 0.30), 0.5)
	var stahl := Models.mat(Color(0.16, 0.16, 0.17), 0.0, 0.5, 0.7)
	Models.box(self, Vector3(5.6, 0.2, 6.4), Vector3(0, -0.1, 0), _beton(Color(0.15, 0.15, 0.15), 0.8))
	Models.box(self, Vector3(5.6, 0.2, 6.4), Vector3(0, 3.0, 0), beton)
	for s: float in [-1.0, 1.0]:
		Models.box(self, Vector3(0.3, 3.2, 6.4), Vector3(2.8 * s, 1.5, 0), beton)
		Models.box(self, Vector3(5.6, 3.2, 0.3), Vector3(0, 1.5, 3.1 * s), beton)
		for i in 3:
			Models.box(self, Vector3(0.02, 0.02, 6.2), Vector3(2.64 * s, 0.8 + i * 0.8, 0), Models.mat(Color(0.06, 0.06, 0.06)))
	_punkt(Vector3(-1.9, 2.4, 1.9), Color(0.6, 0.7, 0.9), 0.9, 4.5)
	_punkt(Vector3(2.0, 2.4, -2.0), Color(0.6, 0.7, 0.9), 0.7, 4.0)
	# Gittertuer hinten, Tisch, Lampe
	Models.box(self, Vector3(1.4, 2.4, 0.1), Vector3(1.4, 1.2, 2.95), Models.mat(Color(0.03, 0.03, 0.03)))
	for i in 9:
		Models.cyl(self, 0.018, 0.018, 2.4, Vector3(0.78 + i * 0.155, 1.2, 2.86), stahl, Vector3.ZERO, 8)
	_schirm(Vector2(0.8, 0.45), Vector3(-1.5, 1.75, -2.93), Vector3.ZERO, FilmFigur.BERNSTEIN, 24, 0.6)
	Models.box(self, Vector3(1.05, 0.04, 0.6), Vector3(0.05, 0.74, -0.12), stahl)
	for x: float in [-0.42, 0.52]:
		Models.box(self, Vector3(0.05, 0.74, 0.5), Vector3(x, 0.37, -0.12), stahl)
	Models.cyl(self, 0.012, 0.012, 0.6, Vector3(0.1, 2.65, -0.25), stahl, Vector3.ZERO, 6)
	Models.cyl(self, 0.05, 0.24, 0.16, Vector3(0.1, 2.3, -0.25), stahl, Vector3.ZERO, 20)
	Models.sphere(self, 0.055, Vector3(0.1, 2.24, -0.25), Models.mat(Color(1.0, 0.9, 0.7), 7.0))
	_flackernd.append(_strahler(Vector3(0.1, 2.2, -0.25), Vector3(0.1, 0, -0.25), Color(1.0, 0.88, 0.68), 3.2, 60))
	# Riss in der Wand, anfangs unsichtbar
	_riss = Node3D.new()
	add_child(_riss)
	for i in 70:
		var y := _rng.randf_range(0.1, 2.7)
		var x := -0.9 + 0.35 * sin(y * 2.6) + _rng.randfn(0, 0.16 + 0.1 * y)
		var l := Models.box(_riss, Vector3(_rng.randf_range(.03, .16), _rng.randf_range(.03, .14), 0.06), Vector3(x, y, -2.95 + _rng.randf_range(0, 0.1)),
			Models.mat(FilmFigur.GRUEN, 3.0) if i % 3 == 0 else Models.mat(Color(0.02, 0.05, 0.02)))
		l.rotation.z = _rng.randf_range(-.4, .4)
	var schrift := _schirm(Vector2(1.5, 2.7), Vector3(-0.85, 1.45, -2.9), Vector3.ZERO, FilmFigur.GRUEN, 26, 2.2, 0.0)
	remove_child(schrift)
	_riss.add_child(schrift)
	var gl := _punkt(Vector3(-0.8, 1.4, -2.3), FilmFigur.GRUEN, 3.5, 5)
	remove_child(gl)
	_riss.add_child(gl)
	_riss.visible = false
	weit = [[Vector3(-2.2, 1.5, 2.6), Vector3(0.15, 1.05, -0.8), 48], [Vector3(2.3, 2.5, 2.5), Vector3(0, 0.9, -0.6), 48]]
	nah = [[Vector3(-0.2, 1.4, -0.6), Vector3(-0.85, 1.35, -2.9), 48]]

# ---------------------------------------------------------------- Nova

func _labor(art: String) -> void:
	var kaputt := art == "zerstoert"
	var still := art == "kiesel"
	_luft(Color(0.01, 0.014, 0.02), Color(0.6, 0.75, 0.9), 0.3 if kaputt else 0.4, Color(0.09, 0.05, 0.04) if kaputt else Color(0.07, 0.11, 0.14), 0.05 if kaputt else 0.018)
	licht_haupt = Color(0.85, 0.95, 1.0) if not still else Color(1.0, 0.9, 0.75)
	licht_kante = Color(1.0, 0.45, 0.2) if kaputt else Color(0.4, 0.85, 1.0)
	var cyan := FilmFigur.CYAN
	var weiss := Models.mat(Color(0.52, 0.55, 0.58) if not kaputt else Color(0.24, 0.24, 0.25), 0.0, 0.35, 0.1)
	var dunkel := Models.mat(Color(0.05, 0.06, 0.07), 0.0, 0.18, 0.4)
	var licht := Models.mat(cyan, 0.25 if still else (1.2 if kaputt else 2.6))
	Models.cyl(self, 8.5, 8.5, 0.2, Vector3(0, -0.1, 0), dunkel, Vector3.ZERO, 64)
	for r: float in [2.2, 4.3, 6.4]:
		Models.torus(self, r, r + 0.03, Vector3(0, 0.005, -3.0 if r < 3 else 0.0), licht)
	for i in 24:
		var a := i * TAU / 24.0
		var o := Vector3(sin(a), 0, cos(a))
		if kaputt and i in [4, 9, 17]:
			continue
		Models.box(self, Vector3(1.9, 4.6, 0.3), o * 7.6 + Vector3(0, 2.3, 0), weiss, Vector3(0, rad_to_deg(a), 0))
		Models.box(self, Vector3(0.05, 3.6, 0.05), o * 7.4 + Vector3(0, 2.1, 0) + Vector3(cos(a), 0, -sin(a)) * 0.98, licht)
		if i % 3 == 0:
			_schirm(Vector2(1.3, 0.75), o * 7.42 + Vector3(0, 1.9, 0), Vector3(0, rad_to_deg(a) + 180, 0), cyan if not kaputt else Color(1.0, 0.3, 0.12), 30, 0.25 if still else 1.0)
		Models.box(self, Vector3(0.35, 0.3, 7.6), o * 3.9 + Vector3(0, 4.6, 0), weiss, Vector3(0, rad_to_deg(a), 0)) if i % 2 == 0 else null
	Models.cyl(self, 8, 8, 0.2, Vector3(0, 4.95, 0), dunkel, Vector3.ZERO, 48)
	# das Geraet: Ringe um eine Kugel aus Licht
	var geraet := Node3D.new()
	geraet.position = Vector3(0, 1.75, -3.0)
	add_child(geraet)
	Models.cyl(self, 1.0, 1.35, 0.35, Vector3(0, 0.17, -3.0), weiss, Vector3.ZERO, 40)
	Models.torus(self, 0.98, 1.04, Vector3(0, 0.36, -3.0), licht)
	for i in 3:
		var ring := Node3D.new()
		ring.rotation_degrees = [Vector3(90, 0, 0), Vector3(62, 0, 30), Vector3(110, 0, -35)][i]
		geraet.add_child(ring)
		Models.torus(ring, 1.12 - i * 0.16, 1.24 - i * 0.16, Vector3.ZERO, weiss)
		Models.torus(ring, 1.105 - i * 0.16, 1.12 - i * 0.16, Vector3.ZERO, licht)
		for k in 8:
			Models.box(ring, Vector3(0.14, 0.12, 0.1), Vector3(sin(k * TAU / 8) * (1.18 - i * 0.16), 0, cos(k * TAU / 8) * (1.18 - i * 0.16)), dunkel, Vector3(0, k * 45, 0))
		if not still and not kaputt:
			ring.set_meta("tempo", [0.5, -0.8, 1.1][i])
			_drehend.append(ring)
	if still:
		Models.cyl(self, 0.16, 0.2, 1.0, Vector3(0, 0.75, -3.0), weiss, Vector3.ZERO, 24)
		var kiesel := Models.sphere(self, 0.07, Vector3(0, 1.29, -3.0), _beton(Color(0.42, 0.40, 0.37), 6.0), 0.09, 32)
		kiesel.scale = Vector3(1.25, 1, 0.95)
		_text("#", Vector3(0.012, 1.30, -2.931), Vector3(-8, 4, 0), Color(0.5, 1.3, 1.6), 0.03)
		_strahler(Vector3(0.7, 3.6, -2.0), Vector3(0, 1.2, -3.0), Color(1.0, 0.9, 0.75), 6.0, 24)
		_punkt(Vector3(0, 3.6, 1.0), Color(1.0, 0.9, 0.78), 1.6, 9)
		nah = [[Vector3(0.22, 1.42, -2.36), Vector3(0, 1.29, -3.0), 22]]
	else:
		var kern := Models.sphere(geraet, 0.42, Vector3.ZERO, Models.mat(Color(0.8, 0.97, 1.0), 0.6 if kaputt else 3.2), -1.0, 40)
		kern.visible = not kaputt
		var huelle := _schirm(Vector2(1.7, 1.7), Vector3(0, 1.75, -2.45), Vector3.ZERO, cyan, 34, 1.4, 0.0)
		(huelle.material_override as ShaderMaterial).set_shader_parameter("rund", 1.0)
		if not kaputt:
			_punkt(Vector3(0, 1.75, -2.6), Color(0.65, 0.93, 1.0), 4.0, 8, true)
		nah = [[Vector3(0.7, 1.7, -0.6), Vector3(0, 1.75, -3.0), 42]]
	for s: float in [-1.0, 1.0]:
		Models.box(self, Vector3(1.5, 0.95, 0.5), Vector3(2.5 * s, 0.47, -1.6), weiss, Vector3(0, 35 * s, 0))
		_schirm(Vector2(1.2, 0.55), Vector3(2.45 * s, 1.35, -1.65), Vector3(-10, 0 - 25 * s, 0), cyan, 34, 0.3 if still else 1.1, 0.03)
	_punkt(Vector3(-3.5, 3.6, 2.0), Color(0.7, 0.88, 1.0), 0.6 if kaputt else 1.4, 8)
	_punkt(Vector3(3.5, 3.6, 2.0), Color(1.0, 0.5, 0.25) if kaputt else Color(0.7, 0.88, 1.0), 1.4, 8)
	if kaputt:
		var schutt := _beton(Color(0.24, 0.24, 0.25), 0.9)
		for i in 60:
			var a := _rng.randf() * TAU
			var r := _rng.randf_range(2.6, 7.0)
			Models.box(self, Vector3(_rng.randf_range(.1, .7), _rng.randf_range(.06, .35), _rng.randf_range(.1, .6)), Vector3(sin(a) * r, 0.1, cos(a) * r), schutt,
				Vector3(_rng.randf_range(-30, 30), _rng.randf() * 180, _rng.randf_range(-30, 30)))
		for o: Vector3 in [Vector3(-3.6, 0.4, -2.6), Vector3(4.2, 0.4, -1.2), Vector3(-4.5, 0.4, 3.0)]:
			_flackernd.append(_punkt(o, Color(1.0, 0.42, 0.12), 3.0, 5.5))
			for i in 5:
				Models.prism(self, Vector3(0.16, 0.4, 0.1) * _rng.randf_range(0.6, 1.5), o + Vector3(_rng.randf_range(-.4, .4), -0.2, _rng.randf_range(-.4, .4)), Models.mat(Color(1.0, 0.45, 0.1), 4.0), Vector3(0, _rng.randf() * 90, _rng.randf_range(-15, 15)))
	weit = [[Vector3(1.5, 1.7, 4.9), Vector3(0, 1.7, -2.6), 50], [Vector3(-4.5, 2.6, 3.5), Vector3(0, 1.4, -1.6), 50]]

func _spiegelstadt() -> void:
	_luft(Color(0.34, 0.48, 0.60), Color(0.75, 0.88, 1.0), 0.55, Color(0.52, 0.68, 0.80), 0.010)
	licht_haupt = Color(1.0, 0.96, 0.9)
	licht_kante = Color(0.5, 0.9, 1.0)
	licht_staerke = 1.1
	var sonne := DirectionalLight3D.new()
	sonne.light_color = Color(1.0, 0.93, 0.84)
	sonne.light_energy = 1.0
	sonne.shadow_enabled = true
	sonne.rotation_degrees = Vector3(-38, 205, 0)
	add_child(sonne)
	var weiss := Models.mat(Color(0.75, 0.8, 0.84), 0.0, 0.22, 0.1)
	var glas := Models.mat(Color(0.30, 0.46, 0.56), 0.0, 0.08, 0.7)
	var licht := Models.mat(FilmFigur.CYAN, 2.0)
	Models.cyl(self, 5.5, 5.2, 0.3, Vector3(0, -0.15, 0), weiss, Vector3.ZERO, 6)
	for r: float in [2.4, 4.4]:
		Models.torus(self, r, r + 0.035, Vector3(0, 0.005, 0), licht)
	for i in 6:
		var a := (i + 0.5) * TAU / 6.0
		Models.box(self, Vector3(4.6, 0.05, 0.05), Vector3(sin(a) * 4.7, 1.0, cos(a) * 4.7), weiss, Vector3(0, rad_to_deg(a), 0))
		Models.box(self, Vector3(4.6, 0.95, 0.02), Vector3(sin(a) * 4.7, 0.5, cos(a) * 4.7), _durchsichtig(Color(0.6, 0.9, 1.0, 0.13)), Vector3(0, rad_to_deg(a), 0))
	# Stadt nach unten und ihr Spiegelbild nach oben
	for i in 90:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(24, 85)
		var b := _rng.randf_range(2.0, 5.5)
		var h := _rng.randf_range(8, 34) * (1.0 - r / 140.0)
		var o := Vector3(sin(a) * r, 0, cos(a) * r)
		var m: Material = glas if i % 3 else weiss
		for s: float in [-1.0, 1.0]:
			var y := 26.0 - h * 0.5 if s > 0 else -13.0 + h * 0.5
			Models.cyl(self, b * (0.62 if s < 0 else 1.0), b * (1.0 if s < 0 else 0.62), h, o + Vector3(0, y, 0), m, Vector3(0, i * 31.0, 0), 6 if i % 2 else 4)
			Models.torus(self, b * 0.92, b * 1.0, o + Vector3(0, y + h * 0.2 * s, 0), licht)
	for i in 3:
		# die drei Kerne kreisen um die Plattform
		var arm := Node3D.new()
		arm.rotation.y = i * TAU / 3.0
		arm.set_meta("tempo", 0.35)
		add_child(arm)
		_drehend.append(arm)
		Models.sphere(arm, 0.34, Vector3(0, 2.7, -6.4), Models.mat(Color(0.8, 1.0, 1.0), 3.0), -1.0, 6)
		Models.torus(arm, 0.5, 0.55, Vector3(0, 2.7, -6.4), weiss, Vector3(70, 0, 0))
	weit = [[Vector3(2.0, 1.2, 6.4), Vector3(-0.2, 3.2, -4), 58], [Vector3(-1.4, 1.35, 5.2), Vector3(0, 2.5, -6), 54]]

func _durchsichtig(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	return m

func _kern() -> void:
	_luft(Color(0.008, 0.012, 0.02), Color(0.6, 0.8, 1.0), 0.4, Color(0.03, 0.05, 0.08), 0.02)
	licht_haupt = Color(0.88, 0.96, 1.0)
	licht_kante = Color(0.45, 0.8, 1.0)
	Models.cyl(self, 30, 30, 0.2, Vector3(0, -0.1, 0), Models.mat(Color(0.015, 0.02, 0.03), 0.0, 0.06, 0.5), Vector3.ZERO, 64)
	for i in 30:
		var a := i * TAU / 30.0
		var r := _rng.randf_range(8, 17)
		_schirm(Vector2(_rng.randf_range(1.2, 3.2), 13), Vector3(sin(a) * r, 5.5, cos(a) * r), Vector3(0, rad_to_deg(a) + 180, 0), Color(0.4, 0.8, 1.0), 12 + i % 9, _rng.randf_range(0.35, 1.1), 0.0)
	# das leere Blatt aus Licht
	var blatt := Models.box(self, Vector3(1.5, 2.2, 0.03), Vector3(0, 2.2, -3.4), Models.mat(Color(0.85, 0.96, 1.0), 2.0))
	_schweben(blatt)
	_punkt(Vector3(0, 2.2, -2.9), Color(0.75, 0.93, 1.0), 4.0, 9, true)
	for i in 40:
		_schweben(Models.box(self, Vector3.ONE * _rng.randf_range(.04, .16), Vector3(_rng.randf_range(-5, 5), _rng.randf_range(.3, 5), _rng.randf_range(-7, -1)), Models.mat(Color(0.5, 0.85, 1.0), 1.6), Vector3(i * 9, i * 23, 0)))
	regen_farbe = Color(0.55, 0.88, 1.0)
	weit = [[Vector3(0.6, 1.45, 5.2), Vector3(0, 1.75, -2.5), 50], [Vector3(-3.5, 2.4, 4), Vector3(0, 1.5, -1), 50]]

# ---------------------------------------------------------------- Splitter

func _boden(farbe: Color, wellen: float, groesse := 60.0) -> void:
	var rausch := FastNoiseLite.new()
	rausch.seed = 11
	rausch.frequency = 0.09
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 70
	var hoehe := func(x: float, z: float) -> float:
		var d := Vector2(x, z).length()
		return (rausch.get_noise_2d(x, z) + 0.2) * wellen * smoothstep(3.5, 11.0, d) - 0.01
	for iz in n:
		for ix in n:
			var q: Array[Vector3] = []
			for e: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var x := (float(ix + e.x) / n - 0.5) * groesse
				var z := (float(iz + e.y) / n - 0.5) * groesse
				q.append(Vector3(x, hoehe.call(x, z), z))
			for v in q:
				st.set_smooth_group(0)
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _beton(farbe, 0.5)
	add_child(mi)

func _sporen(farbe: Color, zahl: int, weite: float) -> void:
	for i in zahl:
		_schweben(Models.sphere(self, _rng.randf_range(0.008, 0.028), Vector3(_rng.randf_range(-weite, weite), _rng.randf_range(0.3, 4.0), _rng.randf_range(-weite, weite * 0.3)), Models.mat(farbe, 5.0), -1.0, 6))

func _wildnis(art: String) -> void:
	var gruen := FilmFigur.GRUEN
	var hell := art == "geteilt"
	if hell:
		_luft(Color(0.50, 0.52, 0.50), Color(0.75, 0.85, 0.95), 0.5, Color(0.62, 0.60, 0.50), 0.022)
		licht_haupt = Color(1.0, 0.87, 0.68)
		licht_kante = Color(1.0, 0.8, 0.5)
	elif art == "feuer":
		_luft(Color(0.03, 0.065, 0.06), Color(0.45, 0.65, 0.65), 1.1, Color(0.035, 0.09, 0.075), 0.045)
		licht_haupt = Color(0.75, 1.0, 0.6)
		licht_kante = Color(0.35, 0.65, 0.9)
	else:
		_luft(Color(0.22, 0.27, 0.30), Color(0.6, 0.75, 0.85), 0.4, Color(0.28, 0.33, 0.34), 0.035)
		licht_haupt = Color(0.95, 0.95, 0.9)
		licht_kante = Color(0.5, 1.0, 0.6)
	regen_farbe = Color(0.75, 0.95, 0.9)
	var sonne := DirectionalLight3D.new()
	sonne.light_color = Color(1.0, 0.85, 0.62) if hell else Color(0.5, 0.75, 0.95)
	sonne.light_energy = 1.7 if hell else (0.7 if art == "feuer" else 0.7)
	sonne.shadow_enabled = true
	sonne.rotation_degrees = Vector3(-24, 200, 0)
	add_child(sonne)
	_boden(Color(0.20, 0.26, 0.12) if hell else Color(0.13, 0.15, 0.12), 3.0)
	for i in 26:
		var a := _rng.randf_range(0.45, 0.9 + PI * 1.1) + PI * 0.38
		var r := _rng.randf_range(4.6, 19)
		var p := Node3D.new()
		p.position = Vector3(sin(a) * r, -0.15, cos(a) * r)
		p.scale = Vector3.ONE * _rng.randf_range(0.45, 1.25)
		p.rotation.y = _rng.randf() * TAU
		add_child(p)
		if hell and i % 2 == 0:
			_baum(p)
		else:
			Models.splitter_growth(p, gruen * 0.35, i + 1)
	var stein := _beton(Color(0.30, 0.32, 0.33), 0.5)
	for i in 26:
		var o := Vector3(_rng.randf_range(-15, 15), _rng.randf_range(3.0, 9.5), _rng.randf_range(-20, -5))
		_schweben(Models.box(self, Vector3(_rng.randf_range(.3, 1.6), _rng.randf_range(.3, 1.3), _rng.randf_range(.3, 1.6)), o, stein if i % 4 else Models.mat(gruen, 1.2), Vector3(_rng.randf() * 60, _rng.randf() * 90, 0)))
	var ruine := _beton(Color(0.25, 0.26, 0.28), 0.4)
	for i in 6:
		Models.box(self, Vector3(3.4, _rng.randf_range(6, 15), 3.4), Vector3(-19 + i * 7.6, 3, -24 - i % 2 * 5), ruine, Vector3(_rng.randf_range(-7, 7), i * 20, _rng.randf_range(-7, 7)))
	_sporen(Color(1.0, 0.85, 0.5) if hell else gruen, 70, 9)
	if art == "feuer":
		var f := Vector3(0.25, 0, 0.55)
		for i in 7:
			Models.box(self, Vector3(0.6, 0.07, 0.09), f + Vector3(0, 0.05 + 0.02 * i, 0), Models.mat(Color(0.12, 0.09, 0.06)), Vector3(6, i * 51, 4))
		for i in 12:
			var fl := Models.cyl(self, 0.0, 0.07, _rng.randf_range(.2, .5), f + Vector3(_rng.randf_range(-.13, .13), 0.26, _rng.randf_range(-.13, .13)), Models.mat(Color(0.45, 1.0, 0.35), 3.0), Vector3(_rng.randf_range(-9, 9), 0, _rng.randf_range(-9, 9)), 5)
			fl.set_meta("flamme", _rng.randf() * TAU)
			_schwebend.append(fl)
		_flackernd.append(_punkt(f + Vector3(0, 0.55, 0), Color(0.7, 1.0, 0.5), 2.0, 7, true))
	weit = [[Vector3(-1.6, 1.3, 5.4), Vector3(0.4, 1.6, -3), 50], [Vector3(4.6, 2.0, 4.2), Vector3(0, 1.3, -2), 50]]

func _baum(p: Node3D) -> void:
	var rinde := Models.mat(Color(0.17, 0.11, 0.07), 0.0, 0.95)
	var laub := [Models.mat(Color(0.18, 0.30, 0.08), 0.0, 0.95), Models.mat(Color(0.28, 0.36, 0.10), 0.0, 0.95)]
	Models.cyl(p, 0.13, 0.3, 4.4, Vector3(0, 2.2, 0), rinde, Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4)), 9)
	for i in 44:
		var o := Vector3(_rng.randfn(0, 0.95), 4.7 + _rng.randfn(0, 0.65), _rng.randfn(0, 0.95))
		Models.sphere(p, _rng.randf_range(0.22, 0.5), o, laub[i % 2], -1.0, 7)

func _nest() -> void:
	_luft(Color(0.004, 0.008, 0.005), Color(0.6, 0.62, 0.52), 0.6, Color(0.02, 0.05, 0.02), 0.045)
	licht_haupt = Color(1.0, 0.88, 0.62)
	licht_kante = Color(0.4, 1.0, 0.45)
	regen_farbe = FilmFigur.GRUEN
	var gruen := FilmFigur.GRUEN
	var haut := _beton(Color(0.30, 0.29, 0.19), 0.7)
	haut.cull_mode = BaseMaterial3D.CULL_DISABLED
	var knochen := Models.mat(Color(0.40, 0.37, 0.28), 0.0, 0.75)
	var rost := _beton(Color(0.28, 0.15, 0.08), 1.2)
	var glut := Models.mat(gruen, 2.6)
	_boden(Color(0.11, 0.11, 0.075), 1.6, 26)
	var kuppel := Models.sphere(self, 8.2, Vector3(0, -0.6, -0.5), haut, 11.0, 40)
	kuppel.name = "Kuppel"
	for i in 14:
		# Rippen laufen vom Boden bis zur Kuppelspitze
		var a := i * TAU / 14.0
		var letzter := Vector3.ZERO
		for k in 11:
			var w := deg_to_rad(4 + k * 8.4)
			var o := Vector3(sin(a) * cos(w) * 7.7, sin(w) * 4.65 - 0.5, cos(a) * cos(w) * 7.7 - 0.5)
			if k > 0:
				var m := Models.cyl(self, 0.13 - k * 0.006, 0.14 - k * 0.006, o.distance_to(letzter) * 1.12, (o + letzter) * 0.5, knochen if i % 3 else rost, Vector3.ZERO, 7)
				var y := (o - letzter).normalized()
				var x := y.cross(Vector3(cos(a), 0, -sin(a))).normalized()
				m.basis = Basis(x, y, x.cross(y))
			letzter = o
		var a2 := a + TAU / 28.0
		for k in 3:
			var w := deg_to_rad(14 + k * 19 + _rng.randf_range(-5, 5))
			var o := Vector3(sin(a2) * cos(w) * 7.75, sin(w) * 4.7 - 0.5, cos(a2) * cos(w) * 7.75 - 0.5)
			Models.sphere(self, _rng.randf_range(0.10, 0.27), o, glut, -1.0, 14)
	for i in 10:
		var a := _rng.randf_range(PI * 0.62, PI * 1.38)      # nie vor der Kamera
		var p := Node3D.new()
		p.position = Vector3(sin(a) * 5.4, -0.1, cos(a) * 5.4)
		p.scale = Vector3.ONE * _rng.randf_range(0.3, 0.6)
		add_child(p)
		Models.splitter_growth(p, gruen * 0.35, i + 20)
	for i in 34:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(3.4, 6.2)
		Models.box(self, Vector3(_rng.randf_range(.15, .8), _rng.randf_range(.1, .6), _rng.randf_range(.15, .8)), Vector3(sin(a) * r, 0.18, cos(a) * r), rost, Vector3(_rng.randf_range(-25, 25), _rng.randf() * 180, _rng.randf_range(-25, 25)))
	_sporen(gruen, 50, 5)
	# Plan der Festung im Staub
	for i in 5:
		Models.box(self, Vector3(1.0, 0.006, 0.025), Vector3(0, 0.006, 0.45), Models.mat(Color(0.7, 1.0, 0.5), 1.2), Vector3(0, i * 72, 0)).position += Vector3(sin(deg_to_rad(i * 72.0)) * 0.68, 0, cos(deg_to_rad(i * 72.0)) * 0.68 - 0.1)
	_flackernd.append(_punkt(Vector3(0, 0.7, -3.4), gruen, 2.6, 7))
	_punkt(Vector3(-4.2, 2.0, 0.5), gruen, 1.5, 6)
	_punkt(Vector3(4.2, 2.4, -0.8), Color(1.0, 0.75, 0.4), 1.6, 6)
	_punkt(Vector3(0, 3.4, 1.5), Color(0.85, 1.0, 0.7), 0.7, 6)
	weit = [[Vector3(0.5, 1.5, 5.0), Vector3(0, 1.45, -1.2), 52], [Vector3(-3.6, 1.1, 3.2), Vector3(0.1, 1.2, -0.9), 50]]

# ---------------------------------------------------------------- Effekte

func riss_zeigen() -> void:
	if _riss:
		_riss.visible = true

func regen(an: bool) -> void:
	if an and _regen == null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		var q := QuadMesh.new()
		q.size = Vector2(0.045, 0.075) * regen_gross
		mm.mesh = q
		mm.instance_count = 2600
		for i in mm.instance_count:
			var o := Vector3(_rng.randf_range(regen_feld.position.x, regen_feld.end.x), 0, _rng.randf_range(regen_feld.position.y, regen_feld.end.y))
			mm.set_instance_transform(i, Transform3D(Basis(), o))
			mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
		_regen = MultiMeshInstance3D.new()
		_regen.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/cinema/zeichenregen.gdshader")
		m.set_shader_parameter("zeichen", zeichen)
		m.set_shader_parameter("farbe", regen_farbe)
		m.set_shader_parameter("hoehe", regen_hoch)
		_regen.material_override = m
		_regen.custom_aabb = AABB(Vector3(-60, -2, -80), Vector3(120, 50, 100))
		_regen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_regen)
	if _regen:
		_regen.visible = an

func _process(delta: float) -> void:
	_t += delta
	for n in _schwebend:
		if n.has_meta("flamme"):
			n.scale.y = 1.0 + 0.45 * sin(_t * 9.0 + n.get_meta("flamme"))
		else:
			n.position.y = n.get_meta("y") + sin(_t * 0.7 + n.get_meta("p")) * 0.13
			n.rotate_y(delta * 0.12)
	for n in _drehend:
		n.rotate_object_local(Vector3.UP, delta * n.get_meta("tempo"))
	for l in _flackernd:
		if not l.has_meta("k"):
			l.set_meta("k", l.light_energy)
		l.light_energy = l.get_meta("k") * (0.88 + 0.08 * sin(_t * 11.0) + 0.06 * sin(_t * 17.3 + 1.0))
