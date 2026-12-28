class_name LightGrid
extends Node3D
## Hangs a lamp at every lamp position of the hall and at the lights of the other zones, and
## drives them all from the water: a water wheel makes their current. Lights that do not hang on
## it, such as an oil lantern, burn the same all the time. A lamp that a harpoon has broken stays dark.
## Also decides which lights cast shadows.

const BALANCE: Balance = preload("res://data/balance.tres")
## Lights of other modules that cast a shadow while they are visible.
const OTHER_SHADOWS_GROUP: StringName = &"shadow_lights"
## The lights of all lamps on the current of the water wheel, in the hall and in the other zones:
## those that dim, burn bright and fail. The group station_lamps holds only those of the hall,
## and after the silence the raised lantern of Hnat.
const WHEEL_GROUP: StringName = &"wheel_lamps"

## Not preloaded: see "Loading" in Architecture.md.
@export var lamp_scene: PackedScene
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
## Lamps of the hall that keep glowing. At least as many as may cast shadows. In the other zones
## every lamp says itself whether it does.
@export var survivor_count: int = 8
@export var survivor_brightness: float = 0.3
## After the silence the lantern of Hnat alone shows her the way, see Rescue. The lamp of the hall nearest
## to here does not go on glowing then: it hangs beside the long ladder and would lead her the other way.
@export var dark_after_silence: Vector3 = Vector3(-3.8, 5.3, -20.28)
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
## How much an oil flame sways, as a part of its brightness.
@export_range(0.0, 0.5) var flame_depth: float = 0.12

@export_group("Shadows")
## How many lights cast shadows at most. Every light in the group "shadow_lights" that casts
## one takes a place from the lamps.
@export_range(0, 6) var shadow_lamp_limit: int = 6:
	set(value):
		shadow_lamp_limit = value
		if is_node_ready():
			_drop_shadows_over_limit()
@export var shadow_choice_interval_s: float = 0.25
## The lamps of the hall cast no shadow while even the nearest of them is further from the camera
## than this, which happens only in the zones away from it. In the other zones a lamp casts none
## that is itself further away.
@export var shadow_reach_m: float = 20.0
## A lamp takes over a shadow only if it is nearer to the camera by this much.
@export var shadow_switch_margin_m: float = 0.6
@export var shadow_fade_s: float = 0.35
## A camera that moves further than this in one frame has been cut to another place.
@export var camera_cut_m: float = 3.0


## What LightGrid knows about one lamp.
class LampRecord:
	var light: OmniLight3D
	## The lamp around the light, or null for a light that the wheel does not drive.
	var lamp: StationLamp
	## The light if it belongs to another zone than the hall, or null.
	var of_zone: ZoneLamp
	var glass_y: float
	var strength: float
	## Moment of the failure at which this lamp goes, from 0 to 1.
	var fails_at: float
	var survives: bool
	## It leads away from Hnat, see dark_after_silence.
	var leads_astray: bool = false
	## The lamp works again once the falling water has brought the current below this.
	var relights_below: float
	## The lamp has gone out in a surge and stays out until it relights.
	var failed: bool = false
	var under_water: bool = false
	## It hangs in the sluice hall, which has filled after the choice. No current comes there any more.
	var is_cut_off: bool = false
	var shown: float = 0.0
	var shadow: float = 0.0
	var wants_shadow: bool = false

	func set_brightness(value: float) -> void:
		shown = value
		if lamp != null:
			lamp.set_brightness(value)
		else:
			of_zone.set_brightness(value)

	## Whether a harpoon has shot it out.
	func is_broken() -> bool:
		return of_zone != null and of_zone.is_broken()

	func casts_shadow() -> bool:
		return light.shadow_enabled

	## Zero switches the shadow off; anything above draws it with that strength.
	func set_shadow(value: float) -> void:
		shadow = value
		# Setting shadow_enabled makes the engine draw the shadow map again, even if it is not new.
		if light.shadow_enabled != (value > 0.0):
			light.shadow_enabled = value > 0.0
		if light.shadow_opacity != value:
			light.shadow_opacity = value


var _records: Array[LampRecord] = []
var _noise: FastNoiseLite = FastNoiseLite.new()
## Current from the wheel, as the brightness of an ordinary lamp.
var _current: float = 1.0
## Seconds since the water stood still at the surge level, or -1.
var _standing_s: float = -1.0
var _water_was_moving: bool = false
## The state in which the lamps know the water.
var _state: WaterSystem.State = WaterSystem.State.WORKING
var _snap: bool = true
var _time_s: float = 0.0
var _pulse_phase: float = 0.0
## Which part of the lamps has its turn, and how long each of them has waited.
var _part: int = 0
var _waited_s: PackedFloat32Array = [0.0, 0.0, 0.0]
var _until_choice_s: float = 0.0
var _camera_position: Vector3 = Vector3.INF
var _places_taken: int = 0
## Whether a shadow has still to fade in or out.
var _is_fading: bool = false

