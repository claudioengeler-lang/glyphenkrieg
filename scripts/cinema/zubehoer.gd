class_name FilmZubehoer
extends RefCounted
## Uniformteile, Abzeichen und Geraete der Filmfiguren, aus Grundformen gebaut
## und an die Knochen gehaengt. Alle Orte sind im Figurraum in Ruhelage angegeben.

static func _an(f: FilmFigur, knochen: String, ort: Vector3) -> Node3D:
	var b := BoneAttachment3D.new()
	b.bone_name = knochen
	f.skelett.add_child(b)
	var n := Node3D.new()
	n.position = ort - f.skelett.get_bone_global_rest(f.skelett.find_bone(knochen)).origin
	b.add_child(n)
	return n

static func _k(f: FilmFigur, knochen: String) -> Vector3:
	return f.skelett.get_bone_global_rest(f.skelett.find_bone(knochen)).origin

static func _text(p: Node3D, text: String, farbe: Color, hoehe: float, ort := Vector3.ZERO) -> void:
	var l := Label3D.new()
	var schrift := SystemFont.new()
	schrift.font_names = PackedStringArray(["DejaVu Sans Mono", "Consolas", "Courier New", "monospace"])
	schrift.font_weight = 700
	l.font = schrift
	l.font_size = 64
	l.outline_size = 0
	l.pixel_size = hoehe / 64.0
	l.text = text
	l.modulate = farbe * 1.6
	l.position = ort
	p.add_child(l)

static func anbringen(f: FilmFigur, angaben: Dictionary) -> void:
	match f.wer:
		"mira": _eisenbund(f, 0 if angaben.get("ohne_rang", false) else 2)
		"brandt": _eisenbund(f, 4)
		"arak": _nova(f)
		"kael": _kael(f)
		"juno": _juno(f)

## Hoher Kragen: ovaler Ring um den Hals
static func _kragen(f: FilmFigur, m: Material, rand: Material, breite: float, hoehe: float, tief := 0.0) -> void:
	var hals := _k(f, "neck01")
	var n := _an(f, "spine01", hals + Vector3(0, 0.022 - tief, 0.012))
	n.rotation.x = deg_to_rad(16)
	n.scale = Vector3(1.0, 1.0, 1.05)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# vorne offener Ring mit Dicke
	var teile := 40
	var auf := 0.34
	for i in teile:
		var a0 := lerpf(auf, TAU - auf, float(i) / teile)
		var a1 := lerpf(auf, TAU - auf, float(i + 1) / teile)
		for s: Array in [[breite, 1.0], [breite - 0.007, -1.0]]:
			var r: float = s[0]
			var u0 := Vector3(sin(a0) * r * 1.12, -hoehe * 0.5, cos(a0) * r * 1.12)
			var u1 := Vector3(sin(a1) * r * 1.12, -hoehe * 0.5, cos(a1) * r * 1.12)
			var o0 := Vector3(sin(a0) * r, hoehe * (0.5 - 0.16 * cos(a0)), cos(a0) * r)
			var o1 := Vector3(sin(a1) * r, hoehe * (0.5 - 0.16 * cos(a1)), cos(a1) * r)
			for v: Vector3 in [u0, o0, u1, u1, o0, o1]:
				st.set_normal(Vector3(v.x, 0, v.z).normalized() * s[1])
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	n.add_child(mi)
	for i in teile:
		var a := lerpf(auf, TAU - auf, (i + 0.5) / teile)
		var r := breite - 0.003
		var b := Models.box(n, Vector3(r * (TAU - 2 * auf) / teile * 1.1, 0.0045, 0.009), Vector3(sin(a) * r, hoehe * (0.5 - 0.16 * cos(a)), cos(a) * r), rand)
		b.rotation.y = a

static func _schulter(f: FilmFigur, s: float, x: float) -> Node3D:
	var z := _k(f, "upperarm01_L").z
	var y := f.oben(x, z)
	var n := _an(f, "clavicle_L" if s > 0 else "clavicle_R", Vector3(x * s, y + 0.004, z))
	return n

