class_name World
extends Node3D
## Spielwelt: Gelaende, Wasser, Glyphit-Vorkommen, Begehbarkeit und Wegsuche.

const CELL := 3.0
const N := 140                       # Zellen pro Kante
const HALF := N * CELL * 0.5         # Karte reicht von -HALF bis +HALF
const HRES := 1.5                    # Abstand der Hoehenpunkte
const HN := 281                      # Hoehenpunkte pro Kante
const WATER := -2.0
const EDGE := 12.0                   # nicht begehbarer Rand

const MAPS := {
	"lauterfurt": {"name": "Lauterfurt", "seed": 2071, "kind": "river",
		"desc": "Ein Fluss teilt die Karte. Drei Übergänge entscheiden den Krieg."},
	"krater": {"name": "Kraterkessel", "seed": 77, "kind": "crater",
		"desc": "Felsige Pässe rund um einen Krater voll weißem Glyphit."},
	"scherbensee": {"name": "Scherbensee", "seed": 512, "kind": "lake",
		"desc": "Ein großer See in der Mitte. Wer schweben, fliegen oder Brücken schreiben kann, ist im Vorteil."},
}

const START := [Vector2(-148, 146), Vector2(148, -146), Vector2(148, 146), Vector2(-148, -146)]

enum Crystal { VIOLETT, WEISS, SCHROTT }
const CRYSTAL_VALUE := [1.0, 2.0, 1.0]

var map_key := "lauterfurt"
var heights := PackedFloat32Array()
var deck := PackedFloat32Array()        # Brueckenhoehe je Zelle, -100 = keine
var base_ground := PackedByteArray()    # 1 = Gelaende fuer Bodentruppen gesperrt
var base_hover := PackedByteArray()
var blocked := PackedByteArray()        # durch Gebaeude belegt
var nav_ground := AStarGrid2D.new()
var nav_hover := AStarGrid2D.new()

# Glyphit als parallele Listen, das ist deutlich schneller als viele Objekte
var c_pos: PackedVector3Array = []
var c_amt: PackedFloat32Array = []
var c_max: PackedFloat32Array = []
var c_kind: PackedByteArray = []
var c_claim := {}                       # Kristall -> Sammler
var fields: Array[Vector2] = []
var neutral_spots: Array = []           # [Gebaeude-Schluessel, Vector2]

var _mm: MultiMeshInstance3D
var _mm_dirty := false
var _regrow := 0.0
var _floaters: Array[Node3D] = []
var _time := 0.0
var _roads: Array = []
var _tint := FastNoiseLite.new()

func setup(key: String) -> void:
	map_key = key
	_tint.frequency = 0.045
	_tint.fractal_octaves = 3
	_plan()
	_make_heights()
	_make_nav()
	_make_terrain_mesh()
	_make_water()
	_make_crystals()
	_make_decor()

# ------------------------------------------------------------ Planung

