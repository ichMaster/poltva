class_name OutletSound
extends Node3D
## What is heard where the canal leaves the station: water that is drawn through the bars of the
## outlet in zone 2. The node stands in the middle of the bars at the height of the working water, and
## the player is where the water runs through them.
##
## A drought leaves a thin stream, which sounds weaker and higher. A surge covers the whole mouth, and
## then only something dull is left. While somebody speaks, the sound steps back: at the footbridge
## the guard explains what she has to do. The loudness is set in the scene; the script only takes
## away from it.

const BALANCE: Balance = preload("res://data/balance.tres")

## What a drought and a surge take from the loudness.
@export var drought_db: float = -5.0
@export var surge_db: float = -9.0
## How much faster or slower the sound is played then.
@export_range(0.5, 2.0) var drought_pitch: float = 1.35
@export_range(0.5, 2.0) var surge_pitch: float = 0.7
## So high above the node the mouth ends. The sound of a surge comes from there.
@export var crown_m: float = 2.1
## While somebody tells the story, it steps back by this much, and so fast.
@export var under_voices_db: float = -6.0
@export var steps_back_db_s: float = 12.0

var _water_db: float = 0.0
var _voices_db: float = 0.0

@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _volume_db: float = _sound.volume_db
@onready var _pitch: float = _sound.pitch_scale


func _ready() -> void:
	_sound.stream = Sounds.of(&"outlet_draw")
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	_on_water_level_changed(WaterSystem.get_height())
	_sound.play()


func _physics_process(delta: float) -> void:
	var wanted_db: float = under_voices_db if VoicePlayer.is_talking() else 0.0
	_voices_db = move_toward(_voices_db, wanted_db, steps_back_db_s * delta)
	_sound.volume_db = _volume_db + _water_db + _voices_db


## The water goes on for some ticks after the level has left the tree, before it is freed.
func _on_water_level_changed(height: float) -> void:
	if not is_inside_tree():
		return
	var low: float = clampf(inverse_lerp(BALANCE.water_level_working_m, BALANCE.water_level_drought_m, height), 0.0, 1.0)
	var high: float = clampf(inverse_lerp(BALANCE.water_level_working_m, BALANCE.water_level_surge_m, height), 0.0, 1.0)
	_water_db = drought_db * low + surge_db * high
	_sound.pitch_scale = _pitch * lerpf(1.0, drought_pitch, low) * lerpf(1.0, surge_pitch, high)
	_sound.volume_db = _volume_db + _water_db + _voices_db
	_sound.global_position.y = minf(height, global_position.y + crown_m)
