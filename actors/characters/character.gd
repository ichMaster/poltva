class_name Character
extends Node3D
## One of the named characters, or the guard of the footbridge: stands at a place of the level
## that is dry in the water state of the moment, does something there, and talks to the player
## when she presses E. What they say is in data/talks.json, CharacterTalk plays it.
##
## A character whose place of every day is flooded has a second, higher one: "way" leads there.
## It is walked when the water changes, and nobody can be spoken to on the way.
##
## After the choice some of them are at another place for good, whatever the water does. The
## player is in the sluice hall then and sees neither of the two places, so they are there at once.
##
## With a weapon in her hands she cannot talk to them, and the prompt tells her so. While the
## bell rings they look at the water. Once the final shot has begun nobody talks.
##
## The player walks round the Target, as she does round the enemies. It hears of no blow.

const GROUP: StringName = &"characters"
const BALANCE: Balance = preload("res://data/balance.tres")
## Instead of the prompt of the Interactable while she holds a weapon.
const PROMPT_WITH_WEAPON: String = "Сховайте зброю, щоб поговорити"
## Where the mouth is, as a share of the height.
const MOUTH_SHARE: float = 0.9
## Her eyes are above the head of a child, and looking straight ahead is enough all the same.
const REACHED_UP_TO_M: float = 1.8
## How fast they turn, in radians per second, and how softly the turn ends.
const TURNS: float = 3.0
const TURN_EASE: float = 4.5
## Turned away less than this they do what they do here. In between they step on the spot.
const FACES_RAD: float = 0.06
## Whoever comes this near is looked at, also without a word.
const WATCHES_M: float = 3.5
## After a conversation they look at her for so long.
const LOOKS_AFTER_S: float = 1.5
## A silhouette changes its pose once in this many frames, and beyond this distance never.
const SILHOUETTE_EVERY_FRAMES: int = 3
const STILL_BEYOND_M: float = 60.0

## The name in data/talks.json.
@export var who: StringName
## The body, one of FigureModel.named.
@export var build: String
@export_group("Rest")
## What they do here by turns, and how far they turn aside for each, in degrees to the left.
@export var rest_clips: Array[StringName] = [&"idle"]
@export var rest_turns_deg: Array[float] = [0.0]
## The same at the higher place, without turning aside.
@export var up_clips: Array[StringName] = [&"idle"]
## For how long, at least and at most.
@export var rest_s: Vector2 = Vector2(9.0, 22.0)
## Everybody looks at the water when the bell rings, except the one who rings it.
@export var minds_bell: bool = true
## What they do meanwhile. Without water in view nobody leans over a rail.
@export var bell_clip: StringName = &"look"
@export_group("Water")
## From here to the higher place, which is the last one and says where they look there. Empty:
## it is dry here in every state.
@export var way: Array[Marker3D] = []
## In these states they are at the higher place.
@export_flags("Drought:1", "Working:2", "Surge:4") var up_in: int = 4
## How far beside the way they can walk to pass the player.
@export var room_beside_m: float = 0.5
@export_group("After the choice")
## Empty: the choice changes nothing about where they are.
@export var after_truth: PlaceAfterChoice
@export var after_silence: PlaceAfterChoice

static var _used_usec: int = 0

var _figure: Figure
## A lantern at the belt, where it hangs at rest, and the bone it hangs on.
var _lantern: Node3D
var _lantern_at_rest: Transform3D
var _hips: int = 0
var _way: CharacterWay
## Where they look when nothing else is going on, here and at the higher place.
var _headings: Array[float] = []
var _heading: float = 0.0
var _turn_speed: float = 0.0
var _is_up: bool = false
## Where they are after the choice. Null before it, and if it changes nothing for them.
var _last_place: PlaceAfterChoice

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _rest: int = 0
var _rest_left_s: float = 0.0
var _attention_s: float = 0.0
var _bell_left_s: float = 0.0
var _frame: int = 0
## When each talk was begun last, counted in talks.
var _told: Dictionary[StringName, int] = {}
var _told_count: int = 0

