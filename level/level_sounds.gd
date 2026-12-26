class_name LevelSounds
extends Node3D
## The sounds of things in the level that move or are used and have no sound of their own: the
## wheels and leaves of the gates, the winches that lift the lowest tier, the lids over its stairs,
## the ferry, the door of the upper walkway, the boards and the hole under the player, and the lamps
## that fail in a surge.
##
## This node only listens. It connects to signals, and where a movement has no signal it looks where
## the thing is now. Nothing depends on it. What a saved game or a checkpoint puts somewhere at once
## makes no sound. The moments inside the sounds are listed in tools/sounds/README.md.

const BALANCE: Balance = preload("res://data/balance.tres")
const NAMES: Array[StringName] = [
	&"gate_wheel", &"gate_run", &"gate_stop", &"winch", &"tier_lifts", &"tier_land", &"lid_shut", &"lid_open",
	&"door_open", &"ferry_start", &"ferry_run", &"ferry_land", &"crawl", &"gangway_creak",
	&"lamp_crackle", &"lamp_out",
]
## The body that carries whoever stands on the lowest tier. How high it is above its rest is its
## place on y.
const TIER_BODY_GROUP: StringName = &"lowest_tier_body"
const LAMP_GROUP: StringName = &"wheel_lamps"
## What moves farther than this in one tick was put there and did not go.
const JUMP_M: float = 0.3

@export_group("Loops")
## How long the sound of a movement takes to come and to go.
@export var comes_s: float = 0.4
@export var goes_s: float = 0.2

@export_group("Lowest tier")
## The winches sound as they were made when the tier moves at this speed.
@export var winch_speed_m_s: float = 0.07
## The pitch of a winch that nearly stands still, and at full speed.
@export var winch_pitch: Vector2 = Vector2(0.72, 1.04)
## A lid falls for so long until it lies on its opening.
@export var lid_falls_s: float = 0.8

@export_group("Ferry")
## How long the boat gains speed, and how long it slows down before the jetty.
@export var ferry_gains_s: float = 1.6
@export var ferry_slows_s: float = 2.2

@export_group("Under the player")
## So far the player goes over the gangway from one creak to the next, at least and at most.
@export var gangway_stride_m: Vector2 = Vector2(1.7, 3.2)
@export var crawl_stride_m: Vector2 = Vector2(1.1, 1.4)

@export_group("Lamps")
## Lamps farther from the camera than this are left out.
@export var lamps_within_m: float = 14.0
## A lamp stutters when it falls below the first share of its light, and burns again above the second.
@export var stutter_shares: Vector2 = Vector2(0.35, 0.65)
## The filament ticks for so long. After that the player can be used for another lamp.
@export var lamp_out_s: float = 0.7

var _gates_move: Tween
var _ferry_crosses: Tween
## What one uses on board. It goes along with the boat.
var _boat: Node3D
var _lift: float = 0.0
var _tier_moves: bool = false
var _are_lids_shut: bool = false
## One for each lid over a stair.
var _lid_players: Array[AudioStreamPlayer3D] = []
var _lids_fall: Tween
var _ways: Array[Way] = []
## Seconds since the surge has reached its height.
var _surge_stands_s: float = 0.0
## The light of a lamp while the surge stood bright, and whether it stutters just now.
var _lamp_light: Dictionary[OmniLight3D, float] = {}
var _lamp_stutters: Dictionary[OmniLight3D, bool] = {}

@onready var _gate_wheel: AudioStreamPlayer3D = $GateWheel
@onready var _gates_run: AudioStreamPlayer3D = $GatesRun
@onready var _gates_stop: AudioStreamPlayer3D = $GatesStop
@onready var _winches: Array[Node] = $Winches.get_children()
@onready var _tier: AudioStreamPlayer3D = $Tier
@onready var _door: AudioStreamPlayer3D = $Door
@onready var _ferry_run: AudioStreamPlayer3D = $FerryRun
@onready var _ferry: AudioStreamPlayer3D = $Ferry
@onready var _under_player: AudioStreamPlayer3D = $UnderPlayer
@onready var _lamps: Array[Node] = $Lamps.get_children()


## A place that is heard while the player goes through it.
class Way:
	var area: Area3D
	var sound: StringName
	var stride_m: Vector2
	var at: Vector3
	var until_next_m: float = 0.0


func _ready() -> void:
	Sounds.load_early(NAMES)
	for node: Node in get_tree().get_nodes_in_group(Interactable.GROUP):
		_listen_to(node as Interactable)
	_add_way($Gangway as Area3D, &"gangway_creak", gangway_stride_m)
	_add_way($Hole as Area3D, &"crawl", crawl_stride_m)
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	var body: Node3D = get_tree().get_first_node_in_group(TIER_BODY_GROUP) as Node3D
	if body != null:
		_lift = body.position.y
	_are_lids_shut = _lift > 0.0


