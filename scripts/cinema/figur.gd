class_name FilmFigur
extends Node3D
## Eine Figur der Filmsequenzen: laedt das Modell aus assets/cinema/figuren,
## kleidet es ein und spielt Haltung, Blick, Mimik und Lippenbewegung.
## Die Figur schaut in Ruhelage nach +Z.

const PFAD := "res://assets/cinema/figuren/"
const SHADER := preload("res://assets/cinema/figur.gdshader")

const BERNSTEIN := Color(1.0, 0.62, 0.15)
const CYAN := Color(0.3, 0.9, 1.0)
const GRUEN := Color(0.35, 1.0, 0.3)

const AUSSEHEN := {
	"mira": {"haut": "skin_middleage_caucasian_female.jpg", "hautton": Color(1.0, 0.95, 0.93),
		"augen": "eyes_grey.png", "brauen": "eyebrows_eyebrow001.png", "wimpern": "eyelashes_eyelashes01.png",
		"haar": "hair_rehmanpolanski_hair_bun_brown_dye.png", "haarfarbe": Color(0.33, 0.27, 0.21), "brauenfarbe": Color(0.13, 0.09, 0.06),
		"stoff": "outfit_toigo_female_double-breasted_suit", "stofffarbe": Color(0.20, 0.20, 0.22), "hemd": 0.93, "licht": BERNSTEIN},
	"brandt": {"haut": "skin_old_caucasian_male_bare.jpg", "hautton": Color(0.95, 0.87, 0.84),
		"augen": "eyes_ice.png", "brauen": "eyebrows_eyebrow008.png", "wimpern": "eyelashes_eyelashes04.png",
		"haar": "hair_short04_dye.png", "haarfarbe": Color(0.62, 0.62, 0.64), "brauenfarbe": Color(0.33, 0.32, 0.32),
		"stoff": "outfit_toigo_male_double-breasted_suit", "stofffarbe": Color(0.15, 0.147, 0.15), "hemd": 0.93, "licht": BERNSTEIN,
		"bart": 0.75, "bartfarbe": Color(0.42, 0.41, 0.41), "bart_laenge": 0.007},
	"arak": {"haut": "skin_middleage_caucasian_female_bare.jpg", "hautton": Color(0.93, 0.82, 0.74),
		"augen": "eyes_darkbrown.png", "brauen": "eyebrows_eyebrow002.png", "wimpern": "eyelashes_eyelashes01.png",
		"haar": "hair_toigo_blunt_bob_dye.png", "haarfarbe": Color(0.11, 0.10, 0.12), "brauenfarbe": Color(0.03, 0.025, 0.025),
		"anzug": Color(0.72, 0.75, 0.78), "besatz": Color(0.30, 0.34, 0.38), "licht": CYAN},
	"kael": {"haut": "skin_middleage_caucasian_male_bare.jpg", "hautton": Color(0.92, 0.84, 0.78),
		"augen": "eyes_green.png", "brauen": "eyebrows_eyebrow009.png", "wimpern": "eyelashes_eyelashes04.png",
		"haar": "hair_short02_dye.png", "haarfarbe": Color(0.13, 0.10, 0.08), "brauenfarbe": Color(0.04, 0.03, 0.02),
		"stoff": "outfit_male_casualsuit05", "stofffarbe": Color(0.22, 0.21, 0.16), "hemd": 0.0, "licht": GRUEN, "raster": 0.5,
		"bart": 0.6, "bartfarbe": Color(0.07, 0.05, 0.04)},
	"juno": {"haut": "skin_young_caucasian_female_bare.jpg", "hautton": Color(0.80, 0.63, 0.52),
		"augen": "eyes_brownlight.png", "brauen": "eyebrows_eyebrow010.png", "wimpern": "eyelashes_eyelashes01.png",
		"haar": "hair_ponytail01_dye.png", "haarfarbe": Color(0.24, 0.13, 0.08), "brauenfarbe": Color(0.06, 0.03, 0.02),
		"anzug": Color(0.16, 0.17, 0.12), "besatz": Color(0.26, 0.17, 0.10), "licht": GRUEN},
	"axiom": {"licht": Color(0.55, 0.95, 1.0)},
}

