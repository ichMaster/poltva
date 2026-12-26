class_name LoadingCurtain
extends CanvasLayer
## The picture of the loading screen: dark, with water that rises as the game is loaded. It lies
## over everything, also over the game that already stands behind it, until it is lifted.

## Between two dots after the word.
const DOT_S: float = 0.35
const DOTS: int = 3
const LEVEL: StringName = &"level"

## The water comes most of its way to a new height within this time.
@export var rising_s: float = 0.6
## The picture gives way to the game within this time.
@export var lifting_s: float = 0.7

## How far the loading is, from 0 to 1.
var progress: float = 0.0

var _passed_s: float = 0.0
var _shown: float = 0.0

@onready var _picture: Control = $Picture
@onready var _word: Label = %Word
@onready var _water: ShaderMaterial = (%Water as ColorRect).material


func _process(delta: float) -> void:
	_passed_s += delta
	_word.visible_characters = _word.text.length() - DOTS + int(_passed_s / DOT_S) % (DOTS + 1)
	_shown = lerpf(progress, _shown, exp(-delta / rising_s))
	_water.set_shader_parameter(LEVEL, _shown)


## Lets the game be seen. The curtain leaves the loading screen for that and removes itself.
func lift() -> void:
	reparent(get_tree().root)
	create_tween().tween_property(_picture, ^"modulate:a", 0.0, lifting_s).finished.connect(queue_free)
