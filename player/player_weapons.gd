class_name PlayerWeapons
extends Node3D
## The pneumatic harpoon gun and the adjustable wrench. Q takes the gun out and puts it away,
## the left button shoots, the right button strikes with the wrench.
##
## The gun reloads by itself while she holds it and has another harpoon. She needs both hands
## to swim and to climb: then the gun is away, and it comes back afterwards. A gun that has
## been under water is damp and can misfire until it has been dried.
##
## In the zones where people live she keeps her weapons lowered: neither of them does anything
## there.
##
## All times are counted in physics ticks. What is seen in her hands is in WeaponView.

## What is heard now, by its name in Sounds. For Asides, which listens to shots that miss and to a
## gun that does not fire, and for tests.
signal sounded(sound: StringName)

enum Blow { NONE, STRIKE, HELD_BACK }

const BALANCE: Balance = preload("res://data/balance.tres")
const SHOT_NOISE: StringName = &"player_shot"
## So many harpoons are in the level at most, flying or in the walls. The next shot takes the oldest.
## She can never own as many, so none disappears that she could still fetch: test_pickups counts them.
const MOST_HARPOONS_OUT: int = 32

## Not preloaded: see "Loading" in Architecture.md.
@export var harpoon_scene: PackedScene
## How long the number of harpoons is seen.
@export var count_shown_s: float = 2.0
## Between two drops that are heard from a damp gun, at least and at most.
@export var drip_pause_s: Vector2 = Vector2(1.2, 3.5)
## How often it is noted in which zone she is.
@export var zone_check_s: float = 0.25

## Decides about misfires. A test sets its seed.
var random: RandomNumberGenerator = RandomNumberGenerator.new()

var _harpoons: int = 0
## Those of them that are in the gun.
var _loaded: int = 0
var _is_damp: bool = false
var _has_wrench: bool = true

## She has taken the gun out. It can still be away while her hands are busy.
var _wants_gun: bool = false
var _gun_is_out: bool = false
var _was_drawn: bool = false
var _hands_free_for_s: float = INF
var _pause_left_s: float = 0.0
var _is_reloading: bool = false
var _reload_left_s: float = 0.0
var _blow: Blow = Blow.NONE
var _blow_s: float = 0.0
var _blow_has_fallen: bool = false

## Buttons that went down since the last tick.
var _pressed: Array[StringName] = []
var _zone: int = 0
var _until_zone_check_s: float = 0.0
var _count_left_s: float = 0.0
var _until_drip_s: float = 0.0
## All that have been shot, the oldest first. Those that are not in the level any more are used again.
var _shot: Array[Harpoon] = []
## How many she had at the last checkpoint.
var _harpoons_at_checkpoint: int = 0

@onready var _player: Player = owner as Player
@onready var _view: WeaponView = $View
@onready var _count: Label = $Screen/Count
@onready var _handling_sound: AudioStreamPlayer = $HandlingSound
@onready var _shot_sound: AudioStreamPlayer = $ShotSound
@onready var _swing_sound: AudioStreamPlayer = $SwingSound
@onready var _blow_sound: AudioStreamPlayer = $BlowSound
@onready var _drip_sound: AudioStreamPlayer = $DripSound
@onready var _pickup_sound: AudioStreamPlayer = $PickupSound


func _ready() -> void:
	random.randomize()
	_view.follow(_player)
	_player.used.connect(_on_used)
	QuestState.saving.connect(_on_saving)
	QuestState.loaded.connect(_on_loaded)
	QuestState.checkpoint_reached.connect(_on_checkpoint_reached)
	QuestState.choice_made.connect(_on_choice_made)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	QuestState.level_ended.connect(_on_level_ended)
	set_harpoons(BALANCE.harpoon_start_count)
	_harpoons_at_checkpoint = _harpoons
	set_damp(false)


func _unhandled_input(event: InputEvent) -> void:
	for action: StringName in [&"shoot", &"strike", &"holster"]:
		if event.is_action_pressed(action) and _player.takes_keys():
			_pressed.append(action)