func _physics_process(delta: float) -> void:
	_follow_tier(delta)
	if _ferry_run.playing:
		_ferry_run.global_position = _boat.global_position
	for way: Way in _ways:
		_follow_player(way)
	_listen_to_lamps(delta)


func _listen_to(thing: Interactable) -> void:
	if thing.owner is GateControl:
		thing.used.connect(func(_user: Node3D) -> void: _on_gate_wheel_used(thing))
	elif thing.owner is OneWayDoor:
		thing.used.connect(func(_user: Node3D) -> void: _play_at(_door, &"door_open", thing.global_position))
	elif thing.owner is Ferry:
		thing.used.connect(_on_ferry_used)
		if thing.get_parent() is AnimatableBody3D:
			_boat = thing


func _play_at(player: AudioStreamPlayer3D, sound: StringName, place: Vector3) -> void:
	player.global_position = place
	Sounds.play_at(player, sound)


## Water that is put somewhere at once takes the gates, the tier and the ferry with it.
func _on_water_state_changed(_state: WaterSystem.State) -> void:
	# The water goes on for some ticks after the level has left the tree, before it is freed.
	if not is_inside_tree():
		return
	if not WaterSystem.is_moving():
		_fall_silent()
		_stop_ferry()
	elif QuestState.get_stage() < QuestState.LAST_STAGE:
		_run_gates()


func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	if is_inside_tree():
		_fall_silent()


func _fall_silent() -> void:
	for tween: Tween in [_gates_move, _lids_fall]:
		if tween != null:
			tween.kill()
	_tier_moves = false
	var loops: Array[Node] = [_gates_run]
	loops.append_array(_winches)
	for loop: AudioStreamPlayer3D in loops:
		loop.stop()


# The gates. Once the dam has cracked they shut or jam, and GateControl has the sounds for that.


func _on_gate_wheel_used(wheel: Node3D) -> void:
	if QuestState.get_stage() < QuestState.LAST_STAGE:
		_play_at(_gate_wheel, &"gate_wheel", wheel.global_position)


## One leaf goes up and another one down as soon as the water changes, for gate_move_s.
func _run_gates() -> void:
	if _gates_move != null:
		_gates_move.kill()
	if not _gates_run.playing:
		_gates_run.volume_linear = 0.0
		Sounds.play_at(_gates_run, &"gate_run")
	_gates_move = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_gates_move.tween_property(_gates_run, ^"volume_linear", 1.0, comes_s)
	_gates_move.tween_interval(BALANCE.gate_move_s - comes_s)
	_gates_move.tween_callback(Sounds.play_at.bind(_gates_stop, &"gate_stop"))
	_gates_move.tween_property(_gates_run, ^"volume_linear", 0.0, goes_s)
	_gates_move.tween_callback(_gates_run.stop)


# The lowest tier and its lids


## The winches are heard as fast as the tier moves.
func _follow_tier(delta: float) -> void:
	var body: Node3D = get_tree().get_first_node_in_group(TIER_BODY_GROUP) as Node3D
	if body == null:
		return
	var way: float = absf(body.position.y - _lift)
	var goes_up: bool = body.position.y > _lift
	_lift = body.position.y
	if way > JUMP_M:
		_fall_silent()
		_are_lids_shut = _lift > 0.0
		return
	if way > 0.0 and not _tier_moves:
		_begin_to_wind(goes_up)
	elif way == 0.0 and _tier_moves:
		_end_winding()
	if _tier_moves:
		_wind(way / delta / winch_speed_m_s)


func _begin_to_wind(goes_up: bool) -> void:
	_tier_moves = true
	for index: int in _winches.size():
		var winch: AudioStreamPlayer3D = _winches[index]
		winch.volume_linear = 0.0
		Sounds.play_at(winch, &"winch")
		# Four people do not turn in step.
		winch.seek(winch.stream.get_length() * index / _winches.size())
	if goes_up and not _are_lids_shut:
		Sounds.play_at(_tier, &"tier_lifts")
		_move_lids(true)


func _wind(speed: float) -> void:
	for winch: AudioStreamPlayer3D in _winches:
		winch.volume_linear = minf(sqrt(speed), 1.0)
		winch.pitch_scale = lerpf(winch_pitch.x, winch_pitch.y, minf(speed, 1.0))


func _end_winding() -> void:
	_tier_moves = false
	for winch: AudioStreamPlayer3D in _winches:
		winch.stop()
	if is_zero_approx(_lift):
		Sounds.play_at(_tier, &"tier_land")
		_move_lids(false)