func _plan() -> void:
	var kind: String = MAPS[map_key].kind
	var s := START
	match kind:
		"river":
			_roads = [[s[0], Vector2(-112, 40)], [Vector2(-112, 40), Vector2(-112, -50)], [Vector2(-112, -50), s[3]],
				[s[2], Vector2(112, 50)], [Vector2(112, 50), Vector2(112, -40)], [Vector2(112, -40), s[1]],
				[s[0], Vector2(0, 62)], [s[2], Vector2(0, 62)], [Vector2(0, 62), Vector2(0, -62)],
				[Vector2(0, -62), s[1]], [Vector2(0, -62), s[3]]]
			fields = [Vector2(-60, 24), Vector2(60, -24), Vector2(0, 100), Vector2(0, -100)]
			neutral_spots = [["x_well", Vector2(-54, 92)], ["x_well", Vector2(54, -92)], ["x_well", Vector2(-172, 0)],
				["x_well", Vector2(172, 0)], ["x_shop", Vector2(26, 52)], ["x_shop", Vector2(-26, -52)],
				["x_ruin", Vector2(-16, 46)], ["x_ruin", Vector2(16, -46)], ["x_ruin", Vector2(-126, 44)], ["x_ruin", Vector2(126, -44)],
				["x_rubble", Vector2(-70, 60)], ["x_rubble", Vector2(70, -60)]]
		"crater":
			_roads = [[s[0], Vector2(0, 0)], [s[1], Vector2(0, 0)], [s[2], Vector2(0, 0)], [s[3], Vector2(0, 0)],
				[s[0], s[2]], [s[1], s[3]], [s[0], s[3]], [s[1], s[2]]]
			fields = [Vector2(0, 0), Vector2(0, 118), Vector2(0, -118), Vector2(118, 0), Vector2(-118, 0)]
			neutral_spots = [["x_well", Vector2(0, 158)], ["x_well", Vector2(0, -158)], ["x_well", Vector2(158, 0)], ["x_well", Vector2(-158, 0)],
				["x_shop", Vector2(34, 0)], ["x_shop", Vector2(-34, 0)],
				["x_ruin", Vector2(28, 28)], ["x_ruin", Vector2(-28, -28)], ["x_ruin", Vector2(28, -28)], ["x_ruin", Vector2(-28, 28)]]
		"lake":
			_roads = [[s[0], s[2]], [s[1], s[3]], [s[0], s[3]], [s[1], s[2]], [Vector2(0, 148), Vector2(0, 84)], [Vector2(0, -148), Vector2(0, -84)]]
			fields = [Vector2(0, 0), Vector2(0, 112), Vector2(0, -112), Vector2(-118, 0), Vector2(118, 0)]
			neutral_spots = [["x_well", Vector2(12, 18)], ["x_well", Vector2(-12, -18)], ["x_well", Vector2(166, 24)], ["x_well", Vector2(-166, -24)],
				["x_shop", Vector2(40, 126)], ["x_shop", Vector2(-40, -126)],
				["x_ruin", Vector2(-40, 128)], ["x_ruin", Vector2(40, -128)], ["x_ruin", Vector2(140, -30)], ["x_ruin", Vector2(-140, 30)]]
	# Jede Startposition bekommt zwei eigene Felder in Richtung Kartenmitte
	for p: Vector2 in START:
		var to_mid: Vector2 = -p.normalized()
		fields.append(p + to_mid.rotated(0.62) * 46.0)
		fields.append(p + to_mid.rotated(-0.75) * 52.0)

func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))

func _water_depth(p: Vector2) -> float:
	# 0 = trocken, 1 = tiefste Stelle
	match MAPS[map_key].kind:
		"river":
			var rz := 20.0 * sin(p.x * 0.021) + 6.0 * sin(p.x * 0.06)
			return smoothstep(17.0, 6.0, absf(p.y - rz))
		"lake":
			var ang := p.angle()
			var shore := 74.0 + 9.0 * sin(ang * 3.0) + 5.0 * sin(ang * 7.0)
			var d := p.length()
			return smoothstep(shore, shore - 12.0, d) * smoothstep(24.0, 34.0, d)
	return 0.0

func _make_heights() -> void:
	var hills := FastNoiseLite.new()
	hills.seed = MAPS[map_key].seed
	hills.frequency = 0.009
	hills.fractal_octaves = 3
	var ridge := FastNoiseLite.new()
	ridge.seed = MAPS[map_key].seed + 5
	ridge.frequency = 0.013
	ridge.fractal_octaves = 2
	var detail := FastNoiseLite.new()
	detail.seed = 7
	detail.frequency = 0.09
	var crater: bool = MAPS[map_key].kind == "crater"
	heights.resize(HN * HN)
	for iz in HN:
		var z := -HALF + iz * HRES
		for ix in HN:
			var x := -HALF + ix * HRES
			var p := Vector2(x, z)
			var h := 3.0 + hills.get_noise_2d(x, z) * 9.0
			# Felsruecken: steile, nicht befahrbare Waende
			var open := 1.0
			for r in _roads:
				var d: float = _seg_dist(p, r[0], r[1])
				if d < 26.0:
					open = minf(open, smoothstep(11.0, 26.0, d))
			for s in START:
				open = minf(open, smoothstep(52.0, 70.0, p.distance_to(s)))
			for f in fields:
				open = minf(open, smoothstep(16.0, 24.0, p.distance_to(f)))
			for q in neutral_spots:
				open = minf(open, smoothstep(9.0, 16.0, p.distance_to(q[1])))
			var rv := 1.0 - absf(ridge.get_noise_2d(x, z)) * 4.0
			if crater:
				rv = maxf(rv, 1.15 - absf(p.length() - 62.0) / 11.0)
			var wall := smoothstep(0.62, 0.86, rv) * open
			h += wall * 9.0
			# Bauplaetze, Strassen und Felder sanft einebnen
			h = lerpf(3.0, h, 0.25 + 0.75 * open)
			for s in START:
				h = lerpf(3.0, h, smoothstep(34.0, 60.0, p.distance_to(s)))
			var wd := _water_depth(p)
			if wd > 0.0:
				var road := 99.0
				if crater == false:
					for r in _roads:
						road = minf(road, _seg_dist(p, r[0], r[1]))
				var keep := smoothstep(5.5, 9.5, road)         # Daemme ueber das Wasser
				h = lerpf(h, -7.0, wd * keep)
			h += detail.get_noise_2d(x, z) * 0.35
			var edge := maxf(absf(x), absf(z)) - (HALF - EDGE)
			if edge > 0.0:
				h += edge * edge * 0.13
			heights[iz * HN + ix] = h

