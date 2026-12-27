class_name Intro
extends Node3D
## The introduction of a new game: over quiet pictures from the level Myroslava tells what time this
## is, why people live down here and what this place is. Then the dark opens on the tunnel, where the
## player stands.
##
## The scene asks QuestState whether there is an introduction at all. Otherwise it does nothing.
## Until QuestState.end_intro() the player stands still and the clocks of the level wait. The keys and
## the mouse belong to this scene, so nobody else hears of them. Whoever calls end_intro() ends the
## introduction: the picture of the player follows at once.
##
## The words lead: a shot lasts as long as its lines, whatever their recordings take. The time is
## counted in physics steps, so that everything goes the same way in a test that runs faster than the
## clock, and stops during a pause.

enum Part { WAITING, SHOT, LEAVING, RETURNING, OVER }


## A way of the camera, and what is said meanwhile. A line that is not in data/lines.json is left out.
class Shot:
	var lines: Array[StringName]
	## Where the camera stands and what it looks at, at the beginning and at the end.
	var way: Array[Vector3]
	## How wide it sees from side to side in a window of the usual shape.
	var view_deg: float
	## The energy of the weak light at the camera.
	var light: float
	## The picture stays dark for so long, then opens for so long. She begins to speak after so long.
	var dark_s: float = DARK_S
	var opens_s: float = OPENS_S
	var speaks_after_s: float = SPEAKS_AFTER_S

	func _init(says: Array[StringName], goes: Array[Vector3], sees_deg: float, shines: float) -> void:
		lines = says
		way = goes
		view_deg = sees_deg
		light = shines


const USUAL_SHAPE: float = 16.0 / 9.0

## Every shot begins and ends in the dark, so that no cut is seen and the lights have found their
## places when it opens. She begins to speak while it opens, and it closes after her last word.
const DARK_S: float = 0.2
const OPENS_S: float = 0.8
const SPEAKS_AFTER_S: float = 0.4
## Between two lines of a shot she thinks for so long, about as long as between two of her sentences.
const BETWEEN_LINES_S: float = 0.7
const AFTER_WORDS_S: float = 0.35
const CLOSES_S: float = 0.5
## A shot whose lines are missing lasts so long.
const WITHOUT_WORDS_S: float = 4.0

## The first shot waits for the caption, which begins alone in the dark.
const FIRST_DARK_S: float = 2.4
const FIRST_OPENS_S: float = 2.0
const FIRST_SPEAKS_AFTER_S: float = 4.6
const CAPTION_FROM_S: float = 0.7
const CAPTION_UNTIL_S: float = 3.7
const CAPTION_FADES_S: float = 0.8

## From the dark after the last word to the picture of the player.
const RETURNS_S: float = 1.4

## Whoever holds one of these for so long goes on to the game. She stands there within half a second.
const SKIP_ACTIONS: Array[StringName] = [&"interact", &"pause"]
const SKIP_HELD_S: float = 1.0
const SKIP_CLOSES_S: float = 0.2
const SKIP_OPENS_S: float = 0.25
## How long the text that explains it stands after any key.
const HINT_S: float = 3.0
const HINT: String = "Утримуйте %s, щоб пропустити"
## The shot over the black water, from 0.
const STIRRED_SHOT: int = 5

