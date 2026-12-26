extends Node3D
## The air of the main hall: tone mapping, haze, mist on the water, lit air around the
## station lamps, dripping water, dust and steam. Follows the water through WaterSystem's signals
## and the lamps through the node group "station_lamps". The environment is that of the whole
## level, so the brightness that the player has set is applied here too, and ZoneAir says how the
## air of another zone differs while the camera is there.

## Every so many frames each of the lamps has been read once, see _turn. The water has the same.
const TURNS: int = 3
const LAMP_GROUP: StringName = &"station_lamps"
## The size of the lamp list in shaders/atmosphere_lamps.gdshaderinc.
const MAX_LAMPS: int = 32
## The global shader parameter in shaders/surface_common.gdshaderinc.
const SHEEN_PARAMETER: StringName = &"hall_sheen"

@export_group("Air by water state")
@export var drought: HallAir
@export var working: HallAir
@export var surge: HallAir
## What glossy surfaces mirror of the dim hall, before the ambient energy of the air.
@export var sheen_color: Color = Color(0.35, 0.33, 0.27)

@export_group("Lamps")
## How far the lit air around a lamp reaches. Below the headroom of a tier, so that it
## never shows on the other side of the boards.
@export_range(0.5, 6.0, 0.05, "suffix:m") var halo_radius: float = 2.2
## How much of the lamps' average light the haze takes on.
@export_range(0.0, 0.1, 0.0005) var haze_lamp_share: float = 0.013

@export_group("Mist")
## Over this distance the mist fades for a camera that leaves the hall through a tunnel stub.
@export_range(0.1, 10.0, 0.1, "suffix:m") var mist_leaving_m: float = 3.0

@export_group("Drips and dust")
## Wet places in the vault and under the tiers. Each lets a drop go once in four seconds.
@export_range(1, 1000) var drip_count: int = 160
@export_range(0, 2000, 10) var mote_count: int = 500

var _air: HallAir
## Half the width of the hall, and half its length with the tunnel stubs.
var _hall_half: Vector2
## Drops and rings.
var _drip_materials: Array[ShaderMaterial] = []
## Drops, rings and dust. The renderer lights none of them: their shaders do it themselves,
## because on Mobile it would give each of these hall-wide meshes only 8 of the 28 lamps.
var _lamp_lit: Array[ShaderMaterial] = []
## The lamps change slowly and are many, so they are read in turns: those of the other zones in one
## frame, the water reads its own in the next, and those of the hall come in the third.
var _turn: int = 0
## The light of all lamps of the hall together, and how many there are.
var _light_of_hall: Color = Color.BLACK
var _lamps_of_hall: int = 0
## Where the halos are, by their number.
var _halo_places: PackedVector3Array = PackedVector3Array()
## Whether the materials still show the light of the player's lamp. Its first look is due.
var _has_spot: bool = true

@onready var _zones: ZoneAir = $ZoneAir
@onready var _world: WorldEnvironment = $WorldEnvironment
@onready var _mist: MeshInstance3D = $Mist
@onready var _halos: MultiMeshInstance3D = $LampHalos
@onready var _drips: GPUParticles3D = $Drips
## Stands over the cauldron of the soap boiler; move the node together with the cauldron.
@onready var _steam: GPUParticles3D = $CauldronSteam
@onready var _motes: MultiMeshInstance3D = $Motes
@onready var _mist_material: ShaderMaterial = _mist.material_override
@onready var _halo_material: ShaderMaterial = _halos.material_override
@onready var _drip_process: ShaderMaterial = _drips.process_material
@onready var _steam_material: ShaderMaterial = _steam.draw_pass_1.surface_get_material(0)


func _ready() -> void:
	# The blending writes into the environment, so the file itself must stay untouched.
	_world.environment = _world.environment.duplicate() as Environment
	for pass_index: int in _drips.draw_passes:
		_drip_materials.append(_drips.get_draw_pass_mesh(pass_index).surface_get_material(0) as ShaderMaterial)
	_lamp_lit = _drip_materials.duplicate()
	_lamp_lit.append(_motes.multimesh.mesh.surface_get_material(0) as ShaderMaterial)
	_place_in_hall()
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()
	_on_water_level_changed(WaterSystem.get_height())
	_update_lamps()
	_zones.update_lamps()
	_update_haze()
	_update_spot()


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var has_changed: bool = camera != null and _zones.follow(camera.global_position, delta)
	if has_changed:
		_apply_air()
	_turn = (_turn + 1) % TURNS
	if _turn == 0 or has_changed:
		_update_lamps()
	if _turn == 1 or has_changed:
		_zones.update_lamps()
		_update_haze()
	_update_spot()
	_update_mist()