func terrain_height(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / HRES, 0.0, HN - 1.001)
	var fz := clampf((z + HALF) / HRES, 0.0, HN - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var i := iz * HN + ix
	var tx := fx - ix
	var tz := fz - iz
	return lerpf(lerpf(heights[i], heights[i + 1], tx), lerpf(heights[i + HN], heights[i + HN + 1], tx), tz)

## Hoehe, auf der eine Bodeneinheit steht (Bruecken eingerechnet).
func height_at(x: float, z: float) -> float:
	var c := cell_of(x, z)
	return maxf(terrain_height(x, z), deck[c.y * N + c.x])

func hover_height(x: float, z: float) -> float:
	return maxf(height_at(x, z), WATER)

# ------------------------------------------------------------ Zellen und Wege

func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(int((x + HALF) / CELL), 0, N - 1), clampi(int((z + HALF) / CELL), 0, N - 1))

func cell_center(c: Vector2i) -> Vector3:
	var x := -HALF + (c.x + 0.5) * CELL
	var z := -HALF + (c.y + 0.5) * CELL
	return Vector3(x, height_at(x, z), z)

func _make_nav() -> void:
	base_ground.resize(N * N)
	base_hover.resize(N * N)
	blocked.resize(N * N)
	blocked.fill(0)
	deck.resize(N * N)
	deck.fill(-100.0)
	for nav: AStarGrid2D in [nav_ground, nav_hover]:
		nav.region = Rect2i(0, 0, N, N)
		nav.cell_size = Vector2(CELL, CELL)
		nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		nav.update()
	for cz in N:
		for cx in N:
			var lo := INF
			var hi := -INF
			for dz in 3:
				for dx in 3:
					var h := heights[(cz * 2 + dz) * HN + cx * 2 + dx]
					lo = minf(lo, h)
					hi = maxf(hi, h)
			var i := cz * N + cx
			var rim := cx < 4 or cz < 4 or cx >= N - 4 or cz >= N - 4
			var steep := hi - maxf(lo, WATER) > 2.9
			base_ground[i] = 1 if rim or steep or lo < WATER - 0.2 else 0
			base_hover[i] = 1 if rim or steep else 0
			_refresh_cell(Vector2i(cx, cz))
	# Zellen neben Hindernissen etwas teurer machen, damit Panzer Abstand halten
	for cz in range(1, N - 1):
		for cx in range(1, N - 1):
			if base_ground[cz * N + cx] == 0:
				var near := 0
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					near += base_ground[(cz + o.y) * N + cx + o.x]
				if near > 0:
					nav_ground.set_point_weight_scale(Vector2i(cx, cz), 1.7)

func _refresh_cell(c: Vector2i) -> void:
	var i := c.y * N + c.x
	var bridge := deck[i] > -50.0
	nav_ground.set_point_solid(c, blocked[i] > 0 or (base_ground[i] > 0 and not bridge))
	nav_hover.set_point_solid(c, blocked[i] > 0 or base_hover[i] > 0)

func set_blocked(origin: Vector2i, size: Vector2i, on: bool) -> void:
	for z in size.y:
		for x in size.x:
			var c := origin + Vector2i(x, z)
			if _inside(c):
				blocked[c.y * N + c.x] = 1 if on else 0
				_refresh_cell(c)

func _inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < N and c.y < N

func nav_for(move: String) -> AStarGrid2D:
	return nav_hover if move == "hover" else nav_ground

func is_free(p: Vector3, move: String) -> bool:
	return not nav_for(move).is_point_solid(cell_of(p.x, p.z))

