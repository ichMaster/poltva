class_name Ambience
extends Node3D
## The sounds that never stop: water, dripping, boards, the crowd, the water wheel.
##
## Water is a surface and not a point. Its players stand where the canal is nearest to the
## listener, a little up and down of her, and move along with her. What they play follows the
## height of the water and how fast it moves, as WaterSystem says it. That it begins to move is
## heard at once and in every zone: the player Change is never farther away than change_within_m.
##
## The people behind the curtains do what the residents in front of them do, whose moods are read
## through the node group of the crowd: they fall silent with them and cry out with them. When the
## water runs away before the eyes of the residents their talk and their work end little by little, as
## one after the other sees it, and while they whisper there is a murmur of many whispers around her.
##
## Every loop runs in several players at different speeds, and single sounds come by chance, so
## nothing here repeats in a way that can be recognised. The loudness of each loop is set in the
## scene; the script only takes away from it or, for a moment, adds a little. All stays below
## steps, enemies and voices.

const BALANCE: Balance = preload("res://data/balance.tres")
## So often the loops follow the water, the people and the listener, on average.
const UPDATE_S: float = 0.1
## Every sound of audio/effects that is played here beside the loops of the scene.
const SINGLE: Array[StringName] = [
	&"ambience_gurgle", &"ambience_drop_water", &"ambience_drop_stone", &"ambience_call", &"ambience_cough",
	&"ambience_shuffle", &"ambience_creak", &"ambience_chain", &"ambience_hammer", &"ambience_pot",
	&"ambience_paddle",
]
const TIER_BODY: StringName = &"lowest_tier_body"
## The wheel is a part of the models of the hall, zone 3. So many blades has it.
const WHEEL: String = "WaterWheel"
const BLADES: int = 14

## Where water can stand, in plan (x and z), and the height of the ground there. The far bank and
## the quays are ground that only a surge covers.
const WATERS: Dictionary[Rect2, float] = {
	Rect2(-3.0, -22.5, 6.0, 59.0): -1.45,
	Rect2(-2.6, -26.5, 5.2, 4.0): -1.45,
	Rect2(-9.0, -22.5, 18.0, 45.0): 0.3,
	Rect2(-1.5, -76.5, 3.0, 50.0): -1.45,
	Rect2(-3.0, -101.5, 6.0, 25.0): -1.45,
	Rect2(-10.0, -101.5, 7.0, 25.0): 0.3,
	Rect2(3.0, -101.5, 7.0, 25.0): 3.0,
}
## The channel beside the upper walkway. A wall hides it from every other zone, and the canal from
## whoever stands there.
const SHAFT: Dictionary[Rect2, float] = {Rect2(3.7, -64.2, 3.0, 39.7): -1.45}
const SHAFT_ZONE: int = 7
## It fills further after the choice, over its platform.
const SLUICE_ZONE: int = 6
## The floor of the entrance tunnel climbs from its lower end: the z and the height of that end,
## and metres up for each metre along. A surge comes up here.
const TUNNEL_FOOT: Vector2 = Vector2(36.5, 0.3)
const TUNNEL_SLOPE: float = 0.05
const TUNNEL_HALF_WIDTH: float = 2.0
## The bed of the canal stays wet in a drought, with a thin stream on it.
const WET_BED_M: float = 0.2

## Below this share of its loudness a loop is stopped, which takes work off the sound thread.
const SILENT: float = 0.003
## Farther than this within one update the listener has been put somewhere else.
const PUT_THERE_M: float = 8.0


## One loop: a player whose loudness goes to a wanted share of the one set in the scene.
class Loop:
	var player: AudioStreamPlayer3D
	var volume_db: float
	var pitch: float
	var share: float = 0.0

	func _init(its_player: AudioStreamPlayer3D) -> void:
		player = its_player
		volume_db = player.volume_db
		pitch = player.pitch_scale

	## "change" is how far the share may go now.
	func go_to(wanted: float, change: float, added_db: float = 0.0) -> void:
		share = move_toward(share, wanted, change)
		if share <= SILENT and wanted <= SILENT:
			player.stop()
			return
		player.volume_db = volume_db + added_db + linear_to_db(maxf(share, SILENT))
		if not player.playing and player.stream != null:
			# Somewhere in the loop, so that two players of the same one are never together.
			player.play(randf() * player.stream.get_length())


