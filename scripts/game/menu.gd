class_name Menu
extends Control
## Hauptmenue mit Kampagne, Gefecht, Einheiten-Lexikon und Steuerung.

signal skirmish(config: Dictionary)
signal mission(id: String, level: int)

const TITLE := """ ██████  ██   ██    ██ ██████  ██   ██ ███████ ███    ██ ██   ██ ██████  ██ ███████  ██████
██       ██    ██  ██  ██   ██ ██   ██ ██      ████   ██ ██  ██  ██   ██ ██ ██      ██
██   ███ ██     ████   ██████  ███████ █████   ██ ██  ██ █████   ██████  ██ █████   ██   ███
██    ██ ██      ██    ██      ██   ██ ██      ██  ██ ██ ██  ██  ██   ██ ██ ██      ██    ██
 ██████  ███████ ██    ██      ██   ██ ███████ ██   ████ ██   ██ ██   ██ ██ ███████  ██████ """

var unlocked := 0
var _body: VBoxContainer
var _rain: Array = []
var _level := 1

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = UiKit.theme()
	for i in 150: _rain.append([randf(), randf(), randf_range(0.02, 0.12), randi() % 14])
	var c := VBoxContainer.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 24)
	add_child(c)
	var t := UiKit.label(TITLE, 13, UiKit.AMBER)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.size_flags_horizontal = SIZE_SHRINK_CENTER
	t.add_theme_constant_override("line_spacing", -2)
	c.add_child(t)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = SIZE_SHRINK_CENTER
	_body.add_theme_constant_override("separation", 10)
	c.add_child(_body)

func _process(delta: float) -> void:
	for r in _rain:
		r[1] += r[2] * delta
		if r[1] > 1.0:
			r[1] = 0.0
			r[0] = randf()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.018, 0.028))
	for r in _rain:
		draw_string(UiKit.font(), Vector2(r[0], r[1]) * size, " .:-=+*#%@|/\\-"[r[3]], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.7, 0.3, 0.1 + r[2]))

func open(page: String) -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	match page:
		"main":
			for e in [["Kampagne", "campaign"], ["Gefecht", "skirmish"], ["Einheiten-Lexikon", "lexikon"], ["Steuerung", "help"]]:
				_add_button(e[0], open.bind(e[1]))
			_add_button("Beenden", func(): get_tree().quit())
		"campaign": _campaign()
		"skirmish": _skirmish()
		"lexikon": _lexikon()
		"help":
			var r := RichTextLabel.new()
			r.bbcode_enabled = true
			r.fit_content = true
			r.custom_minimum_size.x = 860
			r.text = Hud.HELP
			_body.add_child(r)
			_back()

func _add_button(text: String, cb: Callable) -> Button:
	var b := UiKit.button(text, cb, 18)
	b.custom_minimum_size = Vector2(340, 46)
	b.size_flags_horizontal = SIZE_SHRINK_CENTER
	_body.add_child(b)
	return b

func _back() -> void:
	_add_button("Zurück", open.bind("main"))

func _level_row() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UiKit.label("Schwierigkeit:"))
	for i in 3:
		var b := UiKit.button(["Leicht", "Mittel", "Schwer"][i], func(): pass)
		b.toggle_mode = true
		b.button_pressed = i == _level
		b.pressed.connect(func():
			_level = i
			for q in row.get_children():
				if q is Button: q.button_pressed = q == b)
		row.add_child(b)
	_body.add_child(row)