## Grundhaltungen: Knochen -> Drehung in Grad. Links wird gespiegelt.
const HALTUNG := {
	"ruhig": {"shoulder01": Vector3(0, 0, -12), "upperarm01": Vector3(4, 0, -27), "upperleg01": Vector3(0, 0, -5), "lowerarm01": Vector3(-14, 0, -2), "clavicle": Vector3(0, 0, -4)},
	"stramm": {"shoulder01": Vector3(0, 0, -12), "upperleg01": Vector3(0, 0, -6), "upperarm01": Vector3(6, 0, -30), "lowerarm01": Vector3(-6, 0, -4), "clavicle": Vector3(0, 0, 1), "wrist": Vector3(0, 0, 0)},
	"ruecken": {"shoulder01": Vector3(0, 0, -12), "upperleg01": Vector3(0, 0, -4), "upperarm01": Vector3(28, 0, -22), "lowerarm01": Vector3(20, 0, -48), "clavicle": Vector3(0, 0, 0)},
	"sitzen": {"shoulder01": Vector3(0, 0, -12), "upperarm01": Vector3(-22, 0, -27), "lowerarm01": Vector3(-50, 0, -28), "upperleg01": Vector3(-84, 0, 0), "lowerleg01": Vector3(82, 0, 0), "clavicle": Vector3(0, 0, -5)},
}

const GEFUEHLE := {
	"ruhig": {},
	"froh": {"laecheln": 0.55, "augen_schmal": 0.25, "brauen_hoch": 0.12},
	"traurig": {"brauen_innen": 0.8, "traurig": 0.35, "augen_schmal": 0.15},
	"wut": {"brauen_runter": 0.9, "nase": 0.4, "augen_schmal": 0.35, "traurig": 0.25},
	"streng": {"brauen_runter": 0.5, "lippen_zu": 0.25, "augen_schmal": 0.2},
	"angst": {"brauen_innen": 0.7, "brauen_hoch": 0.4, "augen_weit": 0.7, "lippen_auf": 0.2},
}

## Mundformen je Buchstabe: Oeffnung, Breite, Rundung, Schliessen
const LAUTE := {
	"a": [0.85, 0.15, 0.0, 0.0], "ä": [0.65, 0.45, 0.0, 0.0], "e": [0.42, 0.5, 0.0, 0.0], "i": [0.25, 0.7, 0.0, 0.0], "y": [0.25, 0.2, 0.5, 0.0],
	"o": [0.55, 0.0, 0.7, 0.0], "ö": [0.4, 0.0, 0.75, 0.0], "u": [0.28, 0.0, 0.95, 0.0], "ü": [0.22, 0.0, 0.9, 0.0],
	"m": [0.0, 0.0, 0.0, 0.9], "b": [0.0, 0.0, 0.0, 0.9], "p": [0.0, 0.0, 0.0, 0.9], "f": [0.12, 0.2, 0.0, 0.4], "v": [0.12, 0.2, 0.0, 0.4], "w": [0.14, 0.1, 0.2, 0.3],
}

var wer := ""
var skelett: Skeleton3D
var kopfhoehe := 1.6
var gefuehl := "ruhig"
var blickziel := Vector3.INF     # Weltpunkt; INF = geradeaus
var pose := "ruhig"

var _netze: Array[MeshInstance3D] = []
var _materialien: Array[ShaderMaterial] = []
var _mimik := {}
var _zeit := 0.0
var _phase := 0.0
var _naechstes_blinzeln := 2.0
var _blinzeln := 0.0
var _laute: Array = []
var _sprech_zeit := -1.0
var _sprech_dauer := 0.0
var _pegel: PackedFloat32Array = []
var _kopf := Vector2.ZERO        # Drehung und Neigung, geglaettet
var _augen := Vector2.ZERO
var _zucken := Vector2.ZERO
var _zucken_in := 0.0

static func textur(datei: String) -> Texture2D:
	return load(PFAD + datei) if ResourceLoader.exists(PFAD + datei) else null

