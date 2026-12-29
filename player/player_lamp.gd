class_name PlayerLamp
extends Node3D
## The old lamp in the player's left hand: its charge, its light, and the crank that charges it.
##
## No number and no bar tells the charge, only the light does. Below lamp_dims_below_s it gets
## weaker and flickers, in the last seconds it almost goes out again and again, and at zero it is
## out until she cranks. A crank that turns no further means that the lamp is full.
##
## The light is in the node group "shadow_lights". LightGrid gives up one of its shadows while
## it burns.

const BALANCE: Balance = preload("res://data/balance.tres")
const CRANK_NOISE: StringName = &"player_crank"
const LAMP_GROUP: StringName = &"station_lamps"
## Nothing that she sees is nearer to a lamp than about this.
const NEAREST_LAMP_M: float = 2.0

@export_group("Light")
## Energy of the light while the lamp has enough charge.
@export var full_energy: float = 7.5
@export var full_color: Color = Color(1.0, 0.8, 0.54)
## The colour of a filament that hardly glows.
@export var ember_color: Color = Color(1.0, 0.5, 0.2)
## What is left of the light with the last of the charge, as a part of its full energy.
@export_range(0.0, 1.0) var ember_brightness: float = 0.15
## How fast the filament follows its current.
@export var filament_s: float = 0.05
## At the end of the level the light stays for so long, until the picture has gone dark.
@export var stays_at_end_s: float = 1.6

@export_group("Flicker of a weak lamp")
## How often the light can dip in a second.
@export var dips_per_s: float = 2.6
## How deep the dips are at the limit and at the end, as a part of the light.
@export_range(0.0, 1.0) var first_dip_depth: float = 0.3
@export_range(0.0, 1.0) var last_dip_depth: float = 0.95

@export_group("Key hints")
## Keys in texts/ of hints with the name of a key in front.
@export var lamp_hint: String = "HINT_LAMP"
@export var crank_hint: String = "HINT_CRANK"
@export var hint_shown_s: float = 8.0
## She stands in darkness for so long before the key of the lamp is shown.
@export var dark_before_hint_s: float = 4.0
## A place with less light than this from lamps is dark. In the measure of get_light_at().
@export var dark_below: float = 0.1
@export var dark_check_interval_s: float = 0.5
## How often she looks whether light is missing where a lamp has been shot out.
@export var missing_check_interval_s: float = 0.1
## After so much cranking she needs no hint for it.
@export var crank_known_after_s: float = 1.0

var _is_on: bool = false
var _charge_s: float = BALANCE.lamp_start_charge_s
var _brightness: float = 0.0
var _burning_s: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()

var _lamp_was_down: bool = false
var _is_cranking: bool = false
## The lamp is full. The crank turns again after the key has been let go.
var _crank_is_stopped: bool = false
var _cranked_s: float = 0.0
var _until_noise_s: float = 0.0

## She has been told the key or has used it.
var _knows_lamp: bool = false
var _knows_crank: bool = false
## The action whose key the hint tells: &"lamp" or &"crank".
var _hint_action: StringName = &""
var _hint_left_s: float = 0.0
var _dark_s: float = 0.0
var _until_dark_check_s: float = 0.0
var _until_missing_check_s: float = 0.0
var _zone_lamps: Array[OmniLight3D] = []

@onready var _player: Player = owner as Player
@onready var _light: SpotLight3D = $Light
@onready var _view: PlayerLampView = $View
@onready var _click: AudioStreamPlayer = $Click
@onready var _crank: AudioStreamPlayer = $Crank
@onready var _hints: CanvasLayer = $Hints
@onready var _hint: Label = $Hints/Hint


func _ready() -> void:
	_view.follow(_player, self)
	_noise.seed = 7
	_noise.frequency = 1.0
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_click.stream = Sounds.of(&"lamp_click")
	_crank.stream = Sounds.of(&"crank")
	Settings.changed.connect(_write_hint)
	QuestState.saving.connect(_on_saving)
	QuestState.loaded.connect(_on_loaded)
	QuestState.level_ended.connect(_on_level_ended)


## A key that was pressed during a pause was meant for the menu.
func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED and is_node_ready():
		_lamp_was_down = _is_down(&"lamp")


func _physics_process(delta: float) -> void:
	_read_switch()
	_turn_crank(delta)
	if is_lit():
		_charge_s = maxf(_charge_s - delta, 0.0)
	_shine(delta)
	_player.get_target_body().lamp_is_on = is_lit()
	_look_for_missing_light(delta)
	_update_hints(delta)


## Seconds of light that are left.
func get_charge_s() -> float:
	return _charge_s