## Naechste freie Zelle rund um c. Gibt c zurueck, wenn nichts gefunden wird.
func nearest_free(c: Vector2i, move: String, max_r := 14) -> Vector2i:
	var nav := nav_for(move)
	if _inside(c) and not nav.is_point_solid(c):
		return c
	for r in range(1, max_r + 1):
		var best := Vector2i(-1, -1)
		var bd := INF
		for i in range(-r, r + 1):
			for q in [Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)]:
				var t: Vector2i = c + q
				if _inside(t) and not nav.is_point_solid(t):
					var d := Vector2(q).length_squared()
					if d < bd:
						bd = d
						best = t
		if best.x >= 0:
			return best
	return c

func find_path(from: Vector3, to: Vector3, move: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	if move == "air" or move == "dig":
		out.append(Vector3(to.x, 0, to.z))
		return out
	var nav := nav_for(move)
	var a := nearest_free(cell_of(from.x, from.z), move)
	var goal_cell := cell_of(to.x, to.z)
	var b := nearest_free(goal_cell, move)
	var ids := nav.get_id_path(a, b, true)
	if ids.is_empty():
		return out
	# Weg glaetten: so weit wie moeglich geradeaus
	var i := 0
	while i < ids.size() - 1:
		var j := mini(i + 14, ids.size() - 1)
		while j > i + 1 and not _line_free(nav, ids[i], ids[j]):
			j -= 1
		i = j
		out.append(cell_center(ids[i]))
	if out.is_empty():
		out.append(cell_center(ids[0]))
	if b == goal_cell and ids[ids.size() - 1] == b:
		out[out.size() - 1] = Vector3(to.x, 0, to.z)
	return out

func _line_free(nav: AStarGrid2D, a: Vector2i, b: Vector2i) -> bool:
	var d := Vector2(b - a)
	var steps := int(maxf(absf(d.x), absf(d.y)) * 2.0)
	var side := Vector2(-d.y, d.x).normalized() * 0.42       # Platz fuer die Fahrzeugbreite
	for s in range(1, steps + 1):
		var p := Vector2(a) + Vector2(0.5, 0.5) + d * (float(s) / steps)
		if nav.is_point_solid(Vector2i(p + side)) or nav.is_point_solid(Vector2i(p - side)):
			return false
	return true

func reachable(from: Vector3, to: Vector3, move: String) -> bool:
	if move == "air": return true
	var nav := nav_for(move)
	return not nav.get_id_path(nearest_free(cell_of(from.x, from.z), move), nearest_free(cell_of(to.x, to.z), move)).is_empty()

## Schreibt eine begehbare Zeichen-Bruecke aufs Wasser. true, wenn etwas Neues entstand.
func write_bridge(p: Vector3, color: Color) -> bool:
	var c := cell_of(p.x, p.z)
	var made := false
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var q := c + Vector2i(dx, dz)
			if not _inside(q): continue
			var i := q.y * N + q.x
			var center := cell_center(q)
			if deck[i] > -50.0 or base_ground[i] == 0 or terrain_height(center.x, center.z) > 1.5:
				continue
			deck[i] = WATER + 0.9
			_refresh_cell(q)
			made = true
			var plate := Models.box(self, Vector3(CELL * 0.96, 0.5, CELL * 0.96), Vector3(center.x, WATER + 0.65, center.z),
				Models.mat(color * 0.55, 0.9))
			plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made

# ------------------------------------------------------------ Glyphit

func _make_crystals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for fi in fields.size():
		var f := fields[fi]
		var rich: bool = fi == 0 and MAPS[map_key].kind != "river"
		var count := 22 if rich else 20
		for i in count:
			var p := f + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 13.0
			if base_ground[cell_of(p.x, p.y).y * N + cell_of(p.x, p.y).x] > 0:
				continue
			var white: bool = rich or i % 9 == 0
			add_crystal(Vector3(p.x, height_at(p.x, p.y), p.y), rng.randf_range(420, 620), Crystal.WEISS if white else Crystal.VIOLETT)
	var mesh := PrismMesh.new()
	mesh.size = Vector3(1.1, 3.4, 1.1)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.emission_enabled = true
	m.emission = Color(0.55, 0.12, 0.6)
	m.emission_energy_multiplier = 1.4
	mesh.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = 900
	_mm = MultiMeshInstance3D.new()
	_mm.multimesh = mm
	_mm.custom_aabb = AABB(Vector3(-HALF, -20, -HALF), Vector3(HALF * 2, 60, HALF * 2))
	add_child(_mm)
	_mm_dirty = true

func add_crystal(p: Vector3, amount: float, kind: int) -> void:
	# Leere Schrottplaetze wiederverwenden, damit die Liste nicht endlos waechst
	if kind == Crystal.SCHROTT:
		for i in c_kind.size():
			if c_kind[i] == Crystal.SCHROTT and c_amt[i] <= 0.0:
				c_pos[i] = p
				c_amt[i] = amount
				c_max[i] = amount
				_mm_dirty = true
				return
	if c_pos.size() >= 440:
		return
	c_pos.append(p)
	c_amt.append(amount)
	c_max.append(amount)
	c_kind.append(kind)
	_mm_dirty = true

func nearest_crystal(p: Vector3, scrap: bool, who: Object, max_d := 400.0) -> int:
	var best := -1
	var bd := max_d * max_d
	for i in c_pos.size():
		if c_amt[i] < 15.0: continue
		if c_kind[i] == Crystal.SCHROTT and not scrap: continue
		var d := p.distance_squared_to(c_pos[i])
		if d >= bd: continue
		var cl = c_claim.get(i)
		if cl != null and is_instance_valid(cl) and cl != who: continue
		bd = d
		best = i
	return best

func gather(i: int, want: float) -> float:
	var got := minf(want, c_amt[i])
	c_amt[i] -= got
	_mm_dirty = true
	return got * CRYSTAL_VALUE[c_kind[i]]

func tick(delta: float) -> void:
	_regrow += delta
	if _regrow > 2.0:
		for i in c_amt.size():
			if c_kind[i] != Crystal.SCHROTT and c_amt[i] < c_max[i]:
				c_amt[i] = minf(c_amt[i] + 0.7 * _regrow, c_max[i])
		_regrow = 0.0
		_mm_dirty = true

func _process(delta: float) -> void:
	_time += delta
	for b in _floaters:
		b.position.y = b.get_meta("base_y") + sin(_time * 0.8 + b.get_meta("phase")) * 0.6
		b.rotate_y(delta * 0.3)
	if _mm_dirty and _mm:
		_mm_dirty = false
		_update_crystal_meshes()

func _update_crystal_meshes() -> void:
	var mm := _mm.multimesh
	var k := 0
	for i in c_pos.size():
		if c_amt[i] <= 4.0: continue
		var s := 0.35 + 0.75 * clampf(c_amt[i] / 500.0, 0.0, 1.2)
		var col: Color = [Color(0.9, 0.25, 1.0), Color(1.0, 0.95, 1.0), Color(0.55, 0.42, 0.3)][c_kind[i]]
		var parts := 2 if c_kind[i] != Crystal.SCHROTT else 1
		for j in parts:
			var seedv := float(i * 7 + j * 3)
			var basis := Basis.from_euler(Vector3(sin(seedv) * 0.35, seedv, cos(seedv * 1.3) * 0.35))
			var sz := s * (1.0 if j == 0 else 0.65)
			if c_kind[i] == Crystal.SCHROTT:
				basis = Basis.from_euler(Vector3(1.2, seedv, 0.4))
			var off := Vector3(sin(seedv) * 0.9 * j, sz * 1.2, cos(seedv) * 0.9 * j)
			mm.set_instance_transform(k, Transform3D(basis.scaled(Vector3(sz, sz, sz)), c_pos[i] + off))
			mm.set_instance_color(k, col)
			k += 1
	mm.visible_instance_count = k

# ------------------------------------------------------------ Darstellung

func _terrain_color(h: float, slope: float, x: float, z: float) -> Color:
	var c := Color(0.2, 0.29, 0.19)
	if h < WATER + 1.6:
		c = Color(0.5, 0.44, 0.3)
	elif h > 7.0:
		c = c.lerp(Color(0.26, 0.25, 0.3), clampf((h - 7.0) / 4.0, 0.0, 1.0))
	if slope > 0.22:
		c = c.lerp(Color(0.3, 0.28, 0.33), clampf((slope - 0.22) * 4.0, 0.0, 1.0))
	else:
		var road := 99.0
		var p := Vector2(x, z)
		for r in _roads:
			road = minf(road, _seg_dist(p, r[0], r[1]))
		c = c.lerp(Color(0.36, 0.32, 0.25), smoothstep(6.5, 4.0, road) * 0.8)
	# Flecken aus Gras, Geroell und Moos, damit der Boden im Zeichenraster nicht eintoenig wirkt
	var m := _tint.get_noise_2d(x, z) + 0.6 * _tint.get_noise_2d(z * 3.1, x * 3.1)
	return c * clampf(0.78 + m * 0.85, 0.28, 1.4)

func _make_terrain_mesh() -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	# Jeder zweite Hoehenpunkt reicht fuer das Bild
	var m := (HN - 1) / 2 + 1
	verts.resize(m * m)
	norms.resize(m * m)
	cols.resize(m * m)
	for iz in m:
		for ix in m:
			var gx := ix * 2
			var gz := iz * 2
			var x := -HALF + gx * HRES
			var z := -HALF + gz * HRES
			var h := heights[gz * HN + gx]
			var l := heights[gz * HN + maxi(gx - 2, 0)]
			var r := heights[gz * HN + mini(gx + 2, HN - 1)]
			var u := heights[maxi(gz - 2, 0) * HN + gx]
			var d := heights[mini(gz + 2, HN - 1) * HN + gx]
			var n := Vector3(l - r, 4.0 * HRES, u - d).normalized()
			var i := iz * m + ix
			verts[i] = Vector3(x, h, z)
			norms[i] = n
			cols[i] = _terrain_color(h, 1.0 - n.y, x, z)
	idx.resize((m - 1) * (m - 1) * 6)
	var k := 0
	for iz in m - 1:
		for ix in m - 1:
			var a := iz * m + ix
			for q in [a, a + 1, a + m, a + 1, a + m + 1, a + m]:
				idx[k] = q
				k += 1
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = "Gelaende"
	add_child(mi)

func _make_water() -> void:
	if MAPS[map_key].kind == "crater":
		return
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALF * 2, HALF * 2)
	mi.mesh = pm
	mi.position.y = WATER
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.3, 0.75)
	mat.emission_enabled = true
	mat.emission = Color(0.05, 0.25, 0.7)
	mat.emission_energy_multiplier = 0.45
	mat.metallic = 0.3
	mat.roughness = 0.2
	mi.material_override = mat
	mi.name = "Wasser"
	add_child(mi)

