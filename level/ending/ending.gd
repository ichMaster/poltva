class_name Ending
extends Node3D
## The end of the level, after QuestState has sent level_ended: the picture goes dark, the water
## falls, and two shots show what the choice has changed: the hall, and the wall with the marks of
## the children and a new water line. The credits follow.
##
## The scene has a camera of its own and a cover for the dark. What is seen in the hall shows the
## consequences by itself: the tier, the crowd, the characters. Nobody but Myroslava speaks.
##
## The time is counted in physics steps, so that everything goes the same way in a test that runs
## faster than the clock.

enum Part { WAITING, GOING_DARK, HALL, WALL, LEAVING, OVER }

## In this order. A line that is not in data/lines.json is left out.
const LINES: Dictionary[StringName, Array] = {
	QuestState.TRUTH: [&"myroslava_end_truth_01", &"myroslava_end_truth_02"],
	QuestState.SILENCE: [&"myroslava_end_silence_01", &"myroslava_end_silence_02"],
}

## The way of the camera in the hall: where it stands and what it looks at, at the beginning and
## at the end. It goes through the opening between the decks, where nothing hangs and nobody walks.
## After the truth it rises past the empty chains of the lowest tier to the people on the middle
## one. After the silence it sinks past the tier, which is there as before, to the quay with the
## market and the boat.
const HALL_WAYS: Dictionary[StringName, Array] = {
	QuestState.TRUTH: [
		Vector3(0.0, 3.9, 21.4), Vector3(-0.8, 3.3, 0.0), Vector3(0.0, 6.9, 20.0), Vector3(0.0, 4.6, 0.0)],
	QuestState.SILENCE: [
		Vector3(0.3, 4.7, -9.4), Vector3(-0.4, 2.6, 4.0), Vector3(0.1, 1.95, -8.6), Vector3(-1.6, 1.6, 3.0)],
}
## The same before the wall. It stays above the heads of those who pass on the quay, so that nobody
## can hide the new line, and between the wall and the edge of the tiers.
const WALL_WAY: Array[Vector3] = [
	Vector3(6.95, 2.3, -17.6), Vector3(9.0, 1.9, -14.4), Vector3(6.95, 2.35, -14.5), Vector3(9.0, 2.2, -14.5)]
## How wide the camera sees from side to side in a window of the usual shape. In a narrower one it
## sees more above and below, and in a wider one more at the sides, so nothing is cut off.
const HALL_VIEW_DEG: float = 97.0
const WALL_VIEW_DEG: float = 99.0
const USUAL_SHAPE: float = 16.0 / 9.0
## The light at the camera is weak: it only makes the nearest things readable. It is a spot light,
## which does not count among the 8 omni lights of a mesh.
const HALL_LIGHT: float = 1.5
const WALL_LIGHT: float = 0.7

## From the last picture that the player has seen herself to the dark.
const GOES_DARK_S: float = 1.5
## A shot begins in the dark, so that the light and the people have found their places when it opens.
const DARK_S: float = 0.6
const OPENS_S: float = 1.2
const CLOSES_S: float = 1.4
const HALL_S: float = 10.5
## The camera stands still after this time, however long Myroslava speaks.
const WALL_MOVES_S: float = 7.5
## When the hand begins to draw the line: the camera has come so far that the whole line is in the
## picture. NewWaterLine knows how long that takes. Then the hand writes the date, while Myroslava
## begins to speak.
const DRAWS_AFTER_S: float = 6.5
const WRITES_AFTER_S: float = DRAWS_AFTER_S + NewWaterLine.ARRIVES_S
const WRITES_S: float = 1.6
## The shot goes on for so long after her last word, and after the line without any words.
const AFTER_WORDS_S: float = 1.2
const WITHOUT_WORDS_S: float = 7.0