@onready var _interactable: Interactable = $Interactable
@onready var _talk: CharacterTalk = $Talk
@onready var _prompt: String = _interactable.prompt


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	_random.seed = hash(who)
	_rest_left_s = _random.randf_range(rest_s.x, rest_s.y)
	_dress()
	var height_m: float = FigureModel.HEIGHTS_M[build]
	($Target as Target).height_m = height_m
	($Mouth as Node3D).position.y = height_m * MOUTH_SHARE
	_interactable.size.y = maxf(height_m, REACHED_UP_TO_M)
	_interactable.position.y = _interactable.size.y * 0.5
	_interactable.used.connect(_on_used)
	_talk.ended.connect(func() -> void: _attention_s = LOOKS_AFTER_S)
	_set_places()
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	QuestState.choice_made.connect(_on_choice_made)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	QuestState.level_ended.connect(func(_choice: StringName) -> void: _talk.break_off())
	if minds_bell:
		QuestState.bell_rang.connect(_on_bell_rang)
	_go_at_once()


func _physics_process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	_live(delta)
	add_used_usec(started)


func _process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	_animate(delta)
	add_used_usec(started)


## For the monitor of Characters: adds the time since `started`, from Time.get_ticks_usec().
static func add_used_usec(started: int) -> void:
	_used_usec += Time.get_ticks_usec() - started


## The time that all characters have used since the start of the app.
static func get_used_usec() -> int:
	return _used_usec


## One tick of their life.
func _live(delta: float) -> void:
	var her: Target = Target.find_player(get_tree())
	if _way != null:
		_go_on(delta, her)
	_attention_s = maxf(_attention_s - delta, 0.0)
	_bell_left_s = maxf(_bell_left_s - delta, 0.0)
	_rest_left_s -= delta
	if _rest_left_s <= 0.0:
		_rest += 1
		_rest_left_s = _random.randf_range(rest_s.x, rest_s.y)
	_turn_to(_wanted_heading(her), delta)
	_offer_talk(her)


func _animate(delta: float) -> void:
	_frame += 1
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	_figure.look_from(camera.global_position)
	if _figure.detail == Figure.Detail.NEAR:
		_show(delta)
		_show_face(delta)
	elif _frame % SILHOUETTE_EVERY_FRAMES == 0 \
			and camera.global_position.distance_to(global_position) < STILL_BEYOND_M:
		_show(delta * SILHOUETTE_EVERY_FRAMES)


## Whether E would begin a conversation now.
func can_talk() -> bool:
	var her: Target = Target.find_player(get_tree())
	return her != null and not her.holds_weapon and _is_free()


func is_talking() -> bool:
	return _talk.is_going_on()


func is_on_the_way() -> bool:
	return _way != null and not _way.is_at(_is_up)


func get_figure() -> Figure:
	return _figure


## The clip that is shown now, by the names of FigureModel.
func get_clip() -> StringName:
	if is_on_the_way():
		return &"climb" if _way.is_climbing else &"hurry" if _hurries() else &"walk"
	if absf(_turn_speed) > 0.0:
		return &"stroll"
	if _is_speaking():
		return &"talk"
	if _hears_bell():
		return bell_clip
	if _talk.is_going_on() or _attention_s > 0.0 or _is_hushed(Target.find_player(get_tree())):
		return &"idle"
	return up_clips[_rest % up_clips.size()] if _is_up else rest_clips[_rest % rest_clips.size()]


## Whether their voice sounds.
func _is_speaking() -> bool:
	return _talk.is_speaking()


## Which talk begins with E now. Null if there is none.
func choose_talk() -> Talks.Talk:
	return _whose_turn(Talks.allowed_with(who))


