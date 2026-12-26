class_name Hud
extends Control
## Bedienoberflaeche im Gefecht: Seitenleiste, Meldungen, Ziele, Auswahl, Pause.

const WIDTH := 300.0
const TAB_NAMES := {"build": "BAU", "def": "WEHR", "inf": "INF", "veh": "FZG", "tech": "TECH"}
const SPEEDS := [0.5, 0.75, 1.0, 1.5, 2.0]

signal leave
signal restart

var game: Game
var icons: Icons
var tab := "build"
var minimap: Minimap
var _grid: GridContainer
var _tabs := {}
var _credits: Label
var _power: Control
var _shown := 0.0
var _keys: Array = []
var _tip: PanelContainer
var _tip_text: RichTextLabel
var _tip_key := ""
var _msgs: VBoxContainer
var _goals: RichTextLabel
var _info: PanelContainer
var _info_text: RichTextLabel
var _radio: PanelContainer
var _radio_text: RichTextLabel
var _radio_queue: Array = []
var _radio_t := 0.0
var _pause: PanelContainer
var _result: PanelContainer
var _super: Button
var _threats: RichTextLabel
var _repair: Button
var _sell: Button
var _speed_i := 2
var _speed_label: Label
var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if game.human == null: return
	icons = Icons.new()
	add_child(icons)
	_sidebar()
	_left_side()
	_center()
	set_tab("build")

func _rich(size := 13) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = MOUSE_FILTER_IGNORE
	for f in ["normal_font", "bold_font"]: r.add_theme_font_override(f, UiKit.font())
	for f in ["normal_font_size", "bold_font_size"]: r.add_theme_font_size_override(f, size)
	return r

# ------------------------------------------------------------ Aufbau

func _sidebar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	bar.offset_left = -WIDTH
	add_child(bar)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	bar.add_child(v)
	minimap = Minimap.new()
	minimap.game = game
	minimap.custom_minimum_size = Vector2(WIDTH - 18, 250)
	v.add_child(minimap)
	var row := HBoxContainer.new()
	v.add_child(row)
	_credits = UiKit.label("0", 24, Color(0.95, 0.6, 1.0))
	_credits.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_credits)
	_power = Control.new()
	_power.custom_minimum_size = Vector2(130, 32)
	_power.draw.connect(_draw_power)
	row.add_child(_power)
	var tools := HBoxContainer.new()
	v.add_child(tools)
	_repair = UiKit.button("Reparieren R", func(): game.controls.set_mode(Controls.Mode.REPAIR), 12)
	_sell = UiKit.button("Verkaufen V", func(): game.controls.set_mode(Controls.Mode.SELL), 12)
	for b in [_repair, _sell]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		tools.add_child(b)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	v.add_child(tabs)
	for t in TAB_NAMES:
		var b := UiKit.button(TAB_NAMES[t], set_tab.bind(t), 13)
		b.toggle_mode = true
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(b)
		_tabs[t] = b
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 5)
	_grid.add_theme_constant_override("v_separation", 5)
	_grid.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_grid)
	_super = UiKit.button("", func(): if game.human.power_ready(): game.controls.set_mode(Controls.Mode.POWER), 14)
	_super.custom_minimum_size.y = 40
	v.add_child(_super)
	_speed_label = UiKit.label("", 11, UiKit.DIM)
	v.add_child(_speed_label)
	_tip = PanelContainer.new()
	_tip.visible = false
	_tip.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_tip)
	_tip_text = _rich()
	_tip_text.custom_minimum_size.x = 300
	_tip.add_child(_tip_text)

func _left_side() -> void:
	var v := VBoxContainer.new()
	v.position = Vector2(14, 12)
	v.custom_minimum_size.x = 520
	v.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(v)
	_goals = _rich(14)
	v.add_child(_goals)
	_threats = _rich(14)
	v.add_child(_threats)
	_msgs = VBoxContainer.new()
	_msgs.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(_msgs)
	_info = PanelContainer.new()
	_info.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	_info.grow_vertical = GROW_DIRECTION_BEGIN
	_info.offset_left = 14
	_info.offset_bottom = -14
	_info.offset_top = -14
	_info.visible = false
	_info.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_info)
	_info_text = _rich()
	_info_text.custom_minimum_size.x = 400
	_info.add_child(_info_text)