## Zersplitterte Rasterfall-Truemmer auf unzugaenglichem Fels: reine Kulisse.
func _make_decor() -> void:
	var stone := Models.mat(Color(0.5, 0.53, 0.58), 0.0, 0.8)
	var glow := Models.mat(Color(0.4, 0.8, 1.0), 1.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1984
	var made := 0
	for t in 700:
		if made >= 34: break
		var c := Vector2i(rng.randi_range(3, N - 4), rng.randi_range(3, N - 4))
		var i := c.y * N + c.x
		var p := cell_center(c)
		if base_ground[i] == 0 or p.y < WATER + 2.0:
			continue
		made += 1
		var s := Vector3(rng.randf_range(2.5, 4.5), rng.randf_range(4, 10), rng.randf_range(2.5, 4.5))
		Models.box(self, s, p + Vector3(0, s.y * 0.4, 0), stone,
			Vector3(rng.randf_range(-8, 8), rng.randf() * 360.0, rng.randf_range(-8, 8)))
		if made % 2 == 0:
			var cube := Models.box(self, Vector3.ONE * rng.randf_range(0.9, 1.9),
				p + Vector3(rng.randf_range(-3, 3), s.y + rng.randf_range(3, 6), rng.randf_range(-3, 3)), glow)
			cube.set_meta("base_y", cube.position.y)
			cube.set_meta("phase", rng.randf() * TAU)
			_floaters.append(cube)

## Runder Belag, der dem Gelaende folgt (Wucherboden, Brandflecken).
func make_patch(center: Vector3, radius: float, mat: Material, lift := 0.18) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := maxi(int(radius / 3.5), 2)
	var seg := 28
	st.set_normal(Vector3.UP)
	for r in rings + 1:
		for s in seg:
			var a := s * TAU / seg
			var rr := radius * r / rings
			if r == rings:
				rr *= 0.93 + 0.07 * sin(a * 5.0 + center.x)
			var x := center.x + cos(a) * rr
			var z := center.z + sin(a) * rr
			st.add_vertex(Vector3(x - center.x, terrain_height(x, z) + lift - center.y, z - center.z))
	for r in rings:
		for s in seg:
			var a := r * seg + s
			var b := r * seg + (s + 1) % seg
			for q in [a, b, a + seg, b, b + seg, a + seg]:
				st.add_index(q)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = center
	add_child(mi)
	return mi
