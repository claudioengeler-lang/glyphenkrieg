class_name ModelFactory
extends RefCounted
## Liefert zu jedem Schluessel aus Defs ein fertiges Modell.
## Die Modelle bestehen aus Dutzenden Grundformen. Damit hunderte Einheiten fluessig laufen,
## werden sie einmal gebaut, zu wenigen Netzen verschmolzen und dann nur noch kopiert.
##
## Bewegliche Teile heissen "Turm" (dreht zum Ziel) oder "Radar" (dreht sich dauernd).
## Vorwaerts ist -Z.

static var _cache := {}

static func build(key: String, color: Color) -> Node3D:
	var id := key + color.to_html()
	if not _cache.has(id):
		var raw := Node3D.new()
		_make(raw, key, color)
		_cache[id] = _bake(raw)
		raw.free()
	return _cache[id].duplicate()

static func clear_cache() -> void:
	for k in _cache:
		_cache[k].free()
	_cache.clear()

# ------------------------------------------------------------ Verschmelzen

static func _is_pivot(n: Node) -> bool:
	return n.has_meta("pivot") or n.name.begins_with("Radar")

static func _bake(src: Node3D) -> Node3D:
	var out := Node3D.new()
	out.transform = src.transform
	var tools := {}
	_collect(src, Transform3D.IDENTITY, tools, out)
	if not tools.is_empty():
		var mesh := ArrayMesh.new()
		for sig in tools:
			tools[sig][0].commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, tools[sig][1])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.name = "Netz"
		out.add_child(mi)
	return out

static func _collect(n: Node3D, xf: Transform3D, tools: Dictionary, out: Node3D) -> void:
	for c in n.get_children():
		if not c is Node3D: continue
		if _is_pivot(c):
			var p := _bake(c)
			p.transform = xf * c.transform
			p.name = "Radar" if c.name.begins_with("Radar") else "Turm"
			p.set_meta("spin", c.get_meta("spin", 0.0))
			out.add_child(p)
			continue
		var t: Transform3D = xf * c.transform
		if c is MeshInstance3D:
			var m: StandardMaterial3D = c.material_override
			var sig := "%s|%.2f|%.2f|%.2f" % [m.albedo_color.to_html(), m.emission_energy_multiplier if m.emission_enabled else 0.0, m.roughness, m.metallic]
			if not tools.has(sig):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[sig] = [st, m]
			tools[sig][0].append_from(c.mesh, 0, t)
		_collect(c, t, tools, out)

static func _pivot(p: Node3D, pos: Vector3, nm := "Turm") -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.name = nm
	n.set_meta("pivot", true)
	p.add_child(n)
	return n

# ------------------------------------------------------------ Baukasten

class Kit:
	## Farben und Formen einer Fraktion, damit alle ihre Modelle zusammenpassen.
	var p: Node3D
	var hull: Material
	var body: Material
	var steel: Material
	var dark: Material
	var glow: Material
	var soft: Material
	var light: Material

	func _init(root: Node3D, f: int, c: Color) -> void:
		p = root
		dark = Models.mat(Color(0.08, 0.08, 0.09), 0.0, 0.9)
		glow = Models.mat(c, 3.2)
		light = Models.mat(Color(1.0, 0.95, 0.8), 4.0)
		match f:
			Defs.Faction.EISENBUND:
				hull = Models.mat(c * 0.75, 0.5, 0.55, 0.2)
				body = Models.mat(Color(0.45, 0.45, 0.47), 0.0, 0.95)
				steel = Models.mat(Color(0.33, 0.34, 0.38), 0.0, 0.5, 0.5)
				soft = Models.mat(c * 0.5, 0.3)
			Defs.Faction.SPLITTER:
				hull = Models.mat(c * 0.65, 0.5)
				body = Models.mat(Color(0.34, 0.4, 0.27), 0.0, 0.95)
				steel = Models.mat(Color(0.42, 0.26, 0.16), 0.0, 0.95)
				soft = Models.mat(Color(0.62, 0.6, 0.5), 0.0, 0.8)
			Defs.Faction.NOVA:
				hull = Models.mat(Color(0.72, 0.8, 0.88), 0.12, 0.25, 0.3)
				body = Models.mat(Color(0.4, 0.47, 0.56), 0.0, 0.4, 0.4)
				steel = Models.mat(Color(0.25, 0.3, 0.38), 0.0, 0.35, 0.6)
				soft = Models.mat(c * 0.7, 1.0)
			_:
				hull = Models.mat(Color(0.5, 0.5, 0.52), 0.0, 0.9)
				body = Models.mat(Color(0.42, 0.42, 0.45), 0.0, 0.95)
				steel = Models.mat(Color(0.3, 0.3, 0.33), 0.0, 0.8)
				soft = Models.mat(Color(0.35, 0.3, 0.26), 0.0, 0.9)

	func box(x: float, y: float, z: float, sx: float, sy: float, sz: float, m: Material, r := Vector3.ZERO, on: Node3D = null) -> void:
		Models.box(on if on else p, Vector3(sx, sy, sz), Vector3(x, y, z), m, r)

	func cyl(x: float, y: float, z: float, rt: float, rb: float, h: float, m: Material, r := Vector3.ZERO, seg := 12, on: Node3D = null) -> void:
		Models.cyl(on if on else p, rt, rb, h, Vector3(x, y, z), m, r, seg)

	func ball(x: float, y: float, z: float, r: float, m: Material, h := -1.0, on: Node3D = null, seg := 12) -> void:
		Models.sphere(on if on else p, r, Vector3(x, y, z), m, h, seg)

	func ring(x: float, y: float, z: float, ri: float, ro: float, m: Material, r := Vector3.ZERO, on: Node3D = null) -> void:
		Models.torus(on if on else p, ri, ro, Vector3(x, y, z), m, r)

	func spike(x: float, y: float, z: float, r: float, h: float, m: Material, rot := Vector3.ZERO, on: Node3D = null, seg := 6) -> void:
		Models.cyl(on if on else p, 0.0, r, h, Vector3(x, y, z), m, rot, seg)

	func tracks(half_w: float, length: float, h: float, w := 0.75) -> void:
		for s in [-1.0, 1.0]:
			box(half_w * s, h * 0.55, 0, w, h, length, dark)
			var n := int(length / 0.9)
			for i in n:
				cyl(half_w * s, h * 0.5, -length * 0.5 + 0.5 + i * (length - 1.0) / maxf(n - 1, 1), h * 0.42, h * 0.42, w + 0.1, steel, Vector3(0, 0, 90), 8)
			box(half_w * s, h * 1.12, 0, w + 0.2, 0.1, length + 0.2, hull)

	func wheels(half_w: float, zs: Array, r: float, w := 0.5) -> void:
		for s in [-1.0, 1.0]:
			for z in zs:
				cyl(half_w * s, r, z, r, r, w, dark, Vector3(0, 0, 90), 10)
				cyl(half_w * s, r, z, r * 0.45, r * 0.45, w + 0.06, steel, Vector3(0, 0, 90), 6)

	func pads(half_w: float, zs: Array, y := 0.7) -> void:
		## Schwebekissen fuer Nova-Fahrzeuge
		for s in [-1.0, 1.0]:
			for z in zs:
				cyl(half_w * s, y, z, 0.62, 0.42, 0.35, steel, Vector3.ZERO, 10)
				cyl(half_w * s, y - 0.24, z, 0.42, 0.3, 0.12, glow, Vector3.ZERO, 10)

	func soldier(scale := 1.0, helmet := true) -> void:
		## Leicht ueberzeichnete Figur, damit sie im Zeichenraster erkennbar bleibt
		var k := scale * 1.35
		for s in [-1.0, 1.0]:
			box(0.2 * s * k, 0.38 * k, 0.05 * s * k, 0.24 * k, 0.76 * k, 0.28 * k, dark, Vector3(10 * s, 0, 0))
			box(0.45 * s * k, 1.12 * k, -0.12 * k, 0.2 * k, 0.62 * k, 0.24 * k, hull, Vector3(-28, 0, 8 * s))
		box(0, 1.1 * k, 0, 0.68 * k, 0.72 * k, 0.42 * k, hull)
		box(0, 1.12 * k, 0.3 * k, 0.5 * k, 0.55 * k, 0.25 * k, steel)
		ball(0, 1.68 * k, 0, 0.25 * k, body)
		if helmet:
			ball(0, 1.76 * k, 0, 0.31 * k, steel, 0.4 * k)
		box(0, 1.68 * k, -0.24 * k, 0.32 * k, 0.09 * k, 0.08 * k, glow)

