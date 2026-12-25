extends GutTest
## The level after it has left the tree while the water goes on. change_scene_to_file() takes it
## out at once and frees it some ticks later. Nobody in it may still answer to the water: outside
## the tree there are no places, no cameras and no sounds, and the engine writes an error each time.

const GAME: PackedScene = preload("res://level/game.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const STEP_S: float = 1.0

var _game: Node


func before_each() -> void:
	_game = GAME.instantiate()
	add_child(_game)
	await wait_physics_frames(3)
	# From here on the water moves only when a test moves it.
	WaterSystem.set_physics_process(false)


func after_each() -> void:
	_game.free()
	WaterSystem.set_physics_process(true)
	WaterSystem.set_state_immediately(WORKING)


func test_the_water_goes_on_after_the_level_has_left_the_tree(state: WaterSystem.State = use_parameters([SURGE, DROUGHT])) -> void:
	WaterSystem.request_state(state)
	_let_water_move(BALANCE.water_transition_s * 0.5)
	assert_eq(_scripts_with_errors(), {}, "in the tree")
	remove_child(_game)
	_let_water_move(BALANCE.water_transition_s)
	assert_false(WaterSystem.is_moving(), "the water has arrived")
	assert_eq(_scripts_with_errors(), {}, "outside the tree")


func test_the_water_turns_round_after_the_level_has_left_the_tree() -> void:
	WaterSystem.request_state(SURGE)
	_let_water_move(BALANCE.water_transition_s * 0.5)
	remove_child(_game)
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE, WORKING]:
		WaterSystem.request_state(state)
		_let_water_move(BALANCE.water_transition_s)
	for state: WaterSystem.State in [SURGE, DROUGHT, WORKING]:
		WaterSystem.set_state_immediately(state)
	assert_eq(_scripts_with_errors(), {})


func _let_water_move(seconds: float) -> void:
	for step: int in ceili(seconds / STEP_S):
		WaterSystem.advance(STEP_S)


## The scripts of the game in which the engine has met an error so far, with the number of errors.
func _scripts_with_errors() -> Dictionary[String, int]:
	var counts: Dictionary[String, int] = {}
	for error: GutTrackedError in get_errors():
		var script: String = _script_of(error)
		counts[script] = counts.get(script, 0) + 1
	return counts


## The innermost script in which an error happened.
func _script_of(error: GutTrackedError) -> String:
	for trace: ScriptBacktrace in error.backtrace:
		if trace.get_frame_count() > 0:
			return trace.get_frame_file(0)
	return error.file
