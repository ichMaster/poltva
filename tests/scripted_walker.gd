class_name ScriptedWalker
extends Node
## Walks the real Player along a route by pressing her keys and turning her view:
##   var walker: ScriptedWalker = add_child_autofree(ScriptedWalker.new(player))
##   var result: WalkResult = await walker.walk([WalkStep.to(a), WalkStep.climb_up(rungs)])
##   assert_true(result.is_ok(), result.describe())
## The walk ends with the last step or with the first one she cannot do. It runs in fast
## simulated time (see WalkClock).

## Every physics step, before the player moves. The walk waits for this signal and not for the
## one of the scene tree, so that it just ends when the walker is freed.
signal _stepped(delta: float)

## The step has failed when she comes no nearer to her target for this long.
const STUCK_S: float = 3.0
## By how much she has to come nearer within that time.
const PROGRESS_M: float = 0.1
## How long a key is held, or left alone, before the walker tries it again. Longer than she
## needs to crouch or to stand up.
const KEY_TICKS: int = 30
## The same for E, which has to do something within USE_S.
const USE_TICKS: int = 12
const USE_S: float = 2.0
## The time from one click of the right button to the next: a little longer than a blow lasts.
const STRIKE_TICKS: int = 54
## How far from the wall she turns to the rungs to walk against them.
const RUNGS_REACH_M: float = 1.2
const KEYS: Array[StringName] = [&"move_forward", &"move_back", &"run", &"crouch", &"interact"]

var _player: Player
var _result: WalkResult
var _clock: WalkClock = WalkClock.new()
## The outlines of the floors of all zones, by number.
var _floors: Dictionary[int, AABB] = {}
var _step_s: float = 0.0
## The least distance and the least difference in height to the target so far, and the time
## of the step at which one of them last became less.
var _nearest: Vector2
var _progress_at_s: float = 0.0
var _wants_crouch: bool = false
var _crouch_ticks: int = KEY_TICKS


func _init(player: Player) -> void:
	_player = player
	process_physics_priority = -1000


func _physics_process(delta: float) -> void:
	_stepped.emit(delta)


## Also when a test frees the walker in the middle of a walk.
func _exit_tree() -> void:
	_let_go()


func walk(route: Array[WalkStep]) -> WalkResult:
	_result = WalkResult.new()
	_find_floors()
	_wants_crouch = false
	_crouch_ticks = KEY_TICKS
	_clock.speed_up()
	await _stepped
	_result.lowest = _player.global_position
	_result.highest = _player.global_position
	_record(0.0)
	for index: int in route.size():
		var step: WalkStep = route[index]
		_step_s = 0.0
		_progress_at_s = 0.0
		_nearest = Vector2(INF, INF)
		_result.problem = await _do(step)
		_result.step_seconds.append(_step_s)
		if not _result.is_ok():
			_result.failed_step = index
			_result.failed_step_name = step.name
			break
	_let_go()
	# The test goes on from the signal of the tree. During one of its own signals the walker
	# could not be freed.
	await get_tree().physics_frame
	return _result


func _let_go() -> void:
	for key: StringName in KEYS:
		Input.action_release(key)
	_clock.restore()


func _do(step: WalkStep) -> String:
	match step.kind:
		WalkStep.Kind.GO:
			return await _go(step)
		WalkStep.Kind.CLIMB_UP:
			return await _climb_up(step)
		WalkStep.Kind.CLIMB_DOWN:
			return await _climb_down(step)
		WalkStep.Kind.USE:
			return await _use(step) if not step.condition.is_valid() else await _keep_using(step)
		WalkStep.Kind.STRIKE:
			return await _keep_striking(step)
		_:
			return await _wait(step)


func _go(step: WalkStep) -> String:
	_result.target = step.target
	_wants_crouch = step.gait == WalkStep.Gait.CROUCH
	var limit_s: float = step.limit_s if step.limit_s > 0.0 else 10.0 + _distance_to(step.target) * 2.0
	while true:
		var distance: float = _distance_to(step.target)
		var too_high: float = _player.global_position.y - step.target.y
		if distance <= step.tolerance_m and absf(too_high) <= step.height_tolerance_m:
			return ""
		if _player.get_motion() == Player.Motion.CLIMB:
			return "she took hold of rungs on the way"
		if _is_stuck(distance, absf(too_high)):
			if distance <= step.tolerance_m:
				return "she is at the place, but %.2f m too %s" % [absf(too_high), "high" if too_high > 0.0 else "low"]
			if _wants_crouch and not _player.is_crouching() and _player.get_motion() == Player.Motion.WALK:
				return "she does not crouch"
			return "stuck, %.2f m from the target" % distance
		if _step_s >= limit_s:
			return "still %.2f m from the target at the time limit" % distance
		_head_for(step.target, step.gait == WalkStep.Gait.RUN)
		await _tick()
	return ""


