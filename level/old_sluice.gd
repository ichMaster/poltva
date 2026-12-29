class_name OldSluice
extends Node3D
## The old sluice at the end of the settling chamber: an iron leaf, 8.6 m high, in the far wall of a
## tower. Its name stands on it in large letters, a little above the eyes of whoever is on the iron walkway before
## it. Two racks lift it, and it has a wheel of its own on the balcony opposite. Nobody has turned it for decades.
## The origin is the middle of its sill on the face of the wall, and +X points into the tower.
##
## The drive goes around the leaf, so that nothing stands before its name for whoever is at the wheel or on the
## walkway: from the wheel a cross shaft goes to the side wall, a shaft along that wall to the far one, and an
## upright shaft there up to the axle of the pinions. The gears between them are in cases.
##
## Before stage 5 the wheel is rusted in. When the dam has cracked the leaf groans, rust trickles from
## it and the wheel trembles, so that whoever looks for the wheel that Ostap means finds it. It turns
## in three jerks while the key is held, and the leaf comes up with each of them. What is turned stays
## turned. Once the leaf is up, the choice QuestState.SILENCE is made. After the other choice the wheel
## is jammed as the leaf stands.
##
## The leaf, the shafts and the wheel are nodes of their own, because each of them moves. The blocks in this
## scene are solid. What is seen of them comes from models/old_sluice.glb.

## The prompts, as keys in texts/.
const REST_TEXT: String = "PROMPT_SLUICE_REST"
const OPEN_TEXT: String = "PROMPT_SLUICE_OPEN"
const OPENED_TEXT: String = "PROMPT_SLUICE_OPENED"
const BALANCE: Balance = preload("res://data/balance.tres")
const RUST_SOUND: StringName = &"wheel_rusted"
const TURN_SOUND: StringName = &"sluice_turn"
const GROAN_SOUND: StringName = &"sluice_groan"
const RATTLE_SOUND: StringName = &"wheel_rattle"
## The jerks of the sound sluice_turn, how long all of them take in it, and the share of each in which
## the iron only shrieks before it gives way.
const JERKS: int = 3
const SOUND_TURNS_S: float = 3.0
const STUCK_SHARE: float = 0.45
const RUST_GRAINS: int = 120
## Most of the rust falls from the racks above the leaf, the rest from the cross shaft beside the wheel.
const RUST_AT_WHEEL: float = 0.4
## The colour of such a grain in the shader: it ends on the balcony and not in the water.
const ENDS_ON_BALCONY: Color = Color(1.0, 0.0, 0.0)
const ENDS_IN_WATER: Color = Color(0.0, 0.0, 0.0)
const DROPS: int = 70
const SEED: int = 17

## How far the leaf comes up, and half the width of the opening.
@export var leaf_lift_m: float = 3.0
@export var half_width_m: float = 2.0
@export_group("Drive")
## How often the wheel turns until the leaf is up, and with it the cross shaft and the shaft along the wall, and
## the radius of the small gear wheels at the racks. The wheel ends with the gap between two of its grips at the top,
## so that nothing is before the name on the raised leaf.
@export var wheel_turns: float = 1.5
@export var shaft_turns: float = 1.5
@export var pinion_radius_m: float = 0.16
@export_group("Strain")
## Under the pressure of the water the leaf groans for the first time so long after the crack, and
## then again and again. The wheel trembles by this angle for as long as a groan lasts, and between
## them by a part of it.
@export var first_groan_s: float = 1.4
@export var groans_every_s: float = 5.5
@export var groan_lasts_s: float = 2.4
@export var trembles_deg: float = 1.1
@export var trembles_between: float = 0.25
## How often it trembles in a second.
@export var trembles_per_s: float = 11.0
## A try before stage 5, or after the bell, moves the wheel by this angle and back.
@export var gives_way_deg: float = 1.6
@export var gives_way_s: float = 0.35
@export_group("Water")
## How much of the water that an open sluice takes comes through the joints of the closed leaf, once the
## water stands so high above the sill. That is a little more than in the working state.
@export_range(0.0, 1.0) var leaks: float = 0.14
@export var leaks_above_m: float = 2.2