static func _eisenbund(f: FilmFigur, rang: int) -> void:
	var stahl := Models.mat(Color(0.19, 0.19, 0.21), 0.0, 0.38, 0.85)
	var stoff := Models.mat(Color(0.055, 0.055, 0.062), 0.0, 0.85)
	stoff.cull_mode = BaseMaterial3D.CULL_DISABLED
	var messing := Models.mat(Color(0.75, 0.45, 0.14), 0.0, 0.3, 0.9)
	var licht := Models.mat(FilmFigur.BERNSTEIN, 2.2)
	var gross := f.wer == "brandt"
	_kragen(f, stoff, stoff if rang == 0 else messing, 0.083 if gross else 0.068, 0.062 if gross else 0.054)
	if rang == 0:
		# Mira nach der Flucht: Abzeichen abgerissen, Halstuch der Splitter
		var tuchstoff := Models.mat(Color(0.20, 0.25, 0.13), 0.0, 0.95)
		var tuch := _an(f, "spine01", _k(f, "neck01") + Vector3(0, 0.0, 0.012))
		for i in 3:
			Models.torus(tuch, 0.058 + i * 0.007, 0.084 + i * 0.008, Vector3(0, 0.014 - i * 0.017, 0.006), tuchstoff, Vector3(14 + sin(i * 2.1) * 7, i * 47, cos(i * 1.6) * 6))
		_funk(f, stahl, licht)
		return
	# Schulterstuecke mit Rangbalken
	for s: float in [-1.0, 1.0]:
		var n := _schulter(f, s, 0.135 if gross else 0.108)
		n.rotation = Vector3(deg_to_rad(4), 0, deg_to_rad(-19) * s)
		Models.box(n, Vector3(0.105, 0.012, 0.062), Vector3.ZERO, stahl)
		Models.box(n, Vector3(0.112, 0.006, 0.07), Vector3(0, -0.005, 0), messing)
		Models.cyl(n, 0.031, 0.031, 0.012, Vector3(0.052 * s, 0, 0), stahl, Vector3.ZERO, 18)
		for i in rang:
			Models.box(n, Vector3(0.007, 0.004, 0.042), Vector3((-0.034 + i * 0.017) * s, 0.008, 0), licht)
	# Abzeichen: das Eisenbund-Zeichen [#]
	var y := _k(f, "clavicle_L").y - (0.105 if gross else 0.09)
	var bx := 0.088 if gross else 0.074
	var n := _an(f, "spine01", Vector3(bx, y, f.vorn(bx, y) + 0.004))
	n.rotation = Vector3(deg_to_rad(-12), deg_to_rad(24), 0)
	Models.box(n, Vector3(0.044, 0.024, 0.004), Vector3.ZERO, stahl)
	_text(n, "[#]", FilmFigur.BERNSTEIN, 0.021, Vector3(0, 0.001, 0.0032))
	if gross:
		# Ordensspange und Kette
		var farben := [Color(0.5, 0.08, 0.06), Color(0.72, 0.5, 0.15), Color(0.12, 0.18, 0.3), Color(0.35, 0.35, 0.36), Color(0.6, 0.3, 0.08)]
		var o := _an(f, "spine01", Vector3(-0.09, y, f.vorn(-0.09, y) + 0.004))
		o.rotation = Vector3(deg_to_rad(-12), deg_to_rad(-22), 0)
		for r in 3:
			for i in 4:
				Models.box(o, Vector3(0.0165, 0.0085, 0.003), Vector3(-0.026 + i * 0.0175, -r * 0.0105, 0), Models.mat(farben[(i + r * 2) % 5], 0.0, 0.7))
		for i in 2:
			Models.cyl(o, 0.0105, 0.0105, 0.003, Vector3(-0.012 + i * 0.026, -0.047, 0), messing, Vector3(90, 0, 0), 6)
			Models.box(o, Vector3(0.007, 0.018, 0.002), Vector3(-0.012 + i * 0.026, -0.033, 0), Models.mat(farben[i], 0.0, 0.8))
	else:
		_funk(f, stahl, licht)

