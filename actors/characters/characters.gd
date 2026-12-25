class_name Characters
extends Node3D
## The named characters of the level and the guard of the footbridge. Reports what their scripts
## cost as the monitor MONITOR, in microseconds per physics tick, for the limit "Crowd and
## enemies" of Architecture.md.

const MONITOR: StringName = &"poltva/characters_usec"
## After all characters and everything else in the tick.
const LAST: int = 1000

var _used_usec: int = 0
var _has_monitor: bool = false


func _enter_tree() -> void:
	process_physics_priority = LAST
	if not Performance.has_custom_monitor(MONITOR):
		Performance.add_custom_monitor(MONITOR, get_used_usec)
		_has_monitor = true


func _exit_tree() -> void:
	if _has_monitor:
		Performance.remove_custom_monitor(MONITOR)
		_has_monitor = false


func _physics_process(_delta: float) -> void:
	_used_usec = Character.take_used_usec()


## What the characters used since the tick before, with their conversations and the drawing of
## their bodies.
func get_used_usec() -> int:
	return _used_usec
