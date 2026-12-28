extends MeshInstance3D
## The water of the whole level: a plane that WaterSystem raises and lowers. The look is in
## shaders/water.gdshader; this script feeds it the current, the unrest and the lamps. The child
## Below shows the water to eyes under the surface. At its end the canal turns aside into its outlet in
## zone 2, as CURRENT_FILE tells. After the choice the sluice hall fills higher than the rest of the
## level: there the shader lifts the plane.

## How the water runs around the outlet, for the corners of the mesh there. tools/blender/zone_2.py
## writes it together with the model of the outlet.
const CURRENT_FILE: String = "res://level/outlet_current.json"
const LAMP_GROUP: StringName = &"station_lamps"
## The shader has room for one spot light: the player's lamp, which is the only one in the first group, or
## one of the second, which lights the water and leaves drops and dust in the dark. LeftBehind has it, and in
## the shot of the flooded hall the camera of Ending.
const SPOT_GROUPS: Array[StringName] = [&"shadow_lights", &"water_lights"]
const PLAYER_GROUP: StringName = &"player"
## The lamp array in the shader has room for so many station lamps, and after them for so many
## lamps of the other zones.
const MAX_LAMPS: int = 32
const MAX_ZONE_LAMPS: int = 8
## So often, and after so long a way of the camera, the nearest of them are chosen again.
const CHOICE_S: float = 0.25
const CHOICE_WAY_M: float = 1.0
## The shader has room for so many rooms in which the water stands higher.
const MAX_RAISED_ROOMS: int = 2
## The lamps change slowly and are many, so they are read in one frame of three. The lit air reads
## them in the other two.
const TURNS: int = 3
## What shaders/water_below.gdshader needs from the material of the surface.
const SHARED: Array[StringName] = [
	&"seconds", &"swell", &"flow_distance", &"pool_distance", &"agitation", &"flood", &"lamps", &"lamp_count",
	&"lamp_color", &"zone_lamp_count", &"zone_lamp_color", &"hall_ends", &"has_spot", &"spot_light",
	&"spot_place", &"spot_direction",
]

@export_group("Current")
## Speed of the current in metres per second while the water stands at the level of a state. The
## stream of the drought is thin and fast.
@export var flow_drought: float = 0.6
@export var flow_working: float = 0.22
@export var flow_surge: float = 1.0
## The same behind the brickwork, where a drought leaves only pools.
@export var flow_in_pools: float = 0.0
## What a change of the level adds at its fastest.
@export var flow_agitated: float = 0.9

@export_group("Unrest")
## The level moves so fast when a surge comes after the working state. Slower changes stir the
## water less, and faster ones not more.
@export var full_unrest_m_s: float = 0.06
## Seconds the surface needs to get rough and to calm down again.
@export var roughen_s: float = 2.5
@export var calm_s: float = 7.0
## Height of the long waves in metres: at rest, and in a flood.
@export var swell_calm_m: float = 0.005
@export var swell_rough_m: float = 0.045

@export_group("Player")
## How strongly she stirs the water where she stands, and what a metre per second adds.
@export var stir_standing: float = 0.15
@export var stir_moving: float = 0.6
## Seconds in which the water around her gets rough or calm.
@export var stir_fade_s: float = 0.7
## The near plane of her camera, 0.05 m ahead, reaches no further down than this. If the eyes are
## higher above the waves, no part of the picture can be under water.
@export var below_margin_m: float = 0.09

@export_group("Lamps")
## The station lamps light the water between these two places along z: from the brickwork of
## zone 5 to the gate of zone 2. The other zones have walls between them and the hall.
@export var hall_ends: Vector2 = Vector2(-26.5, 29.0)

## How fast the level moves, as a share of full_unrest_m_s.
var _unrest: float = 0.0
var _agitation: float = 0.0
## 0 at the working level, 1 at that of the surge or of the drought.
var _flood: float = 0.0
var _drought: float = 0.0
var _flow_distance: float = 0.0
var _pool_distance: float = 0.0
var _seconds: float = 0.0
var _swell_m: float = 0.0
## Where the player was, and how much she stirs the water.
var _player_place: Vector3 = Vector3.INF
var _stir: float = 0.0
var _material: ShaderMaterial
## The nearest lamps of the zones, as the shader takes them.
var _zone_lamps: PackedVector4Array = PackedVector4Array()
var _all_zone_lamps: Array[OmniLight3D] = []
var _nearest_zone_lamps: Array[OmniLight3D] = []
## Counts the frames, see TURNS.
var _turn: int = 0
var _until_choice_s: float = 0.0
var _chosen_from: Vector3 = Vector3.INF

