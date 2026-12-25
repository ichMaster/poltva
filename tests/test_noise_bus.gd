extends GutTest
## Criterion 2.3, first half: for 6 s after a ring no noise reaches anybody. The bus and the
## clock of the bell are the ones of the game, and time passes in real physics ticks.

const BALANCE: Balance = preload("res://data/balance.tres")
const TICKS_PER_S: int = 60
const PLACE: Vector3 = Vector3(1.0, 2.0, 3.0)

var _clock: WalkClock = WalkClock.new()
var _heard: Array[Array] = []


func before_all() -> void:
	_clock.speed_up()


func after_all() -> void:
	_clock.restore()


func before_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	await _ticks(ceili(BALANCE.bell_mask_s * TICKS_PER_S) + 2)
	assert_false(NoiseBus.is_masked(), "nothing is left of the test before")
	_heard.clear()
	NoiseBus.noise_emitted.connect(_on_noise_emitted)


func after_each() -> void:
	NoiseBus.noise_emitted.disconnect(_on_noise_emitted)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func test_a_noise_arrives_as_it_was_sent() -> void:
	NoiseBus.emit_noise(PLACE, 4.0, &"player_step")
	assert_eq(_heard, [[PLACE, 4.0, &"player_step"]] as Array[Array])


## A noise in every tick, from two seconds before the ring until two seconds after its end.
func test_nothing_is_heard_for_six_seconds_after_a_ring() -> void:
	assert_eq(BALANCE.bell_mask_s, 6.0)
	for tick: int in range(-2 * TICKS_PER_S, 0):
		NoiseBus.emit_noise(PLACE, float(tick), &"before")
		await _ticks(1)
	assert_eq(_heard.size(), 2 * TICKS_PER_S, "all of them before the ring")
	_heard.clear()
	QuestState.ring_bell()
	for tick: int in range(0, 8 * TICKS_PER_S):
		NoiseBus.emit_noise(PLACE, float(tick), &"after")
		await _ticks(1)
	gut.p("the first noise is heard %d ticks after the ring" % int(_heard[0][1]))
	assert_eq(_heard[0][1], 6.0 * TICKS_PER_S, "the first noise that is heard, in ticks after the ring")
	assert_eq(_heard.size(), 2 * TICKS_PER_S, "and all that follow")


func test_every_kind_of_noise_is_drowned_out() -> void:
	QuestState.ring_bell()
	for source: StringName in [&"player_step", &"player_run", &"player_water", &"player_crank", &"player_shot"]:
		NoiseBus.emit_noise(PLACE, 1000.0, source)
	assert_eq(_heard, [] as Array[Array])


func test_a_second_ring_before_the_end_masks_for_six_seconds_from_then_on() -> void:
	QuestState.ring_bell()
	await _ticks(4 * TICKS_PER_S)
	QuestState.ring_bell()
	await _ticks(6 * TICKS_PER_S - 1)
	NoiseBus.emit_noise(PLACE, 4.0, &"player_step")
	assert_eq(_heard.size(), 0, "a tick before the end")
	await _ticks(1)
	NoiseBus.emit_noise(PLACE, 4.0, &"player_step")
	assert_eq(_heard.size(), 1, "at the end")


## Whoever reacts to the ring at once is already drowned out.
func test_a_noise_in_answer_to_the_ring_is_not_heard() -> void:
	var answer: Callable = func(_duration: float) -> void: NoiseBus.emit_noise(PLACE, 4.0, &"answer")
	QuestState.bell_rang.connect(answer)
	QuestState.ring_bell()
	QuestState.bell_rang.disconnect(answer)
	assert_eq(_heard.size(), 0)


## The bell of the rhythm rings in the middle of a tick. In the same tick and for 6 s from
## then on nothing is heard.
func test_a_ring_of_the_rhythm_masks_from_the_tick_in_which_it_begins() -> void:
	var rings: Array[bool] = []
	var note: Callable = func(_duration: float) -> void: rings.append(true)
	QuestState.bell_rang.connect(note)
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	var speaker: Speaker = add_child_autofree(Speaker.new())
	while rings.is_empty() and speaker.ticks < 100 * TICKS_PER_S:
		await _ticks(1)
	var ring_tick: int = speaker.ticks
	await _ticks(7 * TICKS_PER_S)
	QuestState.bell_rang.disconnect(note)
	var ticks_heard: Array[int] = []
	for noise: Array in _heard:
		ticks_heard.append(int(noise[1]))
	assert_true(ring_tick - 1 in ticks_heard, "heard in the tick before the ring")
	assert_false(ring_tick in ticks_heard, "not in the tick of the ring")
	assert_false(ring_tick + 6 * TICKS_PER_S - 1 in ticks_heard, "not in the last tick of the 6 s")
	assert_true(ring_tick + 6 * TICKS_PER_S in ticks_heard, "heard 6 s after the ring")


func _ticks(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


func _on_noise_emitted(position: Vector3, radius: float, source: StringName) -> void:
	_heard.append([position, radius, source])


## Makes a noise in every physics tick, as the player's steps do, and gives its number as radius.
class Speaker:
	extends Node

	var ticks: int = 0


	func _physics_process(_delta: float) -> void:
		ticks += 1
		NoiseBus.emit_noise(PLACE, float(ticks), &"speaker")