var _shots: Array[Shot] = [
	# Down from the street: the evening sky and the burnt-out front of a house, through the grating over
	# the place where the player stands. The camera stays in the shaft and above her head.
	Shot.new([&"myroslava_intro_01", &"myroslava_intro_02"],
		[Vector3(-0.17, 6.5, 95.6), Vector3(0.42, 8.5, 95.62), Vector3(-0.12, 5.9, 95.57), Vector3(0.25, 7.8, 95.6)],
		62.0, 0.0),
	# The locked grate behind her, and the old door that has been shut for longer than anybody knows.
	Shot.new([&"myroslava_intro_03", &"myroslava_intro_04"],
		[Vector3(1.0, 4.6, 93.6), Vector3(0.1, 4.4, 99.0), Vector3(0.6, 4.6, 94.5), Vector3(0.0, 4.5, 100.0)], 65.0, 0.6),
	# The river under the vault behind the wheel, close above the water.
	Shot.new([&"myroslava_intro_05", &"myroslava_intro_06"],
		[Vector3(-1.8, 0.6, -26.0), Vector3(2.0, 0.5, -22.6), Vector3(-1.3, 0.4, -24.5), Vector3(1.9, 0.2, -21.2)], 75.0, 0.2),
	# Up to the second grating, over which only bare stones lie.
	Shot.new([&"myroslava_intro_07"],
		[Vector3(-0.1, 3.7, 65.6), Vector3(0.0, 5.9, 66.0), Vector3(-0.05, 4.4, 65.8), Vector3(0.0, 5.9, 66.0)], 52.0, 0.1),
	# From the wheel up to the lamps.
	Shot.new([&"myroslava_intro_08", &"myroslava_intro_09"],
		[Vector3(-2.6, 1.5, -22.15), Vector3(0.4, 0.3, -19.8), Vector3(-2.6, 1.6, -22.0), Vector3(1.1, 1.85, -19.1)],
		75.0, 1.0),
	# Black water. Something swims there, and only the rings are seen that it leaves.
	Shot.new([&"myroslava_intro_10"],
		[Vector3(-1.6, 1.0, -81.2), Vector3(1.6, -0.9, -78.6), Vector3(-1.4, 0.9, -81.0), Vector3(1.6, -0.9, -78.5)], 62.0, 0.0),
	# The dark tunnel as she sees it when she walks.
	Shot.new([&"myroslava_intro_11", &"myroslava_intro_12"],
		[Vector3(0.3, 3.9, 74.0), Vector3(-0.2, 2.4, 54.0), Vector3(0.15, 3.9, 71.0), Vector3(-0.2, 2.4, 51.0)], 75.0, 1.0),
	# The keeper of the bell over her ledger, beside the heights of the water on the wall, and up to
	# the bell.
	Shot.new([&"myroslava_intro_13", &"myroslava_intro_14"],
		[Vector3(0.6, 6.6, 27.6), Vector3(3.8, 7.1, 26.7), Vector3(0.9, 6.5, 27.4), Vector3(2.8, 8.15, 26.5)], 75.0, 0.4),
]

var _part: Part = Part.WAITING
var _number: int = 0
## Since the beginning of the shot or of the return.
var _time_s: float = 0.0
## How long the way of the camera takes in this shot.
var _way_s: float = 1.0
## How many lines of the shot she has begun.
var _said: int = 0
var _silent_s: float = 0.0
var _closing_s: float = 0.0
var _returns_in_s: float = RETURNS_S
var _darkness: float = 1.0
var _skip_held_s: float = 0.0
## A key that was held already when the scene began, or in a menu, does not count until it has been
## let go.
var _can_skip: bool = false
var _hint_left_s: float = 0.0
## Through which the player sees.
var _camera_before: Camera3D

@onready var _camera: Camera3D = $Camera
@onready var _light: SpotLight3D = $Camera/Light
## Falls through the grating in the first shot. The daylight there belongs to the zone.
@onready var _rain: GPUParticles3D = $Rain
@onready var _stirred_water: StirredWater = $StirredWater
@onready var _screen: CanvasLayer = $Screen
@onready var _dark: ColorRect = $Screen/Dark
@onready var _caption: Label = $Screen/Caption
@onready var _hint: Label = $Screen/Hint


## The player is ready before this scene, so the level has begun. The first picture is dark already.
func _ready() -> void:
	set_physics_process(false)
	set_process(false)
	set_process_input(false)
	if QuestState.begin_intro():
		_begin()


## The VoicePlayer outlives the level, and would go on with the line.
func _exit_tree() -> void:
	if is_going_on():
		_part = Part.OVER
		VoicePlayer.break_off()
		QuestState.end_intro()