@export_group("Water")
## Near the water the ear is among many sources, so it never seems nearer than this.
@export var water_width_m: float = 3.0
## The players up and down the canal are so far from the nearest point.
@export var apart_m: float = 6.0
@export var change_within_m: float = 5.0
## In the entrance tunnel sound is led along. What is farther than this seems nearer than it is.
@export var tunnel_leads_from_m: float = 12.0
@export_range(0.0, 1.0) var tunnel_share: float = 0.25
## The tunnel gathers the roar of a change, which has to be heard over the rain at its upper end.
@export var tunnel_roar_db: float = 3.0
## How fast a player may move along the canal.
@export var player_m_s: float = 14.0
## What walls and floors take from the water, by the number of the zone in which she is. There is
## no zone 0, and the last number is that of the way back, see WayBack.
@export var water_db: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, -7.0, 0.0, -3.0, 4.0, -12.0]

@export_group("Drops")
## Drops a second near her, by the number of the zone.
@export var drops_per_s: PackedFloat32Array = [0.4, 1.0, 0.5, 0.6, 0.2, 1.3, 0.5, 1.1, 0.22]
@export var drops_within_m: float = 10.0
## The way back is dry where she walks. She hears single drops far along the tunnel, between these
## distances. The tunnel leads the sound along, so they are louder than so far away in the open.
@export var far_drops_m: Vector2 = Vector2(12.0, 40.0)
@export var far_drops_db: float = 8.0
## So many of the drops that miss the canal hit a puddle.
@export_range(0.0, 1.0) var puddles: float = 0.35

@export_group("Station")
## What walls take from the voices and the work of the station, by the number of the zone.
@export var station_db: PackedFloat32Array = [0.0, 2.0, 0.0, 0.0, -1.0, -16.0, -60.0, -14.0, -16.0]
## So far from the middle the homes are, across the hall and along it, and between these heights.
@export var homes: Vector2 = Vector2(5.2, 15.0)
@export var homes_y: Vector2 = Vector2(3.0, 9.6)
## The murmur when everybody sleeps, as a share of the one when all are awake.
@export_range(0.0, 1.0) var asleep_share: float = 0.2
@export_range(0.0, 1.0) var drought_share: float = 0.5
@export_range(1.0, 3.0) var alarm_share: float = 1.7
@export_range(0.8, 1.3) var alarm_pitch: float = 1.08
@export var falls_silent_s: float = 0.4
@export var talks_again_s: float = 4.0
## Everybody is silent once this share of those who are awake has seen the water run away.
@export_range(0.1, 1.0) var silent_from_share: float = 0.7
## The murmur of the whispers comes and goes in these times. It is so far from her to both sides.
@export var whispers_rise_s: float = 6.0
@export var whispers_fade_s: float = 9.0
@export var whispers_apart_m: float = 5.0
## What the thin brickwork takes from the high tones of the hall, for whoever stands behind it in the corridor,
## and how much louder the hall is there through the open way.
@export var brickwork_muffles_db: float = -34.0
@export var brickwork_opens_db: float = 7.0
@export var brickwork_middle_m: float = 1.2
## The time between two blows of a hammer.
@export var hammer_s: float = 0.52

@export_group("Loudness")
## All single sounds together, beside what the files have.
@export var singles_db: float = -6.0
## While somebody tells the story, everything here steps back by this much.
@export var under_voices_db: float = -5.0

## What the residents do, as far as it can be heard.
var _awake: float = 1.0
var _hushed: Array[Resident] = []
var _fleeing: Array[Resident] = []
## 1 while the station talks and works as usual, 0 when everybody looks at the water that runs away.
var _is_as_usual: float = 1.0
var _they_whisper: bool = false
var _bell_left_s: float = 0.0

var _update_in_s: float = 0.0
var _since_update_s: float = 0.0
var _zone: int = 0
var _ear: Vector3 = Vector3.INF
var _voices_db: float = 0.0
## The first seconds of a change are the loudest: 1 at its beginning, then falling to 0.
var _onset: float = 0.0
var _gust: float = 1.0
var _next_gust: float = 1.0
var _wheel: Node3D
var _wheel_angle: float = 0.0
## How far the wheel has turned since the last blade and since it creaked, in radians.
var _since_blade: float = 0.0
var _until_creak: float = 1.0
var _tier_y: float = 0.0
var _tier_moves: bool = false
var _blows_left: int = 0
var _next_blow_s: float = 0.0
var _hammer_at: Vector3 = Vector3.ZERO
var _singles: Array[AudioStreamPlayer3D] = []
var _zones: Dictionary[int, AABB] = {}
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()

