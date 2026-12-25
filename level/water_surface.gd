extends MeshInstance3D
## The water of the whole level: a plane that WaterSystem raises and lowers. The look is in
## shaders/water.gdshader; this script feeds it the current, the unrest and the lamps.

const LAMP_GROUP: StringName = &"station_lamps"
## The player's lamp is the only spot light in this group. The shader has room for one.
const SPOT_GROUP: StringName = &"shadow_lights"
## The lamp array in the shader has room for so many station lamps, and after them for so many
## lamps of the other zones.
const MAX_LAMPS: int = 32
const MAX_ZONE_LAMPS: int = 8

## Speed of the current in metres per second: calm, and while the level moves.
@export var flow_speed: float = 0.22
@export var flow_speed_agitated: float = 0.9
## Seconds the surface needs to get rough and to calm down again.
@export var roughen_s: float = 2.5
@export var calm_s: float = 7.0
## The station lamps light the water between these two places along z: from the brickwork of
## zone 5 to the gate of zone 2. The other zones have walls between them and the hall.
@export var hall_ends: Vector2 = Vector2(-26.5, 29.0)
## After so much movement of the camera the nearest lamps of the zones are chosen again.
@export var zone_lamps_choice_m: float = 1.0

var _level_moves: bool = false
var _agitation: float = 0.0
var _flow_distance: float = 0.0
var _material: ShaderMaterial
## The nearest lamps of the zones, as the shader takes them, and the camera's place then.
var _zone_lamps: PackedVector4Array = PackedVector4Array()
var _zone_lamps_chosen_at: Vector3 = Vector3.INF
var _all_zone_lamps: Array[OmniLight3D] = []


func _ready() -> void:
	_material = material_override
	_material.set_shader_parameter(&"hall_ends", hall_ends)
	# After the player's camera has moved. Otherwise the light of her lamp would lag behind.
	process_priority = 1
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	_on_water_level_changed(WaterSystem.get_height())


func _process(delta: float) -> void:
	var fade_s: float = roughen_s if _level_moves else calm_s
	_agitation = move_toward(_agitation, 1.0 if _level_moves else 0.0, delta / fade_s)
	_flow_distance += lerpf(flow_speed, flow_speed_agitated, _agitation) * delta
	_material.set_shader_parameter(&"agitation", _agitation)
	_material.set_shader_parameter(&"flow_distance", _flow_distance)
	_update_lamps()
	_update_spot()


## The water goes on for some ticks after the level has left the tree, before it is freed.
func _on_water_level_changed(height: float) -> void:
	if not is_inside_tree():
		return
	global_position.y = height
	_level_moves = WaterSystem.is_moving()


## The shader lights the water by itself, because the lamps' own range ends above it.
func _update_lamps() -> void:
	var lamps: PackedVector4Array = PackedVector4Array()
	var color: Color = Color.BLACK
	for node: Node in get_tree().get_nodes_in_group(LAMP_GROUP):
		var lamp: OmniLight3D = node as OmniLight3D
		if lamp == null or lamps.size() == MAX_LAMPS:
			continue
		var light: Color = _light_of(lamp)
		lamps.append(_describe(lamp, light))
		color += light
	_material.set_shader_parameter(&"lamp_count", lamps.size())
	_set_color(&"lamp_color", color)
	_choose_zone_lamps()
	if lamps.is_empty() and _zone_lamps.is_empty():
		return
	lamps.resize(MAX_LAMPS)
	lamps.append_array(_zone_lamps)
	lamps.resize(MAX_LAMPS + MAX_ZONE_LAMPS)
	_material.set_shader_parameter(&"lamps", lamps)


## The lamps of the zones neither move nor change, so they are read only when the camera has
## moved on.
func _choose_zone_lamps() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var place: Vector3 = Vector3.ZERO if camera == null else camera.global_position
	if place.distance_to(_zone_lamps_chosen_at) < zone_lamps_choice_m:
		return
	_zone_lamps_chosen_at = place
	if _all_zone_lamps.is_empty():
		# A search of the whole level, so only once.
		for zone: Node in get_tree().get_nodes_in_group(Zone.GROUP):
			_all_zone_lamps.append_array(zone.find_children("*", "OmniLight3D", true, false).filter(
				func(lamp: OmniLight3D) -> bool: return not lamp.is_in_group(LAMP_GROUP)
			))
	var found: Array[OmniLight3D] = _all_zone_lamps.filter(
		func(lamp: OmniLight3D) -> bool: return lamp.is_visible_in_tree()
	)
	found.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_squared_to(place) < b.global_position.distance_squared_to(place)
	)
	_zone_lamps.clear()
	var color: Color = Color.BLACK
	for lamp: OmniLight3D in found.slice(0, MAX_ZONE_LAMPS):
		var light: Color = _light_of(lamp)
		_zone_lamps.append(_describe(lamp, light))
		color += light
	_material.set_shader_parameter(&"zone_lamp_count", _zone_lamps.size())
	_set_color(&"zone_lamp_color", color)


## The shader does without the spot light while none is lit.
func _update_spot() -> void:
	var spot: SpotLight3D = _find_spot()
	_material.set_shader_parameter(&"has_spot", spot != null)
	if spot == null:
		return
	var light: Color = _light_of(spot)
	var place: Vector3 = spot.global_position
	var ahead: Vector3 = -spot.global_basis.z.normalized()
	var cone: float = 1.0 - cos(deg_to_rad(spot.spot_angle))
	_material.set_shader_parameter(&"spot_light", Vector3(light.r, light.g, light.b))
	_material.set_shader_parameter(&"spot_place", Vector4(place.x, place.y, place.z, 1.0 / spot.spot_range))
	_material.set_shader_parameter(&"spot_direction", Vector4(ahead.x, ahead.y, ahead.z, 1.0 / cone))
	_material.set_shader_parameter(
		&"spot_fading", Vector2(spot.spot_attenuation, 1.0 / spot.spot_angle_attenuation)
	)
	_material.set_shader_parameter(&"spot_specular", spot.light_specular)


func _find_spot() -> SpotLight3D:
	for node: Node in get_tree().get_nodes_in_group(SPOT_GROUP):
		var spot: SpotLight3D = node as SpotLight3D
		if spot != null and spot.is_visible_in_tree():
			return spot
	return null


## Its place, and its strength in w.
func _describe(lamp: OmniLight3D, light: Color) -> Vector4:
	var place: Vector3 = lamp.global_position
	return Vector4(place.x, place.y, place.z, maxf(light.r, maxf(light.g, light.b)))


## A lamp dims through its colour, so its strength is its energy times its colour.
func _light_of(lamp: Light3D) -> Color:
	return lamp.light_color.srgb_to_linear() * lamp.light_energy if lamp.is_visible_in_tree() else Color.BLACK


## The colour of all lamps together, by their strength. It stays as it was once they are out.
func _set_color(parameter: StringName, light: Color) -> void:
	var strongest: float = maxf(light.r, maxf(light.g, light.b))
	if strongest > 0.0:
		_material.set_shader_parameter(parameter, (light / strongest).linear_to_srgb())