func _climb_up(step: WalkStep) -> String:
	var rungs: Rungs = step.rungs
	_result.target = rungs.get_landing()
	_wants_crouch = false
	var limit_s: float = _climbing_limit(step)
	while true:
		var feet: Vector3 = _player.global_position
		var local: Vector3 = rungs.to_local(feet)
		var to_go: float = rungs.height - local.y
		var is_climbing: bool = _player.get_motion() == Player.Motion.CLIMB
		# Behind the edge and on its level. Over a low edge a swimmer may climb without rungs.
		if not is_climbing and absf(to_go) < 0.35 and local.z < -rungs.lean:
			return ""
		var on_the_way: Vector3 = rungs.climber_at(clampf(local.y, 0.0, rungs.height))
		if _is_stuck(_distance_to(on_the_way), absf(to_go)):
			return "stuck, %.2f m below the top of the rungs" % to_go
		if _step_s >= limit_s:
			return "still %.2f m below the top of the rungs at the time limit" % to_go
		if is_climbing:
			_hold([&"move_forward"])
		elif absf(local.x) < rungs.width * 0.5 and rungs.to_local(on_the_way).z - 0.3 < local.z and local.z < RUNGS_REACH_M:
			_head_for(on_the_way + rungs.get_forward())
		else:
			_head_for(on_the_way - rungs.get_forward() * 0.25)
		await _tick()
	return ""


func _climb_down(step: WalkStep) -> String:
	var rungs: Rungs = step.rungs
	var landing: Vector3 = rungs.get_landing()
	_result.target = rungs.climber_at(0.0)
	_wants_crouch = false
	var limit_s: float = _climbing_limit(step)
	# On the rungs already: S leads down. From the edge W does, as long as it stays pressed.
	var down: StringName = &"move_back" if _player.get_motion() == Player.Motion.CLIMB else &"move_forward"
	var was_at_edge: bool = false
	var has_climbed: bool = false
	while true:
		var up: float = rungs.to_local(_player.global_position).y
		if _player.get_motion() == Player.Motion.CLIMB:
			has_climbed = true
		elif has_climbed and (_player.get_motion() == Player.Motion.SWIM or up < 0.35):
			return ""
		elif not has_climbed and up < rungs.height - 1.0:
			return "she is %.2f m below the top without holding the rungs" % (rungs.height - up)
		was_at_edge = was_at_edge or _distance_to(landing) < WalkStep.TOLERANCE_M
		if _is_stuck(0.0 if was_at_edge else _distance_to(landing), maxf(up, 0.0)):
			return "stuck, %.2f m above the foot of the rungs" % up
		if _step_s >= limit_s:
			return "still %.2f m above the foot of the rungs at the time limit" % up
		if has_climbed:
			_hold([down])
		elif was_at_edge:
			_head_for(rungs.climber_at(rungs.height) - rungs.get_forward())
		else:
			_head_for(landing)
		await _tick()
	return ""


func _climbing_limit(step: WalkStep) -> float:
	if step.limit_s > 0.0:
		return step.limit_s
	return 10.0 + (_distance_to(step.rungs.global_position) + step.rungs.height) * 2.0


func _use(step: WalkStep) -> String:
	var uses: Array[Node3D] = []
	var count_use: Callable = func(user: Node3D) -> void: uses.append(user)
	step.thing.used.connect(count_use)
	var limit_s: float = step.limit_s if step.limit_s > 0.0 else USE_S
	var ticks: int = 0
	while uses.is_empty() and _step_s < limit_s:
		_result.target = step.thing.global_position
		_look_at(step.thing.global_position)
		# First only a look, so that she notices the thing. Then E, again and again.
		var keys: Array[StringName] = []
		if ticks % (2 * USE_TICKS) >= USE_TICKS:
			keys.append(&"interact")
		ticks += 1
		_hold(keys)
		await _tick()
	step.thing.used.disconnect(count_use)
	if uses.is_empty():
		return "E did nothing, %.2f m from her eyes" % _player.get_eyes().distance_to(step.thing.global_position)
	return "" if uses == [_player] else "used by %s" % [uses]


func _keep_using(step: WalkStep) -> String:
	_result.target = step.thing.global_position
	while not step.condition.call():
		if _step_s >= step.limit_s:
			return "E was held in vain, %.2f m from her eyes" % _player.get_eyes().distance_to(step.thing.global_position)
		_look_at(step.thing.global_position)
		var keys: Array[StringName] = []
		if _step_s >= USE_TICKS / 60.0:
			keys.append(&"interact")
		_hold(keys)
		await _tick()
	return ""


