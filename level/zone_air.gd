class_name ZoneAir
extends Node3D
## The air of the zones other than the hall: how much of the hall's light without lamps, haze and
## mist each of them has, the lit air around their lamps, drips, dust and the spray at the gates.
## HallAtmosphere owns the environment of the level and calls this all the time. The camera's
## zone decides what there is, so far zones cost nothing. For the same reason a whole zone is not
## drawn from where walls hide it.
##
## The way back counts as a zone here, see WayBack: it has a look, lamps and a number.

const HALL: int = 3
## The sizes of the lists in the shaders.
const MAX_LAMPS: int = 32
const MAX_DRIP_AREAS: int = 9
const SPOT_GROUP: StringName = &"shadow_lights"
const WATER_GROUP: StringName = &"water_surface"
## The light that the water of the zones has without lamps, in shaders/water.gdshader.
const WATER_LIGHT: StringName = &"zone_base_light"

@export var looks: Array[ZoneLook] = []
## How long the eye needs to get used to another zone.
@export_range(0.1, 5.0, 0.1, "suffix:s") var change_s: float = 0.8
## A camera that moves further than this in one frame has been cut to another place.
@export var camera_cut_m: float = 3.0
## The lit air around lamps further away than this is not drawn.
@export var sight_m: float = 60.0
@export_range(0, 2000, 10) var mote_count: int = 360

@export_group("Spray at the gates")
## Share of the puffs in each state of the water, and while it moves.
@export_range(0.0, 1.0) var spray_drought: float = 0.15
@export_range(0.0, 1.0) var spray_working: float = 0.45
@export_range(0.0, 1.0) var spray_surge: float = 0.8
@export_range(0.0, 1.0) var spray_moving: float = 1.0
@export var spray_zone: int = 6

## What HallAtmosphere multiplies its air with now.
var ambient: float = 1.0
var density: float = 1.0
var haze: float = 1.0
## How much of the average light of the hall's lamps lies in the haze.
var hall_lamps: float = 1.0
## The light of the other zones' lamps in the haze.
var lamp_light: Color = Color.BLACK

