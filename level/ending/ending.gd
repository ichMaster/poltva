class_name Ending
extends Node3D
## The end of the level, after QuestState has sent level_ended: the picture goes dark, and Myroslava
## tells how it has ended, while the shots show what the choice has changed. First comes the flooded hall, last
## the wall with the marks of the children and a new water line. The credits follow.
##
## After the truth the water stands in the hall under the boards of the middle tier. Then it runs away through
## the outlet of the canal to Stari Mlyny, and the new line lies far above all others. In these shots the water falls.
##
## After the silence it stands under the lowest tier, and falls to the working level behind the next shot. That
## shows the dark water where the hut of Ostap stood, with a few of its boards and his hat on it. Then Hnat is seen
## twice.
##
## The scene has a camera of its own and a cover for the dark. What is seen shows the consequences
## by itself: the water, the crowd, the characters. Nobody but Myroslava speaks. Every shot lasts as
## long as her words, so a new recording changes nothing here.
##
## The time is counted in physics steps, so that everything goes the same way in a test that runs
## faster than the clock.

## BETWEEN is every shot between the one of the hall and the one of the wall.
enum Part { WAITING, GOING_DARK, HALL, BETWEEN, WALL, LEAVING, OVER }

const BALANCE: Balance = preload("res://data/balance.tres")
## What she says in each shot, in this order: the hall, those of BETWEEN_WAYS and the wall. A line
## that is not in data/lines.json is left out.
const LINES: Dictionary[StringName, Array] = {
	QuestState.TRUTH: [
		[&"myroslava_epilogue_truth_01"],
		[&"myroslava_epilogue_truth_02"],
		[&"myroslava_end_truth_01", &"myroslava_end_truth_02"]],
	QuestState.SILENCE: [
		[&"myroslava_epilogue_silence_01", &"myroslava_epilogue_silence_02"],
		[&"myroslava_epilogue_silence_05", &"myroslava_epilogue_silence_03"],
		[&"myroslava_epilogue_silence_06", &"myroslava_epilogue_silence_07"],
		[&"myroslava_epilogue_silence_08", &"myroslava_epilogue_silence_04"],
		[&"myroslava_end_silence_01", &"myroslava_end_silence_02"]],
}