func aufbauen(name_: String, zeichen: Texture2D, angaben := {}) -> void:
	wer = name_
	pose = angaben.get("pose", "ruhig")
	_phase = float(wer.hash() % 100) * 0.13
	_naechstes_blinzeln = 1.0 + fmod(_phase, 2.5)
	var modell: Node = (load(PFAD + wer + ".glb") as PackedScene).instantiate()
	add_child(modell)
	skelett = modell.find_children("*", "Skeleton3D", true, false)[0]
	kopfhoehe = skelett.get_bone_global_rest(skelett.find_bone("head")).origin.y + 0.075
	for m: MeshInstance3D in modell.find_children("*", "MeshInstance3D", true, false):
		_netze.append(m)
		_einkleiden(m, zeichen, angaben)
	if wer != "axiom":
		FilmZubehoer.anbringen(self, angaben)
	_zubehoer_material(zeichen, angaben)
	_haltung_setzen()

func _einkleiden(m: MeshInstance3D, zeichen: Texture2D, angaben: Dictionary) -> void:
	var a: Dictionary = AUSSEHEN[wer]
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("zeichen", zeichen)
	mat.set_shader_parameter("raster", angaben.get("raster", a.get("raster", 0.0)))
	mat.set_shader_parameter("raster_seite", 1.0 if wer == "kael" else 0.0)
	mat.set_shader_parameter("raster_farbe", GRUEN if wer == "kael" else CYAN)
	mat.set_shader_parameter("holo", 1.0 if angaben.get("holo", false) else 0.0)
	mat.set_shader_parameter("holo_farbe", a["licht"])
	var teil := String(m.name)
	if wer == "axiom":
		m.visible = teil in ["haut", "augen"]
		mat.set_shader_parameter("raster", 1.0)
		mat.set_shader_parameter("raster_farbe", a["licht"] if teil == "haut" else Color(1, 1, 1))
		mat.set_shader_parameter("farbton", Color(0.55, 0.6, 0.65))
		mat.set_shader_parameter("zelle", 0.0042)
		mat.set_shader_parameter("relief", 1.0)
		mat.set_shader_parameter("halsende", kopfhoehe - 0.17)
	match teil if wer != "axiom" else "":
		"haut":
			mat.set_shader_parameter("farbe_tex", textur(a["haut"]))
			mat.set_shader_parameter("farbton", a["hautton"])
			mat.set_shader_parameter("rauheit", 0.52)
			mat.set_shader_parameter("glanz", 0.42)
			mat.set_shader_parameter("poren", 0.16)
			mat.set_shader_parameter("streulicht", 0.35)
			mat.set_shader_parameter("saettigung", 0.88)
			mat.set_shader_parameter("bart", a.get("bart", 0.0))
			mat.set_shader_parameter("bartfarbe", a.get("bartfarbe", Color.BLACK))
			if a.get("bart_laenge", 0.0) > 0.0 and not angaben.get("holo", false):
				_bart(m, mat, a)
		"kleidung":
			if a.has("stoff"):
				mat.set_shader_parameter("farbe_tex", textur(a["stoff"] + "_dye.jpg"))
				mat.set_shader_parameter("normal_tex", textur(a["stoff"] + "_normal.jpg"))
				mat.set_shader_parameter("normal_kraft", 1.0)
				mat.set_shader_parameter("farbton", a["stofffarbe"])
				mat.set_shader_parameter("hell_min", a["hemd"])
			else:
				mat.set_shader_parameter("anzug", true)
				mat.set_shader_parameter("farbton", a["anzug"])
				mat.set_shader_parameter("besatz", a["besatz"])
				mat.set_shader_parameter("linien_farbe", a["licht"])
				mat.set_shader_parameter("poren", 0.12)
				mat.set_shader_parameter("poren_dichte", 700.0)
			mat.set_shader_parameter("rauheit", 0.78)
			mat.set_shader_parameter("glanz", 0.3)
		"augen":
			mat.set_shader_parameter("farbe_tex", textur(a["augen"]))
			mat.set_shader_parameter("farbton", Color(0.86, 0.86, 0.88))
			mat.set_shader_parameter("freistellen", true)
			mat.set_shader_parameter("rauheit", 0.16)
			mat.set_shader_parameter("glanz", 0.45)
		"schuhe":
			mat.set_shader_parameter("farbe_tex", textur("outfit_shoes05.jpg"))
			mat.set_shader_parameter("farbton", Color(0.12, 0.12, 0.13))
			mat.set_shader_parameter("rauheit", 0.4)
		"brauen", "wimpern":
			mat.set_shader_parameter("farbe_tex", textur(a[teil]))
			mat.set_shader_parameter("farbton", a["brauenfarbe"] if teil == "brauen" else Color(0.02, 0.015, 0.012))
			mat.set_shader_parameter("freistellen", true)
			mat.set_shader_parameter("nur_form", true)
			m.visible = teil == "brauen" or wer not in ["brandt", "kael"]
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"haar":
			mat.set_shader_parameter("farbe_tex", textur(a["haar"]))
			mat.set_shader_parameter("farbton", a["haarfarbe"])
			mat.set_shader_parameter("freistellen", true)
			mat.set_shader_parameter("rauheit", 0.5)
			mat.set_shader_parameter("glanz", 0.35)
		"zaehne":
			mat.set_shader_parameter("farbe_tex", textur("teeth_teeth_base.png"))
			mat.set_shader_parameter("farbton", Color(0.72, 0.69, 0.64))
			mat.set_shader_parameter("freistellen", true)
			mat.set_shader_parameter("rauheit", 0.3)
		"zunge":
			mat.set_shader_parameter("farbe_tex", textur("tongue_tongue01.jpg"))
			mat.set_shader_parameter("farbton", Color(0.6, 0.45, 0.45))
	m.material_override = mat
	m.extra_cull_margin = 1.0
	_materialien.append(mat)