# ------------------------------------------------------------ Auswahl

static func _make(p: Node3D, key: String, c: Color) -> void:
	var f: int = Defs.get_def(key).get("f", -1)
	var k := Kit.new(p, f, c)
	match key:
		# ---- Eisenbund
		"grenadier":
			k.soldier()
			k.box(0.3, 1.5, -0.65, 0.14, 0.2, 1.3, k.dark)
			for i in 3: k.ball(-0.35 + i * 0.35, 1.05, -0.36, 0.13, k.steel, -1.0, null, 6)
		"panzerknacker":
			k.soldier()
			k.cyl(0.5, 2.0, -0.2, 0.2, 0.2, 2.3, k.steel, Vector3(90, 0, 0), 8)
			k.cyl(0.5, 2.0, -1.4, 0.3, 0.16, 0.4, k.hull, Vector3(90, 0, 0), 8)
		"sappeur":
			k.soldier()
			k.box(0, 1.5, 0.55, 0.9, 0.9, 0.4, k.hull)
			k.box(0.65, 1.2, -0.4, 0.12, 0.12, 1.3, k.steel)
			k.ring(0.65, 1.2, -1.15, 0.16, 0.32, k.light, Vector3(90, 0, 0))
		"schuerfer":
			k.tracks(1.9, 6.2, 1.2, 0.9)
			k.box(0, 1.5, 0.2, 3.2, 1.0, 5.6, k.hull)
			k.box(0, 2.9, 1.1, 3.6, 2.0, 3.8, k.steel)
			for i in 4: k.box(0, 2.9, -0.5 + i * 1.05, 3.8, 2.1, 0.15, k.hull)
			k.box(0, 2.6, -1.7, 2.4, 1.4, 1.5, k.hull, Vector3(-8, 0, 0))
			k.box(0, 2.9, -2.5, 1.9, 0.5, 0.12, k.light)
			k.cyl(0, 0.9, -3.6, 0.75, 0.75, 3.8, k.steel, Vector3(0, 0, 90), 10)
			for i in 8: k.box(-1.6 + i * 0.46, 0.9, -3.6, 0.12, 1.9, 0.3, k.dark, Vector3(i * 40, 0, 0))
			var t := _pivot(p, Vector3(0, 3.5, -1.6))
			k.box(0, 0.2, 0, 0.7, 0.5, 0.8, k.steel, Vector3.ZERO, t)
			k.cyl(0, 0.25, -0.9, 0.08, 0.08, 1.2, k.dark, Vector3(90, 0, 0), 6, t)
		"amboss":
			var t := Models.iron_tank(p, c)
			t.set_meta("pivot", true)
		"greif":
			k.wheels(1.35, [-1.9, 0.9, 2.0], 0.62, 0.55)
			k.box(0, 1.15, 0, 2.3, 0.7, 5.0, k.hull)
			k.box(0, 1.75, -1.5, 2.1, 0.9, 1.5, k.hull, Vector3(-10, 0, 0))
			k.box(0, 1.95, -2.25, 1.6, 0.35, 0.1, k.light)
			var t := _pivot(p, Vector3(0, 1.7, 1.0))
			k.cyl(0, 0.2, 0, 0.9, 1.0, 0.4, k.steel, Vector3.ZERO, 10, t)
			for s in [-1.0, 1.0]:
				k.box(0.75 * s, 0.75, 0.1, 0.25, 0.9, 1.2, k.hull, Vector3.ZERO, t)
				for y in [0.7, 1.05]:
					k.cyl(0.38 * s, y + 0.35, -1.2, 0.08, 0.1, 2.6, k.steel, Vector3(65, 0, 0), 6, t)
			k.box(0, 1.0, 0.5, 0.5, 0.5, 0.4, k.glow, Vector3.ZERO, t)
		"moerser":
			k.tracks(1.5, 5.2, 1.0)
			k.box(0, 1.25, 0.2, 2.5, 0.7, 4.8, k.hull)
			k.box(0, 1.8, -1.6, 2.0, 0.6, 1.2, k.steel)
			var t := _pivot(p, Vector3(0, 1.6, 0.8))
			k.cyl(0, 0.25, 0, 1.2, 1.3, 0.5, k.steel, Vector3.ZERO, 10, t)
			k.cyl(0, 1.9, -0.8, 0.5, 0.65, 3.8, k.hull, Vector3(40, 0, 0), 12, t)
			k.cyl(0, 3.3, -2.0, 0.62, 0.62, 0.35, k.dark, Vector3(40, 0, 0), 12, t)
			for s in [-1.0, 1.0]: k.box(0.75 * s, 0.9, 0, 0.2, 1.3, 1.3, k.steel, Vector3.ZERO, t)
			for s in [-1.0, 1.0]: k.box(1.7 * s, 0.6, 2.6, 0.4, 0.3, 1.5, k.steel, Vector3(15, 20 * s, 0))
		"glocke":
			k.ball(0, 3.2, 0, 2.5, k.hull, 4.4, null, 18)
			p.get_child(p.get_child_count() - 1).scale = Vector3(1.0, 1.0, 2.5)
			for z in [-3.4, -1.2, 1.2, 3.4]:
				k.ring(0, 3.2, z, 2.0 if absf(z) > 2 else 2.35, 2.2 if absf(z) > 2 else 2.55, k.steel, Vector3(90, 0, 0))
			for s in [-1.0, 1.0]:
				k.box(1.9 * s, 3.2, 5.2, 2.2, 0.2, 1.8, k.steel)
				k.cyl(2.7 * s, 1.8, 1.5, 0.5, 0.5, 1.6, k.dark, Vector3(90, 0, 0), 10)
			k.box(0, 4.8, 5.2, 0.2, 2.2, 1.8, k.steel)
			k.box(0, 0.9, -0.5, 1.4, 0.8, 4.6, k.steel)
			k.box(0, 1.0, -2.85, 1.2, 0.4, 0.1, k.light)
			k.cyl(0, -0.5, 0.2, 0.7, 1.7, 1.9, Models.mat(Color(0.75, 0.55, 0.2), 0.2, 0.3, 0.8), Vector3.ZERO, 16)
			k.ring(0, -1.35, 0.2, 1.5, 1.85, k.glow)
			k.ball(0, -1.4, 0.2, 0.4, k.dark)
		"koloss":
			for s in [-1.0, 1.0]:
				for z in [-2.6, 2.6]:
					k.box(3.4 * s, 0.4, z * 1.25, 1.9, 0.8, 2.3, k.steel)
					k.box(3.2 * s, 2.4, z * 1.15, 0.9, 3.6, 1.1, k.hull, Vector3(-8 * signf(z), 0, 6 * s))
					k.cyl(3.0 * s, 4.2, z, 0.8, 0.8, 1.3, k.steel, Vector3(0, 0, 90), 10)
			k.box(0, 5.0, 0, 5.2, 2.0, 7.0, k.hull)
			k.box(0, 4.0, 0, 3.8, 0.6, 6.0, k.dark)
			for s in [-1.0, 1.0]:
				k.box(2.7 * s, 5.0, 0, 0.12, 0.35, 6.0, k.glow)
				k.cyl(1.3 * s, 7.0, 3.0, 0.35, 0.45, 2.6, k.dark, Vector3.ZERO, 8)
			var t := _pivot(p, Vector3(0, 6.1, -0.4))
			k.box(0, 1.0, 0, 3.8, 1.9, 4.2, k.hull, Vector3.ZERO, t)
			k.box(0, 1.3, -2.15, 2.2, 0.35, 0.12, k.glow, Vector3.ZERO, t)
			for s in [-1.0, 1.0]:
				k.cyl(1.1 * s, 0.9, -4.6, 0.3, 0.36, 5.4, k.steel, Vector3(90, 0, 0), 10, t)
				k.cyl(1.1 * s, 0.9, -7.2, 0.5, 0.5, 0.8, k.dark, Vector3(90, 0, 0), 8, t)
				k.box(2.4 * s, 1.8, 0.4, 1.0, 1.1, 2.0, k.steel, Vector3(-15, 0, 0), t)
				for i in 3: k.ball(2.4 * s, 1.6 + i * 0.35, -0.65, 0.14, k.light, -1.0, t, 6)
		"kommandowagen":
			k.tracks(2.1, 7.4, 1.2, 0.9)
			k.box(0, 1.6, 0, 3.6, 1.0, 7.0, k.hull)
			k.box(0, 2.9, 1.0, 3.4, 1.8, 4.6, k.body)
			k.box(0, 2.6, -2.5, 3.0, 1.4, 1.8, k.hull)
			k.box(0, 2.9, -3.42, 2.4, 0.5, 0.1, k.light)
			for i in 5: k.box(0, 3.85, -0.8 + i * 0.9, 3.6, 0.15, 0.2, k.hull)
			k.box(1.1, 4.4, 0.5, 0.4, 0.4, 5.4, k.steel, Vector3(10, 0, 0))
			var r := _pivot(p, Vector3(-0.9, 4.6, 2.2), "Radar")
			r.set_meta("spin", 1.2)
			k.ball(0, 0, 0, 0.9, k.steel, 0.4, r)
		# ---- Splitter
		"streuner":
			k.soldier(0.92, false)
			for i in 4: k.spike(-0.24 + i * 0.16, 2.6, 0.1, 0.09, 0.5, k.glow, Vector3(20, 0, 15 - i * 10))
			k.box(0.45, 1.35, -0.6, 0.12, 0.22, 1.0, k.steel)
		"schrottschuetze":
			k.soldier(1.0, false)
			k.cyl(0.5, 2.05, -0.1, 0.26, 0.2, 2.0, k.steel, Vector3(90, 0, 0), 6)
			k.spike(0.5, 2.05, -1.4, 0.16, 0.7, k.glow, Vector3(-90, 0, 0))
			k.box(-0.3, 1.9, 0.4, 0.5, 0.7, 0.3, k.steel, Vector3(0, 0, 20))
		"pluenderer":
			k.soldier(1.0, false)
			k.ball(0, 1.7, 0.6, 0.6, k.steel, 1.2)
			k.box(0.65, 1.4, -0.5, 0.1, 0.1, 1.3, k.soft)
			k.box(0.65, 1.4, -1.15, 0.5, 0.15, 0.15, k.glow, Vector3(0, 30, 0))
		"hexer":
			k.cyl(0, 0.95, 0, 0.35, 0.85, 1.9, k.body, Vector3.ZERO, 8)
			k.ball(0, 2.2, 0, 0.4, k.soft)
			for s in [-1.0, 1.0]:
				k.spike(0.32 * s, 2.9, 0, 0.14, 1.1, k.soft, Vector3(0, 0, -25 * s))
				k.ball(0.15 * s, 2.25, -0.33, 0.1, k.glow, -1.0, null, 6)
			k.cyl(0.75, 1.6, -0.3, 0.07, 0.07, 3.2, k.steel, Vector3.ZERO, 5)
			k.ball(0.75, 3.4, -0.3, 0.34, k.glow)
			k.ring(0.75, 3.4, -0.3, 0.42, 0.52, k.soft, Vector3(70, 0, 0))
		"fresser":
			k.wheels(1.5, [-1.7, 0, 1.7], 0.72, 0.6)
			k.box(0, 1.2, 0.2, 2.2, 0.6, 4.6, k.steel)
			k.ball(0, 2.1, 1.0, 1.6, k.body, 2.6)
			k.box(0, 1.5, -2.4, 2.4, 1.2, 1.0, k.hull, Vector3(12, 0, 0))
			for i in 5:
				k.spike(-1.0 + i * 0.5, 1.9, -3.1, 0.18, 1.1, k.soft, Vector3(-115, 0, 0))
				k.spike(-1.0 + i * 0.5, 0.7, -3.1, 0.18, 1.0, k.soft, Vector3(-65, 0, 0))
			for s in [-1.0, 1.0]: k.ball(0.7 * s, 2.2, -2.2, 0.26, k.glow)
			k.ball(0, 3.2, 1.0, 0.5, k.glow)
		"buggy":
			var t := Models.splitter_buggy(p, c)
			t.set_meta("pivot", true)
		"schleuder":
			k.wheels(1.6, [-1.8, 1.8], 0.95, 0.6)
			k.box(0, 1.3, 0, 2.4, 0.5, 5.0, k.steel)
			k.box(0, 1.8, -1.9, 1.8, 0.8, 1.0, k.hull)
			var t := _pivot(p, Vector3(0, 1.6, 0.6))
			for s in [-1.0, 1.0]: k.box(0.9 * s, 0.9, 0, 0.25, 2.0, 0.5, k.soft, Vector3(0, 0, 8 * s), t)
			k.box(0, 1.9, 0.6, 0.35, 0.35, 5.0, k.steel, Vector3(28, 0, 0), t)
			k.ball(0, 3.2, 3.0, 0.75, k.glow, -1.0, t)
			k.ring(0, 3.1, 3.0, 0.7, 0.95, k.soft, Vector3.ZERO, t)
			k.box(0, 0.6, -1.6, 1.2, 1.0, 0.8, k.steel, Vector3.ZERO, t)
		"kriecher":
			for i in 5:
				k.ball(0, 1.1 - absf(i - 2) * 0.08, -1.6 + i * 1.15, 1.25 - i * 0.14, k.body if i % 2 else k.hull, 2.0 - i * 0.2)
				for s in [-1.0, 1.0]: k.spike((1.2 - i * 0.12) * s, 0.7, -1.6 + i * 1.15, 0.14, 1.3, k.soft, Vector3(0, 0, 120 * s))
			k.spike(0, 1.1, -3.5, 1.0, 2.6, k.steel, Vector3(-90, 0, 0), null, 8)
			for i in 6: k.box(cos(i * TAU / 6) * 0.55, 1.1 + sin(i * TAU / 6) * 0.55, -3.1, 0.18, 0.18, 1.5, k.soft, Vector3(sin(i * TAU / 6) * 22, -cos(i * TAU / 6) * 22, 0))
			for s in [-1.0, 1.0]: k.ball(0.6 * s, 1.8, -1.9, 0.22, k.glow)
		"schwarmtraeger":
			k.ball(0, 2.4, 0, 2.3, k.body, 3.4, null, 14)
			k.ball(0, 2.7, 2.6, 1.5, k.hull, 2.2)
			for s in [-1.0, 1.0]:
				for i in 3:
					k.box((2.8 + i * 0.6) * s, 3.4 - i * 0.2, -1.0 + i * 1.3, 3.4, 0.08, 1.0, k.soft, Vector3(0, 20 * s, 14 * s))
				k.ball(1.3 * s, 2.0, -1.9, 0.35, k.glow)
				k.spike(0.8 * s, 1.5, -2.9, 0.2, 1.5, k.soft, Vector3(-110, 0, 0))
			for i in 5: k.ball(cos(i * 1.26) * 1.1, 0.8, sin(i * 1.26) * 1.1, 0.5, k.glow, 0.9)
		"rasterbestie":
			k.ball(0, 3.4, 0.5, 2.6, k.body, 4.2, null, 16)
			k.ball(0, 4.4, -2.0, 1.9, k.hull, 3.0, null, 14)
			for s in [-1.0, 1.0]:
				for z in [-2.0, 0.6, 2.8]:
					k.box(2.7 * s, 2.6, z, 2.4, 0.7, 0.8, k.body, Vector3(0, 0, 28 * s))
					k.box(3.8 * s, 1.3, z, 0.6, 2.8, 0.7, k.soft, Vector3(0, 0, -8 * s))
				k.ball(0.8 * s, 5.0, -3.4, 0.35, k.glow)
				k.spike(1.1 * s, 3.4, -4.2, 0.35, 2.4, k.soft, Vector3(-80, 12 * s, 0))
				k.spike(1.3 * s, 6.4, -1.6, 0.35, 2.6, k.soft, Vector3(20, 0, -30 * s))
			for i in 6: k.spike(0, 5.6 - i * 0.35, -0.8 + i * 0.95, 0.35, 1.9 - i * 0.12, k.glow, Vector3(18, 0, 0))
			for i in 4: k.ball(sin(i * 2.1) * 1.8, 4.2, 0.4 + i * 0.7, 0.4, k.glow)
		"nestling":
			k.ball(0, 2.0, 0.4, 2.4, k.body, 3.6, null, 14)
			for i in 6:
				var a := i * TAU / 6.0
				k.box(cos(a) * 2.5, 0.8, sin(a) * 2.8, 0.5, 1.9, 0.5, k.soft, Vector3(sin(a) * 25, 0, -cos(a) * 25))
			k.ball(0, 3.9, 0.4, 0.8, k.glow)
			for s in [-1.0, 1.0]: k.spike(0.7 * s, 1.8, -2.6, 0.25, 1.4, k.soft, Vector3(-85, 0, 0))
		# ---- Nova
		"drohnen":
			for i in 5:
				var a := i * TAU / 5.0
				var x := cos(a) * 0.95
				var z := sin(a) * 0.95
				var y := 1.7 + (i % 3) * 0.45
				k.ball(x, y, z, 0.34, k.hull, 0.4, null, 8)
				k.ring(x, y, z, 0.38, 0.5, k.steel)
				k.ball(x, y, z - 0.3, 0.13, k.glow, -1.0, null, 6)
		"phasenlaeufer":
			k.soldier(1.1)
			k.box(0.35, 1.6, -0.8, 0.12, 0.24, 1.9, k.steel)
			k.box(0.35, 1.72, -0.9, 0.06, 0.08, 1.5, k.glow)
			for s in [-1.0, 1.0]: k.box(0.5 * s, 2.0, 0.5, 0.12, 1.5, 0.3, k.soft, Vector3(-15, 0, 22 * s))
		"programmierer":
			k.soldier()
			k.box(0, 1.7, -0.9, 1.1, 0.7, 0.05, k.soft, Vector3(-20, 0, 0))
			k.ball(-0.7, 2.6, 0.2, 0.22, k.glow)
			k.ball(0.7, 2.9, 0.2, 0.16, k.glow)
		"schwebsammler":
			k.pads(1.9, [-2.0, 2.0])
			k.box(0, 1.4, 0, 3.0, 0.7, 5.8, k.hull)
			k.cyl(0, 2.5, 0.9, 1.5, 1.7, 1.8, k.body, Vector3.ZERO, 8)
			k.ball(0, 3.4, 0.9, 1.3, Models.mat(Color(0.9, 0.3, 1.0), 1.6), 1.6)
			k.box(0, 2.0, -2.0, 1.9, 0.9, 1.6, k.hull, Vector3(-14, 0, 0))
			k.box(0, 2.1, -2.8, 1.4, 0.3, 0.1, k.glow)
			for s in [-1.0, 1.0]: k.box(1.0 * s, 1.0, -3.6, 0.2, 0.3, 1.8, k.steel, Vector3(0, -14 * s, 0))
			k.ball(0, 1.0, -4.0, 0.32, k.glow)
		"gleiter":
			k.pads(1.4, [-1.4, 1.6])
			k.box(0, 1.2, 0.2, 1.9, 0.5, 4.4, k.hull)
			k.box(0, 1.15, -2.3, 1.3, 0.4, 1.3, k.hull, Vector3(0, 45, 0))
			k.ball(0, 1.6, -0.8, 0.7, k.soft, 0.9)
			for s in [-1.0, 1.0]: k.box(1.0 * s, 1.7, 2.0, 0.12, 0.9, 1.1, k.steel, Vector3(-20, 0, 12 * s))
			var t := _pivot(p, Vector3(0, 1.7, 0.7))
			k.cyl(0, 0.15, 0, 0.5, 0.6, 0.35, k.steel, Vector3.ZERO, 8, t)
			k.box(0, 0.45, -0.9, 0.22, 0.25, 2.2, k.hull, Vector3.ZERO, t)
			k.ball(0, 0.45, -2.0, 0.22, k.glow, -1.0, t)
		"lanze":
			k.box(0, 0.7, 0, 3.4, 0.8, 4.6, k.steel)
			k.box(0, 1.25, 0.1, 3.0, 0.6, 4.4, k.hull)
			for s in [-1.0, 1.0]: k.box(1.75 * s, 0.75, 0, 0.1, 0.3, 4.0, k.glow)
			k.box(0, 1.1, -2.4, 2.4, 0.5, 0.8, k.hull, Vector3(35, 0, 0))
			var t := _pivot(p, Vector3(0, 1.6, 0.4))
			k.cyl(0, 0.35, 0, 0.9, 1.1, 0.7, k.hull, Vector3.ZERO, 8, t)
			for s in [-1.0, 1.0]: k.box(0.3 * s, 0.55, -2.4, 0.14, 0.34, 4.6, k.body, Vector3.ZERO, t)
			k.box(0, 0.55, -2.4, 0.18, 0.12, 4.8, k.glow, Vector3.ZERO, t)
			for i in 3: k.ring(0, 0.55, -1.4 - i * 1.3, 0.36, 0.5, k.steel, Vector3(90, 0, 0), t)
			k.box(0, 0.7, 1.1, 1.0, 0.7, 0.9, k.soft, Vector3.ZERO, t)
		"taktgeber":
			k.pads(1.6, [-1.6, 1.6])
			k.cyl(0, 1.3, 0, 2.0, 2.2, 0.7, k.hull, Vector3.ZERO, 8)
			k.cyl(0, 2.4, 0, 0.3, 0.5, 1.8, k.steel, Vector3.ZERO, 8)
			var t := _pivot(p, Vector3(0, 3.6, 0), "Radar")
			t.set_meta("spin", 1.8)
			k.ring(0, 0, 0, 1.3, 1.55, k.glow, Vector3(70, 0, 0), t)
			k.ring(0, 0, 0, 0.85, 1.05, k.hull, Vector3(20, 0, 50), t)
			k.ball(0, 0, 0, 0.5, k.glow, -1.0, t)
		"spiegelschiff":
			k.box(0, 2.0, 0, 1.6, 0.8, 7.0, k.hull)
			k.ball(0, 2.3, -2.4, 0.9, k.soft, 1.0)
			for s in [-1.0, 1.0]:
				for i in 3:
					k.box((1.9 + i * 0.7) * s, 2.0 + i * 0.35, -1.4 + i * 1.7, 2.6, 0.1, 1.5, Models.mat(Color(0.85, 0.95, 1.0), 0.35, 0.05, 0.9), Vector3(0, 0, (18 + i * 8) * s))
				k.cyl(0.9 * s, 1.5, 3.6, 0.35, 0.45, 1.2, k.steel, Vector3(90, 0, 0), 8)
				k.ball(0.9 * s, 1.5, 4.2, 0.3, k.glow)
			k.ball(0, 1.2, 0, 0.7, k.glow)
		"axiom":
			var r := _pivot(p, Vector3(0, 4.4, 0), "Radar")
			r.set_meta("spin", 0.5)
			k.box(0, 0, 0, 2.6, 2.6, 2.6, k.dark, Vector3(35, 45, 0), r)
			k.box(0, 0, 0, 2.0, 2.0, 2.0, k.glow, Vector3(10, 20, 45), r)
			for i in 10:
				var a := i * TAU / 10.0
				k.box(cos(a) * 3.1, sin(i * 1.9) * 1.6, sin(a) * 3.1, 0.8, 0.8, 0.8, k.hull if i % 2 else k.glow, Vector3(i * 33, i * 51, 0), r)
			k.ring(0, 1.0, 0, 2.6, 3.0, k.steel)
			k.ring(0, 0.7, 0, 1.6, 2.0, k.glow)
		"kerntraeger":
			k.pads(2.3, [-2.6, 0, 2.6])
			k.cyl(0, 1.5, 0, 2.7, 3.0, 1.0, k.hull, Vector3.ZERO, 8)
			k.ball(0, 2.8, 0, 1.9, k.body, 2.2)
			k.ring(0, 2.6, 0, 2.1, 2.4, k.glow)
			for i in 4: k.box(cos(i * TAU / 4 + 0.785) * 2.3, 2.8, sin(i * TAU / 4 + 0.785) * 2.3, 0.4, 2.2, 0.4, k.steel, Vector3(sin(i * TAU / 4 + 0.785) * -15, 0, cos(i * TAU / 4 + 0.785) * 15))
			k.ball(0, 4.1, 0, 0.6, k.glow)
		_:
			_make_building(p, key, c, k)

