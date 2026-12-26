extends Node
## Single source of truth for the water level. Every other module learns about the
## water from the signals below and never stores or computes the height itself.
##
## One height holds for the whole level, until the player has chosen. Then the hole in the dam tears
## further open, and the sluice hall fills far above the rest of the level: over its platform and
## the room of Ostap, up to below the landing of its stairs. As long as air can pass through the mouth of the passage
## that leads out of it, both have the same height. Later the passage is full and lets less out than
## comes in. The hall stays full for the rest of the game, whatever the water does elsewhere.
##
## So whoever can be in the sluice hall asks for the height at a place, get_height_at(). SluiceRooms, a
## node of zone 6, tells where that hall is.

## Fires when a transition starts and carries the state the water is moving to.
signal water_state_changed(state: State)
## Fires on every physics tick while the water moves. Metres above the working level.
signal water_level_changed(height: float)
## The same for the sluice hall, also while it has the height of the whole level.
signal sluice_level_changed(height: float)

enum State { DROUGHT, WORKING, SURGE }

const BALANCE: Balance = preload("res://data/balance.tres")
## The stages of the story that move the water. The others go on with the water of the one before.
const STAGE_STATES: Dictionary[int, State] = {3: State.DROUGHT, 5: State.SURGE}

var _state: State = State.WORKING
var _height: float = BALANCE.water_level_working_m
var _from_height: float = _height
var _elapsed_s: float = 0.0
var _moving: bool = false

## The rooms of the sluice hall, global, and how high its passage to the rest of the level is.
var _sluice_rooms: Array[AABB] = []
var _mouth_top_m: float = -INF
var _sluice_height: float = _height
## Seconds since the choice, or less than zero before it, and the height at that moment.
var _flood_s: float = -1.0
var _flood_from_m: float = 0.0
## The passage has been full since the choice, so the sluice hall has a height of its own.
var _is_apart: bool = false


func _ready() -> void:
	QuestState.stage_changed.connect(_on_stage_changed)
	QuestState.choice_made.connect(_on_choice_made)


func _physics_process(delta: float) -> void:
	advance(delta)


## The state the water is in or is moving to.
func get_state() -> State:
	return _state


## The current height, for a module that starts after the last signal. In the sluice hall ask for
## get_height_at().
func get_height() -> float:
	return _height


## The current height at a place, global: in the sluice hall it can be another one.
func get_height_at(place: Vector3) -> float:
	if _sluice_height == _height:
		return _height
	for room: AABB in _sluice_rooms:
		if room.has_point(place):
			return _sluice_height
	return _height


func get_sluice_height() -> float:
	return _sluice_height


## Whether the sluice hall fills now, higher than the rest of the level.
func is_sluice_filling() -> bool:
	return _is_apart and _sluice_height < BALANCE.sluice_flood_full_m


## Zone 6 tells where its hall is, and how high the mouth of the passage out of it is.
func set_sluice(rooms: Array[AABB], mouth_top_m: float) -> void:
	_sluice_rooms = rooms
	_mouth_top_m = mouth_top_m


func get_sluice_rooms() -> Array[AABB]:
	return _sluice_rooms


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


## Puts the water at a state's level at once, for loading a save and for tools. After the choice the
## sluice hall is full then.
func set_state_immediately(state: State) -> void:
	# Listeners expect a transition that has begun to go on, so its end counts as a change.
	var changed: bool = state != _state or _moving
	_state = state
	_height = level_of(state)
	_moving = false
	_flood_s = -1.0
	_is_apart = not QuestState.get_choice().is_empty()
	_sluice_height = maxf(BALANCE.sluice_flood_full_m, _height) if _is_apart else _height
	if changed:
		water_state_changed.emit(_state)
	water_level_changed.emit(_height)
	sluice_level_changed.emit(_sluice_height)


func level_of(state: State) -> float:
	match state:
		State.DROUGHT:
			return BALANCE.water_level_drought_m
		State.SURGE:
			return BALANCE.water_level_surge_m
		_:
			return BALANCE.water_level_working_m


## Moves the transition and the flood forward. Called every physics tick; tests call it directly.
func advance(delta: float) -> void:
	var has_moved: bool = _moving
	if _moving:
		_go_on_moving(delta)
	var sluice_was_m: float = _sluice_height
	_fill_sluice(delta)
	# Both heights are up to date before anybody hears of one.
	if has_moved:
		water_level_changed.emit(_height)
	if _sluice_height != sluice_was_m:
		sluice_level_changed.emit(_sluice_height)


func _go_on_moving(delta: float) -> void:
	_elapsed_s += delta
	var progress: float = clampf(_elapsed_s / BALANCE.water_transition_s, 0.0, 1.0)
	_height = lerpf(_from_height, level_of(_state), progress)
	if progress >= 1.0:
		# lerpf can end beside its target in the last digit.
		_height = level_of(_state)
		_moving = false


func _fill_sluice(delta: float) -> void:
	if QuestState.get_choice().is_empty():
		# Another game has begun.
		_flood_s = -1.0
		_is_apart = false
	if _flood_s >= 0.0:
		_flood_s += delta
		_is_apart = _is_apart or _height >= _mouth_top_m
	if not _is_apart:
		_sluice_height = _height
	elif _flood_s >= 0.0:
		# It may be late, because until now the passage has let the water out. It catches up so slowly
		# that the surfaces on both sides of the mouth part only when that is well under water.
		var wanted_m: float = maxf(_flood_at(_flood_s), _height)
		_sluice_height = maxf(move_toward(_sluice_height, wanted_m, BALANCE.sluice_flood_m_s * delta), _height)
		if _sluice_height >= BALANCE.sluice_flood_full_m:
			_flood_s = -1.0


## The height so long after the choice if nothing held it up: first to the floor of the platform and
## of the room of Ostap, and from there to the end.
func _flood_at(since_choice_s: float) -> float:
	if since_choice_s <= BALANCE.sluice_flood_deck_s:
		return lerpf(_flood_from_m, BALANCE.sluice_flood_deck_m, since_choice_s / BALANCE.sluice_flood_deck_s)
	var share: float = inverse_lerp(BALANCE.sluice_flood_deck_s, BALANCE.sluice_flood_full_s, since_choice_s)
	return lerpf(BALANCE.sluice_flood_deck_m, BALANCE.sluice_flood_full_m, minf(share, 1.0))


func _on_stage_changed(stage: int) -> void:
	if STAGE_STATES.has(stage):
		request_state(STAGE_STATES[stage])


func _on_choice_made(_choice: StringName) -> void:
	_flood_s = 0.0
	_flood_from_m = _height