## The first one, or of those that take turns with it the one that was not told for the longest.
func _whose_turn(allowed: Array[Talks.Talk]) -> Talks.Talk:
	if allowed.is_empty():
		return null
	var first: Talks.Talk = allowed[0]
	if not first.takes_turns:
		return first
	for talk: Talks.Talk in allowed:
		if talk.takes_turns and talk.water == first.water and talk.requires == first.requires \
				and talk.unless == first.unless and _told.get(talk.id, 0) < _told.get(first.id, 0):
			first = talk
	return first


## "her" is the player.
func begin_talk(her: Node3D) -> void:
	var talk: Talks.Talk = choose_talk()
	if talk == null:
		return
	_told_count += 1
	_told[talk.id] = _told_count
	_talk.begin(talk, her)


func _on_used(user: Node3D) -> void:
	if can_talk():
		begin_talk(user)


## Whether nothing but a weapon in her hands would keep them from talking to her.
func _is_free() -> bool:
	return not is_on_the_way() and not _talk.is_going_on() and not QuestState.is_ended() \
			and not VoicePlayer.is_talking() and not VoicePlayer.is_asking()


## With a weapon in her hands the prompt only tells her to put it away.
func _offer_talk(her: Target) -> void:
	_interactable.enabled = her != null and _is_free()
	_interactable.only_tells = her != null and her.holds_weapon
	_interactable.prompt = PROMPT_WITH_WEAPON if _interactable.only_tells else _prompt


# The body


func _dress() -> void:
	_figure = Figure.new()
	_figure.name = "Figure"
	# It is placed in the level and not in the character: the steps tell it how a ladder leans.
	_figure.top_level = true
	add_child(_figure)
	_figure.dress_as(FigureModel.shared(), build, _random.randf())
	# A lantern, or only the light of one that the body holds, turns with it.
	_lantern = get_node_or_null(^"Lantern") as Node3D
	if _lantern != null:
		_lantern.reparent(_figure, false)
		_lantern_at_rest = _lantern.transform
		_hips = FigureModel.shared().find_bone("pelvis")


func _show(delta: float) -> void:
	var clip: StringName = get_clip()
	if not is_on_the_way() and clip != &"stroll":
		_figure.act(clip, delta)
	elif clip == &"hurry" or clip == &"climb":
		_figure.animate_as(clip, _way.speed, delta)
	else:
		_figure.animate(_way.speed if is_on_the_way() else absf(_turn_speed) * 0.2, delta)


## The head and the eyes follow her while she is near or spoken to, and the mouth moves with the
## voice. A lantern at the belt goes with the hips.
func _show_face(delta: float) -> void:
	if _lantern != null and _lantern.visible:
		_lantern.transform = _figure.get_bone_pose(_hips) * _lantern_at_rest
	if not _figure.is_close:
		return
	var her: Target = Target.find_player(get_tree())
	var is_wanted: bool = her != null and not is_on_the_way() and not _hears_bell() \
			and (_talk.is_going_on() or _attention_s > 0.0 or her.global_position.distance_to(global_position) < WATCHES_M)
	_figure.watch(her.eyes if is_wanted else Vector3.ZERO, delta, is_wanted)
	_figure.speak(_is_speaking(), delta)


func _wanted_heading(her: Target) -> float:
	if is_on_the_way():
		return _way.heading
	if _hears_bell():
		# The canal lies along x = 0.
		return signf(global_position.x) * PI * 0.5
	if her != null and _faces(her):
		var to_her: Vector3 = her.global_position - global_position
		return atan2(-to_her.x, -to_her.z)
	return _headings[1] if _is_up else _headings[0] + deg_to_rad(rest_turns_deg[_rest % rest_turns_deg.size()])


## Whether they turn to her from what they do.
func _faces(her: Target) -> bool:
	return _talk.is_going_on() or _attention_s > 0.0 or _is_hushed(her)


func _on_bell_rang(duration: float) -> void:
	_bell_left_s = maxf(_bell_left_s, duration)