## The sparks, the splinters and the sound of the lamp that has been shot out last.
@onready var _break: Node3D = $Break
@onready var _break_sound: AudioStreamPlayer3D = $Break/Sound


func _ready() -> void:
	_noise.seed = random_seed
	_noise.frequency = 1.0
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hang_lamps()
	_hang_lamps_of_zones()
	for record: LampRecord in _records:
		if record.lamp != null:
			record.light.add_to_group(WHEEL_GROUP)
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	WaterSystem.sluice_level_changed.connect(func(_height: float) -> void: _find_flooded())
	_water_was_moving = WaterSystem.is_moving()
	_state = WaterSystem.get_state()
	if _state == WaterSystem.State.SURGE and not _water_was_moving:
		_standing_s = 0.0
	_follow_water(WaterSystem.get_height())
	advance(0.0)


## Every third lamp in one frame, and the others in the next two: a filament follows its current so
## slowly that nobody sees it, and to work on all of them takes too long for every frame.
func _process(delta: float) -> void:
	_go_on(delta)
	if _snap:
		_update_brightness(delta)
		_waited_s.fill(0.0)
	else:
		for part: int in _waited_s.size():
			_waited_s[part] += delta
		_update_brightness(_waited_s[_part], _part, _waited_s.size())
	_waited_s[_part] = 0.0
	_part = (_part + 1) % _waited_s.size()
	_update_shadows(delta)


## Moves all lamps forward in time at once.
func advance(delta: float) -> void:
	_go_on(delta)
	_update_brightness(delta)
	_update_shadows(delta)


func _go_on(delta: float) -> void:
	_time_s += delta
	if _standing_s >= 0.0 and not hold_bright_phase:
		_standing_s += delta
	_pulse_phase = fposmod(_pulse_phase + delta * lerpf(2.8, 1.1, _dimness()), TAU)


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
	var nearest: LampRecord = _records[0]
	for record: LampRecord in _records:
		if (record.lamp.position.distance_squared_to(dark_after_silence)
				< nearest.lamp.position.distance_squared_to(dark_after_silence)):
			nearest = record
	nearest.leads_astray = true


func _hang_lamp(group: String, place: Vector3, random: RandomNumberGenerator) -> void:
	var record: LampRecord = LampRecord.new()
	record.strength = 1.0 + random.randf_range(-lamp_variation, lamp_variation)
	record.fails_at = random.randf()
	record.relights_below = lerpf(working_brightness, surge_brightness, random.randf_range(0.15, 0.6))
	record.lamp = lamp_scene.instantiate()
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
	record.light = record.lamp.light
	record.glass_y = record.light.global_position.y
	_records.append(record)


## The zones enter the tree before the grid. Their lamps come after those of the hall, whose
## differences stay as they are then.
func _hang_lamps_of_zones() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = random_seed + 1
	for light: ZoneLamp in ZoneLamp.all(get_tree()):
		var record: LampRecord = LampRecord.new()
		record.of_zone = light
		record.light = light
		record.strength = 1.0
		record.glass_y = light.global_position.y
		light.light_energy = StationLamp.energy_of(light.strength)
		if light.source == ZoneLamp.Source.WHEEL:
			record.strength += random.randf_range(-lamp_variation, lamp_variation)
			record.fails_at = random.randf()
			record.survives = light.survives
			record.relights_below = lerpf(working_brightness, surge_brightness, random.randf_range(0.15, 0.6))
			record.lamp = lamp_scene.instantiate()
			add_child(record.lamp)
			record.lamp.hang_around(light)
			record.glass_y = record.lamp.global_position.y - StationLamp.LIGHT_DROP_M
			light.glass_changed.connect(_on_glass_changed.bind(record))
		_records.append(record)


## The light goes out at once, not as slowly as a filament cools: there is none any more.
func _on_glass_changed(is_broken: bool, is_new: bool, record: LampRecord) -> void:
	var was_lit: bool = record.shown > StationLamp.DARK
	record.lamp.show_glass(not is_broken)
	if is_broken:
		record.set_brightness(0.0)
	if is_new:
		_break.global_position = record.of_zone.get_flame()
		($Break/Splinters as CPUParticles3D).restart()
		if was_lit:
			($Break/Sparks as CPUParticles3D).restart()
		Sounds.play_at(_break_sound, &"lamp_break")
	_until_choice_s = 0.0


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
	# The flood that has rushed up says at its end that it stands. The lamps have seen that by its height already.
	if state == _state and not _water_was_moving and not WaterSystem.is_moving():
		return
	_state = state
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
	_find_flooded()


## The sluice hall can stand higher than the rest of the level. The water goes on for some ticks after
## the level has left the tree, before it is freed.
func _find_flooded() -> void:
	if not is_inside_tree():
		return
	for record: LampRecord in _records:
		var height: float = WaterSystem.get_height_at(record.light.global_position)
		record.under_water = height > record.glass_y
		record.is_cut_off = height > WaterSystem.get_height() and not WaterSystem.is_sluice_filling()


