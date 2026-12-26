class_name Enemies
extends Node3D
## All enemies of the level. Reports what their scripts cost as the monitor MONITOR, in
## microseconds since the start of the app, for the limit "Crowd and enemies" of Architecture.md.

const MONITOR: StringName = &"poltva/enemies_usec"
const BALANCE: Balance = preload("res://data/balance.tres")

var _has_monitor: bool = false


func _enter_tree() -> void:
	if not Performance.has_custom_monitor(MONITOR):
		Performance.add_custom_monitor(MONITOR, get_used_usec)
		_has_monitor = true


func _ready() -> void:
	# More of them than the balance allows leave the level before it begins, the last ones first.
	for feeler: Node in get_children().filter(func(node: Node) -> bool: return node is Feeler).slice(BALANCE.feelers_in_level):
		feeler.queue_free()


func _exit_tree() -> void:
	if _has_monitor:
		Performance.remove_custom_monitor(MONITOR)
		_has_monitor = false


## What the enemies have used so far, with the movement of their bodies.
func get_used_usec() -> int:
	return Enemy.get_used_usec()