func _physics_process(delta: float) -> void:
	_pause_left_s = maxf(_pause_left_s - delta, 0.0)
	_note_zone(delta)
	if _player.get_motion() == Player.Motion.SWIM or _player.is_under_water():
		set_damp(true)
	if _player.get_motion() == Player.Motion.WALK and not _player.is_stepping_over_edge():
		_hands_free_for_s += delta
	else:
		_hands_free_for_s = 0.0
		_pressed.clear()
		_end_blow()
	_go_on_reloading(delta)
	_go_on_striking(delta)
	for action: StringName in _pressed:
		match action:
			&"shoot":
				_shoot()
			&"strike":
				_strike()
			&"holster":
				_wants_gun = not _wants_gun
	_pressed.clear()
	_hold_gun(_wants_gun and _hands_free_for_s >= BALANCE.gun_return_s)
	_begin_to_reload()
	_tell_if_drawn()
	_drip(delta)
	_count_left_s -= delta
	_count.visible = _count_left_s > 0.0


## All harpoons she has, with the one in the gun.
func get_harpoons() -> int:
	return _harpoons


## Gives her so many harpoons and puts one of them into the gun, ready to shoot.
func set_harpoons(count: int) -> void:
	_harpoons = maxi(count, 0)
	_is_reloading = false
	_pause_left_s = 0.0
	_load()


func is_loaded() -> bool:
	return _loaded > 0


func is_damp() -> bool:
	return _is_damp


func set_damp(value: bool) -> void:
	_is_damp = value
	_view.set_wet(value)
	_player.set_need(&"dry_gun", value)


## Nothing takes the wrench from her so far, but the saved game says whether she has it.
func has_wrench() -> bool:
	return _has_wrench


## Whether she has a weapon in her hands: the gun, or the wrench for a blow.
func is_drawn() -> bool:
	return _gun_is_out or _blow != Blow.NONE


## Whether the gun itself is in her hands, and not only the wrench.
func is_gun_out() -> bool:
	return _gun_is_out


## Whether both of her hands are busy with a new harpoon. Then she cannot hold the lamp.
func needs_both_hands() -> bool:
	return _view.needs_left_hand()


## Puts the gun away if it is out, as Q does.
func put_away() -> void:
	_wants_gun = false


## She wipes the gun dry with a rag. It sinks for a moment while she does.
func wipe_dry() -> void:
	set_damp(false)
	_view.lower_for_a_moment()
	_play(_pickup_sound, &"gun_dry")


func _tell_if_drawn() -> void:
	if is_drawn() != _was_drawn:
		_was_drawn = is_drawn()
		_player.weapon_drawn.emit(_was_drawn)
		_player.get_target_body().holds_weapon = _was_drawn


## The game is also saved between two checkpoints, and what sticks in the walls is not in the file.
func _on_saving(save: SaveGame) -> void:
	save.harpoons = maxi(_harpoons, _harpoons_at_checkpoint)
	save.has_wrench = _has_wrench
	save.gun_is_damp = _is_damp


## The gun is away and loaded, as at the beginning.
func _on_loaded(save: SaveGame) -> void:
	set_harpoons(save.harpoons)
	set_damp(save.gun_is_damp)
	_has_wrench = save.has_wrench
	_harpoons_at_checkpoint = _harpoons


func _on_checkpoint_reached(_stage: int) -> void:
	_harpoons_at_checkpoint = _harpoons


## From the choice on she comes back to another place, and the game is saved.
func _on_choice_made(_choice: StringName) -> void:
	_harpoons_at_checkpoint = _harpoons


## She has at least as many as at the checkpoint. What she gets back must not stick in a wall as
## well, so the last ones that she has shot are gone from there.
func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	var given_back: int = maxi(_harpoons_at_checkpoint - _harpoons, 0)
	for index: int in range(_shot.size() - 1, -1, -1):
		if given_back > 0 and _shot[index].is_out():
			_shot[index].vanish()
			given_back -= 1
	set_harpoons(maxi(_harpoons, _harpoons_at_checkpoint))
	_end_blow()


## Her hands are gone from the picture, and nobody is afraid of a weapon any more.
func _on_level_ended(_choice: StringName) -> void:
	_end_blow()
	_wants_gun = false
	_gun_is_out = false
	_view.visible = false
	_tell_if_drawn()


# The gun