## What was pressed during a pause was meant for the menu.
func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED:
		_can_skip = false


func _physics_process(delta: float) -> void:
	_time_s += delta
	match _part:
		Part.SHOT:
			_go_on_with_shot(delta)
			_listen_for_skip(delta)
		Part.LEAVING:
			_set_darkness(_darkness + delta / SKIP_CLOSES_S)
			if _darkness >= 1.0:
				QuestState.end_intro()
		Part.RETURNING:
			_set_darkness(1.0 - _time_s / _returns_in_s)
			if _darkness <= 0.0:
				_finish()


## Pictures can come more often than physics ticks, so the camera moves between two ticks.
func _process(_delta: float) -> void:
	_place_camera(_time_s - (1.0 - Engine.get_physics_interpolation_fraction()) * get_physics_process_delta_time())


## Before all others that listen to keys and the mouse, so that none of them hears anything. Only the
## debug keys that lead to another place go on to DebugKeys, and end the introduction first.
func _input(event: InputEvent) -> void:
	if _leads_away(event):
		QuestState.end_intro()
		return
	get_viewport().set_input_as_handled()
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo():
		_hint.text = HINT % Settings.key_name(SKIP_ACTIONS[0])
		_hint_left_s = HINT_S


## Until the picture of the player comes.
func is_going_on() -> bool:
	return _part == Part.SHOT or _part == Part.LEAVING


func get_part() -> Part:
	return _part


## The shot that is seen now, from 0.
func get_number() -> int:
	return _number


func get_shots() -> Array[Shot]:
	return _shots


# The order


func _begin() -> void:
	QuestState.intro_ended.connect(_on_intro_ended)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	_camera_before = get_viewport().get_camera_3d()
	_shots[0].dark_s = FIRST_DARK_S
	_shots[0].opens_s = FIRST_OPENS_S
	_shots[0].speaks_after_s = FIRST_SPEAKS_AFTER_S
	_begin_shot(0)
	_camera.make_current()
	_light.show()
	_screen.show()
	set_physics_process(true)
	set_process(true)
	set_process_input(true)


func _begin_shot(number: int) -> void:
	_part = Part.SHOT
	_number = number
	_time_s = 0.0
	_said = 0
	_silent_s = 0.0
	_closing_s = 0.0
	_set_darkness(1.0)
	var shot: Shot = _shots[number]
	_way_s = shot.speaks_after_s + _speaking_s(shot) + AFTER_WORDS_S + CLOSES_S
	_light.light_energy = shot.light
	_show_rain(number == 0)
	_stirred_water.hide()
	if number == STIRRED_SHOT:
		_stirred_water.begin()
	_look_as_wide_as(shot.view_deg, get_viewport().get_visible_rect().size)
	_place_camera(0.0)


## It closes when her last word is over, and the next one begins in the dark.
func _go_on_with_shot(delta: float) -> void:
	var shot: Shot = _shots[_number]
	_silent_s = 0.0 if VoicePlayer.is_talking() else _silent_s + delta
	if _said < shot.lines.size() and _time_s >= shot.speaks_after_s and (_said == 0 or _silent_s >= BETWEEN_LINES_S):
		_say(shot.lines[_said])
		_said += 1
		_silent_s = 0.0
	var is_said: bool = _said == shot.lines.size() and _silent_s >= AFTER_WORDS_S
	if is_said and _time_s >= shot.dark_s + WITHOUT_WORDS_S:
		_closing_s += delta
	_set_darkness(maxf(1.0 - (_time_s - shot.dark_s) / shot.opens_s, _closing_s / CLOSES_S))
	if _number == 0:
		_caption.modulate.a = _caption_at(_time_s)
	if _number == STIRRED_SHOT:
		_stirred_water.go_on(_time_s)
	if _closing_s < CLOSES_S:
		return
	if _number + 1 < _shots.size():
		_begin_shot(_number + 1)
	else:
		QuestState.end_intro()