var _lamps: Array[ZoneLamp] = []
var _zone_of_lamp: PackedInt32Array = []
var _look_of: Dictionary[int, ZoneLook] = {}
var _drips_of: Dictionary[int, GPUParticles3D] = {}
## The zones that walls hide from some places.
var _hidden_zones: Array[Zone] = []
## The floor of every zone that has one. The blocks do not move, so it is read once.
var _floors: Dictionary[int, AABB] = {}
## By the number of the zone; together they are 1.
var _weights: PackedFloat32Array = [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _way_back: WayBack
var _zone: int = HALL
## How dark it is where the camera is, 0 to 1, and what the dark places of its zone leave.
var _darkness: float = 0.0
var _eye: Vector3 = Vector3.INF
var _air: HallAir
var _water_height: float = 0.0
## The surface of the water, and its light without lamps as the shader has it.
var _water: ShaderMaterial
var _water_light: Color = Color.BLACK
## Drops, rings and dust, which light themselves by the list of lamps.
var _lamp_lit: Array[ShaderMaterial] = []

@onready var _halos: MultiMeshInstance3D = $LampHalos
@onready var _motes: MultiMeshInstance3D = $Motes
@onready var _mist: MeshInstance3D = $Mist
@onready var _spray: GPUParticles3D = $Spray
@onready var _drips: GPUParticles3D = $Drips
@onready var _halo_material: ShaderMaterial = _halos.material_override
@onready var _mist_material: ShaderMaterial = _mist.material_override
@onready var _spray_material: ShaderMaterial = _spray.draw_pass_1.surface_get_material(0)
@onready var _drip_materials: Array[ShaderMaterial] = [
	_drips.draw_pass_1.surface_get_material(0) as ShaderMaterial,
	_drips.draw_pass_2.surface_get_material(0) as ShaderMaterial,
]


func _ready() -> void:
	for look: ZoneLook in looks:
		_look_of[look.zone] = look
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		if node.has_node("Floor"):
			_floors[(node as Zone).number] = (node as Zone).get_floor_bounds()
		if not (node as Zone).hidden_from.is_empty():
			_hidden_zones.append(node as Zone)
		for lamp: ZoneLamp in ZoneLamp.of(node as Zone):
			_lamps.append(lamp)
			_zone_of_lamp.append((node as Zone).number)
	_way_back = WayBack.of(get_tree())
	if _way_back != null:
		for lamp: ZoneLamp in ZoneLamp.of(_way_back):
			_lamps.append(lamp)
			_zone_of_lamp.append(WayBack.NUMBER)
	_lamp_lit = _drip_materials.duplicate()
	_lamp_lit.append(_motes.multimesh.mesh.surface_get_material(0) as ShaderMaterial)
	_make_instances()
	_make_drips()
	_find_surface.call_deferred()
	WaterSystem.sluice_level_changed.connect(func(_height: float) -> void: _find_water())
	_show_near()


## The surface may come into the tree later than the air.
func _find_surface() -> void:
	for node: Node in get_tree().get_nodes_in_group(WATER_GROUP) if is_inside_tree() else [] as Array[Node]:
		var material: ShaderMaterial = (node as MeshInstance3D).material_override as ShaderMaterial
		var light: Variant = RenderingServer.shader_get_parameter_default(material.shader.get_rid(), WATER_LIGHT)
		if light != null:
			_water = material
			_water_light = light as Color
			_mix()


func _make_instances() -> void:
	var halos: MultiMesh = MultiMesh.new()
	halos.transform_format = MultiMesh.TRANSFORM_3D
	halos.use_custom_data = true
	halos.mesh = _halos.multimesh.mesh
	halos.instance_count = _lamps.size()
	halos.visible_instance_count = 0
	_halos.multimesh = halos
	var motes: MultiMesh = MultiMesh.new()
	motes.transform_format = MultiMesh.TRANSFORM_3D
	motes.mesh = _motes.multimesh.mesh
	motes.instance_count = mote_count
	_motes.multimesh = motes


## One emitter for each zone, so that the engine works on none that is out of sight.
func _make_drips() -> void:
	for zone: int in _look_of:
		var look: ZoneLook = _look_of[zone]
		if look.drip_count == 0:
			continue
		var drips: GPUParticles3D = _drips.duplicate() as GPUParticles3D
		drips.name = "DripsOfZone%d" % zone
		drips.amount = look.drip_count
		drips.visibility_aabb = look.get_drip_bounds().grow(0.2)
		var process: ShaderMaterial = _drips.process_material.duplicate() as ShaderMaterial
		process.set_shader_parameter(&"places", look.drip_count)
		process.set_shader_parameter(&"area_count", look.drip_areas.size())
		process.set_shader_parameter(&"areas", _filled(look.drip_areas))
		process.set_shader_parameter(&"heights", _filled(look.drip_heights))
		var shares: PackedFloat32Array = look.get_drip_shares()
		shares.resize(MAX_DRIP_AREAS)
		process.set_shader_parameter(&"shares", shares)
		drips.process_material = process
		add_child(drips)
		_drips_of[zone] = drips
	_drips.queue_free()
	# FirstDraw looks into every variable of the level while it loads.
	_drips = null


func _filled(rows: Array[Vector4]) -> PackedVector4Array:
	var result: PackedVector4Array = PackedVector4Array(rows)
	result.resize(MAX_DRIP_AREAS)
	return result


## Takes the place of the camera. Returns whether the shares for HallAtmosphere have changed.
func follow(eye: Vector3, delta: float) -> bool:
	var cut: bool = eye.distance_to(_eye) > camera_cut_m
	_eye = eye
	var zone: int = _zone_at(eye)
	if zone == 0 and cut:
		zone = _nearest_zone(eye)
	# Over a threshold or on rungs there is no floor of a zone. There the last one goes on.
	if zone != 0 and zone != _zone:
		_zone = zone
		_show_near()
		_find_water()
	for hidden: Zone in _hidden_zones:
		hidden.visible = not hidden.is_hidden_from(_zone, eye)
	var step: float = 1.0 if cut else 1.0 - exp(-delta / change_s)
	var changed: bool = false
	for index: int in _weights.size():
		var target: float = 1.0 if index == _zone else 0.0
		if _weights[index] == target:
			continue
		changed = true
		_weights[index] = lerpf(_weights[index], target, step)
		if absf(_weights[index] - target) < 0.002:
			_weights[index] = target
	var look: ZoneLook = _look_of.get(_zone)
	var dark: float = 0.0 if look == null else look.get_darkness(eye)
	if _darkness != dark:
		changed = true
		_darkness = lerpf(_darkness, dark, step)
		if absf(_darkness - dark) < 0.002:
			_darkness = dark
	if changed:
		_mix()
	return changed


func _mix() -> void:
	ambient = 0.0
	density = 0.0
	haze = 0.0
	hall_lamps = 0.0
	var water: float = 0.0
	var sum: float = 0.0
	for index: int in _weights.size():
		var weight: float = _weights[index]
		sum += weight
		var look: ZoneLook = _look_of.get(index)
		# What the dark places leave is a part of the look, so that nothing jumps at a threshold.
		var left: float = 1.0 if look == null else lerpf(1.0, look.dark_share, _darkness)
		ambient += weight * (1.0 if look == null else look.ambient * left)
		density += weight * (1.0 if look == null else look.density)
		haze += weight * (1.0 if look == null else look.haze * left)
		water += weight * (1.0 if look == null else look.water * left)
		hall_lamps += weight * (1.0 if look == null else 0.0)
	ambient /= sum
	density /= sum
	haze /= sum
	hall_lamps /= sum
	if _water != null:
		_water.set_shader_parameter(WATER_LIGHT, _water_light * (water / sum))


## The same rule as WayBack.number_at(), which searches the whole tree and is too much for every frame.
func _zone_at(place: Vector3) -> int:
	var found: int = _way_back.get_number(place) if _way_back != null else 0
	if found != 0:
		return found
	for zone: int in _floors:
		var bounds: AABB = _floors[zone]
		var is_above: bool = (
			place.x >= bounds.position.x and place.x <= bounds.end.x
			and place.z >= bounds.position.z and place.z <= bounds.end.z
			and place.y >= bounds.position.y - 0.05
		)
		if is_above and (found == 0 or bounds.position.y > _floors[found].position.y):
			found = zone
	return found


## For a place that no floor lies under, such as the corridor above zone 5.
func _nearest_zone(place: Vector3) -> int:
	var nearest: int = 0
	var least: float = INF
	for zone: int in _floors:
		var room: AABB = _floors[zone]
		room.size.y += 3.0
		var distance: float = place.distance_to(place.clamp(room.position, room.end))
		if distance < least:
			nearest = zone
			least = distance
	return nearest


## What stands still in a zone out of sight would still be drawn behind the walls.
func _show_near() -> void:
	_motes.visible = _zone != HALL
	for zone: int in _drips_of:
		_drips_of[zone].visible = absi(zone - _zone) <= 1 and _zone != WayBack.NUMBER
	_spray.visible = _zone == spray_zone


## Takes the air of the hall for this height of the water, before any share of a zone.
func set_air(air: HallAir, water_height: float, is_moving: bool) -> void:
	_air = air
	_halo_material.set_shader_parameter(&"strength", air.halo_strength)
	_find_water()
	_spray.amount_ratio = spray_moving if is_moving else _spray_at(water_height)


## The sluice hall can stand higher than the rest of the level. Drops fall into the water of their own
## zone, and the haze lies over that before the eyes.
func _find_water() -> void:
	for zone: int in _drips_of:
		(_drips_of[zone].process_material as ShaderMaterial).set_shader_parameter(&"water_height", _get_water_of(zone))
	_water_height = _get_water_of(_zone)
	_halo_material.set_shader_parameter(&"water_height", _water_height)
	_mist_material.set_shader_parameter(&"water_height", _water_height)
	_spray.position.y = _get_water_of(spray_zone)


func _get_water_of(zone: int) -> float:
	return WaterSystem.get_height_at(_floors[zone].get_center()) if _floors.has(zone) else WaterSystem.get_height()


func _spray_at(height: float) -> float:
	var middle: float = WaterSystem.level_of(WaterSystem.State.WORKING)
	if height < middle:
		return remap(height, WaterSystem.level_of(WaterSystem.State.DROUGHT), middle, spray_drought, spray_working)
	return remap(height, middle, WaterSystem.level_of(WaterSystem.State.SURGE), spray_working, spray_surge)


## The haze and the light without lamps after the shares of the zones.
func set_haze(haze_density: float, ambient_light: Vector3) -> void:
	for material: ShaderMaterial in [_mist_material, _halo_material, _spray_material] + _drip_materials:
		material.set_shader_parameter(&"haze_density", haze_density)
	for material: ShaderMaterial in _drip_materials:
		material.set_shader_parameter(&"ambient", ambient_light)


## Reads the lamps, which change all the time, and lights the air, the dust and the drips by them.
func update_lamps() -> void:
	var halos: MultiMesh = _halos.multimesh
	var shown: int = 0
	var places: PackedVector4Array = []
	var lights: PackedVector4Array = []
	var sums: Array[Color] = []
	var counts: PackedInt32Array = []
	sums.resize(_weights.size())
	counts.resize(_weights.size())
	for index: int in _lamps.size():
		var lamp: ZoneLamp = _lamps[index]
		var zone: int = _zone_of_lamp[index]
		counts[zone] += 1
		if not lamp.is_visible_in_tree():
			continue
		var light: Color = lamp.light_color.srgb_to_linear() * lamp.light_energy
		var place: Vector3 = lamp.global_position
		sums[zone] += light
		var way: Vector3 = _eye - place
		if way.length() > sight_m:
			continue
		if places.size() < MAX_LAMPS:
			places.append(Vector4(place.x, place.y, place.z, lamp.omni_range))
			lights.append(Vector4(light.r, light.g, light.b, lamp.omni_attenuation))
		if lamp.halo_m > 0.0 and (lamp.halo_seen_from == Vector3.ZERO or lamp.halo_seen_from.dot(way) > 0.0):
			halos.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * lamp.halo_m), lamp.get_flame()))
			halos.set_instance_custom_data(shown, light)
			shown += 1
	halos.visible_instance_count = shown
	_halos.visible = shown > 0
	light_materials(_lamp_lit, places, lights)
	lamp_light = Color.BLACK
	for zone: int in _look_of:
		if _weights[zone] > 0.0 and counts[zone] > 0:
			lamp_light += sums[zone] * (_weights[zone] * _look_of[zone].lamp_haze / counts[zone])