func _shoot() -> void:
	if not _gun_is_out:
		_wants_gun = true
	elif _is_in_station() or _aims_into_station() or _aims_at_friend():
		_view.lower_for_a_moment()
	elif _is_reloading or _pause_left_s > 0.0 or _blow != Blow.NONE:
		return
	elif _loaded == 0:
		_view.click()
		_play(_shot_sound, &"gun_empty")
	elif _is_damp and random.randf() < BALANCE.damp_misfire_chance:
		_pause_left_s = BALANCE.misfire_pause_s
		_view.misfire()
		_play(_shot_sound, &"gun_misfire")
	else:
		_fire()


func _fire() -> void:
	_loaded -= 1
	_harpoons -= 1
	_note_count()
	_take_harpoon().launch(_player.get_eyes(), _view_direction(), _view.get_muzzle())
	_show_count()
	_view.set_loaded(is_loaded())
	_view.kick()
	_play(_shot_sound, &"gun_shot")
	NoiseBus.emit_noise(_player.global_position, BALANCE.shot_noise_radius_m, SHOT_NOISE)


func _hold_gun(is_out: bool) -> void:
	if is_out == _gun_is_out:
		return
	_gun_is_out = is_out
	if is_out:
		_pause_left_s = BALANCE.gun_draw_s
		_show_count()
	_is_reloading = false
	_view.set_gun_out(is_out)
	_view.set_reloading(false)
	_play(_handling_sound, &"gun_draw" if is_out else &"gun_holster")


## Whatever the reason for the empty gun is: a shot, or a harpoon that she has just found.
func _begin_to_reload() -> void:
	if _is_reloading or not _gun_is_out or _loaded > 0 or _harpoons == 0:
		return
	_is_reloading = true
	_reload_left_s = BALANCE.harpoon_reload_s
	_view.set_reloading(true)
	_play(_handling_sound, &"gun_reload")


func _go_on_reloading(delta: float) -> void:
	if not _is_reloading:
		return
	_reload_left_s -= delta
	if _reload_left_s > 0.0 and not is_zero_approx(_reload_left_s):
		return
	_is_reloading = false
	_load()
	_show_count()


func _load() -> void:
	_loaded = mini(_harpoons, BALANCE.harpoon_capacity)
	_view.set_reloading(false)
	_view.set_loaded(is_loaded())
	_note_count()


## One that is not in the level now, or a new one. It is the last one in the row from now on.
func _take_harpoon() -> Harpoon:
	var harpoon: Harpoon = null
	for shot: Harpoon in _shot:
		if not shot.is_out():
			harpoon = shot
			break
	if harpoon == null and _shot.size() < MOST_HARPOONS_OUT:
		harpoon = harpoon_scene.instantiate()
		harpoon.sounded.connect(sounded.emit)
		add_child(harpoon)
	elif harpoon == null:
		harpoon = _shot[0]
	_shot.erase(harpoon)
	_shot.append(harpoon)
	return harpoon


# The wrench


func _strike() -> void:
	if _blow != Blow.NONE or not _has_wrench:
		return
	var before_her: Target = _find_within_reach()
	if not _is_in_station() and (before_her == null or not before_her.is_friend):
		_begin_blow(Blow.STRIKE)
		_play(_swing_sound, &"wrench_swing")
	elif _gun_is_out:
		_view.lower_for_a_moment()
	else:
		_begin_blow(Blow.HELD_BACK)


func _begin_blow(blow: Blow) -> void:
	_blow = blow
	_blow_s = 0.0
	_blow_has_fallen = false
	_view.swing(BALANCE.wrench_swing_s, blow == Blow.HELD_BACK)


func _go_on_striking(delta: float) -> void:
	if _blow == Blow.NONE:
		return
	_blow_s += delta
	if _blow == Blow.STRIKE and not _blow_has_fallen and _blow_s >= BALANCE.wrench_windup_s:
		_blow_has_fallen = true
		_let_blow_fall()
	if _blow_s >= BALANCE.wrench_swing_s:
		_end_blow()


func _let_blow_fall() -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var eyes: Vector3 = _player.get_eyes()
	var direction: Vector3 = _view_direction()
	var target: Target = _find_within_reach()
	if target != null and target.is_friend:
		# He has come into the way of a blow that had begun.
		return
	if target != null:
		target.hit(eyes)
		_view.land(false)
		_play(_blow_sound, &"wrench_body")
		return
	var wall: Dictionary = WeaponProbe.find_wall(space, eyes, eyes + direction * BALANCE.wrench_reach_m)
	if not wall.is_empty():
		_view.land(true)
		_play(_blow_sound, &"wrench_wall")
		if wall["collider"] is Block:
			(wall["collider"] as Block).struck.emit()