@onready var _below: MeshInstance3D = $Below
@onready var _below_material: ShaderMaterial = _below.material_override
## The view from below is drawn once while there is nothing to see of it. Otherwise the graphics
## driver would prepare it when she goes under, and that picture would come late.
@onready var _drawn_until_frame: int = Engine.get_process_frames() + 2


func _ready() -> void:
	_material = material_override
	_material.set_shader_parameter(&"hall_ends", hall_ends)
	_show_the_outlet()
	# After the player's camera has moved. Otherwise the light of her lamp would lag behind.
	process_priority = 1
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	WaterSystem.sluice_level_changed.connect(_on_sluice_level_changed)
	_on_water_level_changed(WaterSystem.get_height())
	_on_sluice_level_changed(WaterSystem.get_sluice_height())


## Two texels for each corner of the mesh, as the shader reads them.
func _show_the_outlet() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CURRENT_FILE))
	var cells: Array = table["cells"]
	var columns: int = int(table["columns"])
	var rows: int = cells.size() / columns
	var values: PackedFloat32Array = PackedFloat32Array()
	for cell: Array in cells:
		values.append_array(PackedFloat32Array(cell))
	var picture: Image = Image.create_from_data(columns * 2, rows, false, Image.FORMAT_RGBAF, values.to_byte_array())
	var corner: Array = table["corner"]
	_material.set_shader_parameter(&"outlet_current", ImageTexture.create_from_image(picture))
	_material.set_shader_parameter(&"outlet_corner", Vector3(float(corner[0]), float(corner[1]), 1.0 / float(table["step"])))
	_material.set_shader_parameter(&"outlet_size", Vector2i(columns, rows))
	var eddy: Array = table["eddy"]
	_material.set_shader_parameter(&"outlet_eddy", Vector4(eddy[0], eddy[1], eddy[2], eddy[3]))


func _process(delta: float) -> void:
	_go_on_with_current(delta)
	_go_on_with_wader(delta)
	_turn = (_turn + 1) % TURNS
	if _choose_zone_lamps(delta) or _turn == 2:
		_update_lamps()
	_update_spot()
	_update_below()


## The water goes on for some ticks after the level has left the tree, before it is freed.
func _on_water_level_changed(height: float) -> void:
	if not is_inside_tree():
		return
	global_position.y = height
	var working: float = WaterSystem.level_of(WaterSystem.State.WORKING)
	_flood = clampf(inverse_lerp(working, WaterSystem.level_of(WaterSystem.State.SURGE), height), 0.0, 1.0)
	_drought = clampf(inverse_lerp(working, WaterSystem.level_of(WaterSystem.State.DROUGHT), height), 0.0, 1.0)
	_unrest = 0.0
	if WaterSystem.is_moving():
		var way: float = absf(WaterSystem.level_of(WaterSystem.get_state()) - height)
		_unrest = clampf(way / maxf(WaterSystem.get_time_left(), 0.001) / full_unrest_m_s, 0.0, 1.0)
	_on_sluice_level_changed(WaterSystem.get_sluice_height())


## The box around the plane does not know what the shader lifts, so it is made as much larger.
func _on_sluice_level_changed(height: float) -> void:
	if not is_inside_tree():
		return
	var rooms: PackedVector4Array = PackedVector4Array()
	for room: AABB in WaterSystem.get_sluice_rooms():
		rooms.append(Vector4(room.position.x, room.position.z, room.end.x, room.end.z))
	rooms.resize(MAX_RAISED_ROOMS)
	extra_cull_margin = maxf(height - WaterSystem.get_height(), 0.0)
	_material.set_shader_parameter(&"raised_rooms", rooms)
	_material.set_shader_parameter(&"raised_m", extra_cull_margin)


## Everything that moves is a distance or a time that grows, so a change of speed is never a jump.
func _go_on_with_current(delta: float) -> void:
	_agitation = move_toward(_agitation, _unrest, delta / (roughen_s if _unrest > _agitation else calm_s))
	var added: float = flow_agitated * _agitation
	var flow: float = lerpf(flow_working, flow_surge, _flood)
	_flow_distance += (lerpf(flow, flow_drought, _drought) + added) * delta
	_pool_distance += (lerpf(flow, flow_in_pools, _drought) + added) * delta
	_seconds += delta
	_material.set_shader_parameter(&"agitation", _agitation)
	_material.set_shader_parameter(&"flood", _flood)
	_material.set_shader_parameter(&"drought", _drought)
	_material.set_shader_parameter(&"flow_distance", _flow_distance)
	_material.set_shader_parameter(&"pool_distance", _pool_distance)
	_material.set_shader_parameter(&"seconds", _seconds)
	_swell_m = lerpf(swell_calm_m * (1.0 - _drought), swell_rough_m, maxf(_agitation, _flood * 0.75))
	_material.set_shader_parameter(&"swell", _swell_m)


