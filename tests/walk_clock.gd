class_name WalkClock
extends RefCounted
## Runs the simulation faster than real time without changing it: the engine makes more
## physics steps, and each of them still lasts 1/60 s. With the scene of the hall and without
## a window that gives 50 to 100 simulated seconds in a real one.

const STEP_S: float = 1.0 / 60.0
## More than the processor can do, so the engine always makes as many steps as it is allowed to.
const FACTOR: int = 200
## Physics steps between two calls of _process(). It gets their whole time as delta, so this
## number is small: whatever moves in _process() still moves every 0.13 simulated seconds.
const STEPS_PER_FRAME: int = 8

var _is_fast: bool = false
var _time_scale: float
var _ticks_per_second: int
var _steps_per_frame: int
var _sleep_usec: int


## What the engine has not yet used of the last real frame counts as many short steps then, and it takes those
## beyond STEPS_PER_FRAME off the time of _process(). So the second frame from here on can last less than nothing,
## down to -2.5 s. Whoever needs something that counts time from the first moment waits for settle() before.
func speed_up() -> void:
	if _is_fast:
		return
	_is_fast = true
	_time_scale = Engine.time_scale
	_ticks_per_second = Engine.physics_ticks_per_second
	_steps_per_frame = Engine.max_physics_steps_per_frame
	_sleep_usec = OS.low_processor_usage_mode_sleep_usec
	Engine.time_scale = FACTOR
	Engine.physics_ticks_per_second = roundi(FACTOR / STEP_S)
	Engine.max_physics_steps_per_frame = STEPS_PER_FRAME
	# Without a window the engine sleeps this long in every frame.
	OS.low_processor_usage_mode_sleep_usec = 1


## Lets the first frames pass. Await it.
func settle(tree: SceneTree) -> void:
	for frame: int in 3:
		await tree.process_frame


## Puts back what speed_up() found.
func restore() -> void:
	if not _is_fast:
		return
	_is_fast = false
	Engine.time_scale = _time_scale
	Engine.physics_ticks_per_second = _ticks_per_second
	Engine.max_physics_steps_per_frame = _steps_per_frame
	OS.low_processor_usage_mode_sleep_usec = _sleep_usec