func _end_blow() -> void:
	if _blow != Blow.NONE:
		_blow = Blow.NONE
		_view.end_swing()


# What is around her


## The middle of the picture.
func _view_direction() -> Vector3:
	return -global_basis.z


## Between two zones, as in the stub between the footbridge and the hall, the last one counts.
func _is_in_station() -> bool:
	_note_zone(INF)
	return _zone in Zone.STATION


## Through the open door of the upper walkway or the hole in the end wall.
func _aims_into_station() -> bool:
	var eyes: Vector3 = _player.get_eyes()
	var end: Vector3 = eyes + _view_direction() * BALANCE.harpoon_range_m
	var wall: Dictionary = WeaponProbe.find_wall(get_world_3d().direct_space_state, eyes, end)
	return Zone.number_at(get_tree(), end if wall.is_empty() else wall["position"]) in Zone.STATION


## Ostap lives outside of the station.
func _aims_at_friend() -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var eyes: Vector3 = _player.get_eyes()
	var end: Vector3 = eyes + _view_direction() * BALANCE.harpoon_range_m
	var wall: Dictionary = WeaponProbe.find_wall(space, eyes, end)
	var target: Target = WeaponProbe.find_on_way(space, eyes, end if wall.is_empty() else wall["position"])
	return target != null and target.is_friend


## Whom the wrench would strike now.
func _find_within_reach() -> Target:
	return WeaponProbe.find_near(
		get_world_3d().direct_space_state, _player.get_eyes(), _view_direction(),
		BALANCE.wrench_reach_m, BALANCE.wrench_side_m)


func _note_zone(delta: float) -> void:
	_until_zone_check_s -= delta
	if _until_zone_check_s > 0.0:
		return
	_until_zone_check_s = zone_check_s
	var number: int = Zone.number_at(get_tree(), _player.global_position)
	if number != 0:
		_zone = number


func _on_used(thing: Interactable) -> void:
	match thing.gives:
		&"harpoon":
			_harpoons += thing.amount
			_note_count()
			_play(_pickup_sound, &"pickup")
			_show_count()
		&"dry_gun":
			if _is_damp:
				_play(_pickup_sound, &"gun_dry")
			set_damp(false)
		&"wrench_work":
			_work_with_wrench(thing.amount)


## She breaks something up with the wrench: so many blows in a row, which always land. The thing that
## gives &"wrench_work" counts the same time and breaks by itself; this is what she sees and hears.
func _work_with_wrench(blows: int, goes_on: bool = false) -> void:
	if goes_on and _blow == Blow.NONE:
		# She was brought back to a checkpoint, or her hands were needed for something else.
		return
	# Not a STRIKE, which would look for somebody to hit.
	_blow = Blow.HELD_BACK
	_blow_s = 0.0
	_view.swing(BALANCE.brickwork_blow_s, false)
	_play(_swing_sound, &"wrench_swing")
	get_tree().create_timer(BALANCE.get_brickwork_windup_s(), false, true).timeout.connect(_land_on_work)
	if blows > 1:
		get_tree().create_timer(BALANCE.brickwork_blow_s, false, true).timeout.connect(_work_with_wrench.bind(blows - 1, true))


func _land_on_work() -> void:
	if _blow != Blow.NONE:
		_view.land(true)
		_play(_blow_sound, &"wrench_wall")


# What she sees and hears


## The clips of the gun hold the harpoons beside the one that is in the barrel or in her hand.
func _note_count() -> void:
	_view.set_spares(_harpoons - 1)


func _show_count() -> void:
	_count.text = str(_harpoons)
	_count_left_s = count_shown_s


func _drip(delta: float) -> void:
	var drips: bool = _is_damp and _gun_is_out and not _player.is_under_water()
	_view.set_dripping(drips)
	if not drips:
		return
	_until_drip_s -= delta
	if _until_drip_s <= 0.0:
		_until_drip_s = randf_range(drip_pause_s.x, drip_pause_s.y)
		_play(_drip_sound, &"gun_drip")


func _play(player: AudioStreamPlayer, sound: StringName) -> void:
	Sounds.play(player, sound)
	sounded.emit(sound)