## Kurzer Vollbart: mehrere duenne Schichten ueber der Haut, jede mit weniger Haaren
func _bart(m: MeshInstance3D, haut: ShaderMaterial, a: Dictionary) -> void:
	for i in range(1, 9):
		var s := MeshInstance3D.new()
		s.mesh = m.mesh
		s.skin = m.skin
		m.get_parent().add_child(s)
		s.skeleton = m.skeleton
		var mat: ShaderMaterial = haut.duplicate()
		mat.set_shader_parameter("schicht", i / 8.0)
		mat.set_shader_parameter("schicht_hoehe", a["bart_laenge"] * i / 8.0)
		mat.set_shader_parameter("freistellen", true)
		s.material_override = mat
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.extra_cull_margin = 1.0
		_netze.append(s)
		_materialien.append(mat)

## Zubehoer aus Grundformen soll als Hologramm ebenfalls durchscheinen
func _zubehoer_material(zeichen: Texture2D, angaben: Dictionary) -> void:
	if not angaben.get("holo", false):
		return
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if m in _netze:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("zeichen", zeichen)
		mat.set_shader_parameter("farbton", Color(0.35, 0.35, 0.35))
		mat.set_shader_parameter("holo", 1.0)
		mat.set_shader_parameter("holo_farbe", AUSSEHEN[wer]["licht"])
		m.material_override = mat
		_materialien.append(mat)

func parameter(name_: String, wert: Variant) -> void:
	for m in _materialien:
		m.set_shader_parameter(name_, wert)

# ---------------------------------------------------------------- Haltung

func _drehen(knochen: String, grad: Vector3) -> void:
	var i := skelett.find_bone(knochen)
	if i >= 0:
		skelett.set_bone_pose_rotation(i, Quaternion.from_euler(Vector3(deg_to_rad(grad.x), deg_to_rad(grad.y), deg_to_rad(grad.z))))