## How far the wheel has been turned, from 0 to 1, and how high the leaf is with it.
var _turned: float = 0.0
var _lift: float = 0.0
var _user: Node3D
## Since the crack, or less than zero while nothing presses on the leaf.
var _strained_s: float = -1.0
var _groans: int = 0
## Seconds since the last groan, and since the last try of a wheel that does not turn.
var _since_groan_s: float = INF
var _since_try_s: float = INF
var _leaf_down_y: float = 0.0
var _runs_s: float = 0.0

@onready var _leaf: Node3D = $Leaf
@onready var _pinions: Node3D = $Drive/Pinions
@onready var _cross: Node3D = $Drive/Cross
@onready var _shaft: Node3D = $Drive/Shaft
@onready var _upright: Node3D = $Drive/Upright
@onready var _wheel: Node3D = $Wheel/Turning
@onready var _interactable: Interactable = $Wheel/Interactable
@onready var _wheel_sound: AudioStreamPlayer3D = $Wheel/Sound
@onready var _rattle_sound: AudioStreamPlayer3D = $Wheel/RattleSound
@onready var _leaf_sound: AudioStreamPlayer3D = $LeafSound
@onready var _trickle: AudioStreamPlayer3D = $Trickle
@onready var _water: Overflow = $Water
@onready var _rust: MultiMeshInstance3D = $Rust
@onready var _drops: MultiMeshInstance3D = $Drops
@onready var _rust_material: ShaderMaterial = _rust.material_override
@onready var _drop_material: ShaderMaterial = _drops.material_override


func _ready() -> void:
	Sounds.load_early([RUST_SOUND, TURN_SOUND, GROAN_SOUND, RATTLE_SOUND])
	_leaf_down_y = _leaf.position.y
	_scatter()
	_interactable.used.connect(_on_used)
	QuestState.stage_changed.connect(_on_stage_changed)
	QuestState.choice_made.connect(_on_choice_made)
	QuestState.choice_missed.connect(_show_offer)
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _settle())
	WaterSystem.sluice_level_changed.connect(func(_height: float) -> void: _follow_water())
	QuestState.level_ended.connect(func(_choice: StringName) -> void: _trickle.stop())
	_trickle.finished.connect(_trickle.play)
	_settle()


## How high the leaf is, from 0 to 1.
func get_lift() -> float:
	return _lift


## Whether somebody turns the wheel now.
func is_turning() -> bool:
	return _user != null


func _physics_process(delta: float) -> void:
	if _user == null:
		# The choice was made without her, for example with a debug key.
		if QuestState.get_choice() == QuestState.SILENCE and _turned < 1.0:
			turn(delta)
		return
	if _still_turns():
		turn(delta)
	else:
		_let_go()


## Turns the wheel for so long. Called every physics tick while the key is held; tests call it directly.
func turn(delta: float) -> void:
	var jerk: int = floori(_turned * JERKS)
	var is_first: bool = is_zero_approx(fposmod(_turned * JERKS, 1.0))
	if is_first and jerk < JERKS:
		Sounds.play_at(_leaf_sound, GROAN_SOUND)
	_turned = minf(_turned + delta / BALANCE.old_wheel_turn_s, 1.0)
	# The end of a jerk is met exactly, so that the next one begins with its groan. The sum of many short
	# times can end a hair before it.
	if floori(_turned * JERKS + 0.0001) > jerk:
		_turned = float(jerk + 1) / JERKS
	_put_leaf()
	if _turned >= 1.0:
		_user = null
		QuestState.choose(QuestState.SILENCE)


## Runs while something moves here, or while water comes through.
func _process(delta: float) -> void:
	_runs_s += delta
	_since_try_s += delta
	_since_groan_s += delta
	if _is_strained():
		_strained_s += delta
		if _strained_s >= first_groan_s + _groans * groans_every_s:
			_groan()
	_place_wheel()
	_rust_material.set_shader_parameter(&"passed_s", _runs_s)
	_rust_material.set_shader_parameter(&"strength", _shaking())
	_drop_material.set_shader_parameter(&"passed_s", _runs_s)
	_rust.visible = _is_strained()
	if not _is_strained() and not _drops.visible and _since_try_s > gives_way_s:
		set_process(false)