## The light follows in the next physics tick.
func set_charge_s(seconds: float) -> void:
	_charge_s = clampf(seconds, 0.0, BALANCE.lamp_charge_s)


func is_switched_on() -> bool:
	return _is_on


## Without the click of the key. The light follows in the next physics tick.
func set_switched_on(is_on: bool) -> void:
	_is_on = is_on


## Whether the lamp gives light: it is switched on and has charge.
func is_lit() -> bool:
	return _is_on and _charge_s > 0.0


func is_cranking() -> bool:
	return _is_cranking


## How strongly it shines, from 0 to about 1.
func get_brightness() -> float:
	return _brightness if is_lit() else 0.0


## Whether she holds the lamp in her left hand. Otherwise it is away, or it hangs on her belt while she
## needs both hands: that changes nothing in its light.
func is_in_hand() -> bool:
	return _view.is_held()


func _on_saving(save: SaveGame) -> void:
	save.lamp_charge_s = _charge_s


## The lamp is off, as at the beginning. Whoever has come through the dark tunnel knows its keys.
func _on_loaded(save: SaveGame) -> void:
	set_charge_s(save.lamp_charge_s)
	_knows_lamp = save.stage > 1
	_knows_crank = save.stage > 1


## In the final shot her lamp would shine from where she stands.
func _on_level_ended(_choice: StringName) -> void:
	_is_on = false
	_is_cranking = false
	_view.visible = false
	_player.get_target_body().lamp_is_on = false
	# This node does not run any more, but the light must not go out before the eyes of the player.
	var end: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	end.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	end.tween_callback(_light.hide).set_delay(stays_at_end_s)


# Keys


## Also counts a key that went down and up since the last tick.
func _is_down(action: StringName) -> bool:
	return Input.is_action_pressed(action) or Input.is_action_just_pressed(action)


## An empty lamp that is switched on looks like one that is off. The key does not switch it off,
## because then it would stay dark when she cranks.
func _read_switch() -> void:
	var is_down: bool = _is_down(&"lamp")
	if is_down and not _lamp_was_down and _player.takes_keys():
		_is_on = not _is_on or _charge_s <= 0.0
		_play(_click)
	_lamp_was_down = is_down


## The crank needs both hands, so it stands still while she climbs or swims.
func _can_crank() -> bool:
	return _player.takes_keys() and _player.get_motion() == Player.Motion.WALK


func _turn_crank(delta: float) -> void:
	var is_down: bool = _is_down(&"crank")
	if not is_down:
		_crank_is_stopped = false
	_is_cranking = is_down and not _crank_is_stopped and _can_crank()
	if not _is_cranking:
		_until_noise_s = 0.0
		_crank.stop()
		return
	_charge_s = minf(_charge_s + BALANCE.crank_recharge_rate * delta, BALANCE.lamp_charge_s)
	_crank_is_stopped = _charge_s >= BALANCE.lamp_charge_s
	# Also starts a sound again that has no loop.
	if not _crank.playing:
		_play(_crank)
	if _until_noise_s <= 0.0:
		_until_noise_s += 1.0 / BALANCE.crank_noises_per_s
		NoiseBus.emit_noise(_player.global_position, BALANCE.crank_noise_radius_m, CRANK_NOISE)
	_until_noise_s -= delta
	_cranked_s += delta
	if _cranked_s >= crank_known_after_s:
		_knows_crank = true
		_take_back(&"crank")


func _play(sound: AudioStreamPlayer) -> void:
	if sound.stream != null:
		sound.play()


# Light


func _shine(delta: float) -> void:
	_light.visible = is_lit()
	if not is_lit():
		_brightness = 0.0
		return
	_burning_s += delta
	_brightness = lerpf(_brightness, _wanted_brightness(), 1.0 - exp(-delta / filament_s))
	_light.light_energy = full_energy * _brightness
	_light.light_color = ember_color.lerp(full_color, sqrt(_brightness))


## From 1 for a lamp with enough charge down to almost nothing.
func _wanted_brightness() -> float:
	var strength: float = minf(_charge_s / BALANCE.lamp_dims_below_s, 1.0)
	if strength >= 1.0:
		return 1.0
	var weakness: float = 1.0 - strength
	# Slowly at first, so that a weak lamp can be told from one in its last seconds.
	var steady: float = pow(ember_brightness, pow(weakness, 1.5))
	var wave: float = _noise.get_noise_1d(_burning_s * dips_per_s)
	# Rare dips at first. At the end the light is down for longer than it is up.
	var from: float = lerpf(0.35, -0.25, weakness)
	var dip: float = smoothstep(from, from + 0.25, wave) * lerpf(first_dip_depth, last_dip_depth, weakness)
	var shiver: float = 1.0 + 0.35 * weakness * _noise.get_noise_1d(_burning_s * 11.0 + 500.0)
	return steady * (1.0 - dip) * shiver