func _keep_striking(step: WalkStep) -> String:
	_result.target = step.target
	var ticks: int = 0
	while not step.condition.call():
		if _step_s >= step.limit_s:
			return "her blows did nothing, %.2f m from her eyes" % _player.get_eyes().distance_to(step.target)
		_look_at(step.target)
		_hold([])
		if ticks % STRIKE_TICKS == USE_TICKS:
			_click_to_strike()
		ticks += 1
		await _tick()
	return ""


func _wait(step: WalkStep) -> String:
	_result.target = _player.global_position
	while true:
		if step.condition.is_valid():
			if step.condition.call():
				return ""
		elif _step_s >= step.wait_s:
			return ""
		if _step_s >= step.limit_s:
			return "the condition was not met at the time limit"
		_hold([])
		await _tick()
	return ""


## Lets her move for one physics step with the keys as they are now.
func _tick() -> void:
	var delta: float = await _stepped
	_step_s += delta
	_record(delta)


func _record(delta: float) -> void:
	var feet: Vector3 = _player.global_position
	_result.seconds += delta
	_result.position = feet
	_result.motion = _player.get_motion()
	if _result.motions.is_empty() or _result.motions[-1] != _result.motion:
		_result.motions.append(_result.motion)
	if feet.y < _result.lowest.y:
		_result.lowest = feet
	if feet.y > _result.highest.y:
		_result.highest = feet
	if _player.is_under_water():
		_result.under_water_s += delta
	var zone: int = _zone_at(feet)
	if zone != 0 and (_result.zones.is_empty() or _result.zones[-1] != zone):
		_result.zones.append(zone)


func _find_floors() -> void:
	_floors.clear()
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		var zone: Zone = node as Zone
		var bounds: AABB = zone.get_floor_bounds()
		if bounds.has_volume():
			_floors[zone.number] = bounds


## The zone whose floor lies below a place, or 0. Where floors of several zones lie one above
## the other, it is the highest one that is not above the feet.
func _zone_at(feet: Vector3) -> int:
	var found: int = 0
	for number: int in _floors:
		var bounds: AABB = _floors[number]
		if feet.x < bounds.position.x or feet.x > bounds.end.x or feet.z < bounds.position.z or feet.z > bounds.end.z:
			continue
		if feet.y < bounds.position.y - 0.05:
			continue
		if found == 0 or bounds.position.y > _floors[found].position.y:
			found = number
	return found


func _distance_to(point: Vector3) -> float:
	var way: Vector3 = point - _player.global_position
	return Vector2(way.x, way.z).length()


## Whether neither the distance nor the difference in height has become less for a while.
func _is_stuck(distance: float, height: float) -> bool:
	if distance < _nearest.x - PROGRESS_M:
		_nearest.x = distance
		_progress_at_s = _step_s
	if height < _nearest.y - PROGRESS_M:
		_nearest.y = height
		_progress_at_s = _step_s
	return _step_s - _progress_at_s >= STUCK_S


func _head_for(point: Vector3, running: bool = false) -> void:
	var way: Vector3 = point - _player.global_position
	var keys: Array[StringName] = []
	# Right above or below the point there is no direction to walk in.
	if Vector2(way.x, way.z).length() > 0.05:
		_player.turn_to(atan2(-way.x, -way.z))
		# She crouches first: standing she would run against the edge of a low hole.
		if not _wants_crouch or _player.is_crouching() or _player.get_motion() == Player.Motion.SWIM:
			keys.append(&"move_forward")
			if running:
				keys.append(&"run")
	_hold(keys)


## PlayerWeapons listens to the event and not to the state of the key.
func _click_to_strike() -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = &"strike"
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _look_at(point: Vector3) -> void:
	var way: Vector3 = point - _player.get_eyes()
	_player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


## Holds exactly these keys, and C as she needs it.
func _hold(keys: Array[StringName]) -> void:
	for key: StringName in KEYS:
		var wanted: bool = _should_hold_crouch() if key == &"crouch" else key in keys
		if wanted and not Input.is_action_pressed(key):
			Input.action_press(key)
		elif not wanted and Input.is_action_pressed(key):
			Input.action_release(key)


## Works whether C has to be held or switches at every press. While she is not as she should
## be, the key changes between held and released.
func _should_hold_crouch() -> bool:
	var is_held: bool = Input.is_action_pressed(&"crouch")
	if _player.is_crouching() == _wants_crouch:
		_crouch_ticks = KEY_TICKS
		return is_held and _wants_crouch
	_crouch_ticks += 1
	if _crouch_ticks <= KEY_TICKS:
		return is_held
	_crouch_ticks = 0
	return not is_held
