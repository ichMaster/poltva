class_name SignReader
extends CanvasLayer
## Tells what the important signs of the station mean, for whoever plays in another language than that of the
## station. The signs stay as they are, because this is Lviv. While she stands before one and looks at it, in
## enough light to read it, its meaning stands on the screen, and nothing else happens.
##
## The signs are the SignText nodes below Signs. A few times per second the one in the middle of the view is
## looked for. In Ukrainian nothing runs.
##
## The layer lies below all others of the screen: an unfolded map, a menu and the dark after a failure cover it.

const BALANCE: Balance = preload("res://data/balance.tres")
## The lamps of the hall, and the lights that somebody carries, see "Level" in Architecture.md.
const LAMP_GROUPS: Array[StringName] = [&"shadow_lights", &"station_lamps"]
const SCREEN_LAYER: int = -1

## A sign that is read stays so until she is this much farther away from it, looks this much farther past it, stands
## this much farther aside, or it has this much less light. So the text does not come and go at the edge or while a
## lamp flickers.
@export_range(1.0, 2.0, 0.05) var keeps_share: float = 1.25
## How long the text takes to come and to go.
@export_range(0.0, 1.0, 0.05, "suffix:s") var fade_s: float = 0.2
## The rays end so far before the wall.
@export_range(0.0, 0.2, 0.01, "suffix:m") var before_wall_m: float = 0.06

var _is_on: bool = false
var _has_ended: bool = false
var _read: SignText
var _fade: Tween

@onready var _check: Timer = $Check
## Dark, because the letters on the walls can be as light as the text.
@onready var _plate: Control = $Plate
@onready var _text: Label = $Plate/Text
@onready var _signs: Array[Node] = $Signs.get_children()


func _ready() -> void:
	layer = SCREEN_LAYER
	_plate.modulate.a = 0.0
	_check.timeout.connect(check)
	Settings.changed.connect(_update_switch)
	QuestState.intro_began.connect(_update_switch)
	QuestState.intro_ended.connect(_update_switch)
	QuestState.level_ended.connect(_on_level_ended)
	_update_switch()


## The sign whose meaning is on the screen now, or null.
func get_sign() -> SignText:
	return _read


## Looks once. The timer calls it; tests can call it too.
func check() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	_show(null if camera == null else _find(camera.global_position, -camera.global_basis.z))


## In the introduction and in the final shots a camera of their own shows the level, and nobody reads there.
func _update_switch() -> void:
	var is_on: bool = Settings.language != Settings.FIRST_LANGUAGE and not _has_ended and not QuestState.is_in_intro()
	visible = is_on
	if is_on == _is_on:
		return
	_is_on = is_on
	if is_on:
		_check.start()
	else:
		_check.stop()
		_show(null)


func _on_level_ended(_choice: StringName) -> void:
	_has_ended = true
	_update_switch()


func _show(found: SignText) -> void:
	if found == _read:
		return
	_read = found
	if found != null:
		_text.text = found.text
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_plate, ^"modulate:a", 0.0 if found == null else 1.0, fade_s)


## Of all signs that she could read the one that is nearest to the middle of the view.
func _find(eyes: Vector3, view: Vector3) -> SignText:
	var nearest: SignText = null
	var least: float = INF
	for sign_text: SignText in _signs:
		var place: Vector3 = sign_text.nearest_to_view(eyes, view)
		var past: float = view.angle_to(place - eyes)
		if past < least and _is_before(sign_text, place, eyes, past) and _is_seen(sign_text, place, eyes):
			nearest = sign_text
			least = past
	return nearest


## Whether she is near enough to it, in front of it, and looks at it.
func _is_before(sign_text: SignText, place: Vector3, eyes: Vector3, past: float) -> bool:
	var keeps: float = _get_keeps(sign_text)
	var way: Vector3 = eyes - place
	return (
		way.length() <= BALANCE.sign_read_at_letters * sign_text.letters_m * keeps
		and past <= deg_to_rad(BALANCE.sign_looked_at_deg) * keeps
		and way.angle_to(sign_text.get_front()) <= deg_to_rad(BALANCE.sign_read_aside_deg) * keeps
	)


func _get_keeps(sign_text: SignText) -> float:
	return keeps_share if sign_text == _read else 1.0


## Whether nothing stands before its middle, no water covers it, and there is light on it.
func _is_seen(sign_text: SignText, place: Vector3, eyes: Vector3) -> bool:
	return (
		WaterSystem.get_height_at(place) < place.y
		and _is_free(sign_text.global_position, eyes)
		and get_light_on(sign_text, place) >= BALANCE.sign_read_light / _get_keeps(sign_text)
	)


func _is_free(place: Vector3, other: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			place.move_toward(other, before_wall_m), other, BodyProbe.GROUND_LAYERS)
	return get_viewport().find_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## What the lamps give to a place on a sign, without those that a wall keeps away. More than enough is not counted.
func get_light_on(sign_text: SignText, place: Vector3) -> float:
	var sum: float = 0.0
	for lamp: Light3D in _find_lamps():
		var light: float = _light_from(lamp, place, sign_text.get_front())
		if light > 0.0 and _is_free(place, lamp.global_position):
			sum += light
			if sum >= BALANCE.sign_read_light:
				break
	return sum


## The lamp in her hand comes first, because it is enough by itself.
func _find_lamps() -> Array[Light3D]:
	var lamps: Array[Light3D] = []
	for group: StringName in LAMP_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
			if node is Light3D:
				lamps.append(node as Light3D)
	lamps.append_array(ZoneLamp.all(get_tree()))
	return lamps.filter(func(lamp: Light3D) -> bool: return lamp.is_visible_in_tree())


## What falls from a lamp on a wall that faces this way, as the engine reckons it. A white lamp of energy 1 gives 1
## to a wall that is 1 metre in front of it.
static func _light_from(lamp: Light3D, place: Vector3, front: Vector3) -> float:
	var way: Vector3 = lamp.global_position - place
	var distance: float = way.length()
	var is_spot: bool = lamp is SpotLight3D
	var reach: float = lamp.get(&"spot_range" if is_spot else &"omni_range")
	var falls_by: float = lamp.get(&"spot_attenuation" if is_spot else &"omni_attenuation")
	var slant: float = way.normalized().dot(front)
	if distance >= reach or slant <= 0.0:
		return 0.0
	var rest: float = 1.0 - pow(distance / reach, 4.0)
	var light: float = lamp.light_color.srgb_to_linear().get_luminance() * lamp.light_energy
	light *= rest * rest * pow(distance, -falls_by) * slant
	if is_spot:
		var spot: SpotLight3D = lamp
		var edge: float = cos(deg_to_rad(spot.spot_angle))
		var inside: float = maxf((way.normalized().dot(spot.global_basis.z) - edge) / (1.0 - edge), 0.0)
		light *= 1.0 - pow(1.0 - inside, spot.spot_angle_attenuation)
	return light
