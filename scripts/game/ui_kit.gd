class_name UiKit
extends RefCounted
## Gemeinsames Aussehen aller Menues: dunkle Flaechen, Rahmen aus Zeichen, eine Schrift.

const AMBER := Color(1.0, 0.72, 0.28)
const DIM := Color(0.62, 0.62, 0.66)
const PANEL := Color(0.035, 0.04, 0.055, 0.94)
const LINE := Color(0.42, 0.34, 0.2)

static var _font: SystemFont

static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["DejaVu Sans Mono", "Consolas", "Courier New", "monospace"])
	return _font

static func box(bg := PANEL, line := LINE, w := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = line
	s.set_border_width_all(w)
	s.set_content_margin_all(8)
	return s

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 14
	t.set_stylebox("panel", "Panel", box())
	t.set_stylebox("panel", "PanelContainer", box())
	for st in [["normal", Color(0.08, 0.085, 0.11), LINE], ["hover", Color(0.17, 0.14, 0.09), AMBER], ["pressed", Color(0.28, 0.2, 0.08), AMBER],
			["disabled", Color(0.05, 0.05, 0.06), Color(0.2, 0.2, 0.22)], ["focus", Color(0, 0, 0, 0), AMBER]]:
		t.set_stylebox(st[0], "Button", box(st[1], st[2]))
		t.set_stylebox(st[0], "OptionButton", box(st[1], st[2]))
	t.set_color("font_color", "Button", Color(0.92, 0.88, 0.8))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.4, 0.4, 0.43))
	t.set_color("font_color", "OptionButton", Color(0.92, 0.88, 0.8))
	t.set_stylebox("panel", "PopupMenu", box())
	return t

static func label(text: String, size := 14, c := Color(0.92, 0.9, 0.86)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(text: String, cb: Callable, size := 15) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(cb)
	return b