## Funkgeraet am Ohr mit Buegelmikrofon
static func _funk(f: FilmFigur, stahl: Material, licht: Material) -> void:
	var ohr := _an(f, "head", Vector3(0.0, f.kopfhoehe - 0.012, 0.0))
	Models.cyl(ohr, 0.014, 0.016, 0.012, Vector3(-0.079, 0, 0.0), stahl, Vector3(0, 0, 90), 14)
	Models.sphere(ohr, 0.0035, Vector3(-0.087, 0.004, 0.004), licht)
	Models.cyl(ohr, 0.0014, 0.0014, 0.075, Vector3(-0.073, -0.028, 0.032), stahl, Vector3(52, 0, 6), 6)

static func _nova(f: FilmFigur) -> void:
	var weiss := Models.mat(Color(0.78, 0.8, 0.83), 0.0, 0.4)
	weiss.cull_mode = BaseMaterial3D.CULL_DISABLED
	var licht := Models.mat(FilmFigur.CYAN, 1.8)
	var glas := Models.mat(Color(0.2, 0.32, 0.38), 0.0, 0.12, 0.4)
	_kragen(f, weiss, licht, 0.064, 0.066)
	for s: float in [-1.0, 1.0]:
		var n := _schulter(f, s, 0.112)
		n.rotation = Vector3(0, 0, deg_to_rad(-24) * s)
		var k := Models.sphere(n, 0.058, Vector3(0.012 * s, -0.026, 0), weiss, 0.075, 28)
		k.scale = Vector3(1.0, 1.0, 0.95)
		Models.box(n, Vector3(0.05, 0.003, 0.004), Vector3(0.0, 0.0125, 0.0), licht)
	var y := _k(f, "clavicle_L").y - 0.075
	var n := _an(f, "spine01", Vector3(0, y, f.vorn(0, y) + 0.002))
	n.rotation.x = deg_to_rad(-20)
	Models.cyl(n, 0.017, 0.02, 0.008, Vector3.ZERO, glas, Vector3(90, 0, 0), 6)
	Models.torus(n, 0.0165, 0.0195, Vector3(0, 0, 0.003), licht, Vector3(90, 0, 0))
	_text(n, "*", FilmFigur.CYAN, 0.03, Vector3(0, -0.005, 0.0055))
	var ohr := _an(f, "head", Vector3(0, f.kopfhoehe - 0.045, 0.0))
	for s: float in [-1.0, 1.0]:
		Models.box(ohr, Vector3(0.0022, 0.026, 0.0022), Vector3(0.0735 * s, -0.012, 0.0), licht)

static func _kael(f: FilmFigur) -> void:
	var rost := Models.mat(Color(0.30, 0.17, 0.10), 0.0, 0.75, 0.4)
	var knochen := Models.mat(Color(0.52, 0.48, 0.38), 0.0, 0.7)
	var leder := Models.mat(Color(0.09, 0.075, 0.055), 0.0, 0.8)
	var licht := Models.mat(FilmFigur.GRUEN, 2.2)
	# Halstuch aus verdrehten Stoffwuelsten
	var hals := _k(f, "neck01")
	var tuch := _an(f, "spine01", hals + Vector3(0, 0.0, 0.012))
	var tuchstoff := Models.mat(Color(0.17, 0.20, 0.12), 0.0, 0.95)
	for i in 4:
		var t := Models.torus(tuch, 0.062 + i * 0.006, 0.09 + i * 0.008, Vector3(0.002 * i, 0.024 - i * 0.017, 0.004), tuchstoff, Vector3(13 + sin(i * 2.4) * 8, i * 40, cos(i * 1.9) * 7))
		t.scale = Vector3(1, 0.85, 1.04)
	# Schulterpanzer aus Schrott, nur rechts: links wird er zu Zeichen
	var n := _schulter(f, -1.0, 0.13)
	n.rotation = Vector3(0, 0, deg_to_rad(20))
	for i in 3:
		Models.box(n, Vector3(0.075, 0.01, 0.125 - i * 0.02), Vector3(-0.035 * i + 0.012, 0.012 - i * 0.017, 0), rost, Vector3(3 * i, 5 - i * 7, 15 * i))
	for i in 3:
		Models.cyl(n, 0.0, 0.009, 0.055 - i * 0.008, Vector3(-0.005 - i * 0.03, 0.036 - i * 0.012, -0.03 + i * 0.026), knochen, Vector3(0, 0, 14 + i * 14), 7)
	Models.sphere(n, 0.006, Vector3(0.02, 0.022, 0.045), licht)
	# Gurt schraeg ueber die Brust
	for i in 9:
		var k := i / 8.0
		var x := lerpf(-0.12, 0.10, k)
		var y := lerpf(_k(f, "clavicle_L").y - 0.02, _k(f, "clavicle_L").y - 0.33, k)
		var g := _an(f, "spine01", Vector3(x, y, f.vorn(x, y, 0.03) + 0.004))
		Models.box(g, Vector3(0.034, 0.05, 0.006), Vector3.ZERO, leder, Vector3(-6, x * 260, 35))
		if i in [2, 5]:
			Models.box(g, Vector3(0.036, 0.026, 0.02), Vector3(0, 0, 0.008), rost, Vector3(-6, x * 260, 35))

