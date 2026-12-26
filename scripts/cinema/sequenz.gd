class_name FilmSequenz
extends CanvasLayer
## Spielt eine Filmsequenz aus assets/cinema/drehbuch.json ab.
##
##     var film := preload("res://scenes/cutscene.tscn").instantiate()
##     film.sequence_id = "m01_start"
##     film.finished.connect(film.queue_free)
##     add_child(film)
##
## finished kommt am Ende, beim Ueberspringen (Esc oder Leertaste) und sofort
## bei einer unbekannten Kennung. Liegt unter assets/cinema/film/<kennung>.ogv
## ein fertiger Film (zum Beispiel mit echten Schauspielern), laeuft dieser
## anstelle der gerenderten Szene.

signal finished

const ORDNER := "res://assets/cinema/"
const VORLAUF := 1.5        # Sekunden Aufbau aus Zeichen
const NACHLAUF := 2.2       # Sekunden Zerfall in Zeichen
const AXIOM_GROESSE := 15.0

@export var sequence_id := ""

static var _buch := {}
static var _stimmen := {}

var laeuft := false
var zeit := 0.0              # Sekunden seit Beginn
var gesamt := 0.0            # Laenge der Sequenz

var _seq: Dictionary
var _plan: Array = []        # Einstellungen mit fertigen Zeiten
var _nr := -1
var _zeile := -1
var _schrift: SystemFont
var _bild: SubViewport
var _welt: Node3D
var _buehne: FilmBuehne
var _kamera: Camera3D
var _optik := CameraAttributesPractical.new()
var _haupt: SpotLight3D
var _kante: SpotLight3D
var _fuell: OmniLight3D
var _atlas: GlyphAtlas
var _buehnen := {}
var _figuren := {}           # Schluessel "wer|holo|raster" -> FilmFigur
var _szene := {}             # wer -> FilmFigur in der aktuellen Einstellung
var _bild_mat: ShaderMaterial
var _untertitel: Label
var _sprecher: Label
var _titel: Label
var _axiom: Label
var _hinweis: Label
var _musik: AudioStreamPlayer
var _stimme: AudioStreamPlayer
var _effekt: AudioStreamPlayer
var _tippen: AudioStreamPlayer
var _film: VideoStreamPlayer
var _von := Transform3D()
var _nach := Transform3D()
var _wackeln := 0.12
var _beben := 0.0
var _blitz := 0.0
var _zerfall_gespielt := false

static func buch() -> Dictionary:
	if _buch.is_empty():
		_buch = JSON.parse_string(FileAccess.get_file_as_string(ORDNER + "drehbuch.json"))
		var t := FileAccess.get_file_as_string(ORDNER + "ton/stimmen.json")
		_stimmen = JSON.parse_string(t) if t != "" else {}
	return _buch

static func finde(kennung: String) -> Dictionary:
	for s: Dictionary in buch()["sequenzen"]:
		if s["id"] == kennung:
			return s
	return {}

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_seq = finde(sequence_id)
	if _seq.is_empty():
		_ende.call_deferred()
		return
	var film := ORDNER + "film/" + sequence_id + ".ogv"
	if ResourceLoader.exists(film):
		_film_starten(film)
		return
	_zeitplan()
	_aufbau()
	laeuft = true
	_naechste(0)

func _exit_tree() -> void:
	# Schauplaetze, die gerade nicht im Bild sind, haengen nicht im Baum
	for b: FilmBuehne in _buehnen.values():
		if is_instance_valid(b) and not b.is_inside_tree():
			b.free()
	_buehnen.clear()

func _ende() -> void:
	laeuft = false
	finished.emit()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode in [KEY_ESCAPE, KEY_SPACE] and (laeuft or _film != null):
		get_viewport().set_input_as_handled()
		ueberspringen()

## Erster Druck beendet die Sequenz sofort
func ueberspringen() -> void:
	if _film:
		_film.stop()
		_film = null
	_ende()

