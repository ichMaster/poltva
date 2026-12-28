class_name Hnat
extends Character
## The head of the Masons, with the lantern that shows his office at his belt.
##
## After the choice he waits for her in the hall with the lantern in his raised hand, and speaks to her when Rescue
## says so. Nobody can speak to him with E there. A cone of light comes from the lantern and follows her softly as
## soon as she is in the hall.
##
## After the truth he stands on the middle tier before the door of the upper walkway, at the place "after_truth",
## and the cone rests on that door until she comes out. In the final shots he is still there, with the lantern
## at his belt.
##
## After the silence he is the one who gets her out of the water, and stands at the edge of the lifted
## lowest tier near the wall with the water marks: at the place "after_silence". The cone goes over the water
## until she is in the hall. Another light, wide and weak, always lies on the wall with the
## marks: whoever swims to him below the deck does not see the lantern any more, but this wall. He calls
## her, beckons and pulls her out by the hand. In the final shot he is back on the quay as on any other day.

## The bone from which the lantern hangs in his left hand, and where it hangs then, from the feet of the
## model at rest: with its ring in the fist.
const HAND_BONE: String = "lantern"
const IN_HAND: Vector3 = Vector3(-0.232, 0.61, -0.045)
## The light of the lantern is so far before it, so that it falls on him too and not only on his hand.
const LIGHT_BEFORE: Vector3 = Vector3(0.0, 0.05, -0.4)
## The lit air around the lantern, the glints on the water and the dust come from this group.
const LAMP_GROUP: StringName = &"station_lamps"
## So long after the end of the level the picture is dark, but for the last twentieth of a second. The next one must not
## show the cone on the water.
const DARK_AFTER_S: float = Ending.GOES_DARK_S - 0.05

const CALLS: StringName = &"shine_call"
const WAVES: StringName = &"shine_wave"
const TALKS: StringName = &"shine_talk"
const PULLS: StringName = &"pull_out"

@export_group("The raised lantern")
## The light all around it, and how far it reaches, once she is in the hall. Until then it is as at his
## belt: as long as the lamps of the hall still glow, a stronger one would take the place of one of them on
## the end wall, because a mesh has only 8. It grows so fast that nobody sees it begin.
@export var raised_energy: float = 3.0
@export var raised_range_m: float = 6.5
@export var grows_s: float = 0.8
## How fast the cone follows her: the share of the way that is left falls to a third in this time.
@export var follows_s: float = 0.5
## As long as she is not in the hall the cone rests on the first one after the truth. After the silence it goes
## between the other two and back in so long a time.
@export var looks_at_door: Marker3D
@export var looks_from: Marker3D
@export var looks_to: Marker3D
@export var looks_round_s: float = 9.0
## The middle of the marks on the wall. The light on them begins so far from the lantern, past his own coat.
@export var mark: Marker3D
@export var passes_him_m: float = 1.3
## When she is out of the water the cone goes out. The light around the lantern is before her face then, and
## grows weaker to this share. Both take so long.
@export_range(0.0, 1.0, 0.01) var near_her_share: float = 0.4
@export var settles_s: float = 1.6
@export_group("")

## He is at his place after the choice and holds the lantern up.
var _shines: bool = false
## What he goes back to for the final shot.
var _usual_way: CharacterWay
var _usual_headings: Array[float] = []
var _usual_clips: Array[StringName] = []
var _usual_turns: Array[float] = []
var _hand: int = 0
var _light_at_belt: Vector3
var _energy_at_belt: float
var _range_at_belt: float
var _beam_energy: float
## How far the light around the lantern has grown: 0 to 1.
var _grown: float = 0.0
## How far the light has changed from a call over the water to a talk: 0 to 1.
var _settled: float = 0.0
## Where the cone falls now.
var _aim: Vector3
var _looks_s: float = 0.0
## How long he has been pulling her out, or -1.
var _pulls_s: float = -1.0
## She is in the hall, or in the opening in its end wall. From here he can see her.
var _sees_her: bool = false
## She is out of the water, or on the way out.
var _has_her: bool = false
## One of his lines sounds.
var _speaks: bool = false
## After the truth, once the level has ended: how long he still holds the lantern up.
var _shines_for_s: float = INF

@onready var _beam: SpotLight3D = $Beam
@onready var _on_marks: SpotLight3D = $OnMarks
@onready var _light: OmniLight3D = $Lantern/Light


func _ready() -> void:
	_beam.hide()
	_on_marks.hide()
	_light_at_belt = _light.position
	_energy_at_belt = _light.light_energy
	_range_at_belt = _light.omni_range
	_beam_energy = _beam.light_energy
	_hand = FigureModel.shared().find_bone(HAND_BONE)
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)
	QuestState.level_ended.connect(_on_level_ended)
	super()


## Whether he waits for her or talks to her with the lantern in his raised hand.
func is_shining() -> bool:
	return _shines


## Where the cone of light comes from and where it falls.
func get_beam() -> SpotLight3D:
	return _beam


func get_aim() -> Vector3:
	return _aim


## From Rescue: she has come.
func _on_saw_her() -> void:
	_sees_her = true


## From Rescue: he pulls her out of the water, or she stands before him already.
func _on_took_her(how: Rescue.How, _to: Transform3D) -> void:
	_has_her = true
	_pulls_s = 0.0 if how == Rescue.How.BY_THE_HAND else -1.0


func _on_checkpoint_restored(stage: int, place: Transform3D) -> void:
	_sees_her = false
	_has_her = false
	_pulls_s = -1.0
	_grown = 0.0
	_settled = 0.0
	super(stage, place)


