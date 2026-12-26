class_name FilmKino
extends Control
## Vorfuehrraum: Liste aller Filmsequenzen, unabhaengig vom Spiel.
## In Godot scenes/kino.tscn oeffnen und F6 druecken.

const SZENE := preload("res://scenes/cutscene.tscn")

var film: FilmSequenz
var _warteliste: Array[String] = []
var _menue: Control

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var grund := ColorRect.new()
	grund.color = Color(0.02, 0.025, 0.03)
	grund.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(grund)
	var rand := MarginContainer.new()
	rand.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s: String in ["left", "right", "top", "bottom"]:
		rand.add_theme_constant_override("margin_" + s, 40)
	add_child(rand)
	_menue = rand
	var spalte := VBoxContainer.new()
	spalte.add_theme_constant_override("separation", 16)
	rand.add_child(spalte)
	var titel := Label.new()
	titel.text = "GLYPHENKRIEG: Filmsequenzen"
	titel.add_theme_font_size_override("font_size", 28)
	spalte.add_child(titel)
	var alle := Button.new()
	alle.text = "Alle nacheinander ansehen"
	alle.pressed.connect(_alle)
	spalte.add_child(alle)
	var rolle := ScrollContainer.new()
	rolle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spalte.add_child(rolle)
	var gitter := GridContainer.new()
	gitter.columns = 2
	gitter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolle.add_child(gitter)
	for s: Dictionary in FilmSequenz.buch()["sequenzen"]:
		var k := Button.new()
		k.text = "%s\n%s" % [s["titel"], s["wann"]]
		k.alignment = HORIZONTAL_ALIGNMENT_LEFT
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k.pressed.connect(zeigen.bind(s["id"]))
		gitter.add_child(k)
	alle.grab_focus()

func _alle() -> void:
	_warteliste.clear()
	for s: Dictionary in FilmSequenz.buch()["sequenzen"]:
		_warteliste.append(s["id"])
	zeigen(_warteliste.pop_front())

func zeigen(kennung: String) -> void:
	if film:
		return
	_menue.visible = false
	film = SZENE.instantiate()
	film.sequence_id = kennung
	film.finished.connect(_fertig)
	add_child(film)

func _fertig() -> void:
	film.queue_free()
	film = null
	if _warteliste.is_empty():
		_menue.visible = true
	else:
		zeigen.call_deferred(_warteliste.pop_front())
