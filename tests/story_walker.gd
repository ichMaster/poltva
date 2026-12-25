class_name StoryWalker
extends SneakingWalker
## Plays the level as a person does: every key goes down and up as an event of the keyboard, so
## the whole game hears of it, and an answer is given with the number before it on the screen.
## With enemies in the level she is as careful as a SneakingWalker.

## A key that is only pressed stays down for so long.
const PRESS_TICKS: int = 6

## Residents walk and stand wherever the way leads. A place counts as taken when a resident is
## nearer to it than the first number. Then it is enough that she comes as near as the second.
const TAKEN_M: float = 0.65
const BESIDE_M: float = 0.95

## All actions whose keys she has pressed so far.
var pressed: Dictionary[StringName, bool] = {}

var _goes_to: WalkStep
var _usual_tolerance_m: float


func _physics_process(delta: float) -> void:
	if _goes_to != null:
		_goes_to.tolerance_m = maxf(_usual_tolerance_m, BESIDE_M if _is_taken(_goes_to.target) else 0.0)
	super(delta)


## Chooses the answer with this text, by the number in the same row. False if it is not there.
func answer(text: String) -> bool:
	for row: Node in VoicePlayer.find_child("Answers", true, false).get_node("Rows").get_children():
		var label: Label = row as Label
		if not label.is_visible_in_tree() or not label.text.ends_with(text):
			continue
		for action: StringName in VoicePlayer.ANSWER_ACTIONS:
			if label.text.begins_with(Settings.key_name(action)):
				await press(action)
				# As at the end of walk().
				await get_tree().physics_frame
				return true
	return false


## Presses the key of an action and lets it go again.
func press(action: StringName, ticks: int = PRESS_TICKS) -> void:
	_send(action, true)
	for tick: int in ticks:
		await _stepped
	_send(action, false)


## Looks at a thing and presses E several times, also if it only tells something.
func press_e_at(thing: Interactable, times: int = 3) -> void:
	for time: int in times:
		_look_at(thing.global_position)
		# She has to see it before the key goes down.
		await _stepped
		await _stepped
		await press(&"interact")
	# As at the end of walk().
	await get_tree().physics_frame


func _do(step: WalkStep) -> String:
	if step.kind == WalkStep.Kind.GO:
		_goes_to = step
		_usual_tolerance_m = step.tolerance_m
	var problem: String = await super(step)
	if _goes_to != null:
		_goes_to.tolerance_m = _usual_tolerance_m
		_goes_to = null
	return problem


func _is_taken(place: Vector3) -> bool:
	return get_tree().get_nodes_in_group(Target.ENEMY_GROUP).any(func(node: Node) -> bool:
		var body: Target = node as Target
		return body.get_parent() is CrowdDirector and body.is_active and body.global_position.distance_to(place) < TAKEN_M)


func _hold(keys: Array[StringName]) -> void:
	for key: StringName in KEYS:
		var wanted: bool = _should_hold_crouch() if key == &"crouch" else key in keys
		if wanted != Input.is_action_pressed(key):
			_send(key, wanted)


func _let_go() -> void:
	for key: StringName in KEYS:
		if Input.is_action_pressed(key):
			_send(key, false)
	_clock.restore()


func _send(action: StringName, is_down: bool) -> void:
	if is_down:
		pressed[action] = true
	var event: InputEventKey = InputMap.action_get_events(action)[0].duplicate() as InputEventKey
	event.device = 0
	event.pressed = is_down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
