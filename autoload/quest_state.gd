extends Node
## What has happened in the level so far. In this first form: the last checkpoint, kept in
## memory only, and the clock of the bell that Ostap rings during the drought.

## The bell begins to ring and drowns out everything for "duration" seconds.
signal bell_rang(duration: float)
## The player has come to a new checkpoint, at the beginning of a stage from 1 to 5.
signal checkpoint_reached(stage: int)
## After a failure everything goes back to the last checkpoint. The water already stands there
## as it did then. The player goes to the place, the enemies go back to where they began.
signal checkpoint_restored(stage: int, place: Transform3D)
## The player has learned something. The names of the facts are in data/talks.json.
signal fact_learned(fact: StringName)

const BALANCE: Balance = preload("res://data/balance.tres")

var _stage: int = 1
var _place: Transform3D = Transform3D.IDENTITY
var _water: WaterSystem.State = WaterSystem.State.WORKING
var _until_ring_s: float = BALANCE.bell_interval_s
## What the player knows. A failure does not take it away.
var _facts: Array[StringName] = []
## The water is being put back after a failure, and the player is still where she failed.
var _is_restoring: bool = false


func _ready() -> void:
	WaterSystem.water_state_changed.connect(_on_water_state_changed)


func _physics_process(delta: float) -> void:
	if WaterSystem.get_state() != WaterSystem.State.DROUGHT:
		return
	_until_ring_s -= delta
	if _until_ring_s <= 0.0:
		_until_ring_s += BALANCE.bell_interval_s
		ring_bell()


## The level begins: everything from before is forgotten. The player calls this.
func start_level(place: Transform3D) -> void:
	_until_ring_s = BALANCE.bell_interval_s
	_facts.clear()
	set_checkpoint(1, place)


## The bell rings now, in any water state. The rhythm of the drought goes on as if it had not.
func ring_bell() -> void:
	bell_rang.emit(BALANCE.bell_mask_s)


## The player knows this from now on. Learning it again changes nothing.
func learn(fact: StringName) -> void:
	if not knows(fact):
		_facts.append(fact)
		fact_learned.emit(fact)


func knows(fact: StringName) -> bool:
	return fact in _facts


func get_facts() -> Array[StringName]:
	return _facts.duplicate()


## The stage of the last checkpoint.
func get_stage() -> int:
	return _stage


## Called by the checkpoints of the level. One from an earlier stage, or the same one again,
## does not count, so nobody can heal by walking to and fro. Checkpoints call this only while
## the water stands still, because its state is kept together with the place.
func reach_checkpoint(stage: int, place: Transform3D) -> void:
	if stage > _stage and not _is_restoring:
		set_checkpoint(stage, place)
		checkpoint_reached.emit(stage)


## Makes this the place to return to, whatever the stage was. For the start and debug keys.
func set_checkpoint(stage: int, place: Transform3D) -> void:
	_stage = stage
	_place = place
	_water = WaterSystem.get_state()


## The player has failed: &"hits" or &"drowned". Sends everybody back to the last checkpoint.
func report_failure(_cause: StringName) -> void:
	# The water stands still from here on, and a checkpoint in which she has failed would take
	# her for somebody who has reached it.
	_is_restoring = true
	WaterSystem.set_state_immediately(_water)
	_is_restoring = false
	checkpoint_restored.emit(_stage, _place)


## The rhythm begins anew with every drought.
func _on_water_state_changed(state: WaterSystem.State) -> void:
	if state == WaterSystem.State.DROUGHT:
		_until_ring_s = BALANCE.bell_interval_s
