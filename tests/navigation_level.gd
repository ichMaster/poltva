extends Node3D
## A small level for the tests of the navigation, with every case the baker has to know.
##
## A canal with a bed at -1.45 and a pool of -3.2 at its +z end, an island and a boat.
##   +x  a quay at 0.3 with a rail on a part of its edge, a ramp down into the water, a pillar
##       with its top at 2.8, a gallery at 3.0 with rungs, a door and a drop, and a low room
##       that a surge fills up to its ceiling, with a gap into a second one
##   -x  a bank at 0.7, too high to climb out of the canal, and a deck that a surge raises
##       from 2.4 to 3.1

const LIFT_M: float = 0.7

@onready var _lift: Node3D = $Moving/Lift
@onready var _lift_low_y: float = _lift.position.y


func _ready() -> void:
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	_on_water_state_changed(WaterSystem.get_state())


func _on_water_state_changed(state: WaterSystem.State) -> void:
	_lift.position.y = _lift_low_y + (LIFT_M if state == WaterSystem.State.SURGE else 0.0)