## Whoever holds one of these for so long goes on to the credits, which begin after a short dark.
const SKIP_ACTIONS: Array[StringName] = [&"interact", &"pause"]
const SKIP_HELD_S: float = 1.0
const SKIP_CLOSES_S: float = 0.4
## How long the text that explains it stands after any key.
const HINT_S: float = 3.0
const HINT: String = "Утримуйте %s, щоб пропустити"

## Where it leads. Tests put something else here, because the scene of the test runner must stay.
var open_credits: Callable = App.open_credits

var _part: Part = Part.WAITING
var _choice: StringName = &""
## Since the beginning of the part. While the scene is being left, that of the last shot goes on.
var _time_s: float = 0.0
var _darkness: float = 0.0
var _closes_in_s: float = CLOSES_S
## Eye and target at the beginning and at the end of the shot, and the time that the way takes.
var _way: Array = []
var _way_s: float = 1.0
var _is_drawing: bool = false
var _has_spoken: bool = false
var _silent_s: float = 0.0
var _skip_held_s: float = 0.0
## A key that was held already when the scene began does not count until it has been let go.
var _can_skip: bool = false
var _hint_left_s: float = 0.0

@onready var _camera: Camera3D = $Camera
@onready var _light: SpotLight3D = $Camera/Light
@onready var _line: NewWaterLine = $NewWaterLine
@onready var _screen: CanvasLayer = $Screen
@onready var _dark: ColorRect = $Screen/Dark
@onready var _hint: Label = $Screen/Hint


func _ready() -> void:
	set_physics_process(false)
	set_process(false)
	set_process_input(false)
	_screen.hide()
	QuestState.level_ended.connect(_on_level_ended)
	VoicePlayer.line_began.connect(_on_line_began)


## The VoicePlayer outlives the level, and would go on with the line.
func _exit_tree() -> void:
	if is_going_on():
		VoicePlayer.break_off()


func _physics_process(delta: float) -> void:
	_time_s += delta
	match _part:
		Part.GOING_DARK:
			_set_darkness(_time_s / GOES_DARK_S)
			if _time_s >= GOES_DARK_S:
				_begin_hall()
		Part.HALL:
			_set_darkness(maxf(_opening(), (_time_s - HALL_S + CLOSES_S) / CLOSES_S))
			if _time_s >= HALL_S:
				_begin_wall()
		Part.WALL:
			_set_darkness(_opening())
			_draw()
			_speak(delta)
		Part.LEAVING:
			_set_darkness(_darkness + delta / _closes_in_s)
			if _part == Part.LEAVING and _darkness >= 1.0:
				_finish()
	_listen_for_skip(delta)


## Pictures can come more often than physics ticks, so the camera moves between two ticks.
func _process(_delta: float) -> void:
	_place_camera(_time_s - (1.0 - Engine.get_physics_interpolation_fraction()) * get_physics_process_delta_time())


func _input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo():
		_hint.text = HINT % Settings.key_name(SKIP_ACTIONS[0])
		_hint_left_s = HINT_S


func is_going_on() -> bool:
	return _part != Part.WAITING and _part != Part.OVER


func get_part() -> Part:
	return _part


# The order


## The player puts out her lamp in this same step, so the first step of the darkness is taken at
## once too. The level can have been taken out of the tree already, but not freed.
func _on_level_ended(choice: StringName) -> void:
	if not is_inside_tree() or _part != Part.WAITING:
		return
	_choice = choice
	_begin(Part.GOING_DARK)
	_hush()
	_set_darkness(get_physics_process_delta_time() / GOES_DARK_S)
	_screen.show()
	set_physics_process(true)
	set_process_input(true)


func _begin(part: Part) -> void:
	_part = part
	_time_s = 0.0


func _begin_hall() -> void:
	_begin(Part.HALL)
	_set_darkness(1.0)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_take(HALL_WAYS[_choice], HALL_S, HALL_VIEW_DEG, HALL_LIGHT)
	_camera.make_current()
	set_process(true)