func _haltung_setzen() -> void:
	var h: Dictionary = HALTUNG.get(pose, HALTUNG["ruhig"])
	for k: String in h:
		var g: Vector3 = h[k]
		_drehen(k + "_L", g)
		_drehen(k + "_R", Vector3(g.x, -g.y, -g.z))
	# Finger leicht gekruemmt
	for f in range(2, 6):
		for g in range(1, 4):
			var b := 12.0 + f * 2.0
			_drehen("finger%d-%d_L" % [f, g], Vector3(0, 0, -b))
			_drehen("finger%d-%d_R" % [f, g], Vector3(0, 0, b))
	if pose == "sitzen":
		var r := skelett.find_bone("root")
		skelett.set_bone_pose_position(r, skelett.get_bone_rest(r).origin + Vector3(0, -0.42, 0))
		kopfhoehe -= 0.42

## Vorderster Punkt von Kleidung oder Haut an einer Stelle (Figurraum, Ruhelage)
func vorn(x: float, y: float, r := 0.022) -> float:
	var z := -9.0
	for p in _punkte():
		if absf(p.x - x) < r and absf(p.y - y) < r:
			z = maxf(z, p.z)
	return z if z > -9.0 else 0.1

## Hoechster Punkt der Kleidung (Schulter) an einer Stelle
func oben(x: float, z: float, r := 0.022) -> float:
	var y := -9.0
	for p in _punkte():
		if absf(p.x - x) < r and absf(p.z - z) < r and p.y < kopfhoehe - 0.12:
			y = maxf(y, p.y)
	return y if y > -9.0 else kopfhoehe - 0.25

