class_name Characters
extends Node3D
## The named characters of the level and the guard of the footbridge. Reports what their scripts
## cost as the monitor MONITOR, in microseconds since the start of the app, for the limit "Crowd and
## enemies" of Architecture.md.

const MONITOR: StringName = &"poltva/characters_usec"

var _has_monitor: bool = false


func _enter_tree() -> void:
	if not Performance.has_custom_monitor(MONITOR):
		Performance.add_custom_monitor(MONITOR, get_used_usec)
		_has_monitor = true


func _exit_tree() -> void:
	if _has_monitor:
		Performance.remove_custom_monitor(MONITOR)
		_has_monitor = false


## What the characters have used so far, with their conversations and the movement of their bodies.
func get_used_usec() -> int:
	return Character.get_used_usec()