func _film_starten(pfad: String) -> void:
	var grund := ColorRect.new()
	grund.color = Color.BLACK
	grund.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(grund)
	var rahmen := AspectRatioContainer.new()
	rahmen.set_anchors_preset(Control.PRESET_FULL_RECT)
	rahmen.ratio = 16.0 / 9.0
	add_child(rahmen)
	_film = VideoStreamPlayer.new()
	_film.stream = load(pfad)
	_film.expand = true
	rahmen.add_child(_film)
	_film.finished.connect(ueberspringen)
	_film.play()

# ---------------------------------------------------------------- Zeitplan

func _zeitplan() -> void:
	var t := VORLAUF * 0.75
	var nummer := 0
	var ort: String = _seq["ort"]
	var leute: Dictionary = _seq["besetzung"]
	for e: Dictionary in _seq["einstellungen"]:
		ort = e.get("ort", ort)
		leute = e.get("besetzung", leute) if not e.has("besetzung") or not _nur_axiom(e["besetzung"]) else _mit(leute, e["besetzung"])
		var p := {"start": t, "ort": ort, "leute": leute, "daten": e, "zeilen": []}
		var z := t + 0.45
		for zeile: Dictionary in e["zeilen"]:
			nummer += 1
			var name_ := "%s_%02d" % [sequence_id, nummer]
			var s: Dictionary = _stimmen.get(name_, {})
			var d: float = s.get("dauer", maxf(1.8, String(zeile["text"]).length() / 13.0))
			if zeile["wer"] == "axiom":
				d = String(zeile["text"]).length() * 0.055 + 1.8
			p["zeilen"].append({"start": z, "dauer": d, "name": name_, "pegel": PackedFloat32Array(s.get("pegel", [])), "daten": zeile})
			z += d + 0.4
		t = maxf(z + 0.25, t + float(e.get("dauer", 2.6)))
		p["ende"] = t
		_plan.append(p)
	gesamt = t + NACHLAUF * 0.8

func _nur_axiom(b: Dictionary) -> bool:
	return b.size() == 1 and b.has("axiom")

func _mit(a: Dictionary, b: Dictionary) -> Dictionary:
	var c := a.duplicate()
	c.merge(b, true)
	return c

# ---------------------------------------------------------------- Aufbau

func _aufbau() -> void:
	_schrift = SystemFont.new()
	_schrift.font_names = PackedStringArray(["DejaVu Sans Mono", "Consolas", "Courier New", "monospace"])
	_atlas = GlyphAtlas.new()
	add_child(_atlas)
	_bild = SubViewport.new()
	_bild.own_world_3d = true
	_bild.msaa_3d = Viewport.MSAA_4X
	_bild.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_bild.audio_listener_enable_3d = false
	_bild.positional_shadow_atlas_size = 4096
	add_child(_bild)
	_welt = Node3D.new()
	_bild.add_child(_welt)
	_kamera = Camera3D.new()
	_kamera.near = 0.05
	_kamera.far = 300.0
	_kamera.attributes = _optik
	_welt.add_child(_kamera)
	_kamera.current = true
	_haupt = _filmlicht(0.12)
	_kante = _filmlicht(0.05)
	_fuell = OmniLight3D.new()
	_fuell.omni_range = 3.5
	_fuell.light_specular = 0.2
	_welt.add_child(_fuell)

	var flaeche := TextureRect.new()
	flaeche.texture = _bild.get_texture()
	flaeche.set_anchors_preset(Control.PRESET_FULL_RECT)
	flaeche.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flaeche.stretch_mode = TextureRect.STRETCH_SCALE
	_bild_mat = ShaderMaterial.new()
	_bild_mat.shader = preload("res://assets/cinema/filmbild.gdshader")
	_bild_mat.set_shader_parameter("zeichen", _atlas.get_texture())
	flaeche.material = _bild_mat
	add_child(flaeche)

	_sprecher = _label(Color.WHITE)
	_untertitel = _label(Color(0.95, 0.95, 0.93))
	_titel = _label(Color(0.95, 0.95, 0.93))
	_titel.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_axiom = _label(Color(0.80, 0.97, 1.0))
	_hinweis = _label(Color(1, 1, 1, 0.38))
	_hinweis.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hinweis.text = "Leertaste: überspringen"
	_musik = _ton(-11.0)
	_stimme = _ton(0.0)
	_effekt = _ton(-7.0)
	_tippen = _ton(-12.0)
	var m := _laden("ton/%s.ogg" % _seq["musik"])
	if m is AudioStreamOggVorbis:
		m = m.duplicate()
		m.loop = true
	_musik.stream = m
	_musik.play()
	_effekt.stream = _laden("ton/zerfall.ogg")
	_effekt.play()
	_tippen.stream = _laden("ton/tippen.ogg")
	get_viewport().size_changed.connect(_groesse)
	_groesse()
	# alle Figuren und Orte vorher laden, damit kein Schnitt ruckelt
	for p: Dictionary in _plan:
		_ort_holen(p["ort"])
		for wer: String in p["leute"]:
			_figur_holen(wer, p["leute"][wer])