## The picture is dark here, or gets dark now, and opens on what the player sees.
func _on_intro_ended() -> void:
	if not is_going_on():
		return
	_returns_in_s = SKIP_OPENS_S if _part == Part.LEAVING else RETURNS_S
	_part = Part.RETURNING
	_time_s = 0.0
	VoicePlayer.break_off()
	set_process(false)
	set_process_input(false)
	_set_darkness(1.0)
	_caption.hide()
	_hint.hide()
	_light.hide()
	_show_rain(false)
	_stirred_water.hide()
	if is_instance_valid(_camera_before):
		_camera_before.make_current()


## In the pause she has chosen to go back to the checkpoint. That is where the game begins.
func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	if is_going_on():
		QuestState.end_intro()


func _show_rain(is_shown: bool) -> void:
	_rain.visible = is_shown
	_rain.emitting = is_shown


func _finish() -> void:
	_part = Part.OVER
	set_physics_process(false)
	_screen.hide()


func _set_darkness(darkness: float) -> void:
	_darkness = clampf(darkness, 0.0, 1.0)
	_dark.color.a = _darkness


func _caption_at(time_s: float) -> float:
	return clampf(minf(time_s - CAPTION_FROM_S, CAPTION_UNTIL_S + CAPTION_FADES_S - time_s) / CAPTION_FADES_S, 0.0, 1.0)


# Her words


## They come from the camera: the child Mouth is before it.
func _say(id: StringName) -> void:
	if Lines.find(id) == null:
		push_error("Intro: there is no line \"%s\"" % id)
		return
	VoicePlayer.play(id, _camera)


## How long the lines of a shot will take, with the pauses between them.
func _speaking_s(shot: Shot) -> float:
	var sum_s: float = BETWEEN_LINES_S * (shot.lines.size() - 1)
	for id: StringName in shot.lines:
		var line: Lines.Line = Lines.find(id)
		if line == null:
			continue
		if ResourceLoader.exists(line.audio):
			sum_s += (load(line.audio) as AudioStream).get_length() + VoicePlayer.PAUSE_S
		else:
			sum_s += line.text.length() / VoicePlayer.LETTERS_PER_S
	return maxf(sum_s, WITHOUT_WORDS_S)


# The camera


func _look_as_wide_as(view_deg: float, window: Vector2) -> void:
	var is_wider: bool = window.x / window.y > USUAL_SHAPE
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT if is_wider else Camera3D.KEEP_WIDTH
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(view_deg) * 0.5) / USUAL_SHAPE)) if is_wider else view_deg


## It sets off and arrives softly.
func _place_camera(at_s: float) -> void:
	var way: Array[Vector3] = _shots[_number].way
	var share: float = smoothstep(0.0, _way_s, at_s)
	_camera.look_at_from_position(way[0].lerp(way[2], share), way[1].lerp(way[3], share))


# Going on to the game


func _leads_away(event: InputEvent) -> bool:
	var key: InputEventKey = event as InputEventKey
	if not DebugKeys.are_on or key == null or not key.pressed or key.echo:
		return false
	return key.physical_keycode == KEY_F4 or DebugKeys.find_zone(get_tree(), key) != null


func _listen_for_skip(delta: float) -> void:
	if _part != Part.SHOT:
		return
	_hint_left_s = maxf(_hint_left_s - delta, 0.0)
	_hint.visible = _hint_left_s > 0.0
	var is_held: bool = SKIP_ACTIONS.any(func(action: StringName) -> bool: return Input.is_action_pressed(action))
	_can_skip = _can_skip or not is_held
	_skip_held_s = _skip_held_s + delta if is_held and _can_skip else 0.0
	if _skip_held_s >= SKIP_HELD_S:
		_part = Part.LEAVING
		VoicePlayer.break_off()
		_caption.hide()
		_hint.hide()