## The lids fall when the tier begins to rise, and stand up again when it is down.
func _move_lids(shut: bool) -> void:
	_are_lids_shut = shut
	if _lid_players.is_empty():
		_add_lid_players()
	if _lids_fall != null:
		_lids_fall.kill()
	if _lid_players.is_empty():
		return
	_lids_fall = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if shut:
		_lids_fall.tween_interval(lid_falls_s)
	for player: AudioStreamPlayer3D in _lid_players:
		_lids_fall.tween_callback(Sounds.play_at.bind(player, &"lid_shut" if shut else &"lid_open"))


## The lids stand where the ground of the hall has put them.
func _add_lid_players() -> void:
	for node: Node in get_tree().get_nodes_in_group(StairLid.GROUP):
		if node is StairLid:
			var player: AudioStreamPlayer3D = $Lid.duplicate()
			add_child(player)
			player.global_position = (node as StairLid).global_position
			_lid_players.append(player)


# The ferry


## It goes slowly at first and comes in slowly.
func _on_ferry_used(_user: Node3D) -> void:
	_stop_ferry()
	_play_at(_ferry, &"ferry_start", _boat.global_position)
	_ferry_run.volume_linear = 0.0
	_play_at(_ferry_run, &"ferry_run", _boat.global_position)
	var slows_at_s: float = BALANCE.ferry_crossing_s - ferry_slows_s
	_ferry_crosses = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_ferry_crosses.tween_property(_ferry_run, ^"volume_linear", 1.0, ferry_gains_s)
	_ferry_crosses.tween_interval(slows_at_s - ferry_gains_s)
	_ferry_crosses.tween_property(_ferry_run, ^"volume_linear", 0.0, ferry_slows_s)
	_ferry_crosses.tween_callback(_land_ferry)


func _land_ferry() -> void:
	_ferry_run.stop()
	_play_at(_ferry, &"ferry_land", _boat.global_position)


func _stop_ferry() -> void:
	if _ferry_crosses != null:
		_ferry_crosses.kill()
	_ferry_run.stop()


# Under the player


func _add_way(area: Area3D, sound: StringName, stride_m: Vector2) -> void:
	var way: Way = Way.new()
	way.area = area
	way.sound = sound
	way.stride_m = stride_m
	_ways.append(way)
	area.body_entered.connect(func(body: Node3D) -> void: way.at = body.global_position)


## The first sound comes with the first step on the way, the next ones after some more.
func _follow_player(way: Way) -> void:
	for body: Node3D in way.area.get_overlapping_bodies():
		var gone: Vector3 = body.global_position - way.at
		way.at = body.global_position
		var gone_m: float = Vector2(gone.x, gone.z).length()
		# Whoever falls past it or climbs does not tread on it.
		if gone.length() > JUMP_M or absf(gone.y) > gone_m:
			continue
		way.until_next_m -= gone_m
		if way.until_next_m < 0.0:
			way.until_next_m = randf_range(way.stride_m.x, way.stride_m.y)
			_play_at(_under_player, way.sound, body.global_position)


# The lamps


## LightGrid has no signal for a lamp that fails, so their light is watched while they do, between
## surge_bright_s and surge_failing_s later.
func _listen_to_lamps(delta: float) -> void:
	if WaterSystem.get_state() != WaterSystem.State.SURGE or WaterSystem.is_moving():
		_surge_stands_s = 0.0
		return
	_surge_stands_s += delta
	var since_bright_s: float = _surge_stands_s - BALANCE.surge_bright_s
	if since_bright_s < 0.0 or since_bright_s > BALANCE.surge_failing_s + 1.0:
		_lamp_light.clear()
		_lamp_stutters.clear()
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	for lamp: OmniLight3D in get_tree().get_nodes_in_group(LAMP_GROUP):
		if lamp.global_position.distance_to(camera.global_position) < lamps_within_m:
			_listen_to_lamp(lamp)


func _listen_to_lamp(lamp: OmniLight3D) -> void:
	# Its energy stays the same. A lamp grows darker by its colour.
	var light: float = lamp.light_color.srgb_to_linear().get_luminance() if lamp.visible else 0.0
	var full: float = maxf(_lamp_light.get(lamp, 0.0), light)
	_lamp_light[lamp] = full
	if full == 0.0:
		return
	if light == 0.0:
		# From now on it is dark, until the lamps are watched the next time.
		_lamp_light[lamp] = 0.0
		_play_lamp(lamp, &"lamp_out")
	elif not _lamp_stutters.get(lamp, false) and light < stutter_shares.x * full:
		_lamp_stutters[lamp] = true
		_play_lamp(lamp, &"lamp_crackle")
	elif light > stutter_shares.y * full:
		_lamp_stutters[lamp] = false


## With so few players a lamp stays silent while others are loud.
func _play_lamp(lamp: OmniLight3D, sound: StringName) -> void:
	for player: AudioStreamPlayer3D in _lamps:
		if not player.playing or player.get_playback_position() > lamp_out_s:
			_play_at(player, sound, lamp.global_position)
			return