func _center() -> void:
	_radio = PanelContainer.new()
	_radio.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_radio.grow_horizontal = GROW_DIRECTION_BOTH
	_radio.grow_vertical = GROW_DIRECTION_BEGIN
	_radio.offset_bottom = -22
	_radio.offset_top = -22
	_radio.offset_left = -WIDTH * 0.5 + 40
	_radio.offset_right = -WIDTH * 0.5 + 40
	_radio.visible = false
	_radio.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_radio)
	_radio_text = _rich(15)
	_radio_text.custom_minimum_size.x = 520
	_radio.add_child(_radio_text)
	_pause = _dialog("PAUSE")
	var v: VBoxContainer = _pause.get_child(0)
	v.add_child(UiKit.button("Weiter", toggle_pause))
	v.add_child(UiKit.button("Neu starten", func(): _unpause(); restart.emit()))
	v.add_child(UiKit.button("Zum Hauptmenü", func(): _unpause(); leave.emit()))
	var help := _rich(12)
	help.custom_minimum_size.x = 460
	help.text = HELP
	v.add_child(help)
	_result = _dialog("")

const HELP := """[color=#ffb848]Maus[/color]  Links: auswählen, Rahmen ziehen · Rechts: bewegen, angreifen, sammeln, betreten
Doppelklick: gleiche Einheiten · Umschalt: Befehle anhängen · Strg+Rechts: Beschuss erzwingen
[color=#ffb848]F[/color] Angriffsmarsch  [color=#ffb848]X[/color] Halt  [color=#ffb848]H[/color] Stellung halten  [color=#ffb848]C[/color] Fähigkeit  [color=#ffb848]G[/color] ganze Armee
[color=#ffb848]T[/color] gleicher Typ  [color=#ffb848]Strg+1-9[/color] Gruppe bilden  [color=#ffb848]1-9[/color] Gruppe rufen (doppelt: hinspringen)
[color=#ffb848]R[/color] reparieren  [color=#ffb848]V[/color] verkaufen  [color=#ffb848]Leertaste[/color] letzte Meldung  [color=#ffb848]Rücktaste[/color] Basis
[color=#ffb848]WASD[/color] Kamera  [color=#ffb848]Q/E[/color] drehen  [color=#ffb848]Mausrad[/color] Zoom  [color=#ffb848]+/-[/color] Tempo  [color=#ffb848]F1[/color] ASCII an/aus"""

