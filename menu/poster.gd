class_name Poster
extends TextureRect
## Myroslava at the right side of the main menu, from tools/poster/. The picture stands on the lower edge
## of the screen and is as high as the screen, but never wider than a part of it, because the title and
## the entries stand beside it. It comes slowly out of the dark in which the app begins.

@export var coming_s: float = 1.6
@export_range(0.0, 1.0) var widest: float = 0.56
## The share of its height over which it comes out of the dark if it does not reach the upper edge.
@export_range(0.0, 1.0) var top_until: float = 0.12


func _ready() -> void:
	(get_parent() as Control).resized.connect(_place)
	_place()
	create_tween().tween_property(material, "shader_parameter/shown", 1.0, coming_s).set_trans(Tween.TRANS_SINE)


func _place() -> void:
	var room: Vector2 = (get_parent() as Control).size
	var picture: Vector2 = texture.get_size()
	size = picture * minf(room.y / picture.y, room.x * widest / picture.x)
	position = room - size
	# Where the picture ends below the upper edge of the screen, its own upper edge must not be seen.
	material.set_shader_parameter(&"top_until", 0.0 if size.y >= room.y - 1.0 else top_until)
