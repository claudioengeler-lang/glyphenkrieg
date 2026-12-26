extends TextureRect
## Zeigt ein Modellbild an, sobald es fertig fotografiert ist.

var icons: Icons
var key := ""

func _process(_d: float) -> void:
	if texture == null and is_instance_valid(icons) and icons.textures.has(key):
		texture = icons.textures[key]