## Gives every effect the size of the hall.
func _place_in_hall() -> void:
	var hall: Dictionary = HallLayout.section("hall")
	var tiers: Dictionary = HallLayout.section("tiers")
	var width: float = hall["width"]
	var length: float = hall["length"]
	var tunnels: float = hall["tunnel_depth"]
	var bed: float = hall["canal_bed_y"]
	var apex: float = hall["vault_apex_y"]
	var bounds: AABB = AABB(Vector3(-width, bed, -length) * Vector3(0.5, 1.0, 0.5), Vector3(width, apex - bed, length))
	var decks: Vector3 = HallLayout.vector(tiers["deck_y"] as Array)
	var deck_thickness: float = tiers["deck_thickness"]
	var deck_x: Vector2 = Vector2(float(tiers["inner_x"]), float(tiers["outer_x"]))

	_hall_half = Vector2(width, length + 2.0 * tunnels) * 0.5
	_mist.scale = Vector3(width, 1.0, length + 2.0 * tunnels)

	var halos: MultiMesh = MultiMesh.new()
	halos.transform_format = MultiMesh.TRANSFORM_3D
	halos.use_custom_data = true
	halos.mesh = _halos.multimesh.mesh
	_halos.multimesh = halos
	_halos.custom_aabb = bounds
	_halo_material.set_shader_parameter("deck_undersides", decks - Vector3.ONE * deck_thickness)
	_halo_material.set_shader_parameter("deck_x", deck_x)

	var motes: MultiMesh = MultiMesh.new()
	motes.transform_format = MultiMesh.TRANSFORM_3D
	motes.mesh = _motes.multimesh.mesh
	motes.instance_count = mote_count
	_motes.multimesh = motes
	_motes.custom_aabb = bounds

	_drips.amount = drip_count
	_drips.visibility_aabb = bounds
	var bridges: Array = tiers["bridge_z"]
	var shape: Dictionary[String, Variant] = {
		"places": drip_count,
		"half_width": width * 0.5,
		"half_length": length * 0.5,
		"vault_spring_y": hall["vault_spring_y"],
		"vault_apex_y": apex,
		"quay_y": hall["quay_y"],
		"canal_half_width": hall["canal_half_width"],
		"canal_bed_y": bed,
		"deck_y": decks,
		"deck_thickness": deck_thickness,
		"deck_x": deck_x,
		"bridge_z": absf(float(bridges[0])),
		"bridge_half_width": float(tiers["bridge_width"]) * 0.5,
	}
	for parameter: String in shape:
		_drip_process.set_shader_parameter(parameter, shape[parameter])


## The water goes on for some ticks after the level has left the tree, before it is freed.
func _on_water_level_changed(height: float) -> void:
	if not is_inside_tree():
		return
	_air = _air_at(height)
	_mist.position.y = height + _air.mist_thickness * 0.5
	_mist.scale.y = _air.mist_thickness
	_mist_material.set_shader_parameter("water_height", height)
	_halo_material.set_shader_parameter("water_height", height)
	_drip_process.set_shader_parameter("water_height", height)
	# The surge floods the hearth.
	_steam.emitting = height < _steam.global_position.y
	_zones.set_air(_air, height, WaterSystem.is_moving())
	_apply_air()


## The picture is graded in any case, so this costs nothing more.
func _on_settings_changed() -> void:
	_world.environment.adjustment_brightness = Settings.brightness


## The air belongs to the height of the water, not to a clock: it eases exactly as long as the
## water moves and turns around together with it.
func _air_at(height: float) -> HallAir:
	var middle: float = WaterSystem.level_of(WaterSystem.State.WORKING)
	if height < middle:
		var low: float = WaterSystem.level_of(WaterSystem.State.DROUGHT)
		return drought.blended(working, smoothstep(low, middle, height))
	var high: float = WaterSystem.level_of(WaterSystem.State.SURGE)
	return working.blended(surge, smoothstep(middle, high, height))