var _punkte_cache: PackedVector3Array = []
func _punkte() -> PackedVector3Array:
	if _punkte_cache.is_empty():
		for m in _netze:
			if String(m.name) in ["kleidung", "haut"]:
				_punkte_cache.append_array(m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	return _punkte_cache

func kopf_welt() -> Vector3:
	return global_transform * Vector3(0, kopfhoehe, 0.04)

# ---------------------------------------------------------------- Sprechen

## Bewegt die Lippen passend zum Text; ein Lautstaerke-Verlauf (50 Werte je Sekunde)
## aus der Tonspur steuert, wie weit der Mund aufgeht.
func sprechen(text: String, dauer: float, pegel: PackedFloat32Array = []) -> void:
	_laute.clear()
	for z in text.to_lower():
		if LAUTE.has(z):
			_laute.append(LAUTE[z])
		elif z in " ,.!?:":
			_laute.append([0.02, 0.0, 0.0, 0.0])
		else:
			_laute.append([0.16, 0.2, 0.0, 0.0])
	_pegel = pegel
	_sprech_dauer = dauer
	_sprech_zeit = 0.0

func spricht() -> bool:
	return _sprech_zeit >= 0.0

func _mund(delta: float) -> Array:
	if _sprech_zeit < 0.0:
		return [0.0, 0.0, 0.0, 0.0]
	_sprech_zeit += delta
	if _sprech_zeit >= _sprech_dauer or _laute.is_empty():
		_sprech_zeit = -1.0
		return [0.0, 0.0, 0.0, 0.0]
	var l: Array = _laute[mini(int(_sprech_zeit / _sprech_dauer * _laute.size()), _laute.size() - 1)]
	var k := 0.8
	if not _pegel.is_empty():
		k = clampf(_pegel[mini(int(_sprech_zeit * 50.0), _pegel.size() - 1)] * 1.5, 0.0, 1.0)
	return [l[0] * k, l[1] * k, l[2] * k, l[3] * minf(k + 0.3, 1.0)]

# ---------------------------------------------------------------- Ablauf

func _process(delta: float) -> void:
	if skelett == null:
		return
	_zeit += delta
	var t := _zeit + _phase
	_koerper(t)
	_blick(delta, t)
	_gesicht(delta)

func _koerper(t: float) -> void:
	var atem := sin(t * 1.5)
	var rede := 1.0 if spricht() else 0.0
	_drehen("spine03", Vector3(atem * 0.5 + (9.0 if pose == "sitzen" else 0.0), sin(t * 0.31) * 1.2, sin(t * 0.43) * 0.5))
	_drehen("spine01", Vector3(-atem * 0.9 + sin(t * 2.3) * 0.5 * rede, sin(t * 0.37 + 1.0) * 1.4, 0))
	var h: Vector3 = HALTUNG.get(pose, HALTUNG["ruhig"])["clavicle"]
	_drehen("clavicle_L", h + Vector3(0, 0, atem * 0.7))
	_drehen("clavicle_R", Vector3(h.x, -h.y, -h.z - atem * 0.7))
	if pose == "ruhig":
		var g := sin(t * 1.9) * 7.0 * rede
		_drehen("lowerarm01_R", Vector3(-14 - 28.0 * rede + g, 0, 2.0 + g * 0.5))
	if pose != "sitzen":
		rotation.z = sin(t * 0.5) * 0.004

func _blick(delta: float, t: float) -> void:
	var ziel := Vector2.ZERO
	if blickziel != Vector3.INF:
		var v := (global_transform.affine_inverse() * blickziel) - Vector3(0, kopfhoehe, 0.04)
		ziel = Vector2(rad_to_deg(atan2(v.x, v.z)), -rad_to_deg(atan2(v.y, Vector2(v.x, v.z).length())))
	_zucken_in -= delta
	if _zucken_in <= 0.0:
		_zucken_in = randf_range(0.5, 1.9)
		_zucken = Vector2(randf_range(-2.0, 2.0), randf_range(-1.2, 1.2))
	var kopf_ziel := Vector2(clampf(ziel.x * 0.8, -62, 62), clampf(ziel.y * 0.7, -22, 26))
	_kopf = _kopf.lerp(kopf_ziel, 1.0 - exp(-delta * 3.2))
	var rest := ziel - _kopf + _zucken
	_augen = _augen.lerp(Vector2(clampf(rest.x, -26, 26), clampf(rest.y, -14, 16)), 1.0 - exp(-delta * 22.0))
	var nicken := sin(t * 3.1) * 1.6 + sin(t * 1.7) * 1.2 if spricht() else sin(t * 0.7) * 0.5
	var neigung := sin(t * 0.53) * 1.3 + (sin(t * 1.3) * 1.5 if spricht() else 0.0)
	_drehen("neck01", Vector3(_kopf.y * 0.2, _kopf.x * 0.25, 0))
	_drehen("neck03", Vector3(_kopf.y * 0.2, _kopf.x * 0.25, 0))
	_drehen("head", Vector3(_kopf.y * 0.6 + nicken, _kopf.x * 0.5, neigung))
	for s in ["eye_L", "eye_R"]:
		_drehen(s, Vector3(_augen.y, _augen.x, 0))

## Nach einem Schnitt schaut die Figur schon in die richtige Richtung
func sofort_blicken() -> void:
	for i in 40:
		_blick(0.1, _zeit + _phase)

func _gesicht(delta: float) -> void:
	_naechstes_blinzeln -= delta
	if _naechstes_blinzeln <= 0.0:
		_naechstes_blinzeln = randf_range(1.8, 5.0)
		_blinzeln = 1.0
	_blinzeln = maxf(_blinzeln - delta * 6.5, 0.0)
	var ziel: Dictionary = (GEFUEHLE.get(gefuehl, {}) as Dictionary).duplicate()
	var m := _mund(delta)
	ziel["mund_auf"] = m[0] * 0.62
	ziel["mund_breit"] = m[1] * 0.35
	ziel["mund_rund"] = m[2] * 0.75
	ziel["lippen_zu"] = maxf(ziel.get("lippen_zu", 0.0) * (0.3 if spricht() else 1.0), m[3] * 0.6)
	for k: String in ["blinzeln", "augen_weit", "augen_schmal", "brauen_runter", "brauen_hoch", "brauen_innen", "mund_auf",
			"mund_rund", "mund_breit", "lippen_auf", "lippen_zu", "laecheln", "traurig", "nase"]:
		var tempo := 24.0 if k.begins_with("mund") or k == "lippen_zu" else 5.0
		_mimik[k] = lerpf(_mimik.get(k, 0.0), ziel.get(k, 0.0), 1.0 - exp(-delta * tempo))
	_mimik["blinzeln"] = sin(_blinzeln * PI)
	for n in _netze:
		for k: String in _mimik:
			var i := n.find_blend_shape_by_name(k)
			if i >= 0:
				n.set_blend_shape_value(i, _mimik[k])