## After the truth the water falls in every shot but that of the hall: from these heights, where it is while the
## picture is still dark. In the outlet it first covers nearly the whole arch, and then shows more and more of it. At
## the wall the highest old line comes out of it as the picture opens, only its letters are seen before. While she
## says where she will go when the water is down, it still stands on the quay.
const FALLS_FROM_M: Array[float] = [1.9, 2.75]
## In the end the camera is so near the outlet that lower water is below the picture. If the words take longer than in
## Ukrainian, so does the shot, and the water begins to fall so much higher that it is still seen then.
const OUTLET_SEES_DOWN_TO_M: float = 0.67
## The way of the camera in the hall: where it stands and what it looks at, at the beginning and
## at the end. It goes through the opening between the decks, where nothing hangs and nobody walks. It sinks from
## the people on the middle tier to the black water, on which the boat floats as high as the boards.
## After the truth these are the boards on which the people stand: the lowest tier is gone, and all below is under
## water. After the silence the water is close under the lowest tier, which nobody is on. The quays, the market and
## the water wheel are under it. At its end the camera is so low that it looks in between the water and the boards.
const HALL_WAYS: Dictionary[StringName, Array] = {
	QuestState.TRUTH: [
		Vector3(-0.3, 7.2, 3.6), Vector3(0.6, 4.6, -4.0), Vector3(0.0, 5.8, 2.4), Vector3(1.6, 5.5, -9.0)],
	QuestState.SILENCE: [
		Vector3(-0.2, 6.7, 2.9), Vector3(0.3, 3.7, -9.0), Vector3(0.0, 2.8, 2.2), Vector3(2.2, 2.72, -9.0)],
}
## The same for the shots between the hall and the wall. After the truth the camera is in the chamber of the
## footbridge. The water goes past it to the arch in the side wall, and the camera follows down to the bars, behind
## which the drain bends away into the dark. After the silence it is in the sluice hall and looks over the flood at
## the wall that the hut of Ostap was built onto, between the landing of the gallery and the barred arch, and
## sinks towards his hat. Then Hnat stands at his place on the quay with the lantern at his belt: first from the
## tunnel at the end of the hall, past the water wheel, small below the tiers, and then near, from between him and the
## wheel. From there his face is seen from the front or from the side, whichever way he has turned.
const BETWEEN_WAYS: Dictionary[StringName, Array] = {
	QuestState.TRUTH: [
		[Vector3(1.6, 2.9, 31.2), Vector3(-3.2, 1.4, 33.6), Vector3(-1.9, 1.5, 33.6), Vector3(-4.4, 1.05, 33.9)]],
	QuestState.SILENCE: [
		[Vector3(-4.0, 6.8, -95.9), Vector3(-9.0, 5.2, -94.8), Vector3(-5.5, 6.0, -95.6), Vector3(-8.6, 5.2, -94.85)],
		[Vector3(0.7, 1.6, -24.6), Vector3(-3.1, 1.3, -19.0), Vector3(-0.4, 1.7, -22.9), Vector3(-3.3, 1.3, -19.0)],
		[Vector3(-1.75, 1.7, -20.6), Vector3(-3.7, 1.45, -19.0), Vector3(-1.35, 1.72, -18.75), Vector3(-3.7, 1.45, -19.0)]],
}
## The same before the wall. After the truth it begins at the old marks and goes back and up, until the highest old
## line and the new one far above it are in one picture. There is room for that where the lowest tier was. After
## the silence it stays above the heads of those who pass on the quay, so that nobody can hide the new line, and
## between the wall and the edge of the tiers.
const WALL_WAYS: Dictionary[StringName, Array] = {
	QuestState.TRUTH: [
		Vector3(6.9, 3.15, -15.2), Vector3(9.0, 2.6, -14.6), Vector3(4.6, 3.3, -14.5), Vector3(9.0, 3.3, -14.5)],
	QuestState.SILENCE: [
		Vector3(6.95, 2.3, -17.6), Vector3(9.0, 1.9, -14.4), Vector3(6.95, 2.35, -14.5), Vector3(9.0, 2.2, -14.5)],
}
## How wide the camera sees from side to side in a window of the usual shape. In a narrower one it
## sees more above and below, and in a wider one more at the sides, so nothing is cut off.
const HALL_VIEW_DEG: float = 97.0
const BETWEEN_VIEW_DEG: float = 84.0
## The same in each of the shots of BETWEEN_WAYS. The face of Hnat is seen as in a portrait, without a wide view.
const BETWEEN_VIEWS_DEG: Dictionary[StringName, Array] = {
	QuestState.TRUTH: [BETWEEN_VIEW_DEG],
	QuestState.SILENCE: [BETWEEN_VIEW_DEG, BETWEEN_VIEW_DEG, 60.0],
}
const WALL_VIEW_DEG: float = 99.0
const USUAL_SHAPE: float = 16.0 / 9.0
## The light at the camera is weak: it only makes the nearest things readable, and is stronger for
## the black coat of Hnat. It is a spot light, which does not count among the 8 omni lights of a mesh.
## In the flooded hall nearly all lamps have failed, so there it has to show everything, and the water too.
const HALL_LIGHT: float = 8.0
## The group from which WaterSurface takes the one spot light that the water shows.
const WATER_LIGHTS: StringName = &"water_lights"
## In each of the shots of BETWEEN_WAYS. No lamp shines into the outlet. Over the flood LeftBehind has a light of
## its own for the water around the hat, and the rest stays darker.
const BETWEEN_LIGHTS: Dictionary[StringName, Array] = {
	QuestState.TRUTH: [4.0],
	QuestState.SILENCE: [1.6, 6.0, 2.0],
}
## After the truth the camera is farther away in the end, and the lamp on the wall has failed in the surge: it burns
## again only when the water has fallen for some seconds.
const WALL_LIGHTS: Dictionary[StringName, float] = {QuestState.TRUTH: 5.0, QuestState.SILENCE: 0.7}

## From the last picture that the player has seen herself to the dark.
const GOES_DARK_S: float = 1.5
## A shot begins in the dark, so that the light and the people have found their places when it opens.
const DARK_S: float = 0.6
const OPENS_S: float = 1.2
const CLOSES_S: float = 1.4
## The same between two shots.
const CUTS_S: float = 0.8
## She begins to speak as soon as the picture opens. A shot closes when she has finished, and lasts
## at least so long. The way of the camera takes as long as the shot.
const SPEAKS_AFTER_S: float = DARK_S
const HALL_S: float = 10.5
const BETWEEN_S: float = 6.0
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
## How long the text that explains it stands after any key. The text is a key of texts/.
const HINT_S: float = 3.0
const HINT: String = "HINT_HOLD_TO_SKIP"

## Where it leads. Tests put something else here, because the scene of the test runner must stay.
var open_credits: Callable = App.open_credits

var _part: Part = Part.WAITING
var _choice: StringName = &""
## Since the beginning of the part, or of the shot. While the scene is being left, the time of the
## last shot goes on.
var _time_s: float = 0.0
var _darkness: float = 0.0
var _closes_in_s: float = CLOSES_S
## Eye and target at the beginning and at the end of the shot, and the time that the way takes.
var _way: Array = []
var _way_s: float = 1.0
## Which of the shots this is, counted from 0. The last one is that of the wall.
var _shot: int = 0
## When the shot begins to close, or INF while that is not known.
var _closes_at_s: float = INF
var _is_drawing: bool = false
## Her words for this shot have begun.
var _has_spoken: bool = false
var _silent_s: float = 0.0
var _skip_held_s: float = 0.0
## A key that was held already when the scene began does not count until it has been let go.
var _can_skip: bool = false
var _hint_left_s: float = 0.0