static func _juno(f: FilmFigur) -> void:
	var leder := Models.mat(Color(0.12, 0.075, 0.045), 0.0, 0.75)
	var metall := Models.mat(Color(0.30, 0.27, 0.22), 0.0, 0.4, 0.8)
	var glas := Models.mat(Color(0.05, 0.12, 0.05), 0.35, 0.05, 0.3)
	glas.emission = FilmFigur.GRUEN
	var tuchstoff := Models.mat(Color(0.42, 0.18, 0.08), 0.0, 0.95)
	# Halstuch
	var hals := _k(f, "neck01")
	var tuch := _an(f, "spine01", hals + Vector3(0, 0.004, 0.012))
	for i in 4:
		var t := Models.torus(tuch, 0.046 + i * 0.006, 0.073 + i * 0.008, Vector3(-0.002 * i, 0.022 - i * 0.015, 0.004), tuchstoff, Vector3(14 + cos(i * 2.1) * 8, i * 55, sin(i * 1.7) * 7))
		t.scale = Vector3(1, 0.9, 1.05)
	# Schutzbrille, auf die Stirn geschoben
	var y := f.kopfhoehe + 0.036
	var z := f.vorn(0.03, y)
	for s: float in [-1.0, 1.0]:
		var n := _an(f, "head", Vector3(0.031 * s, y, z + 0.004))
		n.rotation = Vector3(deg_to_rad(-24), deg_to_rad(15) * s, 0)
		Models.cyl(n, 0.024, 0.027, 0.02, Vector3.ZERO, leder, Vector3(90, 0, 0), 20)
		Models.torus(n, 0.019, 0.0255, Vector3(0, 0, 0.011), metall, Vector3(90, 0, 0))
		Models.cyl(n, 0.0195, 0.0195, 0.003, Vector3(0, 0, 0.0095), glas, Vector3(90, 0, 0), 20)
	var band := _an(f, "head", Vector3(0, y + 0.004, z - 0.083))
	var b := Models.torus(band, 0.0765, 0.081, Vector3.ZERO, leder, Vector3(-9, 0, 0))
	b.scale = Vector3(0.98, 4.2, 1.16)
	# Westengurte mit Taschen
	var k := _k(f, "clavicle_L").y
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var yy := k - 0.03 - i * 0.045
			var g := _an(f, "spine01", Vector3(0.062 * s, yy, f.vorn(0.062 * s, yy) + 0.003))
			Models.box(g, Vector3(0.026, 0.05, 0.006), Vector3.ZERO, leder, Vector3(-8 if i < 3 else 8, 12 * s, 0))
			if i in [1, 4]:
				Models.box(g, Vector3(0.045, 0.036, 0.02), Vector3(0, 0, 0.011), Models.mat(Color(0.17, 0.16, 0.10), 0.0, 0.9), Vector3(-4, 12 * s, 0))
				Models.box(g, Vector3(0.008, 0.006, 0.003), Vector3(0, -0.004, 0.0225), metall)