func _apply_air() -> void:
	var environment: Environment = _world.environment
	var ambient_energy: float = _air.ambient_energy * _zones.ambient
	var haze_density: float = _air.haze_density * _zones.density
	environment.ambient_light_color = _air.ambient_color
	environment.ambient_light_energy = ambient_energy
	var sheen: Color = sheen_color.srgb_to_linear() * ambient_energy
	RenderingServer.global_shader_parameter_set(SHEEN_PARAMETER, Vector3(sheen.r, sheen.g, sheen.b))
	environment.fog_density = haze_density
	environment.adjustment_saturation = _air.saturation
	_mist_material.set_shader_parameter("thickness", _air.mist_thickness)
	_update_mist()
	_halo_material.set_shader_parameter("strength", _air.halo_strength)
	var fogged: Array[ShaderMaterial] = [_mist_material, _halo_material, _steam_material]
	for material: ShaderMaterial in fogged + _drip_materials:
		material.set_shader_parameter("haze_density", haze_density)
	# The part of the ambient light that does not come from the sky.
	var ambient: Color = _air.ambient_color.srgb_to_linear() * ambient_energy * (1.0 - environment.ambient_light_sky_contribution)
	for material: ShaderMaterial in _drip_materials:
		material.set_shader_parameter("ambient", Vector3(ambient.r, ambient.g, ambient.b))
	_zones.set_haze(haze_density, Vector3(ambient.r, ambient.g, ambient.b))


## Around an eye that is low enough the shader draws the mist over the whole screen, without a
## border at the ends of the hall. So the mist must be gone when the camera is in another zone.
func _update_mist() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var share: float = 1.0
	if camera != null:
		var place: Vector3 = camera.global_position
		var outside: Vector2 = Vector2(absf(place.x), absf(place.z)) - _hall_half
		share = 1.0 - smoothstep(0.0, mist_leaving_m, maxf(outside.x, outside.y))
	_mist.visible = share > 0.0
	_mist_material.set_shader_parameter("density", _air.mist_density * share)


## The player's lamp moves with her eyes, so its light is taken in every frame.
func _update_spot() -> void:
	var spot: SpotLight3D = ZoneAir.find_spot(get_tree())
	if spot == null and not _has_spot:
		return
	_has_spot = spot != null
	ZoneAir.light_by_spot(_lamp_lit, spot)
	_zones.update_spot(spot)


## Halos take the light of their lamps all the time, so dimming and flicker need no signal.
## Dust and drips get the list of burning lamps.
func _update_lamps() -> void:
	var lamps: Array[Node] = get_tree().get_nodes_in_group(LAMP_GROUP)
	var halos: MultiMesh = _halos.multimesh
	if halos.instance_count < lamps.size():
		halos.instance_count = lamps.size()
		_halo_places.resize(lamps.size())
		_halo_places.fill(Vector3.INF)
	var lit: int = 0
	var total: Color = Color.BLACK
	var places: PackedVector4Array = PackedVector4Array()
	var lights: PackedVector4Array = PackedVector4Array()
	var size: Basis = Basis.from_scale(Vector3.ONE * halo_radius)
	for node: Node in lamps:
		var lamp: OmniLight3D = node as OmniLight3D
		if lamp == null or not lamp.is_visible_in_tree():
			continue
		var light: Color = lamp.light_color.srgb_to_linear() * lamp.light_energy
		var place: Vector3 = lamp.global_position
		if lit < MAX_LAMPS:
			places.append(Vector4(place.x, place.y, place.z, lamp.omni_range))
			lights.append(Vector4(light.r, light.g, light.b, lamp.omni_attenuation))
		if _halo_places[lit] != place:
			_halo_places[lit] = place
			halos.set_instance_transform(lit, Transform3D(size, place))
		halos.set_instance_custom_data(lit, light)
		total += light
		lit += 1
	halos.visible_instance_count = lit
	_light_of_hall = total
	_lamps_of_hall = lamps.size()
	ZoneAir.light_materials(_lamp_lit, places, lights)


## The haze takes the average of all lamps around the camera, dark ones included, so it fades when
## they fail.
func _update_haze() -> void:
	var light_in_haze: Color = Color.WHITE * (_air.haze_brightness * _zones.haze) + _zones.lamp_light * haze_lamp_share
	if _lamps_of_hall > 0:
		light_in_haze += _light_of_hall * (haze_lamp_share * _zones.hall_lamps / float(_lamps_of_hall))
	light_in_haze.a = 1.0
	var haze: Color = light_in_haze * _air.haze_color.srgb_to_linear()
	var mist: Color = light_in_haze * _air.mist_color.srgb_to_linear()
	_world.environment.fog_light_color = haze.linear_to_srgb()
	_mist_material.set_shader_parameter("light", Vector3(mist.r, mist.g, mist.b))
	_steam_material.set_shader_parameter("light", Vector3(haze.r, haze.g, haze.b))
	_zones.set_light(light_in_haze)