@onready var _camera: Camera3D = $Camera
@onready var _light: SpotLight3D = $Camera/Light
@onready var _line: NewWaterLine = $NewWaterLine
@onready var _left_behind: LeftBehind = $LeftBehind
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
	Settings.changed.connect(_write_hint)
	_write_hint()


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
			_tell(HALL_S)
		Part.BETWEEN:
			_tell(BETWEEN_S)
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
	_shot = 0
	_begin_shot(Part.HALL)
	# They would hang in the water before the camera.
	get_tree().call_group(Enemy.GROUP, &"hide")
	_put_water_at(WaterSystem.State.SURGE)
	_shine_on_water(true)
	_take(HALL_WAYS[_choice], _get_length(HALL_S), HALL_VIEW_DEG, HALL_LIGHT)
	_camera.make_current()
	set_process(true)


func _begin_next() -> void:
	_shot += 1
	if _choice == QuestState.TRUTH:
		WaterSystem.let_fall_from(_get_height_before())
	else:
		_put_water_at(WaterSystem.State.WORKING)
	_shine_on_water(_choice == QuestState.TRUTH)
	_left_behind.visible = _shot == 1 and _choice == QuestState.SILENCE
	var ways: Array = BETWEEN_WAYS[_choice]
	if _shot > ways.size():
		_begin_wall()
		return
	_begin_shot(Part.BETWEEN)
	var index: int = _shot - 1
	_take(ways[index], _get_length(BETWEEN_S), BETWEEN_VIEWS_DEG[_choice][index], BETWEEN_LIGHTS[_choice][index])


## From where the water falls in this shot.
func _get_height_before() -> float:
	var usual_m: float = FALLS_FROM_M[_shot - 1]
	if _shot > BETWEEN_WAYS[_choice].size():
		return usual_m
	var way_m: float = BALANCE.sluice_flood_full_m - WaterSystem.level_of(WaterSystem.State.WORKING)
	var falls_m: float = way_m / BALANCE.water_transition_s * _get_length(BETWEEN_S)
	return maxf(usual_m, OUTLET_SEES_DOWN_TO_M + falls_m)


## Only while the picture is dark. A surge that stands already is left alone: put there once more, it would let
## the lamps burn again that have failed in it.
func _put_water_at(state: WaterSystem.State) -> void:
	if WaterSystem.get_state() != state or WaterSystem.is_moving():
		WaterSystem.set_state_immediately(state)


## Whether the water shows the light of the camera, as it shows the lamp of the player.
func _shine_on_water(is_shown: bool) -> void:
	if is_shown:
		_light.add_to_group(WATER_LIGHTS)
	elif _light.is_in_group(WATER_LIGHTS):
		_light.remove_from_group(WATER_LIGHTS)


func _begin_shot(part: Part) -> void:
	_begin(part)
	_set_darkness(1.0)
	_has_spoken = false
	_closes_at_s = INF


## One step of a shot with words from its beginning to its end.
func _tell(least_s: float) -> void:
	if not _has_spoken and _time_s >= SPEAKS_AFTER_S:
		_say_lines()
	if _closes_at_s == INF and _has_spoken and not VoicePlayer.is_talking() and _time_s >= least_s - CUTS_S:
		_closes_at_s = _time_s
	_set_darkness(maxf(_opening(), (_time_s - _closes_at_s) / CUTS_S))
	if _time_s >= _closes_at_s + CUTS_S:
		_begin_next()


## How long such a shot will last, by the lengths of the recordings.
func _get_length(least_s: float) -> float:
	var words_s: float = 0.0
	for id: StringName in _get_lines():
		words_s += _get_length_of(id)
	return maxf(SPEAKS_AFTER_S + words_s + CUTS_S, least_s)


## The time that VoicePlayer takes for a line.
func _get_length_of(id: StringName) -> float:
	var line: Lines.Line = Lines.find(id)
	if line == null:
		return 0.0
	if not ResourceLoader.exists(line.audio):
		return 1.0 + line.text.length() / VoicePlayer.LETTERS_PER_S
	var sound: AudioStream = load(line.audio)
	return maxf(sound.get_length() + VoicePlayer.PAUSE_S, VoicePlayer.SHORTEST_S)


func _begin_wall() -> void:
	_begin_shot(Part.WALL)
	_hush()
	_line.prepare(_choice)
	_take(WALL_WAYS[_choice], WALL_MOVES_S, WALL_VIEW_DEG, WALL_LIGHTS[_choice])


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
		_say_lines()
	_silent_s = 0.0 if VoicePlayer.is_talking() else _silent_s + delta
	if _silent_s >= AFTER_WORDS_S and _time_s >= WRITES_AFTER_S + WITHOUT_WORDS_S:
		_leave(CLOSES_S)


func _get_lines() -> Array:
	return LINES[_choice][_shot]


## They come from the camera: the child Mouth is before it.
func _say_lines() -> void:
	_has_spoken = true
	for id: StringName in _get_lines():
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
	if is_going_on() and not LINES[_choice].any(func(lines: Array) -> bool: return id in lines):
		VoicePlayer.break_off_rumour()


# Going on to the credits


func _write_hint() -> void:
	_hint.text = tr(HINT) % Settings.key_name(SKIP_ACTIONS[0])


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