## 0 with the current of the working state and more, 1 with that of a drought.
func _dimness() -> float:
	return clampf(inverse_lerp(working_brightness, drought_brightness, _current), 0.0, 1.0)


## Of every lamp, or of every so many beginning with one of the first.
func _update_brightness(delta: float, first: int = 0, step: int = 1) -> void:
	var pulse: float = 1.0 + sin(_pulse_phase) * lerpf(pulse_working, pulse_drought, _dimness())
	var follow: float = 1.0 if _snap else 1.0 - exp(-delta / filament_s)
	_snap = false
	for index: int in range(first, _records.size(), step):
		var record: LampRecord = _records[index]
		var target: float = 0.0
		if record.is_broken():
			target = 0.0
		elif record.lamp == null:
			target = 0.0 if record.under_water else _steady_brightness(record, index)
		elif not record.under_water:
			var full: float = _current * record.strength * pulse * _dip(index)
			var rest: float = survivor_brightness * pulse if _goes_on(record) else 0.0
			target = lerpf(rest, full, _health(record, index))
		record.set_brightness(lerpf(record.shown, target, follow))


## Of a light that does not hang on the wheel. A flame sways a little, faster and slower.
func _steady_brightness(record: LampRecord, index: int) -> float:
	if record.of_zone.source != ZoneLamp.Source.OIL:
		return 1.0
	var sway: float = _noise.get_noise_2d(_time_s * 1.1, index * 9.1) + 0.5 * _noise.get_noise_2d(_time_s * 5.0, index * 3.3)
	return 1.0 + flame_depth * sway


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


## Whether it glows on when the others have failed.
func _goes_on(record: LampRecord) -> bool:
	return record.survives and not _misleads(record)


## Then it is also the first that fails: whoever runs all the way from the wheel is in the hall soon after.
func _misleads(record: LampRecord) -> bool:
	return record.leads_astray and QuestState.get_choice() == QuestState.SILENCE


func _is_out(record: LampRecord) -> bool:
	if record.under_water or record.is_broken():
		return true
	return record.lamp != null and not _goes_on(record) and _failure_progress(record) >= 1.0


## 0 while the lamp works, 1 once it has gone out.
func _failure_progress(record: LampRecord) -> float:
	if record.is_cut_off:
		return 1.0
	if _current < record.relights_below:
		record.failed = false
		return 0.0
	if record.failed:
		return 1.0
	var share: float = 0.0 if _misleads(record) else record.fails_at
	var starts_at_s: float = BALANCE.surge_bright_s + share * maxf(BALANCE.surge_failing_s - stutter_s, 0.0)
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
	var of_hall: Array[Vector2] = []
	var ranking: Array[Vector2] = []
	var nearest_of_hall: float = INF
	for index: int in _records.size():
		var record: LampRecord = _records[index]
		var distance: float = record.light.global_position.distance_to(camera_position)
		var is_near: bool = distance <= shadow_reach_m
		if record.of_zone == null:
			nearest_of_hall = minf(nearest_of_hall, distance)
		if record.casts_shadow() and record.wants_shadow:
			distance -= margin
		if _is_out(record):
			distance += 1000.0
		record.wants_shadow = false
		if record.of_zone == null:
			of_hall.append(Vector2(distance, index))
		elif is_near and record.of_zone.casts_shadow:
			ranking.append(Vector2(distance, index))
	if nearest_of_hall <= shadow_reach_m:
		ranking.append_array(of_hall)
	ranking.sort()
	for place: int in mini(_shadow_places(), ranking.size()):
		_records[int(ranking[place].y)].wants_shadow = true
	_is_fading = true


## A lamp gives its place away only when its shadow has faded out, and the next one then
## fades in, so the number of shadow maps never exceeds the limit.
func _fade_shadows(step: float) -> void:
	if not _is_fading:
		return
	_is_fading = false
	var used: int = 0
	for record: LampRecord in _records:
		if not record.casts_shadow():
			continue
		record.set_shadow(clampf(record.shadow + (step if record.wants_shadow else -step), 0.0, 1.0))
		if record.shadow > 0.0:
			used += 1
		if record.shadow != (1.0 if record.wants_shadow else 0.0):
			_is_fading = true
	for record: LampRecord in _records:
		if used >= _shadow_places():
			return
		if record.wants_shadow and not record.casts_shadow():
			record.set_shadow(clampf(step, 0.01, 1.0))
			used += 1
			_is_fading = true


## The place in the budget is needed at once, so the furthest lamps lose their shadows
## without a fade.
func _drop_shadows_over_limit() -> void:
	_choose_shadow_lamps(_camera_position, 0.0)
	var used: int = 0
	for record: LampRecord in _records:
		used += int(record.casts_shadow())
	for record: LampRecord in _records:
		if used > _shadow_places() and record.casts_shadow() and not record.wants_shadow:
			record.set_shadow(0.0)
			used -= 1