func get_clip() -> StringName:
	if not _shines:
		return super()
	if _pulls_s >= 0.0:
		return PULLS
	if _has_her:
		return TALKS
	return CALLS if _speaks else WAVES


# The place


func _stay_at(place: PlaceAfterChoice) -> void:
	if not _shines and not QuestState.is_ended():
		_usual_way = _way
		_usual_headings = _headings
		_usual_clips = rest_clips
		_usual_turns = rest_turns_deg
		_raise_lantern(true)
	super(place)


## After the silence the final shots show him at the working water, where he always is then.
func _go_at_once() -> void:
	if _shines and QuestState.is_ended() and _last_place == after_silence:
		_last_place = null
		_way = _usual_way
		_headings = _usual_headings
		rest_clips = _usual_clips
		rest_turns_deg = _usual_turns
		_raise_lantern(false)
	super()


## The final shots put the water back after the silence, and he goes back with it. If somebody has done that already
## with the keys for checking, no change of the water tells him any more. After the truth the water stands as it is,
## and he takes the lantern down when the picture has become dark.
func _on_level_ended(choice: StringName) -> void:
	if not is_inside_tree() or not _shines:
		return
	if choice == QuestState.TRUTH:
		_shines_for_s = DARK_AFTER_S
	elif not WaterSystem.is_moving() and WaterSystem.get_state() == WaterSystem.State.WORKING:
		_go_at_once()


func _raise_lantern(is_raised: bool) -> void:
	_shines = is_raised
	_beam.visible = is_raised
	_on_marks.visible = is_raised and _last_place == after_silence
	_light.position = LIGHT_BEFORE if is_raised else _light_at_belt
	_light.light_energy = _energy_at_belt
	_light.omni_range = _range_at_belt
	if is_raised:
		_light.add_to_group(LAMP_GROUP)
		_aim = _look_for_her()
	else:
		_light.remove_from_group(LAMP_GROUP)


# What he does there


## He keeps his eyes on her, also when nobody else sees her any more: see Rescue.
func _live(delta: float) -> void:
	super(delta)
	if not _shines:
		return
	_shines_for_s -= delta
	if _shines_for_s <= 0.0:
		_raise_lantern(false)
		return
	if _pulls_s >= 0.0:
		_pulls_s += delta
		if _pulls_s >= Rescue.PULL_S:
			_pulls_s = -1.0


func _is_free() -> bool:
	return super() and not _shines


func _wanted_heading(her: Target) -> float:
	if not _shines:
		return super(her)
	var seen: Target = _find_her()
	if seen == null:
		return _headings[0]
	var way: Vector3 = seen.global_position - global_position
	return atan2(-way.x, -way.z)


## The player, once he can see her. Target.find_player() does not find her any more: see Rescue.
func _find_her() -> Target:
	return get_tree().get_first_node_in_group(Target.PLAYER_GROUP) as Target if _sees_her else null


func _animate(delta: float) -> void:
	super(delta)
	if _shines:
		_shine(delta)


func _show(delta: float) -> void:
	if _pulls_s >= 0.0:
		_figure.act_at(PULLS, _pulls_s / Rescue.PULL_S, delta)
	else:
		super(delta)


func _show_face(delta: float) -> void:
	if not _shines:
		super(delta)
		return
	_lantern.transform = _figure.get_bone_pose(_hand) * Transform3D(Basis.IDENTITY, IN_HAND)
	if not _figure.is_close:
		return
	var her: Target = _find_her()
	_figure.watch(her.eyes if her != null else Vector3.ZERO, delta, her != null)
	_figure.speak(_speaks, delta)


func _shine(delta: float) -> void:
	_looks_s += delta
	var her: Target = _find_her()
	var wanted: Vector3 = her.eyes if her != null else _look_for_her()
	_aim = _aim.lerp(wanted, 1.0 - exp(-delta / follows_s))
	_beam.global_position = _lantern.global_position
	_beam.look_at(_aim)
	if _on_marks.visible:
		var to_marks: Vector3 = _lantern.global_position.direction_to(mark.global_position)
		_on_marks.global_position = _lantern.global_position + to_marks * passes_him_m
		_on_marks.look_at(mark.global_position)
	_settled = move_toward(_settled, 1.0 if _has_her else 0.0, delta / settles_s)
	var soft: float = smoothstep(0.0, 1.0, _settled)
	_beam.light_energy = _beam_energy * (1.0 - soft)
	# The water can show only one light like this: once the cone is out, that of the final shots gets its place.
	_beam.visible = _settled < 1.0
	_grown = move_toward(_grown, 1.0 if _sees_her else 0.0, delta / grows_s)
	_light.light_energy = lerpf(_energy_at_belt, raised_energy, _grown) * lerpf(1.0, near_her_share, soft)
	_light.omni_range = lerpf(_range_at_belt, raised_range_m, _grown)


## Where the cone falls while he waits.
func _look_for_her() -> Vector3:
	if _last_place == after_truth:
		return looks_at_door.global_position
	return looks_from.global_position.lerp(looks_to.global_position, 0.5 - 0.5 * cos(TAU * _looks_s / looks_round_s))


func _on_line_began(line: StringName) -> void:
	_speaks = _is_his(line)


func _on_line_ended(line: StringName) -> void:
	if _is_his(line):
		_speaks = false


func _is_his(id: StringName) -> bool:
	var line: Lines.Line = Lines.find(id)
	return line != null and line.speaker == who