func update_spot(spot: SpotLight3D) -> void:
	light_by_spot(_lamp_lit, spot)


## Gives the haze over the water and the spray their light.
func set_light(light_in_haze: Color) -> void:
	var look: ZoneLook = _look_of.get(_zone)
	var share: float = smoothstep(0.4, 1.0, _weights[_zone])
	_mist.visible = look != null and look.mist_density > 0.0 and share > 0.0
	if _mist.visible:
		var thickness: float = _air.mist_thickness * look.mist_thickness
		var area: Vector2 = look.mist_area.get_center()
		_mist.position = Vector3(area.x, _water_height + thickness * 0.5, area.y)
		_mist.scale = Vector3(look.mist_area.size.x, thickness, look.mist_area.size.y)
		_mist_material.set_shader_parameter(&"thickness", thickness)
		_mist_material.set_shader_parameter(&"density", _air.mist_density * look.mist_density * share)
	var mist: Color = light_in_haze * _air.mist_color.srgb_to_linear()
	_mist_material.set_shader_parameter(&"light", Vector3(mist.r, mist.g, mist.b))
	_spray_material.set_shader_parameter(&"light", Vector3(mist.r, mist.g, mist.b))


## The lamp of the player, or null while it is off.
static func find_spot(tree: SceneTree) -> SpotLight3D:
	for node: Node in tree.get_nodes_in_group(SPOT_GROUP):
		var spot: SpotLight3D = node as SpotLight3D
		if spot != null and spot.is_visible_in_tree():
			return spot
	return null


