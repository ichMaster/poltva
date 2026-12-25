extends Node
## Single source of truth for the water level. Every other module learns about the
## water from the two signals below and never stores or computes the height itself.

## Fires when a transition starts and carries the state the water is moving to.
signal water_state_changed(state: State)
## Fires on every physics tick while the water moves. Metres above the working level.
signal water_level_changed(height: float)

enum State { DROUGHT, WORKING, SURGE }

const BALANCE: Balance = preload("res://data/balance.tres")
## The stages of the story that move the water. The others go on with the water of the one before.
const STAGE_STATES: Dictionary[int, State] = {3: State.DROUGHT, 5: State.SURGE}

var _state: State = State.WORKING
var _height: float = BALANCE.water_level_working_m
var _from_height: float = _height
var _elapsed_s: float = 0.0
var _moving: bool = false


func _ready() -> void:
	QuestState.stage_changed.connect(_on_stage_changed)


func _physics_process(delta: float) -> void:
	advance(delta)


## The state the water is in or is moving to.
func get_state() -> State:
	return _state


## The current height, for a module that starts after the last signal.
func get_height() -> float:
	return _height


func is_moving() -> bool:
	return _moving


## Seconds until the water stands still, or 0 if it does.
func get_time_left() -> float:
	return maxf(BALANCE.water_transition_s - _elapsed_s, 0.0) if _moving else 0.0


## Starts a transition from the current height. A request during a transition redirects
## the water and takes the full transition time again. A repeated request does nothing.
func request_state(state: State) -> void:
	if state == _state:
		return
	_state = state
	_from_height = _height
	_elapsed_s = 0.0
	_moving = true
	water_state_changed.emit(_state)


## Puts the water at a state's level at once, for loading a save and for tools.
func set_state_immediately(state: State) -> void:
	# Listeners expect a transition that has begun to go on, so its end counts as a change.
	var changed: bool = state != _state or _moving
	_state = state
	_height = level_of(state)
	_moving = false
	if changed:
		water_state_changed.emit(_state)
	water_level_changed.emit(_height)


func level_of(state: State) -> float:
	match state:
		State.DROUGHT:
			return BALANCE.water_level_drought_m
		State.SURGE:
			return BALANCE.water_level_surge_m
		_:
			return BALANCE.water_level_working_m


## Moves the transition forward. Called every physics tick; tests call it directly.
func advance(delta: float) -> void:
	if not _moving:
		return
	_elapsed_s += delta
	var progress: float = clampf(_elapsed_s / BALANCE.water_transition_s, 0.0, 1.0)
	_height = lerpf(_from_height, level_of(_state), progress)
	if progress >= 1.0:
		# lerpf can end beside its target in the last digit.
		_height = level_of(_state)
		_moving = false
	water_level_changed.emit(_height)


func _on_stage_changed(stage: int) -> void:
	if STAGE_STATES.has(stage):
		request_state(STAGE_STATES[stage])