# Key hints


## They wait while she reads the map, which lies below them.
func _update_hints(delta: float) -> void:
	_hints.visible = not _player.reads_map()
	if _hint.visible and _hints.visible:
		_hint_left_s -= delta
		_hint.visible = _hint_left_s > 0.0
	if _is_on:
		_knows_lamp = true
		_take_back(&"lamp")
	if not _player.takes_keys():
		return
	if not _knows_crank and _is_on and _charge_s < BALANCE.lamp_dims_below_s and _can_crank():
		_knows_crank = true
		_show_hint(&"crank")
	if not _knows_lamp and _is_long_in_darkness(delta):
		_knows_lamp = true
		_show_hint(&"lamp")


func _show_hint(action: StringName) -> void:
	_hint_action = action
	_write_hint()
	_hint.visible = true
	_hint_left_s = hint_shown_s


## The key can get another one while the hint is seen, and the game another language.
func _write_hint() -> void:
	if not _hint_action.is_empty():
		var hint: String = lamp_hint if _hint_action == &"lamp" else crank_hint
		_hint.text = tr(hint) % Settings.key_name(_hint_action)


func _take_back(action: StringName) -> void:
	if _hint_action == action:
		_hint.visible = false


func _is_long_in_darkness(delta: float) -> bool:
	_until_dark_check_s -= delta
	if _until_dark_check_s <= 0.0:
		_until_dark_check_s += dark_check_interval_s
		_dark_s = _dark_s + dark_check_interval_s if get_light_at(_player.get_eyes()) < dark_below else 0.0
	return _dark_s >= dark_before_hint_s


## The light that the lamps of the station and of the zones give at a place, without what walls
## keep away. A white lamp of energy 1 gives 1 at a distance of 1 metre.
func get_light_at(place: Vector3) -> float:
	var sum: float = 0.0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for lamp: OmniLight3D in _find_lamps():
		if lamp.is_visible_in_tree():
			sum += _light_from(lamp, lamp.light_color, place, space)
	return sum


## Whether the lamps that she has shot out would give a place more light than it still has from all
## the others. A drought makes the whole station dim, but not dark in this sense.
func is_light_missing_at(place: Vector3) -> bool:
	var missing: float = 0.0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for lamp: OmniLight3D in _find_lamps():
		var of_zone: ZoneLamp = lamp as ZoneLamp
		if of_zone != null and of_zone.is_broken():
			missing += _light_from(lamp, of_zone.get_full_color(), place, space)
	return missing > BALANCE.dark_missing_light and get_light_at(place) < missing


func _look_for_missing_light(delta: float) -> void:
	_until_missing_check_s -= delta
	if _until_missing_check_s <= 0.0:
		_until_missing_check_s = missing_check_interval_s
		var target: Target = _player.get_target_body()
		target.is_in_dark = is_light_missing_at(target.get_middle())


## What a lamp of this colour gives at a place, or 0 behind a wall.
func _light_from(
	lamp: OmniLight3D, color: Color, place: Vector3, space: PhysicsDirectSpaceState3D
) -> float:
	var distance: float = maxf(place.distance_to(lamp.global_position), NEAREST_LAMP_M)
	if distance >= lamp.omni_range:
		return 0.0
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		place, lamp.global_position, BodyProbe.GROUND_LAYERS
	)
	if not space.intersect_ray(ray).is_empty():
		return 0.0
	# How the engine weakens a light with the distance.
	var rest: float = 1.0 - pow(distance / lamp.omni_range, 4.0)
	return color.srgb_to_linear().get_luminance() * lamp.light_energy * rest * rest * pow(distance, -lamp.omni_attenuation)


func _find_lamps() -> Array[OmniLight3D]:
	if _zone_lamps.is_empty():
		# A search of the whole level, so only once.
		for zone: Node in get_tree().get_nodes_in_group(Zone.GROUP) + get_tree().get_nodes_in_group(WayBack.GROUP):
			_zone_lamps.append_array(zone.find_children("*", "OmniLight3D", true, false))
	var lamps: Array[OmniLight3D] = _zone_lamps.duplicate()
	for node: Node in get_tree().get_nodes_in_group(LAMP_GROUP):
		if node is OmniLight3D and not node in _zone_lamps:
			lamps.append(node as OmniLight3D)
	return lamps