## Fills the lists of shaders/atmosphere_lamps.gdshaderinc.
static func light_materials(
	materials: Array[ShaderMaterial], places: PackedVector4Array, lights: PackedVector4Array
) -> void:
	var count: int = places.size()
	places.resize(MAX_LAMPS)
	lights.resize(MAX_LAMPS)
	for material: ShaderMaterial in materials:
		material.set_shader_parameter(&"lamp_count", count)
		material.set_shader_parameter(&"lamp_places", places)
		material.set_shader_parameter(&"lamp_lights", lights)


## The same for the lamp of the player, which is null while it is off.
static func light_by_spot(materials: Array[ShaderMaterial], spot: SpotLight3D) -> void:
	var spot_light: Vector4 = Vector4.ZERO
	var spot_place: Vector4 = Vector4.ZERO
	var spot_direction: Vector4 = Vector4(0.0, 0.0, -1.0, 1.0)
	if spot != null:
		var light: Color = spot.light_color.srgb_to_linear() * spot.light_energy
		var place: Vector3 = spot.global_position
		var ahead: Vector3 = -spot.global_basis.z.normalized()
		spot_light = Vector4(light.r, light.g, light.b, spot.spot_attenuation)
		spot_place = Vector4(place.x, place.y, place.z, 1.0 / spot.spot_range)
		spot_direction = Vector4(ahead.x, ahead.y, ahead.z, 1.0 / (1.0 - cos(deg_to_rad(spot.spot_angle))))
	for material: ShaderMaterial in materials:
		material.set_shader_parameter(&"spot_light", spot_light)
		material.set_shader_parameter(&"spot_place", spot_place)
		material.set_shader_parameter(&"spot_direction", spot_direction)
		if spot != null:
			material.set_shader_parameter(&"spot_edge", spot.spot_angle_attenuation)