func _is_strained() -> bool:
	return _strained_s >= 0.0 and _turned < 1.0


## The leaf groans, and what holds it shakes: from 0 to 1.
func _shaking() -> float:
	if not _is_strained():
		return 0.0
	if is_turning():
		return 1.0
	return maxf(trembles_between, 1.0 - _since_groan_s / groan_lasts_s)


func _groan() -> void:
	_groans += 1
	if is_turning():
		return
	_since_groan_s = 0.0
	Sounds.play_at(_leaf_sound, GROAN_SOUND)
	Sounds.play_at(_rattle_sound, RATTLE_SOUND)


## Whoever uses it without a key, such as a test, only touches it.
func _still_turns() -> bool:
	var her: Player = _user as Player
	return (her != null and QuestState.can_choose() and Input.is_action_pressed(&"interact")
			and her.takes_keys() and her.get_target() == _interactable)


func _let_go() -> void:
	_user = null
	_wheel_sound.stop()
	QuestState.keep_choosing(false)


func _on_used(user: Node3D) -> void:
	if _user != null:
		return
	if QuestState.can_choose() and _turned < 1.0:
		_user = user
		QuestState.keep_choosing(true)
		Sounds.play_at(_wheel_sound, TURN_SOUND)
		_wheel_sound.pitch_scale = SOUND_TURNS_S / BALANCE.old_wheel_turn_s
		_wheel_sound.seek(_turned * SOUND_TURNS_S)
	else:
		_since_try_s = 0.0
		_wheel_sound.pitch_scale = 1.0
		Sounds.play_at(_wheel_sound, RUST_SOUND)
	set_process(true)


## In each jerk the iron holds at first, and then the leaf comes up at once.
static func lift_after(turned: float) -> float:
	var jerks: float = turned * JERKS
	var done: float = floorf(jerks)
	return (done + smoothstep(STUCK_SHARE, 1.0, jerks - done)) / JERKS


func _put_leaf() -> void:
	_lift = lift_after(_turned)
	_leaf.position.y = _leaf_down_y + leaf_lift_m * _lift
	_let_trickle(_trickle.playing and _lift <= 0.0)
	_pinions.rotation.z = -leaf_lift_m * _lift / pinion_radius_m
	_upright.rotation.y = -_pinions.rotation.z
	# Two bevel gears of the same size at each corner, so all three turn by the same angle.
	_cross.rotation.z = TAU * shaft_turns * _lift
	_shaft.rotation.x = TAU * shaft_turns * _lift
	_let_water_through()
	_place_wheel()


func _place_wheel() -> void:
	var trembling: float = trembles_deg * _shaking() * sin(_runs_s * trembles_per_s * TAU) * sin(_runs_s * trembles_per_s * 2.3)
	var tried: float = gives_way_deg * sin(PI * clampf(_since_try_s / gives_way_s, 0.0, 1.0))
	_wheel.rotation.z = -TAU * wheel_turns * _lift + deg_to_rad(trembling - tried)


## The dam cracks, and the water presses on the leaf. After a failure it does so anew.
func _on_stage_changed(stage: int) -> void:
	if stage == QuestState.LAST_STAGE and QuestState.get_choice().is_empty():
		_strained_s = 0.0
		_groans = 0
		set_process(true)
	_show_offer()


func _on_choice_made(_choice: StringName) -> void:
	_let_go_quietly()
	_strained_s = -1.0
	_show_offer()


## The sound of the last jerk goes on to its end.
func _let_go_quietly() -> void:
	_user = null


## As the choice has left it, without a movement or a sound. What she has turned before the bell stays.
func _settle() -> void:
	_let_go_quietly()
	_strained_s = -1.0
	_groans = 0
	_since_groan_s = INF
	_since_try_s = INF
	for sound: AudioStreamPlayer3D in [_wheel_sound, _rattle_sound, _leaf_sound]:
		sound.stop()
	match QuestState.get_choice():
		QuestState.SILENCE:
			_turned = 1.0
		QuestState.TRUTH:
			pass
		_:
			_turned = 0.0
	_rust.hide()
	_put_leaf()
	_follow_water()
	_show_offer()