## Whether the bell rings and they have nothing to say. A drawn weapon goes before it, as for the
## residents. At a place after the choice there is no rail to look over.
func _hears_bell() -> bool:
	return _bell_left_s > 0.0 and _last_place == null and not _talk.is_going_on() \
			and not _is_hushed(Target.find_player(get_tree()))


## Whoever sees a drawn weapon is silent and looks at her.
func _is_hushed(her: Target) -> bool:
	return her != null and her.holds_weapon \
			and her.global_position.distance_to(global_position) < BALANCE.hush_radius_m


func _turn_to(heading: float, delta: float) -> void:
	var rest: float = angle_difference(_heading, heading)
	_turn_speed = 0.0
	if absf(rest) > FACES_RAD:
		_turn_speed = clampf(rest * TURN_EASE, -TURNS, TURNS)
		rest = _turn_speed * delta
	_heading += rest
	_figure.place(global_position, _heading)


# Water


func _set_places() -> void:
	_heading = global_rotation.y
	_headings = [_heading, _heading]
	if way.is_empty():
		return
	_headings[1] = way[-1].global_rotation.y
	var points: PackedVector3Array = [global_position]
	for marker: Marker3D in way:
		points.append(marker.global_position)
	_way = CharacterWay.new(points, room_beside_m)


func _go_on(delta: float, her: Target) -> void:
	# They go up as soon as the water rises, and down once it stands still again.
	var is_wanted_up: bool = _is_wanted_up()
	if is_wanted_up != _is_up and (is_wanted_up or not WaterSystem.is_moving()):
		_is_up = is_wanted_up
	if not is_on_the_way():
		return
	_talk.break_off()
	var others: PackedVector3Array = [her.global_position] if her != null else []
	_way.advance(delta, _is_up, _walks_m_s(),
			BALANCE.resident_hurry_climb_m_s if _is_up else BALANCE.resident_climb_m_s, others)
	global_position = _way.position


func _is_wanted_up() -> bool:
	return up_in & (1 << WaterSystem.get_state()) != 0


## Whether they run on the way.
func _hurries() -> bool:
	return _is_up


func _walks_m_s() -> float:
	return BALANCE.resident_hurry_m_s if _hurries() else BALANCE.resident_fastest_m_s


## The water was put there at once, for example after a failure: so are they.
func _on_water_state_changed(_state: WaterSystem.State) -> void:
	# The level has been taken out of the tree, but not freed.
	if not is_inside_tree():
		return
	if not WaterSystem.is_moving():
		_go_at_once()


func _go_at_once() -> void:
	if _last_place != null:
		_stay_at(_last_place)
	elif _way != null:
		_is_up = _is_wanted_up()
		if is_on_the_way():
			_talk.break_off()
		_way.put_at(_is_up)
		global_position = _way.position
	_heading = _headings[1 if _is_up else 0]
	_turn_to(_heading, 0.0)


# The choice


func _on_choice_made(choice: StringName) -> void:
	_last_place = _place_after(choice)
	if _last_place != null and is_inside_tree():
		_go_at_once()


## In a loaded game the choice has been made before this level began.
func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_last_place = _place_after(QuestState.get_choice())
	if _last_place != null and is_inside_tree():
		_go_at_once()


func _place_after(choice: StringName) -> PlaceAfterChoice:
	match choice:
		QuestState.TRUTH:
			return after_truth
		QuestState.SILENCE:
			return after_silence
		_:
			return null


## They stay there for good: nothing leads back from the choice in this level.
func _stay_at(place: PlaceAfterChoice) -> void:
	if _way != null or not global_position.is_equal_approx(place.global_position):
		_talk.break_off()
	_way = null
	_is_up = false
	global_position = place.global_position
	_headings = [place.global_rotation.y, place.global_rotation.y]
	rest_clips = place.clips
	rest_turns_deg = place.turns_deg
	place.show()
	if _lantern != null and place.without_lantern:
		_lantern.hide()
