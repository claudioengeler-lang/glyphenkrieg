class_name GlyphAtlas
extends SubViewport
## Zeichnet alle Zeichen einmal nebeneinander in eine Textur.
## Der ASCII-Shader schneidet daraus pro Bildschirmzelle das passende Zeichen aus.

## Helligkeits-Rampe von dunkel nach hell, danach 4 Kanten-Zeichen.
const RAMP := " .:-=+*#%@"
const EDGES := "|\\-/"

@export var cell := Vector2i(18, 30)   # Aufloesung pro Zeichen im Atlas (2x Bildschirmzelle)
@export var font_size := 26

func _init() -> void:
	transparent_bg = true
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS

func _ready() -> void:
	var glyphs := glyph_string()
	size = Vector2i(cell.x * glyphs.length(), cell.y)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Mono", "Consolas", "Courier New", "monospace"])
	font.font_weight = 700
	for i in glyphs.length():
		var l := Label.new()
		l.text = glyphs[i]
		l.position = Vector2(i * cell.x, 0)
		l.size = Vector2(cell)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", font_size)
		l.add_theme_color_override("font_color", Color.WHITE)
		add_child(l)

static func glyph_string() -> String:
	return RAMP + EDGES

static func ramp_count() -> int:
	return RAMP.length()