func _begin_wall() -> void:
	_begin(Part.WALL)
	_set_darkness(1.0)
	_hush()
	_line.prepare(_choice)
	_take(WALL_WAY, WALL_MOVES_S, WALL_VIEW_DEG, WALL_LIGHT)


func _leave(closes_in_s: float) -> void:
	_part = Part.LEAVING
	_closes_in_s = closes_in_s


func _finish() -> void:
	_part = Part.OVER
	set_physics_process(false)
	set_process(false)
	set_process_input(false)
	_hint.hide()
	VoicePlayer.break_off()
	QuestState.delete_save()
	open_credits.call(get_tree())


## From 1 in the dark at the beginning of a shot to 0.
func _opening() -> float:
	return 1.0 - (_time_s - DARK_S) / OPENS_S


func _set_darkness(darkness: float) -> void:
	_darkness = clampf(darkness, 0.0, 1.0)
	_dark.color.a = _darkness


# The camera


func _take(way: Array, way_s: float, view_deg: float, light: float) -> void:
	_way = way
	_way_s = way_s
	_look_as_wide_as(view_deg, get_viewport().get_visible_rect().size)
	_light.light_energy = light
	_light.show()
	_place_camera(0.0)


func _look_as_wide_as(view_deg: float, window: Vector2) -> void:
	var is_wider: bool = window.x / window.y > USUAL_SHAPE
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT if is_wider else Camera3D.KEEP_WIDTH
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(view_deg) * 0.5) / USUAL_SHAPE)) if is_wider else view_deg


## It sets off and arrives softly.
func _place_camera(at_s: float) -> void:
	var share: float = smoothstep(0.0, _way_s, at_s)
	var eye: Vector3 = (_way[0] as Vector3).lerp(_way[2] as Vector3, share)
	_camera.look_at_from_position(eye, (_way[1] as Vector3).lerp(_way[3] as Vector3, share))


# The new line


func _draw() -> void:
	var drawn_s: float = _time_s - DRAWS_AFTER_S
	if drawn_s < 0.0:
		return
	if not _is_drawing:
		_is_drawing = true
		_line.begin_sound()
	_line.draw_line_at(drawn_s)
	_line.draw_date_up_to((_time_s - WRITES_AFTER_S) / WRITES_S)


## Her words come when the line is there, and the shot lasts until they are over.
func _speak(delta: float) -> void:
	if _time_s < WRITES_AFTER_S:
		return
	if not _has_spoken:
		_has_spoken = true
		_say_lines()
	_silent_s = 0.0 if VoicePlayer.is_talking() else _silent_s + delta
	if _silent_s >= AFTER_WORDS_S and _time_s >= WRITES_AFTER_S + WITHOUT_WORDS_S:
		_leave(CLOSES_S)


## They come from the camera: the child Mouth is before it.
func _say_lines() -> void:
	for id: StringName in LINES[_choice]:
		if Lines.find(id) == null:
			push_error("Ending: there is no line \"%s\"" % id)
			continue
		VoicePlayer.play(id, _camera)


## Nobody else says anything from here on.
func _hush() -> void:
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()


## A resident near the player begins a rumour. She is not there any more.
func _on_line_began(id: StringName) -> void:
	if is_going_on() and not id in LINES[_choice]:
		VoicePlayer.break_off_rumour()


# Going on to the credits


func _listen_for_skip(delta: float) -> void:
	_hint_left_s = maxf(_hint_left_s - delta, 0.0)
	_hint.visible = _hint_left_s > 0.0 and _part != Part.LEAVING
	if _part == Part.LEAVING or not is_going_on():
		return
	var is_held: bool = SKIP_ACTIONS.any(func(action: StringName) -> bool: return Input.is_action_pressed(action))
	_can_skip = _can_skip or not is_held
	_skip_held_s = _skip_held_s + delta if is_held and _can_skip else 0.0
	if _skip_held_s >= SKIP_HELD_S:
		VoicePlayer.break_off()
		_leave(SKIP_CLOSES_S)
