class_name Models
extends RefCounted
## Baut alle Modelle aus einfachen Grundformen zusammen (Boxen, Zylinder, Kugeln).
## Ziel: klare, kraeftige Silhouetten wie in klassischen Militaer-Strategiespielen,
## aber mit vielen kleinen Details, damit der ASCII-Shader genug Kanten und Flaechen findet.
## Vorwaerts ist bei allen Fahrzeugen -Z.

# ------------------------------------------------------------ Grundformen

static func mat(color: Color, emission := 0.0, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

static func _place(p: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot_deg: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))
	p.add_child(mi)
	return mi

static func box(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _place(p, bm, pos, m, rot_deg)

static func cyl(p: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, m: Material,
		rot_deg := Vector3.ZERO, seg := 16) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	return _place(p, cm, pos, m, rot_deg)

static func sphere(p: Node3D, r: float, pos: Vector3, m: Material, h := -1.0, seg := 16) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0 if h < 0.0 else h
	sm.radial_segments = seg
	sm.rings = maxi(seg / 2, 4)
	return _place(p, sm, pos, m, Vector3.ZERO)

static func torus(p: Node3D, r_in: float, r_out: float, pos: Vector3, m: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = r_in
	tm.outer_radius = r_out
	tm.rings = 24
	tm.ring_segments = 8
	return _place(p, tm, pos, m, rot_deg)

static func prism(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var pm := PrismMesh.new()
	pm.size = size
	return _place(p, pm, pos, m, rot_deg)

# ------------------------------------------------------------ Eisenbund

## Amboss-Panzer: Kettenfahrzeug mit Laufrollen, Schuerzen, Sechseck-Turm und Muendungsbremse.
## Gibt den Turm-Knoten zurueck, damit er sich drehen kann.
static func iron_tank(p: Node3D, faction: Color) -> Node3D:
	var hull := mat(faction * 0.75, 0.55, 0.55, 0.2)
	var steel := mat(Color(0.32, 0.33, 0.36), 0.0, 0.5, 0.6)
	var dark := mat(Color(0.1, 0.1, 0.11), 0.0, 0.9)
	var glow := mat(faction, 3.0)
	var light := mat(Color(1.0, 0.95, 0.8), 4.0)

	for s in [-1.0, 1.0]:
		var x: float = 1.35 * s
		box(p, Vector3(0.72, 0.85, 4.5), Vector3(x, 0.55, 0), dark)                 # Kette
		for i in 5:
			cyl(p, 0.36, 0.36, 0.8, Vector3(x, 0.48, -1.6 + i * 0.8), steel, Vector3(0, 0, 90), 10)  # Laufrollen
		cyl(p, 0.44, 0.44, 0.82, Vector3(x, 0.66, -2.1), steel, Vector3(0, 0, 90), 8)   # Antriebsrad
		cyl(p, 0.4, 0.4, 0.82, Vector3(x, 0.62, 2.1), steel, Vector3(0, 0, 90), 8)      # Leitrad
		box(p, Vector3(0.9, 0.08, 4.8), Vector3(x, 1.02, 0), hull)                   # Kettenblech
		box(p, Vector3(0.08, 0.5, 3.4), Vector3(x + 0.46 * s, 0.8, 0.1), hull)       # Seitenschuerze
		box(p, Vector3(0.55, 0.32, 0.9), Vector3(x, 1.22, 1.5), steel)               # Staukiste
		box(p, Vector3(0.3, 0.12, 0.08), Vector3(0.75 * s, 1.15, -2.3), light)       # Scheinwerfer

	box(p, Vector3(2.0, 0.6, 4.1), Vector3(0, 0.85, 0), hull)                        # Wanne unten
	box(p, Vector3(2.6, 0.45, 3.1), Vector3(0, 1.32, 0.35), hull)                    # Aufbau
	box(p, Vector3(2.6, 0.1, 1.35), Vector3(0, 1.2, -1.72), hull, Vector3(-22, 0, 0)) # Bugplatte schraeg
	box(p, Vector3(2.4, 0.08, 0.5), Vector3(0, 1.0, -2.25), steel, Vector3(-55, 0, 0))
	for i in 4:
		box(p, Vector3(1.9, 0.05, 0.1), Vector3(0, 1.58, 1.15 + i * 0.22), dark)      # Motorgitter
	for s in [-1.0, 1.0]:
		cyl(p, 0.1, 0.12, 0.35, Vector3(0.65 * s, 1.35, 2.0), dark, Vector3(90, 0, 0), 8)  # Auspuff
	box(p, Vector3(2.62, 0.06, 0.12), Vector3(0, 1.55, -0.6), glow)                  # Leuchtstreifen

	var turret := Node3D.new()
	turret.position = Vector3(0, 1.58, 0.15)
	p.add_child(turret)
	var t := cyl(turret, 0.92, 1.12, 0.58, Vector3(0, 0.29, 0), hull, Vector3.ZERO, 6)
	t.scale = Vector3(1.0, 1.0, 1.25)
	box(turret, Vector3(1.35, 0.46, 0.85), Vector3(0, 0.27, 1.25), hull)            # Heck-Ueberhang
	box(turret, Vector3(1.0, 0.5, 0.4), Vector3(0, 0.3, -1.2), steel)                # Blende
	cyl(turret, 0.13, 0.15, 2.9, Vector3(0, 0.32, -2.75), steel, Vector3(90, 0, 0), 10)   # Rohr
	cyl(turret, 0.19, 0.19, 0.45, Vector3(0, 0.32, -2.5), steel, Vector3(90, 0, 0), 10)   # Rauchabsauger
	cyl(turret, 0.22, 0.22, 0.38, Vector3(0, 0.32, -4.15), dark, Vector3(90, 0, 0), 8)    # Muendungsbremse
	cyl(turret, 0.3, 0.34, 0.3, Vector3(0.45, 0.72, 0.35), steel, Vector3.ZERO, 10)  # Kommandantenkuppel
	box(turret, Vector3(0.08, 0.08, 0.7), Vector3(0.45, 0.95, 0.05), dark)           # MG
	cyl(turret, 0.015, 0.025, 1.8, Vector3(-0.6, 1.4, 1.3), dark, Vector3.ZERO, 4)   # Antenne
	box(turret, Vector3(0.5, 0.22, 0.3), Vector3(-0.55, 0.65, -0.55), dark)          # Optik
	for s in [-1.0, 1.0]:
		for i in 3:
			cyl(turret, 0.06, 0.06, 0.3, Vector3(0.95 * s, 0.4, -0.75 + i * 0.16), dark, Vector3(-60, 0, 90 * s), 6)  # Nebelwerfer
	box(turret, Vector3(0.05, 0.12, 1.0), Vector3(0.98, 0.32, 0.2), glow)
	box(turret, Vector3(0.05, 0.12, 1.0), Vector3(-0.98, 0.32, 0.2), glow)
	return turret

static func iron_command_center(p: Node3D, faction: Color) -> void:
	var concrete := mat(Color(0.45, 0.45, 0.47), 0.0, 0.95)
	var steel := mat(Color(0.34, 0.35, 0.39), 0.0, 0.5, 0.5)
	var paint := mat(faction * 0.7, 0.45, 0.6, 0.2)
	var dark := mat(Color(0.08, 0.08, 0.09), 0.0, 0.9)
	var window := mat(faction, 3.5)
	var lamp := mat(Color(1.0, 0.3, 0.2), 5.0)

	box(p, Vector3(16, 0.8, 13), Vector3(0, 0.4, 0), concrete)                       # Fundament
	for s in [-1.0, 1.0]:
		box(p, Vector3(16, 0.25, 0.3), Vector3(0, 0.82, 6.35 * s), paint)          # Randmarkierung
	box(p, Vector3(10, 4.2, 8), Vector3(0, 2.9, 0), steel)                           # Haupthalle
	box(p, Vector3(10.4, 0.4, 8.4), Vector3(0, 5.2, 0), paint)                       # Dachkante
	box(p, Vector3(10, 1.4, 3), Vector3(0, 5.6, 2.4), steel, Vector3(-28, 0, 0))     # Schraegdach
	box(p, Vector3(4.6, 3.0, 0.4), Vector3(0, 2.3, -4.1), dark)                      # Tor
	for i in 5:
		box(p, Vector3(0.5, 3.0, 0.1), Vector3(-2.0 + i * 1.0, 2.3, -4.35), paint, Vector3(0, 0, 35))  # Warnstreifen
	for i in 6:
		box(p, Vector3(1.0, 0.35, 0.1), Vector3(-4.2 + i * 1.6 + (0.0 if i < 3 else 0.0), 4.3, -4.05), window)  # Fensterband
	for s in [-1.0, 1.0]:
		box(p, Vector3(0.6, 4.6, 8.6), Vector3(5.2 * s, 2.9, 0), paint)              # Seitenpfeiler
		box(p, Vector3(2.2, 1.6, 2.2), Vector3(7.0 * s, 1.6, -5.0), concrete)        # Eckbunker
		box(p, Vector3(1.4, 0.3, 0.2), Vector3(7.0 * s, 2.0, -6.15), dark)           # Schiessscharte

	# Kommandoturm mit Glaskanzel
	box(p, Vector3(2.8, 6.5, 2.8), Vector3(-3.0, 4.0, 2.0), steel)
	box(p, Vector3(4.2, 1.6, 4.2), Vector3(-3.0, 8.0, 2.0), paint)
	box(p, Vector3(4.3, 0.6, 4.3), Vector3(-3.0, 8.0, 2.0), window)
	box(p, Vector3(4.6, 0.25, 4.6), Vector3(-3.0, 8.9, 2.0), steel)
	cyl(p, 0.05, 0.08, 3.0, Vector3(-4.2, 10.4, 3.2), dark, Vector3.ZERO, 4)
	sphere(p, 0.18, Vector3(-4.2, 11.9, 3.2), lamp)

	# Radarschuessel auf Mast
	cyl(p, 0.25, 0.35, 3.0, Vector3(3.0, 6.9, 2.5), steel, Vector3.ZERO, 8)
	var dish := Node3D.new()
	dish.position = Vector3(3.0, 8.6, 2.5)
	dish.rotation = Vector3(deg_to_rad(-35), deg_to_rad(30), 0)
	dish.set_meta("spin", 0.6)
	dish.name = "Radar"
	p.add_child(dish)
	sphere(dish, 2.0, Vector3(0, 0, 0), steel, 0.9, 20)
	cyl(dish, 0.04, 0.08, 1.6, Vector3(0, 0.8, 0), dark, Vector3.ZERO, 4)
	sphere(dish, 0.15, Vector3(0, 1.6, 0), window)

	# Landeplatz
	cyl(p, 2.6, 2.6, 0.2, Vector3(2.5, 5.5, -1.5), concrete, Vector3.ZERO, 24)
	torus(p, 2.1, 2.35, Vector3(2.5, 5.62, -1.5), window)

static func iron_reactor(p: Node3D, faction: Color) -> void:
	var concrete := mat(Color(0.5, 0.5, 0.52), 0.0, 0.95)
	var steel := mat(Color(0.33, 0.34, 0.37), 0.0, 0.5, 0.5)
	var core := mat(faction, 4.0)
	var paint := mat(faction * 0.7, 0.4)
	cyl(p, 3.4, 4.2, 0.6, Vector3(0, 0.3, 0), concrete, Vector3.ZERO, 24)
	cyl(p, 2.2, 3.4, 4.5, Vector3(0, 2.85, 0), concrete, Vector3.ZERO, 24)          # Kuehlturm unten
	cyl(p, 2.6, 2.2, 3.5, Vector3(0, 6.85, 0), concrete, Vector3.ZERO, 24)          # Kuehlturm oben
	torus(p, 2.15, 2.5, Vector3(0, 5.1, 0), paint)
	torus(p, 2.5, 2.75, Vector3(0, 8.55, 0), steel)
	sphere(p, 1.9, Vector3(0, 8.0, 0), core, 1.0)                                    # Glut im Inneren
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		cyl(p, 0.25, 0.25, 4.2, Vector3(cos(a) * 3.5, 2.1, sin(a) * 3.5), steel, Vector3.ZERO, 8)
	# Reaktorkern im Kaefig daneben
	box(p, Vector3(3.2, 0.5, 3.2), Vector3(5.2, 0.25, 1.0), concrete)
	sphere(p, 1.1, Vector3(5.2, 1.8, 1.0), core)
	for i in 6:
		var a := i * TAU / 6.0
		cyl(p, 0.08, 0.08, 2.6, Vector3(5.2 + cos(a) * 1.3, 1.6, 1.0 + sin(a) * 1.3), steel, Vector3.ZERO, 4)
	torus(p, 1.2, 1.4, Vector3(5.2, 2.9, 1.0), steel)
	cyl(p, 0.3, 0.3, 3.0, Vector3(3.6, 1.2, 1.0), steel, Vector3(0, 0, 90), 8)      # Rohrleitung

static func iron_refinery(p: Node3D, faction: Color) -> void:
	var concrete := mat(Color(0.45, 0.45, 0.47), 0.0, 0.95)
	var steel := mat(Color(0.34, 0.35, 0.39), 0.0, 0.5, 0.5)
	var paint := mat(faction * 0.7, 0.45)
	var glyphit := mat(Color(0.9, 0.2, 1.0), 2.5)
	var dark := mat(Color(0.08, 0.08, 0.09), 0.0, 0.9)
	box(p, Vector3(11, 0.6, 8), Vector3(0, 0.3, 0), concrete)
	box(p, Vector3(6, 3.4, 5), Vector3(-1.5, 2.3, 0), steel)                         # Verarbeitungshalle
	box(p, Vector3(6.3, 0.3, 5.3), Vector3(-1.5, 4.1, 0), paint)
	for i in 3:
		cyl(p, 1.0, 1.0, 5.0, Vector3(3.2, 3.0, -2.5 + i * 2.5), steel, Vector3.ZERO, 16)   # Silos
		sphere(p, 1.0, Vector3(3.2, 5.5, -2.5 + i * 2.5), paint, 1.0)
		torus(p, 0.95, 1.1, Vector3(3.2, 2.0, -2.5 + i * 2.5), dark)
	cyl(p, 0.5, 0.7, 7.0, Vector3(-3.5, 4.5, 1.6), steel, Vector3.ZERO, 12)         # Schornstein
	torus(p, 0.45, 0.65, Vector3(-3.5, 8.0, 1.6), glyphit)
	box(p, Vector3(1.4, 0.3, 6.0), Vector3(-1.5, 2.0, -5.5), steel, Vector3(-18, 0, 0))  # Foerderband
	for i in 4:
		prism(p, Vector3(0.6, 0.7, 0.6), Vector3(-1.5, 2.3 - i * 0.45, -3.4 - i * 1.3), glyphit)
	box(p, Vector3(4, 0.15, 4), Vector3(-1.5, 0.65, -6.5), dark)                     # Andockplatz

static func iron_factory(p: Node3D, faction: Color) -> void:
	var concrete := mat(Color(0.45, 0.45, 0.47), 0.0, 0.95)
	var steel := mat(Color(0.34, 0.35, 0.39), 0.0, 0.5, 0.5)
	var paint := mat(faction * 0.7, 0.45)
	var dark := mat(Color(0.08, 0.08, 0.09), 0.0, 0.9)
	var window := mat(faction, 3.0)
	box(p, Vector3(12, 0.6, 10), Vector3(0, 0.3, 0), concrete)
	box(p, Vector3(10, 3.5, 8), Vector3(0, 2.35, 0.5), steel)
	cyl(p, 4.0, 4.0, 10.0, Vector3(0, 4.1, 0.5), steel, Vector3(0, 0, 90), 12).scale = Vector3(1, 1, 0.55)  # Tonnendach
	for i in 5:
		box(p, Vector3(10.2, 0.2, 0.3), Vector3(0, 4.3 + 0.0 * i, -2.8 + i * 1.65), paint)   # Dachrippen
	box(p, Vector3(6, 3.2, 0.3), Vector3(0, 2.2, -3.6), dark)                        # Hallentor
	for i in 6:
		box(p, Vector3(0.45, 3.2, 0.08), Vector3(-2.5 + i * 1.0, 2.2, -3.8), paint, Vector3(0, 0, -35))
	box(p, Vector3(6.4, 0.4, 0.5), Vector3(0, 4.0, -3.7), window)
	# Kran-Portal ueber dem Ausgang
	for s in [-1.0, 1.0]:
		box(p, Vector3(0.4, 5.5, 0.4), Vector3(4.0 * s, 3.3, -5.5), steel)
	box(p, Vector3(8.8, 0.5, 0.6), Vector3(0, 6.0, -5.5), paint)
	box(p, Vector3(0.8, 0.6, 0.8), Vector3(1.0, 5.5, -5.5), dark)
	cyl(p, 0.03, 0.03, 2.0, Vector3(1.0, 4.2, -5.5), dark, Vector3.ZERO, 4)

static func iron_tower(p: Node3D, faction: Color) -> void:
	var concrete := mat(Color(0.48, 0.48, 0.5), 0.0, 0.95)
	var steel := mat(Color(0.33, 0.34, 0.37), 0.0, 0.5, 0.6)
	var paint := mat(faction * 0.7, 0.45)
	var dark := mat(Color(0.08, 0.08, 0.09), 0.0, 0.9)
	var glow := mat(faction, 3.5)
	cyl(p, 1.6, 2.1, 1.0, Vector3(0, 0.5, 0), concrete, Vector3.ZERO, 8)
	cyl(p, 1.2, 1.5, 3.6, Vector3(0, 2.8, 0), concrete, Vector3.ZERO, 8)
	torus(p, 1.2, 1.45, Vector3(0, 3.6, 0), paint)
	var head := Node3D.new()
	head.position = Vector3(0, 5.0, 0)
	head.name = "TurmKopf"
	p.add_child(head)
	box(head, Vector3(2.2, 1.2, 2.4), Vector3.ZERO, paint)
	box(head, Vector3(1.8, 0.3, 1.9), Vector3(0, 0.72, 0.1), steel)
	for s in [-1.0, 1.0]:
		cyl(head, 0.12, 0.14, 2.4, Vector3(0.45 * s, 0.05, -2.2), steel, Vector3(90, 0, 0), 8)
		cyl(head, 0.18, 0.18, 0.3, Vector3(0.45 * s, 0.05, -3.35), dark, Vector3(90, 0, 0), 8)
	box(head, Vector3(1.0, 0.15, 0.1), Vector3(0, 0.25, -1.22), glow)

static func iron_wall(p: Node3D, length: float) -> void:
	var concrete := mat(Color(0.42, 0.42, 0.44), 0.0, 0.95)
	box(p, Vector3(length, 1.6, 0.8), Vector3(0, 0.8, 0), concrete)
	box(p, Vector3(length, 0.3, 1.1), Vector3(0, 1.75, 0), concrete)

# ------------------------------------------------------------ Splitter

## Buggy der Splitter: offener Rahmen, grosse Raeder, Stacheln, Raketenwerfer.
static func splitter_buggy(p: Node3D, faction: Color) -> Node3D:
	var scrap := mat(Color(0.3, 0.28, 0.22), 0.0, 0.9, 0.3)
	var rust := mat(Color(0.42, 0.25, 0.15), 0.0, 0.95)
	var paint := mat(faction * 0.7, 0.6)
	var dark := mat(Color(0.07, 0.08, 0.07), 0.0, 0.95)
	var glow := mat(faction, 3.5)

	box(p, Vector3(1.5, 0.3, 3.4), Vector3(0, 0.85, 0), scrap)                       # Rahmen
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var w := Vector3(1.15 * sx, 0.6, 1.2 * sz)
			cyl(p, 0.6, 0.6, 0.5, w, dark, Vector3(0, 0, 90), 10)                  # Reifen
			cyl(p, 0.28, 0.28, 0.54, w, rust, Vector3(0, 0, 90), 6)                # Felge
			box(p, Vector3(0.7, 0.1, 0.12), Vector3(0.6 * sx, 0.8, 1.2 * sz), scrap, Vector3(0, 0, -20 * sx))  # Querlenker
			box(p, Vector3(0.6, 0.08, 1.0), Vector3(1.15 * sx, 1.28, 1.2 * sz), paint, Vector3(0, 0, 15 * sx)) # Kotfluegel
	box(p, Vector3(1.6, 0.5, 1.2), Vector3(0, 1.15, -1.3), paint, Vector3(18, 0, 0))   # Bugnase
	for i in 3:
		cyl(p, 0.0, 0.14, 0.8, Vector3(-0.55 + i * 0.55, 0.95, -2.05), rust, Vector3(-80, 0, 0), 5)  # Rammstacheln
	box(p, Vector3(1.8, 0.12, 0.2), Vector3(0, 0.85, -1.95), scrap)                  # Rammbuegel
	# Ueberrollkaefig
	for sx in [-1.0, 1.0]:
		box(p, Vector3(0.1, 1.2, 0.1), Vector3(0.65 * sx, 1.6, -0.3), scrap, Vector3(-12, 0, 0))
		box(p, Vector3(0.1, 1.1, 0.1), Vector3(0.65 * sx, 1.55, 0.7), scrap)
		box(p, Vector3(0.1, 0.1, 1.1), Vector3(0.65 * sx, 2.1, 0.25), scrap)
	box(p, Vector3(1.4, 0.1, 0.1), Vector3(0, 2.1, -0.3), scrap)
	box(p, Vector3(1.4, 0.1, 0.1), Vector3(0, 2.1, 0.75), scrap)
	box(p, Vector3(0.5, 0.5, 0.5), Vector3(0, 1.25, 0.2), dark)                      # Sitz
	box(p, Vector3(1.1, 0.06, 0.08), Vector3(0, 1.45, -0.75), glow)
	for sx in [-1.0, 1.0]:
		box(p, Vector3(0.05, 0.25, 2.0), Vector3(0.78 * sx, 1.0, 0.2), glow)       # Seitenleuchten
		box(p, Vector3(0.08, 0.7, 1.1), Vector3(0.82 * sx, 1.2, 0.3), rust, Vector3(8 * sx, 0, 6))  # Schrottplatten
	cyl(p, 0.12, 0.12, 0.6, Vector3(0.5, 1.4, 1.75), dark, Vector3(60, 0, 0), 6)    # Auspuff

	var turret := Node3D.new()
	turret.position = Vector3(0, 1.3, 1.25)
	p.add_child(turret)
	box(turret, Vector3(0.35, 0.4, 0.35), Vector3(0, 0.2, 0), scrap)
	box(turret, Vector3(1.0, 0.65, 1.0), Vector3(0, 0.6, 0), paint, Vector3(-10, 0, 0))   # Raketenkasten
	for ix in 2:
		for iy in 2:
			cyl(turret, 0.13, 0.13, 1.15, Vector3(-0.22 + ix * 0.44, 0.45 + iy * 0.33, -0.1), dark, Vector3(80, 0, 0), 8)
			sphere(turret, 0.09, Vector3(-0.22 + ix * 0.44, 0.55 + iy * 0.33, -0.68), glow)
	return turret

static func splitter_nest(p: Node3D, faction: Color) -> void:
	var hide := mat(Color(0.32, 0.38, 0.26), 0.0, 0.95)
	var bone := mat(Color(0.6, 0.58, 0.48), 0.0, 0.8)
	var scrap := mat(Color(0.3, 0.28, 0.22), 0.0, 0.9, 0.3)
	var glow := mat(faction, 3.0)
	var paint := mat(faction * 0.6, 0.7)
	sphere(p, 7.0, Vector3(0, 0.5, 0), hide, 8.5, 24)                                 # Kuppel
	sphere(p, 3.5, Vector3(0, 4.3, 0), paint, 3.0, 16)                                # Krone
	sphere(p, 1.2, Vector3(0, 5.8, 0), glow)
	for i in 10:
		var a := i * TAU / 10.0
		var rib := Node3D.new()
		rib.rotation.y = -a
		p.add_child(rib)
		box(rib, Vector3(0.45, 0.45, 6.5), Vector3(0, 3.1, 3.8), bone, Vector3(-38, 0, 0))    # Rippen
		box(rib, Vector3(0.35, 0.35, 2.4), Vector3(0, 0.7, 7.2), bone, Vector3(25, 0, 0))
	for i in 5:
		var pore := Node3D.new()
		pore.rotation.y = -(i * TAU / 5.0 + 0.3)
		p.add_child(pore)
		sphere(pore, 0.65, Vector3(0, 2.2, 5.2), glow)                              # Leucht-Poren
		torus(pore, 0.6, 0.85, Vector3(0, 2.2, 5.3), bone, Vector3(90, 0, 0))
	box(p, Vector3(3.2, 2.6, 2.0), Vector3(0, 1.3, -6.4), mat(Color(0.03, 0.03, 0.03)))   # Eingang
	for s in [-1.0, 1.0]:
		cyl(p, 0.0, 0.55, 3.2, Vector3(1.9 * s, 2.0, -6.9), bone, Vector3(-30, 0, 15 * s), 6)   # Hauer

static func splitter_spike_tower(p: Node3D, faction: Color) -> void:
	var bone := mat(Color(0.6, 0.58, 0.48), 0.0, 0.8)
	var hide := mat(Color(0.32, 0.38, 0.26), 0.0, 0.95)
	var glow := mat(faction, 3.5)
	sphere(p, 1.8, Vector3(0, 0.4, 0), hide, 2.0)
	for i in 5:
		var a := i * TAU / 5.0
		cyl(p, 0.0, 0.45, 5.5, Vector3(cos(a) * 0.7, 2.6, sin(a) * 0.7), bone,
			Vector3(rad_to_deg(sin(a)) * 0.35, 0, -rad_to_deg(cos(a)) * 0.35), 6)
	sphere(p, 0.7, Vector3(0, 2.0, 0), glow)

static func splitter_scrapyard(p: Node3D, faction: Color) -> void:
	var scrap := mat(Color(0.3, 0.28, 0.22), 0.0, 0.9, 0.3)
	var rust := mat(Color(0.42, 0.25, 0.15), 0.0, 0.95)
	var paint := mat(faction * 0.6, 0.6)
	var glow := mat(faction, 3.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 22:                                                                     # Schrotthaufen
		var s := Vector3(rng.randf_range(0.6, 2.2), rng.randf_range(0.4, 1.4), rng.randf_range(0.6, 2.4))
		box(p, s, Vector3(rng.randf_range(-3.5, 3.5), rng.randf_range(0.2, 1.8), rng.randf_range(-3.0, 3.0)),
			rust if rng.randf() < 0.5 else scrap,
			Vector3(rng.randf_range(-25, 25), rng.randf() * 360.0, rng.randf_range(-25, 25)))
	cyl(p, 0.35, 0.45, 7.0, Vector3(4.5, 3.5, 2.0), scrap, Vector3.ZERO, 6)          # Kranmast
	box(p, Vector3(0.5, 0.5, 8.0), Vector3(4.5, 7.0, -1.0), paint, Vector3(-8, 0, 0))   # Ausleger
	cyl(p, 0.03, 0.03, 3.5, Vector3(4.5, 5.0, -4.6), scrap, Vector3.ZERO, 4)
	box(p, Vector3(1.2, 0.3, 1.2), Vector3(4.5, 3.2, -4.6), glow)                   # Magnet
	sphere(p, 0.4, Vector3(4.5, 7.4, 2.0), glow)

static func splitter_growth(p: Node3D, faction: Color, seed_val: int) -> void:
	# Wucherung: Ranken aus Kugeln, die kleiner werden und am Ende leuchten
	var hide := mat(Color(0.34, 0.42, 0.26), 0.0, 0.95)
	var glow := mat(faction, 3.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	sphere(p, 1.6, Vector3(0, 0.5, 0), hide)
	for b in 4:
		var pos := Vector3(0, 0.8, 0)
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.6, 1.2), rng.randf_range(-1, 1)).normalized()
		var r := 0.7
		for k in 7:
			pos += dir * r * 1.3
			dir = (dir + Vector3(rng.randf_range(-0.4, 0.4), -0.08, rng.randf_range(-0.4, 0.4))).normalized()
			sphere(p, r, pos, hide if k < 6 else glow, -1.0, 10)
			r *= 0.85
