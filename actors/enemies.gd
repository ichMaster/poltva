class_name Enemies
extends Node3D
## All enemies of the level. Reports what their scripts cost as the monitor MONITOR, in
## microseconds per physics tick, for the limit "Crowd and enemies" of Architecture.md.

const MONITOR: StringName = &"poltva/enemies_usec"
## After all enemies and everything else in the tick.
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
	_used_usec = Enemy.take_used_usec()


## What the enemies used since the tick before, with the drawing of their bodies.
func get_used_usec() -> int:
	return _used_usec
