class_name LoadingCurtain
extends CanvasLayer
## The picture of the loading screen: dark, with water that rises as the game is loaded. It lies
## over everything, also over the game that already stands behind it, until it is lifted.

## Between two dots after the word.
const DOT_S: float = 0.35
const DOTS: int = 3
const WORD: StringName = &"MENU_LOADING"
const LEVEL: StringName = &"level"

## The water comes most of its way to a new height within this time.
@export var rising_s: float = 0.6
## The picture gives way to the game within this time.
@export var lifting_s: float = 0.7
## The text about the accent stands at least this long, because a fast Mac loads the game sooner than
## anybody can read it.
@export var reading_s: float = 5.0

## How far the loading is, from 0 to 1.
var progress: float = 0.0

var _passed_s: float = 0.0
var _began_usec: int = Time.get_ticks_usec()
var _shown: float = 0.0

@onready var _picture: Control = $Picture
@onready var _word: Label = %Word
@onready var _accent: Label = %Accent
@onready var _water: ShaderMaterial = (%Water as ColorRect).material


func _ready() -> void:
	Settings.changed.connect(_write_texts)
	_write_texts()


func _process(delta: float) -> void:
	_passed_s += delta
	_word.visible_characters = _word.text.length() - DOTS + int(_passed_s / DOT_S) % (DOTS + 1)
	_shown = lerpf(progress, _shown, exp(-delta / rising_s))
	_water.set_shader_parameter(LEVEL, _shown)


## The word ends with "…", which is one sign. Written as three, the dots come one by one.
##
## Before the first voice is heard, the English version says that its accent is intentional. Whoever
## goes on with a saved game knows the voices already.
func _write_texts() -> void:
	_word.text = tr(WORD).replace("…", ".".repeat(DOTS))
	_accent.visible = App.is_new_game and Settings.language == "en"


## Whether nobody has to wait for a text on this picture any more.
func is_read() -> bool:
	return not _accent.visible or Time.get_ticks_usec() - _began_usec >= int(reading_s * 1000000.0)


## Lets the game be seen. The curtain leaves the loading screen for that and removes itself.
func lift() -> void:
	reparent(get_tree().root)
	create_tween().tween_property(_picture, ^"modulate:a", 0.0, lifting_s).finished.connect(queue_free)