func _campaign() -> void:
	_body.add_child(UiKit.label("AKT 1: EISENBUND", 20, UiKit.AMBER))
	_level_row()
	for i in Mission.LIST.size():
		var m: Dictionary = Mission.LIST[i]
		var free := i <= unlocked
		var b := UiKit.button("%d  %s%s\n%s" % [i + 1, m.name, "" if free else "  (gesperrt)", m.brief if free else "Schließe zuerst die vorige Mission ab."],
			func(): mission.emit(m.id, _level), 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(860, 74)
		b.disabled = not free
		_body.add_child(b)
	_back()

# ------------------------------------------------------------ Gefecht

func _pick(items: Array, sel := 0) -> OptionButton:
	var o := OptionButton.new()
	for i in items: o.add_item(i)
	o.select(sel)
	o.focus_mode = FOCUS_NONE
	o.custom_minimum_size.x = 220
	return o

func _skirmish() -> void:
	var names := []
	for f in Defs.FACTIONS: names.append(Defs.FACTIONS[f].name)
	var keys := World.MAPS.keys()
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 8)
	_body.add_child(g)
	var row := func(label: String, a: Control, b: Control = null):
		g.add_child(UiKit.label(label))
		g.add_child(a)
		g.add_child(b if b else Control.new())
	var map := _pick(keys.map(func(k): return World.MAPS[k].name))
	var desc := UiKit.label(World.MAPS[keys[0]].desc, 12, UiKit.DIM)
	desc.custom_minimum_size.x = 380
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map.item_selected.connect(func(i): desc.text = World.MAPS[keys[i]].desc)
	row.call("Karte", map, desc)
	var mine := _pick(names)
	var fdesc := UiKit.label(Defs.FACTIONS[0].desc, 12, UiKit.DIM)
	fdesc.custom_minimum_size.x = 380
	fdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mine.item_selected.connect(func(i): fdesc.text = Defs.FACTIONS[i].desc)
	row.call("Deine Fraktion", mine, fdesc)
	var foes := []
	for i in 3:
		var f := _pick(["(niemand)"] + names if i > 0 else names, 1 if i == 0 else 0)
		var l := _pick(["Leicht", "Mittel", "Schwer"], 1)
		foes.append([f, l])
		row.call("Gegner %d" % (i + 1), f, l)
	var money := _pick(["6.000 (normal)", "12.000 (viel)", "25.000 (Materialschlacht)"])
	row.call("Startguthaben", money)
	var supers := _pick(["an", "aus"])
	row.call("Superwaffen", supers)
	var ally := _pick(["alle gegen alle", "Gegner verbündet"])
	row.call("Bündnisse", ally)
	_add_button("Gefecht starten", func():
		var players := [{"faction": mine.selected, "human": true, "team": 0}]
		for i in 3:
			var sel: int = foes[i][0].selected - (1 if i > 0 else 0)
			if sel < 0: continue
			players.append({"faction": sel, "level": foes[i][1].selected, "team": 1 if ally.selected == 1 else players.size(), "start": i + 1})
		skirmish.emit({"map": keys[map.selected], "credits": [6000, 12000, 25000][money.selected], "supers": supers.selected == 0, "players": players}))
	_back()

# ------------------------------------------------------------ Lexikon

func _lexikon() -> void:
	var icons := Icons.new()
	add_child(icons)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(row)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(1060, 520)
	_body.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	sc.add_child(list)
	var fill := func(f: int):
		for c in list.get_children(): c.queue_free()
		var keys := Defs.unit_keys(f)
		icons.textures.clear()
		icons.start(keys, Defs.FACTIONS[f].color)
		for k in keys:
			var d: Dictionary = Defs.UNITS[k]
			var h := HBoxContainer.new()
			var pic := TextureRect.new()
			pic.custom_minimum_size = Vector2(106, 84)
			pic.set_script(preload("res://scripts/game/icon_rect.gd"))
			pic.icons = icons
			pic.key = k
			h.add_child(pic)
			var t := UiKit.label("%s   %d\n%s\n%s   Leben %d · Tempo %d · Stufe %d" % [d.name, d.cost, d.desc, Defs.strengths(d), d.hp, d.speed, d.tier + 1], 13)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.size_flags_horizontal = SIZE_EXPAND_FILL
			h.add_child(t)
			list.add_child(h)
	for f in Defs.FACTIONS: row.add_child(UiKit.button(Defs.FACTIONS[f].name, func(): fill.call(f)))
	fill.call(0)
	_back()
