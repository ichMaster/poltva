class_name Bell
extends Node3D
## The sound of the bell in zone 4. It is heard through the whole level and grows louder on the
## way to it. The bell itself is a part of the zone scene; this node only stands where it hangs.
##
## The loudness is set in the scene. It falls by 6 dB with each doubling of the distance beyond
## unit_size, and max_distance is 0, which means that the sound has no limit.
##
## The ring drowns out other noises only for a while. The sound is gone at that moment too,
## although a bell would ring on: the player has to hear when a step can be heard again.

const SILENT_DB: float = -60.0

## So long before the end of the ring the sound begins to die away.
@export var fade_s: float = 1.0

var _left_s: float = 0.0

@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _volume_db: float = _sound.volume_db


func _ready() -> void:
	_sound.stream = Sounds.of(&"bell")
	QuestState.bell_rang.connect(_on_bell_rang)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_left_s -= delta
	_sound.volume_db = lerpf(SILENT_DB, _volume_db, clampf(_left_s / fade_s, 0.0, 1.0))
	if _left_s <= 0.0:
		_sound.stop()
		set_physics_process(false)


## A ring before the last one has died away does not cut it off: the player has two voices.
func _on_bell_rang(duration: float) -> void:
	if not is_inside_tree():
		return
	_left_s = maxf(_left_s, duration)
	_sound.volume_db = _volume_db
	set_physics_process(true)
	if _sound.stream != null:
		_sound.play()