func _dialog(title: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(PRESET_CENTER)
	p.grow_horizontal = GROW_DIRECTION_BOTH
	p.grow_vertical = GROW_DIRECTION_BOTH
	p.visible = false
	var sb := UiKit.box(UiKit.PANEL, UiKit.AMBER, 2)
	sb.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var l := UiKit.label(title, 26, UiKit.AMBER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return p

# ------------------------------------------------------------ Bauleiste

func set_tab(t: String) -> void:
	tab = t
	for k in _tabs: _tabs[k].button_pressed = k == t
	_keys = [null]          # erzwingt den Neuaufbau, auch wenn der Reiter leer ist
	_refresh_grid()

func _refresh_grid() -> void:
	var keys := game.human.options(tab)
	if keys == _keys: return
	_keys = keys
	hide_tip(_tip_key)
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	for k in keys:
		var b := BuildButton.new()
		b.hud = self
		b.key = k
		_grid.add_child(b)
	if keys.is_empty():
		var l := UiKit.label({"inf": "Baue eine Kaserne.", "veh": "Baue ein Fahrzeugwerk.", "tech": "Baue ein Labor.",
			"build": "Kein Hauptgebäude.", "def": "Kein Hauptgebäude."}[tab], 12, UiKit.DIM)
		_grid.add_child(l)
	else:
		icons.start(keys.filter(func(k): return not Defs.UPGRADES.has(k)), game.human.color)

func build_clicked(key: String, n: int) -> void:
	var p := game.human
	var t := Defs.tab_of(key)
	if p.ready.get(t, "") == key:
		game.controls.set_mode(Controls.Mode.PLACE, key)
		return
	if Defs.BUILDINGS.has(key) and Defs.BUILDINGS[key].role == "wall":
		if p.why_not(key) == "": game.controls.set_mode(Controls.Mode.WALL, key)
		return
	if t == "build" or t == "def": n = 1
	var why := p.why_not(key)
	if why == "" and (t == "build" or t == "def") and p.ready[t] != "":
		why = "Erst das fertige Gebäude platzieren"
	if why != "":
		message(why, "nein")
		game.fx.sound("nein", Vector3.INF, 0.4)
		return
	for i in n: p.enqueue(key)
	game.fx.sound("klick", Vector3.INF, 0.4)

func build_cancelled(key: String) -> void:
	if game.human.cancel(key):
		game.fx.sound("nein", Vector3.INF, 0.3)
		if game.controls.place_key == key: game.controls.set_mode(Controls.Mode.NORMAL)

func show_tip(key: String) -> void:
	_tip_key = key
	var d := Defs.get_def(key)
	var s := "[color=#ffb848]%s[/color]   %d\n%s" % [d.name, d.cost, d.desc]
	if Defs.UNITS.has(key) and Defs.strengths(d) != "": s += "\n[color=#8fe08f]%s[/color]" % Defs.strengths(d)
	if d.get("power", 0) != 0: s += "\nEnergie: %+d" % d.power
	var speed := maxf(game.human.build_speed(Defs.tab_of(key)), 0.2)
	s += "\n[color=#9a9aa2]Bauzeit ca. %d s[/color]" % ceili(d.cost / Defs.BUILD_RATE / speed)
	var why := game.human.why_not(key)
	if why != "": s += "\n[color=#ff7050]%s[/color]" % why
	_tip_text.text = s
	_tip.visible = true
	_tip.reset_size()

func hide_tip(key: String) -> void:
	if _tip and key == _tip_key: _tip.visible = false

func mode_changed() -> void:
	if _repair == null: return
	_repair.modulate = Color(0.5, 1, 0.6) if game.controls.mode == Controls.Mode.REPAIR else Color.WHITE
	_sell.modulate = Color(1, 0.8, 0.3) if game.controls.mode == Controls.Mode.SELL else Color.WHITE

func _draw_power() -> void:
	var p := game.human
	var w := _power.size.x
	if p.power_make == 0 and p.power_use == 0:
		_power.draw_string(UiKit.font(), Vector2(0, 20), "ohne Energie" if p.faction == Defs.Faction.SPLITTER else "", HORIZONTAL_ALIGNMENT_RIGHT, w, 11, UiKit.DIM)
		return
	var top := maxf(maxf(p.power_make, p.power_use), 1.0)
	var c := Color(1, 0.3, 0.2) if p.low_power() else (Color(1, 0.85, 0.3) if p.power_use > p.power_make * 0.85 else Color(0.4, 1, 0.5))
	_power.draw_string(UiKit.font(), Vector2(0, 13), "Energie %d/%d" % [p.power_use, p.power_make], HORIZONTAL_ALIGNMENT_RIGHT, w, 11, c)
	_power.draw_rect(Rect2(0, 18, w, 9), Color(0.1, 0.1, 0.12))
	_power.draw_rect(Rect2(0, 18, w * p.power_make / top, 9), Color(0.25, 0.3, 0.27))
	_power.draw_rect(Rect2(0, 18, w * p.power_use / top, 9), c)

# ------------------------------------------------------------ Meldungen

func message(text: String, kind := "info", at := Vector3.INF) -> void:
	if _msgs == null: return
	var c: Color = {"info": Color(0.85, 0.87, 0.9), "gut": Color(0.55, 1, 0.6), "warnung": Color(1, 0.45, 0.3), "super": Color(1, 0.8, 0.25), "nein": Color(1, 0.7, 0.55)}[kind]
	var l := UiKit.label("> " + text, 14, c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.set_meta("t", 6.0)
	_msgs.add_child(l)
	if _msgs.get_child_count() > 6: _msgs.get_child(0).queue_free()
	if at != Vector3.INF:
		game.controls.event_pos = at
		minimap.ping(at)

func radio(who: String, text: String) -> void:
	if _radio == null: return
	_radio_queue.append([who, text])

func change_speed(d: int) -> void:
	_speed_i = clampi(_speed_i + d, 0, SPEEDS.size() - 1)
	Engine.time_scale = SPEEDS[_speed_i]
	message("Spieltempo: %s" % ["sehr langsam", "langsam", "normal", "schnell", "sehr schnell"][_speed_i])

func selection_changed() -> void:
	if _info: _update_info()

func _describe(u: Unit) -> String:
	return {"idle": "wartet", "hold": "hält Stellung", "move": "fährt", "amove": "Angriffsmarsch", "attack": "greift an",
		"harvest": "sammelt", "enter": "betritt Gebäude", "guard": "begleitet", "cast": "setzt Fähigkeit ein"}.get(u.order.t, "")

func _update_info() -> void:
	var list := game.controls.selection.filter(func(e): return is_instance_valid(e) and not e.dead)
	_info.visible = not list.is_empty()
	if list.is_empty(): return
	var s := ""
	if list.size() == 1:
		var e: Entity = list[0]
		var own: String = "neutral" if e.owner_id < 0 else game.players[e.owner_id].name
		s = "[color=#ffb848]%s[/color]  [color=#9a9aa2]%s[/color]\n" % [e.def.name, own]
		s += "Leben %d/%d" % [ceili(e.hp), int(e.max_hp)]
		if e.max_shield > 0: s += "   Schild %d" % int(e.shield)
		s += "   Rang: %s" % ["Rekrut", "Veteran", "Elite"][e.rank]
		if e is Unit and e.owner_id == game.human.id:
			s += "\n%s" % _describe(e)
			if e.def.has("harvest"): s += "   Ladung %d/%d" % [int(e.cargo), e.def.harvest]
			else: s += "   Abschüsse %d" % e.kills
			if e.ability_cd > 0.5: s += "   Fähigkeit in %d s" % ceili(e.ability_cd)
			elif e.def.has("ability"): s += "   [color=#8fd0ff]C: Fähigkeit bereit[/color]"
		s += "\n[color=#b8b8bd]%s[/color]" % e.def.desc
		if e is Building and e.owner_id == game.human.id:
			if e.def.has("packs"): s += "\n[color=#8fd0ff]C: Kern lösen und umziehen[/color]"
			elif not e.inside.is_empty(): s += "\n[color=#8fd0ff]C: Besatzung abziehen[/color]"
			elif e.def.role in ["barracks", "factory"]: s += "\n[color=#8fd0ff]Rechtsklick: Sammelpunkt setzen[/color]"
	else:
		var n := {}
		for e in list: n[e.def.name] = n.get(e.def.name, 0) + 1
		s = "[color=#ffb848]%d ausgewählt[/color]\n" % list.size()
		var parts := []
		for k in n: parts.append("%d× %s" % [n[k], k])
		s += ", ".join(parts)
		s += "\n[color=#9a9aa2]F Angriffsmarsch · H halten · X Halt · C Fähigkeit[/color]"
	_info_text.text = s

func _update_goals() -> void:
	var s := ""
	if game.mission:
		s = "[color=#ffb848]ZIELE[/color]"
		if game.mission.timer >= 0: s += "   [color=#ffffff]%02d:%02d[/color]" % [int(game.mission.timer) / 60, int(game.mission.timer) % 60]
		for g in game.mission.goals:
			var extra := ""
			if g.text.contains("fördern"): extra = "  (%d)" % int(game.human.stats.mined)
			s += "\n[color=%s][%s] %s%s%s[/color]" % ["#80e080" if g.done else "#e8e4da", "x" if g.done else " ", g.text, extra, " (freiwillig)" if g.get("optional", false) else ""]
	_goals.text = s
	var th := ""
	for p in game.players:
		if p == game.human or not p.allow_super or p.count_role("super") == 0: continue
		var left: float = p.power_def().charge - p.charge
		th += "[color=#ff8060]%s: %s %s[/color]\n" % [p.name, p.power_def().name, "BEREIT" if left <= 0 else "in %d:%02d" % [int(left) / 60, int(left) % 60]]
	_threats.text = th

# ------------------------------------------------------------ Takt

func _process(delta: float) -> void:
	if game.human == null: return
	var real := delta / maxf(Engine.time_scale, 0.01)
	var p := game.human
	_shown = lerpf(_shown, p.credits, clampf(real * 9.0, 0, 1)) if absf(_shown - p.credits) > 1.0 else p.credits
	_credits.text = "◆ %d" % int(_shown)
	if _tip.visible:
		_tip.position = Vector2(size.x - WIDTH - _tip.size.x - 8, clampf(get_local_mouse_position().y - 30, 8, size.y - _tip.size.y - 8))
	for l in _msgs.get_children():
		var t: float = l.get_meta("t") - real
		l.set_meta("t", t)
		l.modulate.a = clampf(t, 0, 1)
		if t <= 0: l.queue_free()
	if _radio_t > 0.0:
		_radio_t -= real
		if _radio_t <= 0.0: _radio.visible = false
	elif not _radio_queue.is_empty() and not game.halted:
		var r: Array = _radio_queue.pop_front()
		_radio_text.text = "[color=#ffb848]%s[/color]\n%s" % r
		_radio.visible = true
		_radio_t = 3.0 + r[1].length() * 0.055
		game.fx.sound("befehl", Vector3.INF, 0.5)
	_t -= real
	if _t > 0.0: return
	_t = 0.2
	_refresh_grid()
	_power.queue_redraw()
	_update_info()
	_update_goals()
	for t in _tabs:
		var waiting: bool = p.ready.get(t, "") != ""
		_tabs[t].modulate = Color(0.5, 1, 0.6) if waiting else (Color.WHITE if not p.options(t).is_empty() else Color(0.55, 0.55, 0.6))
	var has := p.allow_super and p.count_role("super") > 0
	_super.visible = has
	if has:
		var left: float = p.power_def().charge - p.charge
		_super.text = p.power_def().name + (" EINSETZEN" if left <= 0 else "  %d:%02d" % [int(left) / 60, int(left) % 60])
		_super.disabled = left > 0
		_super.tooltip_text = p.power_def().desc
	_speed_label.text = "Zeit %02d:%02d   Truppen %d/%d   Esc: Menü" % [int(game.time) / 60, int(game.time) % 60, p.army_size(), Defs.UNIT_LIMIT]

# ------------------------------------------------------------ Pause und Ergebnis

func _unpause() -> void:
	game.halted = false
	get_tree().paused = false
	_pause.visible = false

func toggle_pause() -> void:
	if game.over: return
	game.halted = not game.halted
	get_tree().paused = game.halted
	_pause.visible = game.halted

func show_result(won: bool) -> void:
	if game.human == null: return
	Engine.time_scale = 1.0
	var v: VBoxContainer = _result.get_child(0)
	v.get_child(0).text = "SIEG" if won else "NIEDERLAGE"
	v.get_child(0).add_theme_color_override("font_color", Color(0.5, 1, 0.55) if won else Color(1, 0.4, 0.3))
	var s := "%-22s%8s%8s%8s%9s\n" % ["", "gebaut", "verloren", "Siege", "Glyphit"]
	for p in game.players:
		s += "%-22s%8d%8d%8d%9d\n" % [p.name.left(21), p.stats.built, p.stats.lost, p.stats.killed + p.stats.razed, int(p.stats.mined)]
	v.add_child(UiKit.label("Dauer %02d:%02d\n\n%s" % [int(game.time) / 60, int(game.time) % 60, s], 14))
	if won: v.add_child(UiKit.button("Weiter", func(): leave.emit()))
	else:
		v.add_child(UiKit.button("Noch einmal", func(): restart.emit()))
		v.add_child(UiKit.button("Zum Hauptmenü", func(): leave.emit()))
	_result.visible = true
