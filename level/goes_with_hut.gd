class_name GoesWithHut
extends Node
## A thing that stands in the hut of Ostap and belongs to another scene, as his stool, which is with the
## characters. The scene of the level joins KeeperHut.washed_away to fall() and KeeperHut.gone_changed to
## set_gone(): the thing falls into the water with the floor under it, and in a loaded game it is gone at once.

@export var thing: Node3D

@export_group("Look")
## It stands for so long until the floor breaks away under it, and falls so far within the time after it.
@export var stands_for_s: float = 0.6
@export var falls_for_s: float = 0.8
@export var falls_m: Vector3 = Vector3(0.7, -3.6, 1.2)
@export var turns_deg: Vector3 = Vector3(110.0, 40.0, -50.0)

var _home: Transform3D
var _fall: Tween


## The hut may tell that it is gone before this node is ready.
func _enter_tree() -> void:
	_home = thing.transform


## The hut breaks now.
func fall() -> void:
	_stop()
	_fall = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_fall.tween_interval(stands_for_s)
	_fall.tween_method(_put, 0.0, 1.0, falls_for_s)
	_fall.tween_callback(thing.hide)


## After fall() it is still on its way.
func set_gone(is_gone: bool) -> void:
	if is_gone and _fall != null and _fall.is_running():
		return
	_stop()
	thing.transform = _home
	thing.reset_physics_interpolation()
	thing.visible = not is_gone


## Faster and faster downward, and at an even speed to the side.
func _put(share: float) -> void:
	var turned: Basis = Basis.from_euler(turns_deg * share * (PI / 180.0))
	var fallen_m: Vector3 = Vector3(falls_m.x * share, falls_m.y * share * share, falls_m.z * share)
	thing.transform = Transform3D(turned * _home.basis, _home.origin + fallen_m)


func _stop() -> void:
	if _fall != null:
		_fall.kill()
		_fall = null