func _filmlicht(weich: float) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.spot_angle = 26.0
	l.spot_angle_attenuation = 0.6
	l.shadow_enabled = true
	l.shadow_blur = 1.6
	l.light_size = weich
	l.shadow_bias = 0.02
	_welt.add_child(l)
	return l

func _label(farbe: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", _schrift)
	l.add_theme_color_override("font_color", farbe)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _ton(db: float) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.volume_db = db
	add_child(a)
	return a

func _laden(datei: String) -> Resource:
	return load(ORDNER + datei) if ResourceLoader.exists(ORDNER + datei) else null

## Bildgroesse folgt dem Fenster: auf einem 4K-Bildschirm wird in 4K gerendert
func _groesse() -> void:
	var g := get_viewport().get_visible_rect().size
	var echt := Vector2(DisplayServer.window_get_size())
	_bild.size = Vector2i(echt if echt.y > g.y else g)
	_bild_mat.set_shader_parameter("groesse", Vector2(_bild.size))
	var h := g.y
	var balken := maxf(0.0, (h - g.x / 2.39) * 0.5)
	_bild_mat.set_shader_parameter("balken", balken / h)
	for p: Array in [[_untertitel, 0.027], [_sprecher, 0.019], [_titel, 0.022], [_axiom, 0.046], [_hinweis, 0.015]]:
		(p[0] as Label).add_theme_font_size_override("font_size", maxi(10, int(h * p[1])))
	# Untertitel stehen im unteren Kinobalken; ohne Balken ueber dem Bildrand
	var oben := h - maxf(balken, h * 0.128) + h * 0.008
	_sprecher.position = Vector2(g.x * 0.08, oben)
	_sprecher.size = Vector2(g.x * 0.84, h * 0.03)
	_untertitel.position = Vector2(g.x * 0.08, oben + h * 0.027)
	_untertitel.size = Vector2(g.x * 0.84, h * 0.08)
	_titel.position = Vector2(g.x * 0.045, balken + h * 0.04)
	_titel.size = Vector2(g.x * 0.6, h * 0.1)
	_axiom.position = Vector2(g.x * 0.08, h * 0.64)
	_axiom.size = Vector2(g.x * 0.84, h * 0.2)
	_hinweis.position = Vector2(g.x * 0.6, h * 0.045)
	_hinweis.size = Vector2(g.x * 0.375, h * 0.03)

func _ort_holen(ort: String) -> FilmBuehne:
	if not _buehnen.has(ort):
		var b := FilmBuehne.new()
		b.bauen(ort, _atlas.get_texture())
		_buehnen[ort] = b
	return _buehnen[ort]

func _figur_holen(wer: String, angaben: Dictionary) -> FilmFigur:
	var k := "%s|%s|%s|%s|%s" % [wer, angaben.get("ohne_rang", false), angaben.get("holo", false), angaben.get("raster", -1), angaben.get("pose", "ruhig")]
	if not _figuren.has(k):
		var f := FilmFigur.new()
		f.visible = false
		_welt.add_child(f)
		f.aufbauen(wer, _atlas.get_texture(), angaben)
		if angaben.get("pose", "") == "sitzen":
			var holz := Models.mat(Color(0.15, 0.15, 0.16), 0.0, 0.6, 0.4)
			Models.box(f, Vector3(0.42, 0.05, 0.42), Vector3(0, 0.42, -0.06), holz)
			for x: float in [-0.17, 0.17]:
				for z: float in [-0.22, 0.12]:
					Models.box(f, Vector3(0.04, 0.42, 0.04), Vector3(x, 0.21, z), holz)
		_figuren[k] = f
	return _figuren[k]

# ---------------------------------------------------------------- Einstellungen

func _naechste(i: int) -> void:
	_nr = i
	_zeile = -1
	var p: Dictionary = _plan[i]
	var e: Dictionary = p["daten"]
	var b := _ort_holen(p["ort"])
	if b != _buehne:
		if _buehne:
			_welt.remove_child(_buehne)
		_buehne = b
		_welt.add_child(b)
		_kamera.environment = b.umgebung
	_besetzen(p["leute"])
	var fx: Array = e.get("fx", [])
	_buehne.regen("zeichenregen" in fx)
	if "riss" in fx:
		_buehne.riss_zeigen()
	_beben = 1.0 if "beben" in fx else 0.0
	_blitz = 1.0 if "blitz" in fx else 0.0
	if _beben > 0.0 or _blitz > 0.0:
		_effekt.stream = _laden("ton/blitz.ogg" if _blitz > 0.0 else "ton/beben.ogg")
		_effekt.play()
	_kamera_setzen(e)
	# Blicke gleich zu Beginn ausrichten, sonst drehen sich nach dem Schnitt alle Koepfe
	var erster: String = p["zeilen"][0]["daten"]["wer"] if not p["zeilen"].is_empty() else ""
	_blicke(erster)
	for wer: String in _szene:
		_szene[wer].sofort_blicken()

func _besetzen(leute: Dictionary) -> void:
	for f: FilmFigur in _figuren.values():
		f.visible = false
	_szene.clear()
	for wer: String in leute:
		var a: Dictionary = leute[wer]
		var f := _figur_holen(wer, a)
		f.visible = true
		f.gefuehl = "ruhig"
		f.position = Vector3(a["pos"][0], 0, a["pos"][1])
		if wer == "axiom":
			f.scale = Vector3.ONE * AXIOM_GROESSE
			f.position.y = 4.6 - f.kopfhoehe * AXIOM_GROESSE
		_szene[wer] = f
	for wer: String in _szene:
		var f: FilmFigur = _szene[wer]
		var winkel := 0.0
		if leute[wer].has("blick"):
			winkel = deg_to_rad(leute[wer]["blick"])
		else:
			# Koerper zum naechsten Gegenueber, leicht zur Kamera geoeffnet
			var partner := _partner(wer)
			if partner:
				var v := partner.position - f.position
				winkel = lerp_angle(atan2(v.x, v.z), 0.0, 0.16)
		f.rotation.y = winkel

func _partner(wer: String) -> FilmFigur:
	var best: FilmFigur = null
	for w: String in _szene:
		if w != wer and w != "axiom" and (best == null
				or _szene[w].position.distance_to(_szene[wer].position) < best.position.distance_to(_szene[wer].position)):
			best = _szene[w]
	return best

func _blicke(sprecher: String) -> void:
	var e: Dictionary = _plan[_nr]["daten"]
	var kam := String(e["kamera"]).split(":")
	for wer: String in _szene:
		var f: FilmFigur = _szene[wer]
		var ziel: FilmFigur = null
		if _szene.has(sprecher) and sprecher != wer:
			ziel = _szene[sprecher]
		elif kam[0] == "schulter" and wer == kam[1] and _szene.has(kam[2]):
			ziel = _szene[kam[2]]
		else:
			ziel = _partner(wer)
		var zur_kamera: bool = kam[0] in ["nah", "halb"] and kam[1] == wer and _plan[_nr]["leute"][wer].has("blick")
		if wer == "axiom" or ziel == null or zur_kamera:
			# allein oder mit fester Blickrichtung: knapp an der Kamera vorbei
			f.blickziel = _von.origin + _von.basis.x * 0.12 if kam[0] in ["nah", "halb"] and kam[1] == wer else Vector3.INF
		else:
			f.blickziel = _kopf(ziel)

func _kopf(f: FilmFigur) -> Vector3:
	return f.kopf_welt()

func _kamera_setzen(e: Dictionary) -> void:
	var teile := String(e["kamera"]).split(":")
	var auge := Vector3.ZERO
	var ziel := Vector3.ZERO
	var winkel := 30.0
	var schaerfe := 0.0
	var gesicht: FilmFigur = null
	var grad := 1.0 if (_nr % 2 == 0) else -1.0
	match teile[0]:
		"nah", "halb":
			gesicht = _szene.get(teile[1])
			var k := _kopf(gesicht)
			var g := AXIOM_GROESSE if teile[1] == "axiom" else 1.0
			var vorne := gesicht.global_basis.z.normalized()
			var partner := _partner(teile[1])
			if partner and teile[1] != "axiom" and not _plan[_nr]["leute"][teile[1]].has("blick"):
				# auf der Seite bleiben, auf der auch das Gegenueber steht
				var zum := (partner.position - gesicht.position).normalized()
				vorne = zum
				grad = 1.0 if zum.cross(Vector3.BACK).y > 0.0 else -1.0
			var seite := vorne.rotated(Vector3.UP, deg_to_rad(24.0) * grad)
			var weit := (0.86 if teile[0] == "nah" else 1.75) * g
			winkel = 29.0 if teile[0] == "nah" else 32.0
			if g > 1.0:
				weit = 6.4 if teile[0] == "nah" else 9.0
				winkel = 40.0
				seite = vorne.rotated(Vector3.UP, deg_to_rad(10.0) * grad)
			ziel = k + Vector3(0, -0.55 if g > 1.0 else (-0.055 if teile[0] == "nah" else -0.24), 0)
			auge = k + seite * weit + Vector3(0, -0.02 if g == 1.0 else -2.4, 0)
			# Platz in Blickrichtung lassen
			var rechts := (ziel - auge).cross(Vector3.UP).normalized()
			var raum := vorne.dot(rechts) * (0.16 if teile[0] == "nah" else 0.30)
			if g == 1.0:
				ziel += rechts * raum
				auge += rechts * raum * 0.6
			schaerfe = weit
		"schulter":
			gesicht = _szene.get(teile[1])
			var ruecken: FilmFigur = _szene.get(teile[2])
			if ruecken == null:
				ruecken = _partner(teile[1])
			var a := _kopf(gesicht)
			var c := _kopf(ruecken)
			var v := a - c
			v.y = 0
			v = v.normalized()
			var seite := v.cross(Vector3.UP)
			grad = 1.0 if seite.z > 0.0 else -1.0
			auge = c - v * 0.72 + seite * 0.36 * grad + Vector3(0, 0.10, 0)
			auge.y = maxf(auge.y, a.y - 0.1)
			ziel = a + Vector3(0, -0.12, 0) - seite * 0.10 * grad
			schaerfe = auge.distance_to(a)
			winkel = rad_to_deg(2.0 * atan(0.46 / schaerfe))
		"zwei":
			var a := _kopf(_szene[teile[1]])
			var c := _kopf(_szene[teile[2]])
			gesicht = _szene[teile[1]]
			ziel = (a + c) * 0.5 + Vector3(0, -0.15, 0)
			var quer := (c - a).cross(Vector3.UP).normalized()
			if quer.z < 0.0:
				quer = -quer
			auge = ziel + quer * 2.6 + Vector3(0, 0.12, 0)
			schaerfe = 2.6
		_:
			var liste: Array = _buehne.nah if teile[0] == "detail" else _buehne.weit
			var k: Array = liste[clampi(int(teile[1]) - 1, 0, liste.size() - 1)]
			auge = k[0]
			ziel = k[1]
			winkel = k[2]
	_kamera.fov = winkel
	var blick := Transform3D(Basis(), auge).looking_at(ziel, Vector3.UP)
	_von = blick
	_nach = blick
	var laenge := auge.distance_to(ziel) if schaerfe > 0.0 else 3.0
	_wackeln = 0.12
	match e.get("fahrt", "still"):
		"rein": _nach.origin += -blick.basis.z * laenge * 0.13
		"raus": _nach.origin += blick.basis.z * laenge * 0.15
		"links": _nach.origin -= blick.basis.x * laenge * 0.24
		"rechts": _nach.origin += blick.basis.x * laenge * 0.24
		"hoch":
			_von.origin.y -= minf(laenge * 0.3, _von.origin.y - 0.4)
			_nach.origin.y += laenge * 0.32
		"hand": _wackeln = 0.9
	_optik.dof_blur_far_enabled = schaerfe > 0.0
	_optik.dof_blur_far_distance = schaerfe + 0.35 * maxf(1.0, schaerfe)
	_optik.dof_blur_far_transition = schaerfe * 1.6
	_optik.dof_blur_near_enabled = teile[0] == "schulter"
	_optik.dof_blur_near_distance = schaerfe * 0.62
	_optik.dof_blur_near_transition = schaerfe * 0.4
	_optik.dof_blur_amount = 0.07
	_licht_setzen(gesicht, auge)

## Klassisches Drei-Punkt-Licht, das bei jedem Schnitt auf das Gesicht eingerichtet wird
func _licht_setzen(f: FilmFigur, auge: Vector3) -> void:
	var gross := f != null and f.wer == "axiom"
	if f == null or gross:
		f = null
		for w: String in _szene:
			if w != "axiom" and f == null:
				f = _szene[w]
	_haupt.visible = f != null
	_kante.visible = f != null
	_fuell.visible = f != null
	if f == null:
		return
	var k := _kopf(f)
	var zur := auge - k
	zur.y = 0
	zur = zur.normalized()
	var vorne := f.global_basis.z.normalized()
	# Hauptlicht auf der kameraabgewandten Seite des Gesichts, von schraeg oben
	var drehung := 1.0 if zur.cross(vorne).y > 0.0 else -1.0
	var weit := 1.0 if auge.distance_to(k) < 3.2 else 1.35
	_haupt.position = k + zur.rotated(Vector3.UP, deg_to_rad(52.0) * drehung) * 1.75 * weit + Vector3(0, 0.85, 0)
	_haupt.look_at(k, Vector3.UP)
	_haupt.spot_range = 5.0
	_haupt.light_color = _buehne.licht_haupt
	_haupt.light_energy = 2.3 * _buehne.licht_staerke * weit
	_kante.position = k - zur.rotated(Vector3.UP, deg_to_rad(-38.0) * drehung) * 1.7 + Vector3(0, 0.75, 0)
	_kante.look_at(k, Vector3.UP)
	_kante.spot_range = 5.0
	_kante.light_color = _buehne.licht_kante
	_kante.light_energy = 3.2 * _buehne.licht_staerke
	_fuell.position = k + zur * 1.5 + Vector3(0, -0.25, 0)
	_fuell.light_color = _buehne.licht_kante.lerp(Color.WHITE, 0.4)
	_fuell.light_energy = 0.16 * _buehne.licht_staerke

# ---------------------------------------------------------------- Ablauf

func _process(delta: float) -> void:
	if not laeuft:
		return
	zeit += delta
	if zeit >= gesamt:
		_ende()
		return
	var p: Dictionary = _plan[_nr]
	if zeit >= p["ende"] and _nr + 1 < _plan.size():
		_naechste(_nr + 1)
		p = _plan[_nr]
	_kamera_fuehren(p, delta)
	_zeilen(p)
	_ueberblenden()

func _kamera_fuehren(p: Dictionary, delta: float) -> void:
	var k := clampf((zeit - p["start"]) / (p["ende"] - p["start"]), 0.0, 1.0)
	k = lerpf(k, k * k * (3.0 - 2.0 * k), 0.6)
	var t := _von
	t.origin = _von.origin.lerp(_nach.origin, k)
	_beben = maxf(_beben - delta * 0.32, 0.0)
	var w := _wackeln * 0.006 + _beben * 0.03
	var s := 1.3 + _beben * 9.0
	t.basis = t.basis * Basis.from_euler(Vector3(
		(sin(zeit * s) + sin(zeit * s * 2.3 + 1.0) * 0.5) * w,
		(sin(zeit * s * 0.8 + 2.0) + sin(zeit * s * 1.9) * 0.5) * w,
		sin(zeit * s * 0.6) * w * 0.4))
	_kamera.transform = t
	_blitz = maxf(_blitz - delta * 1.6, 0.0)
	_bild_mat.set_shader_parameter("blitz", _blitz * (0.6 + 0.4 * sin(zeit * 60.0)))

func _zeilen(p: Dictionary) -> void:
	var zeilen: Array = p["zeilen"]
	if _zeile + 1 < zeilen.size() and zeit >= zeilen[_zeile + 1]["start"]:
		_zeile += 1
		_zeile_starten(zeilen[_zeile])
	var text := ""
	if _zeile >= 0:
		var z: Dictionary = zeilen[_zeile]
		if zeit < z["start"] + z["dauer"] + 0.3:
			text = z["daten"]["text"]
			if z["daten"]["wer"] == "axiom":
				# AXIOM hat keine Stimme, seine Worte schreiben sich selbst
				var n := int((zeit - z["start"]) / 0.055)
				if n < text.length() and n != _axiom.visible_characters and n % 2 == 0:
					_tippen.play()
				_axiom.text = text
				_axiom.visible_characters = mini(n, text.length())
				_untertitel.text = ""
				_sprecher.text = ""
				return
	_axiom.text = ""
	_untertitel.text = text
	if text == "":
		_sprecher.text = ""

func _zeile_starten(z: Dictionary) -> void:
	var d: Dictionary = z["daten"]
	var wer: String = d["wer"]
	var angaben: Dictionary = buch()["figuren"][wer]
	_sprecher.text = String(angaben["name"]).to_upper()
	_sprecher.add_theme_color_override("font_color", Color(angaben["farbe"]))
	_blicke(wer)
	if wer != "axiom":
		_stimme.stream = _laden("ton/stimmen/%s.ogg" % z["name"])
		if _stimme.stream:
			_stimme.play()
	var im_bild: bool = _szene.has(wer) and not d.get("off", false)
	if _szene.has(wer):
		_szene[wer].gefuehl = d.get("gefuehl", "ruhig")
	if im_bild:
		_szene[wer].sprechen(d["text"], z["dauer"], z["pegel"])

func _ueberblenden() -> void:
	# Anfang: das Bild setzt sich aus Zeichen zusammen. Ende: es zerfaellt wieder ins Spiel.
	var u := clampf(1.0 - zeit / VORLAUF, 0.0, 1.0)
	var rest := gesamt - zeit
	if rest < NACHLAUF:
		u = 1.0 - rest / NACHLAUF
		if not _zerfall_gespielt:
			_zerfall_gespielt = true
			_effekt.stream = _laden("ton/zerfall.ogg")
			_effekt.play()
		_musik.volume_db = -11.0 - u * 30.0
	_bild_mat.set_shader_parameter("zerfall", u)
	_hinweis.visible = zeit < 5.0
	var schrift := "%s\n%s" % [String(_seq["titel"]).to_upper(), _seq["zeit"]]
	_titel.text = schrift
	_titel.visible = zeit > 0.6 and zeit < 6.0
	_titel.visible_characters = int((zeit - 0.6) * 26.0) if zeit < 5.0 else int(schrift.length() * (6.0 - zeit))
