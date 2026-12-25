class_name LightGrid
extends Node3D
## Hangs a lamp at every lamp position of the hall and drives them all from the water:
## a water wheel makes their current. Also decides which lamps cast shadows.

const LAMP: PackedScene = preload("res://level/station_lamp.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
## Lights of other modules that cast a shadow while they are visible.
const OTHER_SHADOWS_GROUP: StringName = &"shadow_lights"

@export var random_seed: int = 4

@export_group("Brightness")
## Brightness of a lamp in each state; 1 is the normal light of the station.
@export var drought_brightness: float = 0.06
@export var working_brightness: float = 1.0
@export var surge_brightness: float = 1.8
## How much the lamps differ from one another, as a part of their brightness.
@export_range(0.0, 0.5) var lamp_variation: float = 0.14

@export_group("Failure in a surge")
## How long a single lamp stutters before it goes out.
@export var stutter_s: float = 1.6
## Lamps that keep glowing. At least as many as may cast shadows.
@export var survivor_count: int = 8
@export var survivor_brightness: float = 0.3
## Keeps the lamps in the bright phase, for still pictures.
@export var hold_bright_phase: bool = false:
	set(value):
		hold_bright_phase = value
		if value and _standing_s >= 0.0:
			_restart_surge()

@export_group("Flicker")
## Slow pulse of all lamps together, from the paddles of the wheel.
@export_range(0.0, 0.5) var pulse_working: float = 0.025
@export_range(0.0, 0.5) var pulse_drought: float = 0.22
## Depth of the occasional dips of single lamps.
@export_range(0.0, 1.0) var dip_depth: float = 0.45
## How fast a filament follows its current.
@export var filament_s: float = 0.07

@export_group("Shadows")
## How many lights cast shadows at most. Every light in the group "shadow_lights" that casts
## one takes a place from the lamps.
@export_range(0, 6) var shadow_lamp_limit: int = 6:
	set(value):
		shadow_lamp_limit = value
		if is_node_ready():
			_drop_shadows_over_limit()
@export var shadow_choice_interval_s: float = 0.25
## No lamp casts a shadow while even the nearest one is further from the camera than this,
## which happens only in the zones away from the hall.
@export var shadow_reach_m: float = 20.0
## A lamp takes over a shadow only if it is nearer to the camera by this much.
@export var shadow_switch_margin_m: float = 0.6
@export var shadow_fade_s: float = 0.35
## A camera that moves further than this in one frame has been cut to another place.
@export var camera_cut_m: float = 3.0


## What LightGrid knows about one lamp.
class LampRecord:
	var lamp: StationLamp
	var glass_y: float
	var strength: float
	## Moment of the failure at which this lamp goes, from 0 to 1.
	var fails_at: float
	var survives: bool
	## The lamp works again once the falling water has brought the current below this.
	var relights_below: float
	## The lamp has gone out in a surge and stays out until it relights.
	var failed: bool = false
	var under_water: bool = false
	var shown: float = 0.0
	var shadow: float = 0.0
	var wants_shadow: bool = false


var _records: Array[LampRecord] = []
var _noise: FastNoiseLite = FastNoiseLite.new()
## Current from the wheel, as the brightness of an ordinary lamp.
var _current: float = 1.0
## Seconds since the water stood still at the surge level, or -1.
var _standing_s: float = -1.0
var _water_was_moving: bool = false
var _snap: bool = true
var _time_s: float = 0.0
var _pulse_phase: float = 0.0
var _until_choice_s: float = 0.0
var _camera_position: Vector3 = Vector3.INF
var _places_taken: int = 0


func _ready() -> void:
	_noise.seed = random_seed
	_noise.frequency = 1.0
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hang_lamps()
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	_water_was_moving = WaterSystem.is_moving()
	if WaterSystem.get_state() == WaterSystem.State.SURGE and not _water_was_moving:
		_standing_s = 0.0
	_follow_water(WaterSystem.get_height())
	advance(0.0)


func _process(delta: float) -> void:
	advance(delta)


## Moves the lamps forward in time. Called every frame; tests call it directly.
func advance(delta: float) -> void:
	_time_s += delta
	if _standing_s >= 0.0 and not hold_bright_phase:
		_standing_s += delta
	_update_brightness(delta)
	_update_shadows(delta)


## Skips to the end of the failure, for still pictures. Does nothing outside a surge.
func skip_to_failed() -> void:
	if _standing_s < 0.0:
		return
	hold_bright_phase = false
	_standing_s = BALANCE.surge_bright_s + BALANCE.surge_failing_s
	_snap = true


func _hang_lamps() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = random_seed
	var groups: Dictionary = HallLayout.section("lamps")
	for group: String in groups:
		var places: Array = groups[group]
		for place: Array in places:
			_hang_lamp(group, HallLayout.vector(place), random)
	_choose_survivors(random)


func _hang_lamp(group: String, place: Vector3, random: RandomNumberGenerator) -> void:
	var record: LampRecord = LampRecord.new()
	record.strength = 1.0 + random.randf_range(-lamp_variation, lamp_variation)
	record.fails_at = random.randf()
	record.relights_below = lerpf(working_brightness, surge_brightness, random.randf_range(0.15, 0.6))
	record.lamp = LAMP.instantiate()
	add_child(record.lamp)
	record.lamp.position = place
	if group == "wall":
		record.lamp.set_mount(StationLamp.Mount.WALL)
		record.lamp.rotation.y = -signf(place.x) * PI / 2.0
	else:
		record.lamp.set_mount(StationLamp.Mount.VAULT if group == "vault" else StationLamp.Mount.DECK)
		record.lamp.rotation.y = random.randf() * TAU
	# The Blender scripts divide the meshes of the hall by the same ranges.
	record.lamp.light.omni_range = HallLayout.section("lamp_range_m")[group]
	record.lamp.strengthen(HallLayout.section("lamp_strength")[group])
	# The engine compares the box around the range of a light with the box of a mesh. In a lamp
	# that is turned the box would be up to 1.4 times wider, and the light would take a place
	# among the 8 lamps of meshes that it does not reach.
	record.lamp.light.global_basis = Basis.IDENTITY
	record.glass_y = record.lamp.light.global_position.y
	_records.append(record)


## Spreads the surviving lamps over the hall: from the lamps that stay above the water,
## picks at random, each time the one of three candidates that is furthest from the others.
func _choose_survivors(random: RandomNumberGenerator) -> void:
	var candidates: Array[LampRecord] = []
	for record: LampRecord in _records:
		if record.glass_y > BALANCE.water_level_surge_m:
			candidates.append(record)
	var chosen: Array[LampRecord] = []
	while chosen.size() < survivor_count and not candidates.is_empty():
		var best: LampRecord = null
		var best_distance: float = -1.0
		for attempt: int in 3:
			var candidate: LampRecord = candidates[random.randi_range(0, candidates.size() - 1)]
			var nearest: float = INF
			for other: LampRecord in chosen:
				nearest = minf(nearest, candidate.lamp.position.distance_to(other.lamp.position))
			if nearest > best_distance:
				best = candidate
				best_distance = nearest
		best.survives = true
		chosen.append(best)
		candidates.erase(best)


func _on_water_state_changed(state: WaterSystem.State) -> void:
	_water_was_moving = WaterSystem.is_moving()
	if not _water_was_moving:
		_restart_surge()
	elif state == WaterSystem.State.SURGE or _standing_s < BALANCE.surge_bright_s:
		# A new surge starts its own bright phase. Lamps that are out stay out, see failed.
		_standing_s = -1.0


func _on_water_level_changed(height: float) -> void:
	_follow_water(height)
	if WaterSystem.is_moving():
		if _current <= working_brightness:
			_standing_s = -1.0
		return
	if not _water_was_moving:
		_restart_surge()
	elif WaterSystem.get_state() != WaterSystem.State.SURGE:
		_standing_s = -1.0
	elif _standing_s < 0.0:
		_standing_s = 0.0
	_water_was_moving = false
	_snap = true


## The water was put at its level at once, so the lamps show the beginning of that state.
func _restart_surge() -> void:
	_standing_s = 0.0 if WaterSystem.get_state() == WaterSystem.State.SURGE else -1.0
	for record: LampRecord in _records:
		record.failed = false
	_snap = true


## The wheel gives more current the higher the water stands. Equal steps of the water look
## like equal steps of light, so the brightness changes by a ratio, not by a difference.
func _follow_water(height: float) -> void:
	if height <= BALANCE.water_level_working_m:
		var below: float = inverse_lerp(BALANCE.water_level_working_m, BALANCE.water_level_drought_m, height)
		_current = working_brightness * pow(drought_brightness / working_brightness, clampf(below, 0.0, 1.0))
	else:
		var above: float = inverse_lerp(BALANCE.water_level_working_m, BALANCE.water_level_surge_m, height)
		_current = working_brightness * pow(surge_brightness / working_brightness, clampf(above, 0.0, 1.0))
	for record: LampRecord in _records:
		record.under_water = height > record.glass_y


func _update_brightness(delta: float) -> void:
	var dimness: float = clampf(inverse_lerp(working_brightness, drought_brightness, _current), 0.0, 1.0)
	_pulse_phase = fposmod(_pulse_phase + delta * lerpf(2.8, 1.1, dimness), TAU)
	var pulse: float = 1.0 + sin(_pulse_phase) * lerpf(pulse_working, pulse_drought, dimness)
	var follow: float = 1.0 if _snap else 1.0 - exp(-delta / filament_s)
	_snap = false
	for index: int in _records.size():
		var record: LampRecord = _records[index]
		var target: float = 0.0
		if not record.under_water:
			var full: float = _current * record.strength * pulse * _dip(index)
			var rest: float = survivor_brightness * pulse if record.survives else 0.0
			target = lerpf(rest, full, _health(record, index))
		record.shown = lerpf(record.shown, target, follow)
		record.lamp.set_brightness(record.shown)


## Occasional dips of a single lamp, at irregular moments.
func _dip(index: int) -> float:
	var weakness: float = smoothstep(0.35, 0.6, _noise.get_noise_2d(_time_s * 0.6, index * 13.7))
	if weakness <= 0.0:
		return 1.0
	return 1.0 - dip_depth * weakness * (0.55 + 0.45 * _noise.get_noise_2d(_time_s * 9.0, index * 7.3))


## From 1 for a lamp that works to 0 for one that has failed.
func _health(record: LampRecord, index: int) -> float:
	var progress: float = _failure_progress(record)
	if progress <= 0.0:
		return 1.0
	if progress >= 1.0:
		return 0.0
	var spark: float = _noise.get_noise_2d(_time_s * 7.0, index * 5.1 + 400.0)
	return 1.0 if spark > lerpf(-0.35, 0.3, progress) else 0.08


func _is_out(record: LampRecord) -> bool:
	if record.under_water:
		return true
	return not record.survives and _failure_progress(record) >= 1.0


## 0 while the lamp works, 1 once it has gone out.
func _failure_progress(record: LampRecord) -> float:
	if _current < record.relights_below:
		record.failed = false
		return 0.0
	if record.failed:
		return 1.0
	var starts_at_s: float = BALANCE.surge_bright_s + record.fails_at * maxf(BALANCE.surge_failing_s - stutter_s, 0.0)
	var progress: float = clampf((_standing_s - starts_at_s) / stutter_s, 0.0, 1.0)
	record.failed = progress >= 1.0
	return progress


func _update_shadows(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var place: Vector3 = global_position if camera == null else camera.global_position
	var cut: bool = place.distance_to(_camera_position) > camera_cut_m
	_camera_position = place
	_leave_places_to_others()
	_until_choice_s -= delta
	if cut or _until_choice_s <= 0.0:
		_until_choice_s = shadow_choice_interval_s
		_choose_shadow_lamps(place, 0.0 if cut else shadow_switch_margin_m)
	_fade_shadows(1.0 if cut else delta / shadow_fade_s)


## Asked in every frame, so that there are never more shadows than the limit in a picture.
func _leave_places_to_others() -> void:
	var taken: int = 0
	for node: Node in get_tree().get_nodes_in_group(OTHER_SHADOWS_GROUP):
		var light: Light3D = node as Light3D
		if light != null and light.shadow_enabled and light.is_visible_in_tree():
			taken += 1
	if taken != _places_taken:
		_places_taken = taken
		_drop_shadows_over_limit()


## How many places are left for the lamps.
func _shadow_places() -> int:
	return maxi(shadow_lamp_limit - _places_taken, 0)


## Marks the lamps nearest to the camera. A lamp that has gone out needs no shadow.
func _choose_shadow_lamps(camera_position: Vector3, margin: float) -> void:
	var ranking: Array[Vector2] = []
	var nearest: float = INF
	for index: int in _records.size():
		var record: LampRecord = _records[index]
		var distance: float = record.lamp.light.global_position.distance_to(camera_position)
		nearest = minf(nearest, distance)
		if record.lamp.casts_shadow() and record.wants_shadow:
			distance -= margin
		if _is_out(record):
			distance += 1000.0
		record.wants_shadow = false
		ranking.append(Vector2(distance, index))
	if nearest > shadow_reach_m:
		return
	ranking.sort()
	for place: int in mini(_shadow_places(), ranking.size()):
		_records[int(ranking[place].y)].wants_shadow = true


## A lamp gives its place away only when its shadow has faded out, and the next one then
## fades in, so the number of shadow maps never exceeds the limit.
func _fade_shadows(step: float) -> void:
	var used: int = 0
	for record: LampRecord in _records:
		if not record.lamp.casts_shadow():
			continue
		record.shadow = clampf(record.shadow + (step if record.wants_shadow else -step), 0.0, 1.0)
		record.lamp.set_shadow(record.shadow)
		if record.shadow > 0.0:
			used += 1
	for record: LampRecord in _records:
		if used >= _shadow_places():
			return
		if record.wants_shadow and not record.lamp.casts_shadow():
			record.shadow = clampf(step, 0.01, 1.0)
			record.lamp.set_shadow(record.shadow)
			used += 1


## The place in the budget is needed at once, so the furthest lamps lose their shadows
## without a fade.
func _drop_shadows_over_limit() -> void:
	_choose_shadow_lamps(_camera_position, 0.0)
	var used: int = 0
	for record: LampRecord in _records:
		used += int(record.lamp.casts_shadow())
	for record: LampRecord in _records:
		if used > _shadow_places() and record.lamp.casts_shadow() and not record.wants_shadow:
			record.shadow = 0.0
			record.lamp.set_shadow(0.0)
			used -= 1