## The player stirs the water that reaches above her feet.
func _go_on_with_wader(delta: float) -> void:
	var player: Node3D = get_tree().get_first_node_in_group(PLAYER_GROUP) as Node3D
	var wanted: float = 0.0
	if player != null:
		var place: Vector3 = player.global_position
		if place.y < WaterSystem.get_height_at(place) and delta > 0.0:
			var way: Vector3 = place - _player_place if _player_place.is_finite() else Vector3.ZERO
			wanted = clampf(stir_standing + stir_moving * Vector2(way.x, way.z).length() / delta, 0.0, 1.0)
		_player_place = place
	_stir = move_toward(_stir, wanted, delta / stir_fade_s)
	_material.set_shader_parameter(&"wader", Vector3(_player_place.x, _player_place.z, _stir) if _stir > 0.0 else Vector3.ZERO)


## The picture under water costs nothing while the eyes are well above the surface.
func _update_below() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var water_y: float = global_position.y if camera == null else WaterSystem.get_height_at(camera.global_position)
	var is_near: bool = camera != null and camera.global_position.y < water_y + _swell_m + below_margin_m
	_below.visible = is_near or Engine.get_process_frames() < _drawn_until_frame
	if not _below.visible:
		return
	_below_material.set_shader_parameter(&"water_height", water_y)
	for parameter: StringName in SHARED:
		_below_material.set_shader_parameter(parameter, _material.get_shader_parameter(parameter))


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
	_read_zone_lamps()
	if lamps.is_empty() and _zone_lamps.is_empty():
		return
	lamps.resize(MAX_LAMPS)
	lamps.append_array(_zone_lamps)
	lamps.resize(MAX_LAMPS + MAX_ZONE_LAMPS)
	_material.set_shader_parameter(&"lamps", lamps)


## The lamps of the zones do not move, so the nearest are looked up a few times per second, and at
## once when the camera is somewhere else. Returns whether they have been.
func _choose_zone_lamps(delta: float) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var place: Vector3 = Vector3.ZERO if camera == null else camera.global_position
	_until_choice_s -= delta
	if _until_choice_s > 0.0 and place.distance_to(_chosen_from) <= CHOICE_WAY_M:
		return false
	_until_choice_s = CHOICE_S
	_chosen_from = place
	_find_nearest_zone_lamps(place)
	return true


## They dim, flicker and fail with the water.
func _read_zone_lamps() -> void:
	_zone_lamps.clear()
	var color: Color = Color.BLACK
	for lamp: OmniLight3D in _nearest_zone_lamps:
		if lamp.is_visible_in_tree():
			var light: Color = _light_of(lamp)
			_zone_lamps.append(_describe(lamp, light))
			color += light
	_material.set_shader_parameter(&"zone_lamp_count", _zone_lamps.size())
	_set_color(&"zone_lamp_color", color)


func _find_nearest_zone_lamps(place: Vector3) -> void:
	if _all_zone_lamps.is_empty():
		# A search of the whole level, so only once.
		for zone: Node in get_tree().get_nodes_in_group(Zone.GROUP):
			_all_zone_lamps.append_array(zone.find_children("*", "OmniLight3D", true, false).filter(
				func(lamp: OmniLight3D) -> bool: return not lamp.is_in_group(LAMP_GROUP)
			))
	_nearest_zone_lamps = _all_zone_lamps.filter(
		func(lamp: OmniLight3D) -> bool: return lamp.is_visible_in_tree() and _is_on_her_side(lamp, place)
	)
	_nearest_zone_lamps.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_squared_to(place) < b.global_position.distance_squared_to(place)
	)
	_nearest_zone_lamps.resize(mini(_nearest_zone_lamps.size(), MAX_ZONE_LAMPS))


## The shader does not see walls. The one between the rooms beside the sluice hall and the hall has only narrow
## openings, so no lamp of the one side shows in the water of the other.
func _is_on_her_side(lamp: OmniLight3D, place: Vector3) -> bool:
	for node: Node in get_tree().get_nodes_in_group(SideWater.GROUP):
		var rooms: AABB = (node as SideWater).rooms
		if rooms.has_point(place) != rooms.has_point(lamp.global_position):
			return false
	return true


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
	for group: StringName in SPOT_GROUPS:
		for node: Node in get_tree().get_nodes_in_group(group):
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