@onready var _canal: Array[Loop] = _loops($Water/Canal1, $Water/Canal2)
@onready var _trickle: Array[Loop] = _loops($Water/Trickle1, $Water/Trickle2)
@onready var _rush: Array[Loop] = _loops($Water/Rush1, $Water/Rush2)
@onready var _change: Loop = Loop.new($Water/Change)
@onready var _gates: Loop = Loop.new($Gates)
@onready var _leaks: Loop = Loop.new($Leaks)
@onready var _wheel_water: Loop = Loop.new($WheelWater)
@onready var _wind: Loop = Loop.new($Wind)
@onready var _rain: Loop = Loop.new($Rain)
@onready var _crowd: Array[Loop] = _loops($CrowdLeft, $CrowdRight)
@onready var _whispers: Array[Loop] = _loops($WhispersUp, $WhispersDown)
@onready var _behind_brickwork: Array[Loop] = _loops($BehindBrickwork/People, $BehindBrickwork/Water)


func _ready() -> void:
	Sounds.load_early(SINGLE)
	for node: Node in $Singles.get_children():
		_singles.append(node as AudioStreamPlayer3D)
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		var zone: Zone = node as Zone
		_zones[zone.number] = zone.get_floor_bounds()
		if _wheel == null:
			_wheel = zone.find_child(WHEEL, true, false) as Node3D
	if _wheel != null:
		_wheel_angle = _angle_of_wheel()
	_ray.collision_mask = 1 | 2
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	QuestState.bell_rang.connect(_on_bell_rang)


func _physics_process(delta: float) -> void:
	_bell_left_s = maxf(_bell_left_s - delta, 0.0)
	_since_update_s += delta
	_update_in_s -= delta
	if _blows_left > 0:
		_go_on_hammering(delta)
	if _update_in_s <= 0.0:
		# Not at even times: a rhythm would be heard in the drops.
		_update_in_s = UPDATE_S * randf_range(0.7, 1.3)
		update(_since_update_s)
		_since_update_s = 0.0


