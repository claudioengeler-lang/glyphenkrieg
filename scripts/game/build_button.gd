class_name BuildButton
extends Control
## Ein Feld der Bauleiste: Bild, Preis, Fortschritt und Anzahl in der Warteschlange.

var hud: Hud
var key := ""
var _hover := false

func _init() -> void:
	custom_minimum_size = Vector2(66, 60)
	mouse_entered.connect(func(): _hover = true; hud.show_tip(key))
	mouse_exited.connect(func(): _hover = false; hud.hide_tip(key))

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_LEFT: hud.build_clicked(key, 5 if ev.shift_pressed else 1)
		elif ev.button_index == MOUSE_BUTTON_RIGHT: hud.build_cancelled(key)
		accept_event()

func _process(_d: float) -> void:
	if is_visible_in_tree(): queue_redraw()

func _draw() -> void:
	var p := hud.game.human
	var d := Defs.get_def(key)
	var tab := Defs.tab_of(key)
	var n := p.queued(key)
	var is_ready: bool = p.ready.get(tab, "") == key
	var q: Array = p.queues[tab]
	var active: bool = not q.is_empty() and q[0].key == key and not is_ready
	var blocked := p.why_not(key) != "" and n == 0
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.09, 0.095, 0.12))
	var tex = hud.icons.textures.get(key)
	if tex:
		draw_texture_rect(tex, Rect2(0, -2, size.x, size.x * 104.0 / 132.0), false, Color(0.32, 0.32, 0.35) if blocked else Color.WHITE)
	else:
		var ch: String = d.get("icon", d.name.left(2))
		draw_string(UiKit.font(), Vector2(0, 34), ch, HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, UiKit.DIM if blocked else p.color)
	if active:
		var f := p.progress(tab)
		draw_rect(Rect2(0, 0, size.x, size.y * (1.0 - f)), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(0, size.y - 15, size.x * f, 2), p.color)
	draw_rect(Rect2(0, size.y - 13, size.x, 13), Color(0, 0, 0, 0.72))
	draw_string(UiKit.font(), Vector2(0, size.y - 3), "FERTIG" if is_ready else str(d.cost), HORIZONTAL_ALIGNMENT_CENTER, size.x, 11,
		Color(0.5, 1, 0.55) if is_ready else (UiKit.DIM if blocked else (UiKit.AMBER if p.credits >= d.cost else Color(1, 0.5, 0.35))))
	if n > 1 or (n == 1 and not active and not is_ready):
		draw_rect(Rect2(size.x - 18, 0, 18, 16), Color(0, 0, 0, 0.75))
		draw_string(UiKit.font(), Vector2(size.x - 18, 12), str(n), HORIZONTAL_ALIGNMENT_CENTER, 18, 12, Color.WHITE)
	var line := UiKit.LINE
	if is_ready: line = Color(0.4, 1, 0.5) if int(Time.get_ticks_msec() / 350) % 2 else Color.WHITE
	elif _hover: line = UiKit.AMBER
	draw_rect(r, line, false, 2.0 if is_ready or _hover else 1.0)
