extends Node
## The one channel for sounds that matter to the game: whoever makes a noise reports it here,
## and whoever can hear listens to the signal. While the bell rings nothing gets through.
## What the player hears from the loudspeakers has nothing to do with it.

## "radius" is how far the noise is heard, in metres. "source" says what it was, such as
## &"player_step".
signal noise_emitted(position: Vector3, radius: float, source: StringName)

var _masked_s: float = 0.0


func _ready() -> void:
	QuestState.bell_rang.connect(_on_bell_rang)


func _physics_process(delta: float) -> void:
	_masked_s = maxf(_masked_s - delta, 0.0)
	if is_zero_approx(_masked_s):
		# What rounding leaves after some hundred ticks would mask one tick more.
		_masked_s = 0.0


## Whoever makes a noise calls this, once per sound.
func emit_noise(position: Vector3, radius: float, source: StringName) -> void:
	if not is_masked():
		noise_emitted.emit(position, radius, source)


## Whether the bell drowns out everything now.
func is_masked() -> bool:
	return _masked_s > 0.0


func _on_bell_rang(duration: float) -> void:
	_masked_s = maxf(_masked_s, duration)