## Lets everything follow what has happened in the last seconds. Called some times a second; tests
## call it directly.
func update(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var ear: Vector3 = camera.global_position
	var step_m: float = player_m_s * delta if ear.distance_to(_ear) < PUT_THERE_M else INF
	_ear = ear
	_zone = _zone_at(ear)
	_voices_db = move_toward(_voices_db, under_voices_db if VoicePlayer.is_talking() else 0.0, 12.0 * delta)
	_ask_residents()
	_hear_water(delta, step_m)
	_hear_wheel(delta)
	_hear_sky(delta)
	_hear_crowd(delta, step_m)
	_hear_station(delta)
	_hear_through_brickwork(delta)
	_let_drops_fall(delta)


## The zone in which she is, or the nearest one: between two zones, or where only a camera gets.
func _zone_at(place: Vector3) -> int:
	var found: int = WayBack.number_at(get_tree(), place)
	var least: float = INF
	if found == 0:
		for number: int in _zones:
			var away: float = place.distance_squared_to(place.clamp(_zones[number].position, _zones[number].end))
			if away < least:
				least = away
				found = number
	return found


# --- Water ----------------------------------------------------------------------------------


## The share of the fastest change there is, from the drought to the surge: above 0 while the water
## rises, below 0 while it falls.
func get_water_speed() -> float:
	var fastest: float = (BALANCE.water_level_surge_m - BALANCE.water_level_drought_m) / BALANCE.water_transition_s
	if WaterSystem.is_sluice_filling() and _zone == SLUICE_ZONE:
		var rise_m: float = BALANCE.sluice_flood_full_m - BALANCE.sluice_flood_deck_m
		return rise_m / (BALANCE.sluice_flood_full_s - BALANCE.sluice_flood_deck_s) / fastest
	if not WaterSystem.is_moving():
		return 0.0
	var way: float = WaterSystem.level_of(WaterSystem.get_state()) - WaterSystem.get_height()
	return way / maxf(WaterSystem.get_time_left(), 0.01) / fastest


func _hear_water(delta: float, step_m: float) -> void:
	var height: float = WaterSystem.get_height_at(_ear)
	var low: float = clampf(inverse_lerp(BALANCE.water_level_working_m, BALANCE.water_level_drought_m, height), 0.0, 1.0)
	var high: float = clampf(inverse_lerp(BALANCE.water_level_working_m, BALANCE.water_level_surge_m, height), 0.0, 1.0)
	var speed: float = get_water_speed()
	var nearest: Vector3 = _nearest_water(_ear, height)
	var up: Vector3 = _nearest_water(_ear + Vector3.BACK * apart_m, height)
	var down: Vector3 = _nearest_water(_ear + Vector3.FORWARD * apart_m, height)
	var places: Array[Vector3] = [_heard_at(up, water_width_m), _heard_at(down, water_width_m)]
	var walls_db: float = water_db[_zone] + _voices_db
	# A player that is about to begin is put in its place first; one that sounds glides there.
	for number: int in 2:
		for loop: Loop in [_canal[number], _trickle[number], _rush[number]]:
			_move(loop.player, places[number], step_m)
		_canal[number].go_to(sqrt((1.0 - low) * (1.0 - high)), delta / 3.0, walls_db)
		_trickle[number].go_to(sqrt(low), delta / 3.0, walls_db)
		_rush[number].go_to(pow(high, 0.7), delta / 2.0, walls_db)

	# The roar grows with the speed, and with the mass of water that already runs.
	_onset = move_toward(_onset, 0.0, delta / 3.0)
	var change: float = 0.0
	if speed > 0.0:
		change = lerpf(0.55, 1.0, minf(speed, 1.0)) * (0.8 + 0.3 * high) * (1.0 + 0.5 * _onset)
	elif speed < 0.0:
		change = lerpf(0.2, 0.5, minf(-speed, 1.0)) * (1.0 + 0.5 * _onset)
	var way: Vector3 = _heard_at(nearest, water_width_m) - _ear
	_move(_change.player, _ear + way.limit_length(change_within_m), step_m)
	# It comes within a moment and goes slowly.
	var gathered_db: float = tunnel_roar_db if _zone == 1 else 0.0
	_change.go_to(change, delta / (0.5 if change > _change.share else 6.0), gathered_db + _voices_db)
	_change.player.pitch_scale = _change.pitch * (1.0 + 0.12 * minf(speed, 1.0))
	if speed < 0.0 and _happens(0.8, delta):
		# What runs out of the canal gurgles somewhere along it.
		_play(&"ambience_gurgle", _heard_at(_nearest_water(_near(apart_m), height), 0.5), walls_db, randf_range(0.8, 1.15))

	var before_wall: float = -12.0 if _zone == SHAFT_ZONE else 0.0
	_gates.go_to(0.3 + 0.4 * (1.0 - low) + 0.3 * high, delta / 3.0, _voices_db + before_wall)
	# The dam lets a little through, until it breaks. What the surge covers is not heard.
	var is_whole: bool = QuestState.get_stage() < QuestState.LAST_STAGE
	_leaks.go_to(1.0 - high if is_whole else 0.0, delta / 2.0, _voices_db + before_wall)


## The point of the water's surface that is nearest to a place.
func _nearest_water(place: Vector3, height: float) -> Vector3:
	var flat: Vector2 = Vector2(place.x, place.z)
	var best: Vector2 = Vector2.INF
	var waters: Dictionary[Rect2, float] = SHAFT if _zone == SHAFT_ZONE else WATERS
	for area: Rect2 in waters:
		if height + WET_BED_M > waters[area]:
			var point: Vector2 = flat.clamp(area.position, area.end)
			if point.distance_squared_to(flat) < best.distance_squared_to(flat):
				best = point
	if _zone != SHAFT_ZONE and height > TUNNEL_FOOT.y:
		var reaches_z: float = TUNNEL_FOOT.x + (height - TUNNEL_FOOT.y) / TUNNEL_SLOPE
		var point: Vector2 = flat.clamp(Vector2(-TUNNEL_HALF_WIDTH, TUNNEL_FOOT.x), Vector2(TUNNEL_HALF_WIDTH, reaches_z))
		if point.distance_squared_to(flat) < best.distance_squared_to(flat):
			best = point
	return Vector3(best.x, height, best.y)


## Where the player of something wide has to stand, so that it is as loud as something wide: never
## right at the ear, and in the tunnel not as far away as it is.
func _heard_at(point: Vector3, width_m: float) -> Vector3:
	var way: Vector3 = point - _ear
	var metres: float = way.length()
	var heard_m: float = metres
	if _zone == 1 and metres > tunnel_leads_from_m:
		heard_m = tunnel_leads_from_m + (metres - tunnel_leads_from_m) * tunnel_share
	heard_m = sqrt(heard_m * heard_m + width_m * width_m)
	return _ear + (way / metres if metres > 0.01 else Vector3.DOWN) * heard_m


func _move(player: AudioStreamPlayer3D, to: Vector3, step_m: float) -> void:
	player.global_position = player.global_position.move_toward(to, step_m) if player.playing else to


## The surface announces what comes.
func _on_water_state_changed(state: WaterSystem.State) -> void:
	if not is_inside_tree() or not WaterSystem.is_moving():
		return
	if WaterSystem.level_of(state) > WaterSystem.get_height():
		_onset = 1.0
	_update_in_s = 0.0


# --- The wheel ------------------------------------------------------------------------------


## The wheel sounds as it turns, whatever turns it: each blade that goes into the water, the axle
## at uneven places, and what runs off the blades.
func _hear_wheel(delta: float) -> void:
	if _wheel == null or delta <= 0.0:
		return
	var angle: float = _angle_of_wheel()
	var turned: float = absf(angle_difference(_wheel_angle, angle))
	_wheel_angle = angle
	var speed: float = turned / delta
	var hub: Vector3 = _wheel.global_position
	var height: float = WaterSystem.get_height()
	var radius: float = HallLayout.section("water_wheel")["radius"]
	var is_in_water: bool = height > hub.y - radius
	var is_covered: bool = height > hub.y + 0.7 * radius
	var walls_db: float = water_db[_zone] + _voices_db
	var wet: float = clampf(speed / 0.3, 0.0, 1.3) if is_in_water and not is_covered else 0.0
	_wheel_water.go_to(wet, delta / 1.5, walls_db)
	if hub.distance_to(_ear) > _wheel_water.player.max_distance:
		return
	_since_blade += turned
	if _since_blade >= TAU / BLADES:
		_since_blade = fmod(_since_blade, TAU / BLADES)
		if is_in_water:
			var strength_db: float = lerpf(-9.0, 1.0, clampf(speed / 0.8, 0.0, 1.0)) - (5.0 if is_covered else 0.0)
			var pitch: float = (0.62 if is_covered else 0.92) + 0.2 * speed + randf_range(-0.07, 0.07)
			_play(&"ambience_paddle", Vector3(hub.x, minf(height, hub.y), hub.z), walls_db + strength_db, pitch)
	_until_creak -= turned
	if _until_creak <= 0.0:
		_until_creak = randf_range(0.5, 2.4)
		_play(&"ambience_creak", hub, walls_db - (6.0 if is_covered else 1.0), randf_range(0.5, 0.62) + 0.15 * speed)


func _angle_of_wheel() -> float:
	var up: Vector3 = _wheel.global_basis.y
	return atan2(up.z, up.y)


# --- Wind, rain and drops ---------------------------------------------------------------------


## Wind and rain come down through the grate at the upper end of the tunnel. How strong they are
## wanders, over the gusts of the loops. Nothing else is left of the city above.
func _hear_sky(delta: float) -> void:
	if _happens(0.13, delta):
		_next_gust = randf_range(0.45, 1.25)
	_gust = move_toward(_gust, _next_gust, delta / 6.0)
	var heard: float = 1.0 if _zone == 1 else (0.5 if _zone == 2 else 0.0)
	_wind.go_to(heard * _gust, delta / 2.5, _voices_db)
	_wind.player.pitch_scale = _wind.pitch * (0.93 + 0.08 * _gust)
	# The rain gets heavier with the wind, but it does not stop between the gusts.
	_rain.go_to(heard * (0.6 + 0.4 * _gust), delta / 2.5, _voices_db)


## Single drops from the vault, anywhere around her and at any time.
func _let_drops_fall(delta: float) -> void:
	if not _happens(drops_per_s[_zone], delta):
		return
	if _zone == WayBack.NUMBER:
		_let_far_drop_fall(WayBack.of(get_tree()).rooms[0])
	if not _zones.has(_zone):
		return
	var room: AABB = _zones[_zone]
	if _zone == SHAFT_ZONE:
		var shaft: Rect2 = SHAFT.keys()[0]
		room = room.expand(Vector3(shaft.end.x, room.position.y, shaft.end.y))
	var place: Vector3 = Vector3(
		_somewhere(_ear.x, room.position.x, room.end.x), _ear.y, _somewhere(_ear.z, room.position.z, room.end.z)
	)
	_ray.from = place + Vector3.UP * randf_range(0.2, 2.5)
	_ray.to = place + Vector3.DOWN * 20.0
	var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
	if ground.is_empty():
		return
	place = ground["position"]
	var height: float = WaterSystem.get_height_at(place)
	var body: Node = ground["collider"]
	var is_wood: bool = body.is_in_group(Block.SURFACES[Block.Kind.WOOD])
	if place.y < height:
		place.y = height
		_play(&"ambience_drop_water", place, _voices_db + randf_range(-7.0, 0.0), randf_range(0.8, 1.25))
	elif not is_wood and randf() < puddles:
		# A puddle is shallow, so the bubble in it is small.
		_play(&"ambience_drop_water", place, _voices_db + randf_range(-10.0, -4.0), randf_range(1.05, 1.6))
	else:
		_play(&"ambience_drop_stone", place, _voices_db + randf_range(-6.0, 1.0), randf_range(0.6, 0.8) if is_wood else randf_range(0.85, 1.25))


## Somewhere along a room that is long in z, up or down of her, on its dry floor.
func _let_far_drop_fall(room: AABB) -> void:
	var up_m: float = room.end.z - _ear.z
	var down_m: float = _ear.z - room.position.z
	var goes_up: bool = randf() * (up_m + down_m) < up_m
	var away: float = randf_range(far_drops_m.x, minf(far_drops_m.y, maxf(far_drops_m.x, up_m if goes_up else down_m)))
	var place: Vector3 = Vector3(room.get_center().x, room.position.y, _ear.z + (away if goes_up else -away))
	_play(&"ambience_drop_stone", place, _voices_db + far_drops_db + randf_range(-6.0, 0.0), randf_range(0.8, 1.2))


# --- The station ------------------------------------------------------------------------------


## Reads what the thirty residents do. The people behind the curtains do the same.
func _ask_residents() -> void:
	_hushed.clear()
	_fleeing.clear()
	_is_as_usual = 1.0
	_they_whisper = false
	var director: CrowdDirector = get_tree().get_first_node_in_group(CrowdDirector.GROUP) as CrowdDirector
	if director == null:
		return
	_they_whisper = director.is_whispering()
	var awake: int = 0
	var looking: int = 0
	for resident: Resident in director.get_residents():
		if not resident.is_hidden:
			awake += 1
		if resident.has_seen_water():
			looking += 1
		match resident.mood:
			Resident.Mood.HUSHED:
				_hushed.append(resident)
			Resident.Mood.FLEEING, Resident.Mood.HELPING:
				_fleeing.append(resident)
			_:
				pass
	_awake = awake / float(CrowdDirector.RESIDENTS)
	# One or two who stop at the rail in a drought change nothing.
	_is_as_usual = 1.0 - smoothstep(0.1, silent_from_share, looking / maxf(awake, 1.0))


## How loud the station talks, as a share of its usual loudness. 0 is silence.
func get_murmur() -> float:
	if _bell_left_s > 0.0 or not _hushed.is_empty():
		return 0.0
	if not _fleeing.is_empty():
		return alarm_share
	var is_dark: bool = WaterSystem.get_state() == WaterSystem.State.DROUGHT
	return lerpf(asleep_share, 1.0, _awake) * (drought_share if is_dark else 1.0) * _is_as_usual


func _hear_crowd(delta: float, step_m: float) -> void:
	var murmur: float = get_murmur()
	var takes_s: float = talks_again_s
	if murmur < _crowd[0].share:
		takes_s = falls_silent_s
	elif not _fleeing.is_empty():
		takes_s = 1.5
	var is_alarm: bool = not _fleeing.is_empty() and murmur > 0.0
	for number: int in 2:
		var loop: Loop = _crowd[number]
		loop.player.pitch_scale = move_toward(loop.player.pitch_scale, loop.pitch * (alarm_pitch if is_alarm else 1.0), 0.05 * delta)
		var home: Vector3 = Vector3(
			homes.x * (1.0 if number == 1 else -1.0),
			clampf(_ear.y + 1.0, homes_y.x, homes_y.y),
			clampf(_ear.z, -homes.y, homes.y)
		)
		_move(loop.player, _heard_at(home, water_width_m), step_m)
		loop.go_to(murmur, delta / takes_s, station_db[_zone] + _voices_db)
	_hear_whispers(delta, step_m)


## The people and the water of the hall, heard through the thin brickwork by whoever stands before it in the
## corridor. A few metres away they are silent. With every blow of the wrench they get clearer and louder, and
## in the hall itself everything is heard as always.
func _hear_through_brickwork(delta: float) -> void:
	var brickwork: ThinBrickwork = get_tree().get_first_node_in_group(ThinBrickwork.GROUP) as ThinBrickwork
	if brickwork == null:
		return
	var is_behind: bool = brickwork.to_local(_ear).z < 0.0
	var is_open: float = brickwork.get_open_share()
	var low: float = clampf(inverse_lerp(BALANCE.water_level_working_m, BALANCE.water_level_drought_m, WaterSystem.get_height()), 0.0, 1.0)
	var shares: Array[float] = [get_murmur(), 1.0 - 0.7 * low]
	for number: int in 2:
		var loop: Loop = _behind_brickwork[number]
		loop.player.global_position = brickwork.global_position + Vector3.UP * brickwork_middle_m
		loop.player.attenuation_filter_db = lerpf(brickwork_muffles_db, 0.0, is_open)
		loop.go_to(shares[number] if is_behind else 0.0, delta / 0.6, _voices_db + brickwork_opens_db * is_open)


## Many people whisper up and down the hall, too many to understand one of them. The bell and a weapon
## silence them as they silence everybody.
func _hear_whispers(delta: float, step_m: float) -> void:
	var is_silenced: bool = _bell_left_s > 0.0 or not _hushed.is_empty() or not _fleeing.is_empty()
	var wanted: float = 1.0 if _they_whisper and not is_silenced else 0.0
	var takes_s: float = falls_silent_s if is_silenced else whispers_rise_s if wanted > 0.0 else whispers_fade_s
	for number: int in 2:
		var loop: Loop = _whispers[number]
		var place: Vector3 = Vector3(
			0.0,
			clampf(_ear.y, homes_y.x, homes_y.y),
			clampf(_ear.z, -homes.y, homes.y) + whispers_apart_m * (1.0 if number == 0 else -1.0)
		)
		_move(loop.player, _heard_at(place, water_width_m), step_m)
		loop.go_to(wanted, delta / takes_s, station_db[_zone] + _voices_db)


## What people do, and the tiers on their chains under them.
func _hear_station(delta: float) -> void:
	var tier: Node3D = get_tree().get_first_node_in_group(TIER_BODY) as Node3D
	if tier != null:
		_tier_moves = absf(tier.global_position.y - _tier_y) > 0.0002
		_tier_y = tier.global_position.y
	var walls_db: float = station_db[_zone] + _voices_db
	if walls_db < -30.0:
		return
	if _tier_moves:
		# Thirty people wind up a floor with their homes on it.
		if _happens(1.6, delta):
			_play(&"ambience_chain", _on_tier(0), walls_db + randf_range(-1.0, 5.0), randf_range(0.75, 1.05))
		if _happens(1.8, delta):
			_play(&"ambience_creak", _on_tier(0), walls_db + randf_range(0.0, 5.0), randf_range(0.6, 1.0))
	elif _happens(0.16, delta):
		_play(&"ambience_creak", _on_tier(randi() % 3), walls_db + randf_range(-8.0, -1.0), randf_range(0.75, 1.3))
	elif _happens(0.05, delta):
		_play(&"ambience_chain", _on_tier(randi() % 3), walls_db + randf_range(-10.0, -4.0), randf_range(0.85, 1.1))

	if not _fleeing.is_empty():
		var who: Resident = _fleeing.pick_random()
		if _happens(0.6, delta) and _bell_left_s == 0.0:
			_play(&"ambience_call", who.get_position() + Vector3.UP * 1.6, walls_db + randf_range(-5.0, 1.0), randf_range(0.9, 1.12))
		if _happens(2.5, delta):
			_play(&"ambience_shuffle", who.get_position(), walls_db + randf_range(-2.0, 4.0), randf_range(1.1, 1.45))
	elif not _hushed.is_empty():
		if _happens(1.3, delta):
			var who: Resident = _hushed.pick_random()
			_play(&"ambience_shuffle", who.get_position(), walls_db + randf_range(-6.0, 0.0), randf_range(0.85, 1.1))
	elif _bell_left_s == 0.0:
		_let_them_work(delta, walls_db)


## The sounds of a household, each from one of the homes.
func _let_them_work(delta: float, walls_db: float) -> void:
	delta *= _is_as_usual
	if _happens(0.05, delta):
		_play(&"ambience_cough", _in_home(), walls_db + randf_range(-9.0, -2.0), randf_range(0.92, 1.1))
	if _happens(0.10 * _awake, delta):
		_play(&"ambience_pot", _in_home(), walls_db + randf_range(-9.0, -2.0), randf_range(0.85, 1.2))
	if _blows_left == 0 and _awake > 0.4 and _happens(0.035, delta):
		_blows_left = randi_range(3, 7)
		_next_blow_s = 0.0
		_hammer_at = _in_home()


func _go_on_hammering(delta: float) -> void:
	if get_murmur() == 0.0 or not _fleeing.is_empty():
		_blows_left = 0
		return
	_next_blow_s -= delta
	if _next_blow_s <= 0.0:
		_blows_left -= 1
		_next_blow_s = hammer_s * randf_range(0.88, 1.14)
		_play(&"ambience_hammer", _hammer_at, station_db[_zone] + _voices_db + randf_range(-7.0, -4.0), randf_range(0.96, 1.04))


## A place on a tier near her, 0 for the lowest one.
func _on_tier(number: int) -> Vector3:
	var deck_y: float = HallLayout.section("tiers")["deck_y"][number]
	var side: float = 1.0 if randf() < 0.5 else -1.0
	var along: float = clampf(_ear.z + randf_range(-10.0, 10.0), -homes.y - 5.0, homes.y + 5.0)
	return Vector3(side * randf_range(1.6, 6.4), deck_y + (_tier_y if number == 0 else 0.0), along)


func _in_home() -> Vector3:
	return _on_tier(randi() % 3) * Vector3(0.0, 1.0, 1.0) + Vector3(homes.x * (1.0 if randf() < 0.5 else -1.0), 1.0, 0.0)


func _on_bell_rang(duration: float) -> void:
	_bell_left_s = maxf(_bell_left_s, duration)
	_update_in_s = 0.0


# --- Single sounds ----------------------------------------------------------------------------


## Whether something that comes so many times a second, but by chance, comes now.
func _happens(per_s: float, delta: float) -> bool:
	return randf() < per_s * delta


## Somewhere around her, everywhere as likely, but not at the ear.
func _near(within_m: float) -> Vector3:
	var way: Vector2 = Vector2.from_angle(randf() * TAU) * within_m * sqrt(randf_range(0.02, 1.0))
	return _ear + Vector3(way.x, 0.0, way.y)


## Within drops_within_m of a coordinate, but inside the room.
func _somewhere(near: float, least: float, most: float) -> float:
	return randf_range(clampf(near - drops_within_m, least, most), clampf(near + drops_within_m, least, most))


## Plays a sound at a place, or nothing if every player is busy: none is cut off.
func _play(sound: StringName, place: Vector3, volume_db: float, pitch: float) -> void:
	for player: AudioStreamPlayer3D in _singles:
		if not player.playing:
			player.global_position = place
			player.volume_db = singles_db + volume_db
			player.pitch_scale = pitch
			Sounds.play_at(player, sound)
			return


func _loops(one: AudioStreamPlayer3D, other: AudioStreamPlayer3D) -> Array[Loop]:
	return [Loop.new(one), Loop.new(other)]