func _show_offer() -> void:
	_interactable.only_tells = false
	if QuestState.can_choose():
		_interactable.say(OPEN_TEXT)
	elif QuestState.get_choice() == QuestState.SILENCE:
		_interactable.say(OPENED_TEXT)
		_interactable.only_tells = true
	elif QuestState.get_choice() == QuestState.TRUTH or QuestState.get_stage() == QuestState.LAST_STAGE:
		_interactable.say(GateControl.JAMMED_TEXT, true)
	else:
		_interactable.say(REST_TEXT, true)


# What is seen of the water and of the rust


## The working water stands quietly before the leaf. What stands higher spurts at its joints, along the line
## of the surface. Above the leaf there is nothing that holds it back.
func _follow_water() -> void:
	if not is_inside_tree():
		return
	var above_m: float = _water_above_sill()
	var opening_m: float = leaf_lift_m * _lift
	var leaf: Block = _leaf.get_node("Solid")
	_let_water_through()
	_drops.visible = above_m > maxf(opening_m, leaks_above_m) and above_m < opening_m + leaf.size.y and _turned < 1.0
	_drops.position.y = above_m
	_rust_material.set_shader_parameter(&"ends_y", global_position.y + maxf(above_m, 0.0))
	if _drops.visible:
		set_process(true)
	_let_trickle(above_m <= leaks_above_m and _turned <= 0.0 and not QuestState.is_ended())


func _water_above_sill() -> float:
	return WaterSystem.get_height_at(global_position) - global_position.y


func _let_water_through() -> void:
	if is_inside_tree():
		var closed: float = leaks if _water_above_sill() > leaks_above_m else 0.0
		_water.set_opening(lerpf(leaks, 1.0, _lift) if _lift > 0.0 else closed)


## A little water always comes through the joints. It is heard in the dark before one sees the sluice. Once
## high water stands before the leaf or runs below it, Overflow is heard instead.
func _let_trickle(is_heard: bool) -> void:
	if is_heard and not _trickle.playing:
		_trickle.play()
	elif not is_heard:
		_trickle.stop()


## Where a grain of rust comes off, in the space of the sluice: somewhere before the leaf from its upper edge to the
## ends of the racks, or below the cross shaft beside the wheel. Each part of "share" is from 0 to 1.
func rust_from(share: Vector3, is_at_wheel: bool) -> Vector3:
	if is_at_wheel:
		var along: float = lerpf(_cross.position.z, _shaft.position.z, share.z)
		return Vector3(_cross.position.x + 0.1 * share.x - 0.05, _cross.position.y - 0.06, along)
	var racks: AABB = AABB(Vector3(0.24, 8.8, -half_width_m), Vector3(0.2, 2.3, 2.0 * half_width_m))
	return racks.position + racks.size * share


func _scatter() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SEED
	_rust.multimesh.instance_count = RUST_GRAINS
	_rust_material.set_shader_parameter(&"balcony_y", ($Wheel as Node3D).global_position.y)
	for index: int in RUST_GRAINS:
		var is_at_wheel: bool = index < RUST_GRAINS * RUST_AT_WHEEL
		var place: Vector3 = rust_from(Vector3(random.randf(), random.randf(), random.randf()), is_at_wheel) - _rust.position
		_rust.multimesh.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * random.randf_range(0.006, 0.018)), place))
		_rust.multimesh.set_instance_color(index, ENDS_ON_BALCONY if is_at_wheel else ENDS_IN_WATER)
		_rust.multimesh.set_instance_custom_data(index, Color(random.randf(), random.randf_range(0.05, 0.35), random.randf_range(-0.12, 0.12), random.randf()))
	_drops.multimesh.instance_count = DROPS
	for index: int in DROPS:
		# Most of them at the two upright joints, the others along the leaf.
		var side: float = signf(random.randf_range(-1.0, 1.0))
		var along: float = side * half_width_m * (random.randf_range(0.94, 1.0) if random.randf() < 0.6 else random.randf())
		_drops.multimesh.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * random.randf_range(0.008, 0.02)), Vector3(0.02, 0.0, along)))
		_drops.multimesh.set_instance_custom_data(index, Color(random.randf_range(0.2, 1.1), random.randf_range(0.7, 2.0), random.randf_range(-0.6, 0.6), random.randf()))