# ------------------------------------------------------------ Gebaeude

static func _make_building(p: Node3D, key: String, c: Color, k: Kit) -> void:
	match key:
		"e_hq": Models.iron_command_center(p, c)
		"e_power":
			var g := Node3D.new()
			g.position = Vector3(-2.0, 0, 0)
			p.add_child(g)
			Models.iron_reactor(g, c)
		"e_ref":
			var g := Node3D.new()
			g.position = Vector3(0, 0, 0.8)
			p.add_child(g)
			Models.iron_refinery(g, c)
		"e_fac": Models.iron_factory(p, c)
		"e_bar":
			k.box(0, 0.3, 0, 8.6, 0.6, 8.6, k.body)
			k.box(0, 1.9, 1.2, 7.4, 2.8, 4.6, k.steel)
			k.cyl(0, 3.2, 1.2, 2.3, 2.3, 7.4, k.hull, Vector3(0, 0, 90), 10)
			k.box(0, 1.6, -1.3, 2.2, 2.2, 0.5, k.dark)
			k.box(0, 2.95, -1.4, 2.8, 0.25, 0.5, k.glow)
			for s in [-1.0, 1.0]:
				k.box(2.7 * s, 2.0, -1.15, 1.1, 0.7, 0.1, k.glow)
				for i in 3: k.box((2.2 + i * 0.7) * s, 0.9, -3.4, 0.65, 0.5, 0.6, k.soft)
			k.cyl(-3.4, 4.0, -3.2, 0.08, 0.12, 7.0, k.steel, Vector3.ZERO, 6)
			k.box(-2.5, 6.6, -3.2, 1.8, 1.1, 0.08, k.glow)
		"e_rad":
			k.box(0, 0.3, 0, 8.4, 0.6, 8.4, k.body)
			k.box(0, 1.8, 1.5, 6.0, 2.6, 4.0, k.steel)
			k.box(0, 3.2, 1.5, 6.3, 0.25, 4.3, k.hull)
			for s in [-1.0, 1.0]:
				for z in [-1.0, 1.0]: k.box(1.0 * s, 6.0, z - 1.2, 0.3, 11.0, 0.3, k.steel, Vector3(4 * z, 0, -4 * s))
			for y in [3.0, 5.5, 8.0]: k.box(0, y, -1.2, 2.2, 0.2, 2.2, k.hull)
			var r := _pivot(p, Vector3(0, 12.2, -1.2), "Radar")
			r.set_meta("spin", 0.8)
			k.box(0, 0, 0, 5.4, 2.0, 0.3, k.hull, Vector3(-12, 0, 0), r)
			for i in 6: k.box(-2.3 + i * 0.92, 0, -0.2, 0.12, 1.8, 0.2, k.glow, Vector3(-12, 0, 0), r)
		"e_lab":
			k.box(0, 0.3, 0, 11.4, 0.6, 8.4, k.body)
			k.box(-1.5, 2.6, 0.5, 7.0, 4.2, 6.0, k.steel)
			k.box(-1.5, 4.9, 0.5, 7.4, 0.4, 6.4, k.hull)
			for i in 4: k.box(-4.2 + i * 1.8, 3.0, -2.6, 1.1, 1.8, 0.12, k.glow)
			k.cyl(4.0, 3.4, 0.5, 1.6, 1.6, 6.2, k.hull, Vector3.ZERO, 14)
			for y in [1.6, 3.4, 5.2]: k.ring(4.0, y, 0.5, 1.5, 1.85, k.glow)
			k.ball(4.0, 6.5, 0.5, 1.6, k.steel, 1.6)
			for s in [-1.0, 1.0]: k.cyl(-1.5 + 2.0 * s, 6.2, 1.8, 0.4, 0.5, 2.6, k.dark, Vector3.ZERO, 8)
		"e_sup":
			k.box(0, 0.3, 0, 14.4, 0.6, 14.4, k.body)
			for s in [-1.0, 1.0]:
				k.box(5.8 * s, 5.0, 1.0, 1.6, 9.0, 10.0, k.steel)
				k.box(4.9 * s, 5.0, 1.0, 0.15, 0.5, 9.0, k.glow)
				k.box(5.8 * s, 9.8, 1.0, 2.2, 0.6, 10.6, k.hull)
				for i in 4: k.box((4.2 - i * 0.02) * s, 7.6, -2.6 + i * 2.4, 2.0, 0.4, 0.4, k.steel, Vector3(0, 0, -20 * s))
			k.box(0, 5.0, 6.0, 11.0, 9.0, 1.0, k.steel)
			k.box(0, 10.0, 3.5, 12.5, 0.6, 5.0, k.hull)
			for i in 7: k.box(-4.5 + i * 1.5, 0.66, -3.0, 0.6, 0.08, 6.0, k.glow if i % 2 else k.dark)
			k.cyl(0, 12.5, 4.0, 0.7, 1.0, 5.0, k.hull, Vector3(-30, 0, 0), 12)
			k.cyl(0, 15.5, 2.3, 0.5, 0.5, 3.0, k.dark, Vector3(-30, 0, 0), 12)
		"e_mg":
			for i in 7:
				var a := i * TAU / 7.0
				k.box(cos(a) * 1.15, 0.5, sin(a) * 1.15, 1.0, 1.0, 0.5, k.body, Vector3(0, -rad_to_deg(a) + 90, 0))
			var t := _pivot(p, Vector3(0, 1.3, 0))
			k.box(0, 0.1, 0.1, 0.8, 0.6, 0.9, k.hull, Vector3.ZERO, t)
			for s in [-1.0, 1.0]: k.cyl(0.2 * s, 0.2, -1.2, 0.08, 0.08, 1.7, k.dark, Vector3(90, 0, 0), 6, t)
			k.box(0, 0.35, -0.4, 1.4, 0.8, 0.1, k.steel, Vector3.ZERO, t)
		"e_tow":
			Models.iron_tower(p, c)
			p.get_node("TurmKopf").set_meta("pivot", true)
		"e_aa":
			k.box(0, 0.4, 0, 5.2, 0.8, 5.2, k.body)
			for s in [-1.0, 1.0]:
				for z in [-1.0, 1.0]: k.box(2.2 * s, 1.1, 2.2 * z, 0.9, 0.8, 0.9, k.soft)
			var t := _pivot(p, Vector3(0, 0.9, 0))
			k.cyl(0, 0.4, 0, 1.2, 1.4, 0.8, k.steel, Vector3.ZERO, 10, t)
			for s in [-1.0, 1.0]:
				k.box(1.0 * s, 1.3, 0.3, 0.4, 1.3, 1.6, k.hull, Vector3.ZERO, t)
				for i in 2: k.cyl((0.35 + i * 0.32) * s, 2.5, -1.0, 0.1, 0.13, 3.6, k.steel, Vector3(48, 0, 0), 8, t)
			k.box(0, 1.6, 0.8, 0.9, 0.7, 0.5, k.glow, Vector3.ZERO, t)
		"e_wall":
			k.box(0, 1.0, 0, 3.0, 2.0, 1.6, k.body)
			k.box(0, 1.0, 0, 1.6, 2.0, 3.0, k.body)
			k.box(0, 2.1, 0, 2.2, 0.4, 2.2, k.soft)
		# ---- Splitter
		"s_hq": Models.splitter_nest(p, c)
		"s_gro":
			var g := Node3D.new()
			g.scale = Vector3.ONE * 0.8
			p.add_child(g)
			Models.splitter_growth(g, c, 4)
		"s_ref": Models.splitter_scrapyard(p, c)
		"s_bar":
			k.ball(0, 0.4, 0, 4.0, k.body, 2.4, null, 16)
			for i in 7:
				var a := i * TAU / 7.0
				k.ball(cos(a) * 2.5, 1.5, sin(a) * 2.5, 0.95, k.glow if i % 2 else k.hull, 1.9)
				k.spike(cos(a) * 3.8, 1.5, sin(a) * 3.8, 0.35, 3.0, k.soft, Vector3(sin(a) * -25, 0, cos(a) * 25))
			k.ball(0, 2.0, 0, 1.5, k.dark, 1.6)
		"s_fac":
			for s in [-1.0, 1.0]:
				k.box(4.6 * s, 3.0, 0.5, 0.8, 6.0, 0.8, k.steel, Vector3(0, 0, 6 * s))
				k.box(4.6 * s, 3.0, 4.0, 0.8, 6.0, 0.8, k.steel, Vector3(0, 0, 6 * s))
				k.box(4.4 * s, 1.6, 2.2, 0.4, 3.0, 5.0, k.hull)
			k.box(0, 6.0, 0.5, 10.0, 0.6, 0.9, k.steel)
			k.box(0, 6.0, 4.0, 10.0, 0.6, 0.9, k.steel)
			k.box(0, 6.4, 2.3, 9.4, 0.25, 5.0, k.hull, Vector3(6, 0, 3))
			k.box(0, 0.15, -1.0, 9.0, 0.3, 9.0, k.steel)
			for i in 6: k.box(sin(i * 2.4) * 3.0, 0.8, 3.2 + cos(i * 1.7) * 1.4, 1.5, 1.1, 1.4, k.steel if i % 2 else k.body, Vector3(i * 13, i * 40, 0))
			k.ball(-3.4, 4.6, 0.2, 0.5, k.glow)
			k.ball(3.4, 4.6, 0.2, 0.5, k.glow)
			for i in 4: k.spike(-3.6 + i * 2.4, 7.3, 0.5, 0.3, 2.0, k.soft)
		"s_rad":
			k.ball(0, 0.4, 0, 3.4, k.body, 2.4, null, 14)
			k.cyl(0, 4.0, 0, 0.5, 1.1, 7.0, k.body, Vector3(4, 0, 3), 8)
			var r := _pivot(p, Vector3(0, 8.2, 0), "Radar")
			r.set_meta("spin", 0.45)
			for s in [-1.0, 1.0]:
				k.ball(1.9 * s, 0.4, 0, 1.6, k.soft, 1.0, r)
				k.ball(1.9 * s, 0.7, 0, 0.8, k.glow, 0.8, r)
			k.ball(0, 0.4, 0, 1.0, k.hull, -1.0, r)
		"s_lab":
			k.cyl(0, 0.9, 0, 4.8, 5.4, 1.8, k.body, Vector3.ZERO, 16)
			k.cyl(0, 1.75, 0, 4.1, 4.1, 0.3, k.glow, Vector3.ZERO, 16)
			for i in 8:
				var a := i * TAU / 8.0
				k.spike(cos(a) * 4.8, 3.4, sin(a) * 4.0, 0.45, 4.6, k.soft, Vector3(sin(a) * -28, 0, cos(a) * 28))
			for i in 5: k.ball(sin(i * 2.2) * 2.4, 2.1, cos(i * 1.8) * 2.2, 0.6 + 0.12 * i, k.hull, 1.0)
		"s_sup":
			k.cyl(0, 0.6, 0, 7.2, 7.8, 1.2, k.body, Vector3.ZERO, 18)
			k.cyl(0, 1.25, 0, 4.6, 4.6, 0.2, k.dark, Vector3.ZERO, 18)
			k.ring(0, 1.3, 0, 4.4, 5.1, k.glow)
			for i in 9:
				var a := i * TAU / 9.0
				k.spike(cos(a) * 5.8, 5.4, sin(a) * 5.8, 0.75, 9.5, k.soft, Vector3(sin(a) * -20, 0, cos(a) * 20))
			for i in 4: k.box(cos(i * 1.57) * 3.0, 6.0, sin(i * 1.57) * 3.0, 0.15, 9.0, 0.15, k.steel, Vector3(sin(i * 1.57) * 30, 0, -cos(i * 1.57) * 30))
			k.ball(0, 2.2, 0, 2.0, k.hull, 2.4)
		"s_spike":
			Models.splitter_spike_tower(p, c)
		"s_tow":
			k.ball(0, 0.6, 0, 2.7, k.body, 2.4, null, 14)
			k.cyl(0, 2.4, 0.3, 0.9, 1.5, 3.4, k.body, Vector3(-10, 0, 0), 10)
			var t := _pivot(p, Vector3(0, 4.3, 0))
			k.ball(0, 0, 0, 1.4, k.hull, 2.0, t)
			k.cyl(0, 0, -1.5, 1.0, 0.7, 1.2, k.body, Vector3(-90, 0, 0), 10, t)
			k.ball(0, 0, -1.7, 0.75, k.glow, -1.0, t)
			for i in 6: k.spike(cos(i * TAU / 6) * 0.95, sin(i * TAU / 6) * 0.95, -2.4, 0.18, 1.0, k.soft, Vector3(-90, 0, 0), t)
		"s_aa":
			k.ball(0, 0.4, 0, 2.6, k.body, 2.0, null, 12)
			var t := _pivot(p, Vector3(0, 1.2, 0))
			for i in 7: k.spike(cos(i * TAU / 7) * 1.1, 2.2, sin(i * TAU / 7) * 1.1, 0.32, 4.6, k.soft if i % 2 else k.glow, Vector3(sin(i * TAU / 7) * 14, 0, -cos(i * TAU / 7) * 14), t)
			k.ball(0, 0.6, 0, 1.1, k.glow, -1.0, t)
		"s_mine":
			k.ball(0, 0.0, 0, 1.2, k.body, 0.7, null, 8)
			for i in 6: k.spike(cos(i * TAU / 6) * 0.8, 0.5, sin(i * TAU / 6) * 0.8, 0.14, 1.0, k.soft, Vector3(sin(i * TAU / 6) * 30, 0, -cos(i * TAU / 6) * 30))
			k.ball(0, 0.4, 0, 0.35, k.glow)
		# ---- Nova
		"n_hq":
			k.cyl(0, 0.4, 0, 6.8, 7.4, 0.8, k.steel, Vector3.ZERO, 8)
			k.ring(0, 1.0, 0, 5.6, 6.2, k.glow)
			k.cyl(0, 3.2, 0, 3.4, 4.8, 3.4, k.hull, Vector3.ZERO, 8)
			k.cyl(0, 5.6, 0, 4.2, 3.4, 1.4, k.body, Vector3.ZERO, 8)
			k.ball(0, 7.0, 0, 3.0, k.hull, 3.6, null, 16)
			for i in 6:
				var a := i * TAU / 6.0
				k.box(cos(a) * 5.4, 3.6, sin(a) * 5.4, 0.5, 6.4, 0.5, k.hull, Vector3(sin(a) * 14, 0, -cos(a) * 14))
				k.ball(cos(a) * 4.6, 6.9, sin(a) * 4.6, 0.4, k.glow)
			var r := _pivot(p, Vector3(0, 11.2, 0), "Radar")
			r.set_meta("spin", 0.7)
			k.box(0, 0, 0, 1.6, 1.6, 1.6, k.glow, Vector3(35, 45, 0), r)
			k.ring(0, 0, 0, 1.9, 2.2, k.hull, Vector3(24, 0, 0), r)
		"n_power":
			k.cyl(0, 0.4, 0, 3.8, 4.2, 0.8, k.steel, Vector3.ZERO, 6)
			for i in 3:
				var a := i * TAU / 3.0
				k.box(cos(a) * 2.8, 3.0, sin(a) * 2.8, 0.7, 5.6, 0.7, k.hull, Vector3(sin(a) * 10, 0, -cos(a) * 10))
			var r := _pivot(p, Vector3(0, 4.6, 0), "Radar")
			r.set_meta("spin", 1.0)
			Models.prism(r, Vector3(2.4, 3.4, 2.4), Vector3(0, 0.9, 0), k.glow)
			Models.prism(r, Vector3(2.4, 3.0, 2.4), Vector3(0, -2.2, 0), k.glow, Vector3(180, 0, 0))
			k.ring(0, 1.0, 0, 2.6, 3.0, k.glow)
		"n_ref":
			k.box(0, 0.35, 0, 11.4, 0.7, 8.4, k.steel)
			k.cyl(-2.4, 2.9, 0.5, 2.6, 3.0, 4.6, k.hull, Vector3.ZERO, 8)
			k.ball(-2.4, 5.4, 0.5, 2.3, Models.mat(Color(0.9, 0.3, 1.0), 1.6), 2.8)
			k.ring(-2.4, 5.2, 0.5, 2.5, 2.9, k.body)
			for i in 3:
				k.cyl(3.4, 2.2 + i * 0.5, -2.2 + i * 2.4, 0.8, 0.9, 3.4 + i, k.body, Vector3.ZERO, 8)
				k.ball(3.4, 4.2 + i, -2.2 + i * 2.4, 0.5, k.glow)
			k.box(0.6, 3.4, 0.5, 3.6, 0.4, 0.8, k.soft)
		"n_bar":
			k.cyl(0, 0.4, 0, 4.2, 4.4, 0.8, k.steel, Vector3.ZERO, 8)
			for i in 6:
				var a := i * TAU / 6.0
				k.cyl(cos(a) * 2.6, 2.4, sin(a) * 2.6, 0.75, 0.75, 3.2, k.hull, Vector3.ZERO, 8)
				k.cyl(cos(a) * 2.6, 2.4, sin(a) * 2.6, 0.8, 0.8, 1.6, k.soft, Vector3.ZERO, 8)
			k.cyl(0, 3.0, 0, 0.9, 1.5, 5.0, k.body, Vector3.ZERO, 8)
			k.ball(0, 6.0, 0, 0.9, k.glow)
		"n_fac":
			k.box(0, 0.3, 0, 11.4, 0.6, 11.4, k.steel)
			for s in [-1.0, 1.0]:
				k.box(4.6 * s, 3.4, 1.0, 1.0, 6.0, 8.0, k.hull, Vector3(0, 0, 12 * s))
				k.box(4.0 * s, 2.6, 1.0, 0.12, 0.4, 7.4, k.glow)
			k.box(0, 6.2, 1.6, 8.0, 0.5, 6.4, k.hull)
			k.box(0, 6.6, 1.6, 3.0, 0.6, 5.0, k.soft)
			k.box(0, 3.0, 4.8, 8.0, 5.4, 0.6, k.body)
			for i in 4: k.box(0, 0.66, -4.6 + i * 1.6, 5.0 - i * 0.8, 0.08, 0.35, k.glow)
		"n_rad":
			k.cyl(0, 0.4, 0, 4.0, 4.4, 0.8, k.steel, Vector3.ZERO, 8)
			k.cyl(0, 2.6, 0, 2.2, 3.0, 3.8, k.hull, Vector3.ZERO, 8)
			k.ball(0, 5.2, 0, 2.7, k.body, 4.4, null, 16)
			var r := _pivot(p, Vector3(0, 6.4, 0), "Radar")
			r.set_meta("spin", 0.4)
			k.cyl(0, 1.2, -1.8, 0.55, 0.75, 4.4, k.hull, Vector3(55, 0, 0), 10, r)
			k.ball(0, 2.5, -3.6, 0.6, k.glow, -1.0, r)
			k.ring(0, 0, 0, 3.0, 3.3, k.glow, Vector3.ZERO, r)
		"n_lab":
			k.box(0, 0.35, 0, 11.4, 0.7, 8.4, k.steel)
			k.ball(-2.6, 1.6, 0.4, 3.3, k.hull, 6.0, null, 16)
			k.ball(3.2, 1.2, -0.8, 2.1, k.hull, 4.0, null, 14)
			k.cyl(0.6, 1.8, 0, 0.9, 0.9, 4.0, k.body, Vector3(0, 0, 90), 10)
			k.ring(-2.6, 1.8, 0.4, 3.2, 3.6, k.glow)
			k.ring(3.2, 1.6, -0.8, 1.9, 2.3, k.glow)
			k.cyl(3.4, 4.6, 2.8, 0.15, 0.3, 7.6, k.steel, Vector3.ZERO, 6)
			k.ball(3.4, 8.6, 2.8, 0.6, k.glow)
		"n_sup":
			k.cyl(0, 0.5, 0, 7.0, 7.6, 1.0, k.steel, Vector3.ZERO, 8)
			for i in 8:
				var a := i * TAU / 8.0
				k.box(cos(a) * 5.8, 4.6, sin(a) * 5.8, 0.8, 8.4, 0.8, k.hull, Vector3(sin(a) * -9, 0, cos(a) * 9))
				k.box(cos(a) * 5.3, 4.6, sin(a) * 5.3, 0.25, 6.4, 0.25, k.glow, Vector3(sin(a) * -9, 0, cos(a) * 9))
			k.ring(0, 8.8, 0, 6.0, 6.6, k.hull)
			var r := _pivot(p, Vector3(0, 6.0, 0), "Radar")
			r.set_meta("spin", 0.35)
			k.box(0, 0, 0, 3.4, 3.4, 3.4, k.dark, Vector3(35, 45, 0), r)
			k.box(0, 0, 0, 2.8, 2.8, 2.8, k.glow, Vector3(12, 15, 45), r)
			k.ring(0, 0, 0, 3.6, 4.0, k.soft, Vector3(35, 0, 0), r)
		"n_need":
			k.cyl(0, 0.4, 0, 1.1, 1.4, 0.8, k.steel, Vector3.ZERO, 6)
			k.cyl(0, 3.0, 0, 0.2, 0.6, 5.0, k.hull, Vector3.ZERO, 6)
			var t := _pivot(p, Vector3(0, 5.7, 0))
			k.ball(0, 0, 0, 0.6, k.glow, -1.0, t)
			k.ring(0, 0, 0, 0.75, 0.95, k.hull, Vector3(90, 0, 0), t)
		"n_tow":
			k.cyl(0, 0.5, 0, 2.4, 2.8, 1.0, k.steel, Vector3.ZERO, 8)
			for i in 4:
				var a := i * TAU / 4.0 + 0.785
				k.box(cos(a) * 1.4, 3.6, sin(a) * 1.4, 0.35, 5.6, 0.35, k.hull, Vector3(sin(a) * -10, 0, cos(a) * 10))
			for i in 3: k.ring(0, 2.4 + i * 1.4, 0, 1.2 - i * 0.22, 1.5 - i * 0.22, k.glow)
			k.ball(0, 7.0, 0, 1.0, k.glow)
		"n_aa":
			k.cyl(0, 0.5, 0, 2.3, 2.7, 1.0, k.steel, Vector3.ZERO, 6)
			var t := _pivot(p, Vector3(0, 1.4, 0))
			k.cyl(0, 0.5, 0, 0.6, 0.9, 1.6, k.hull, Vector3.ZERO, 8, t)
			k.ball(0, 2.2, -0.3, 1.9, k.hull, 1.0, t, 16)
			k.ball(0, 2.7, -0.3, 0.9, k.glow, 0.9, t)
			for s in [-1.0, 1.0]: k.box(1.5 * s, 2.6, -1.0, 0.15, 0.25, 2.8, k.steel, Vector3(35, 0, 0), t)
		"n_wall":
			for s in [-1.0, 1.0]: k.box(1.2 * s, 1.3, 0, 0.4, 2.6, 0.6, k.hull)
			k.box(0, 1.2, 0, 2.6, 2.0, 0.25, k.soft)
			k.box(0, 1.2, 0, 0.25, 2.0, 2.6, k.soft)
		# ---- Neutral
		"x_well":
			k.cyl(0, 0.5, 0, 3.8, 4.3, 1.0, k.body, Vector3.ZERO, 10)
			var gl := Models.mat(Color(0.9, 0.35, 1.0), 2.4)
			k.cyl(0, 1.0, 0, 2.2, 2.2, 0.4, gl, Vector3.ZERO, 12)
			for i in 3:
				var a := i * TAU / 3.0
				k.box(cos(a) * 2.6, 4.0, sin(a) * 2.6, 0.45, 7.6, 0.45, k.steel, Vector3(sin(a) * -19, 0, cos(a) * 19))
			k.ring(0, 5.0, 0, 1.5, 1.9, k.hull)
			for i in 4: Models.prism(p, Vector3(0.9, 2.6 - i * 0.3, 0.9), Vector3(sin(i * 1.9), 2.0, cos(i * 1.9)), gl, Vector3(i * 9, i * 70, 0))
			k.box(0, 7.6, 0, 1.6, 0.5, 1.6, k.glow)
		"x_shop":
			k.box(0, 0.25, 0, 11.4, 0.5, 8.4, k.body)
			k.box(-3.2, 2.2, 0.5, 4.2, 3.6, 6.0, k.hull)
			k.box(-3.2, 4.1, 0.5, 4.6, 0.3, 6.4, k.soft)
			k.box(-3.2, 1.6, -2.6, 2.6, 2.2, 0.15, k.dark)
			k.cyl(2.8, 0.6, 0, 2.8, 2.8, 0.25, k.steel, Vector3.ZERO, 16)
			k.box(2.8, 0.8, 0, 2.6, 0.1, 0.7, k.glow)
			k.box(2.8, 0.8, 0, 0.7, 0.1, 2.6, k.glow)
			k.box(1.0, 4.4, 2.6, 6.0, 0.4, 0.4, k.steel)
			k.cyl(3.4, 3.3, 2.6, 0.05, 0.05, 2.0, k.dark, Vector3.ZERO, 4)
		"x_ruin":
			k.box(0, 0.3, 0, 8.4, 0.6, 8.4, k.body)
			for f in 4:
				var y := 1.9 + f * 2.9
				var sh := 1.0 - f * 0.05
				k.box(0, y + 1.3, 0, 7.2 * sh, 0.35, 7.2 * sh, k.body)
				for i in 4:
					var a := i * TAU / 4.0 + 0.785
					k.box(cos(a) * 4.6 * sh, y, sin(a) * 4.6 * sh, 0.9, 2.7, 0.9, k.hull)
				if f < 3:
					k.box(0, y, 0, 5.6, 2.5, 5.6, k.dark)
					for i in 3: k.box(-2.0 + i * 2.0, y - 0.8, -3.2, 1.6, 0.9, 0.25, k.hull)
			k.box(1.6, 13.0, 1.2, 3.0, 2.4, 3.6, k.hull, Vector3(6, 12, 9))
			for i in 4: k.box(sin(i * 2.3) * 3.6, 0.9, cos(i * 2.3) * 3.8, 1.3, 1.0, 1.2, k.body, Vector3(i * 22, i * 31, 10))
		"x_rubble":
			k.box(0, 1.8, 0, 4.6, 3.6, 4.4, k.hull, Vector3(4, 12, -5))
			k.box(1.2, 4.0, 0.6, 2.6, 2.2, 2.6, k.body, Vector3(20, 33, 14))
			k.box(-1.0, 3.9, -0.9, 0.9, 0.9, 0.9, Models.mat(Color(0.4, 0.8, 1.0), 2.0), Vector3(30, 40, 0))
		_:
			k.box(0, 1.0, 0, 2, 2, 2, k.hull)
