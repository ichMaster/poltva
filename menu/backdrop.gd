extends TextureRect
## The picture behind the main menu. It comes slowly out of the dark in which the app begins, so
## that nothing flashes when the window opens.

@export var coming_s: float = 1.6


func _ready() -> void:
	create_tween().tween_property(material, "shader_parameter/shown", 1.0, coming_s).set_trans(Tween.TRANS_SINE)
