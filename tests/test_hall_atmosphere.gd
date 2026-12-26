extends GutTest
## The air of the hall: one environment without a sky, drips along the whole hall, and the
## reaction to the water and to the lamps.

const ATMOSPHERE: PackedScene = preload("res://level/hall_atmosphere.tscn")
const PROBE: PackedScene = preload("res://level/probe.tscn")
const LAMP_GROUP: StringName = &"station_lamps"
const LAMP_LIST: String = "res://shaders/atmosphere_lamps.gdshaderinc"

## After so many frames every lamp has been read, and the haze has taken its light.
const ALL_READ: int = 4

var _atmosphere: Node3D


func before_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_atmosphere = ATMOSPHERE.instantiate()
	add_child_autofree(_atmosphere)
	await wait_process_frames(2)


func after_each() -> void:
	Settings.reset()


func after_all() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func test_probe_holds_exactly_one_environment() -> void:
	var probe: Node = PROBE.instantiate()
	add_child_autofree(probe)
	assert_eq(probe.find_children("*", "WorldEnvironment", true, false).size(), 1)


func test_background_is_black_and_not_a_sky() -> void:
	var environment: Environment = _environment()
	assert_eq(environment.background_mode, Environment.BG_COLOR)
	assert_eq(environment.background_color, Color.BLACK)
	assert_true(environment.fog_enabled, "haze")


func test_drips_run_and_cover_the_hall() -> void:
	var drips: GPUParticles3D = _drips()
	assert_true(drips.emitting)
	assert_true(drips.is_visible_in_tree())
	assert_false(drips.one_shot)
	assert_gt(drips.amount, 0)
	var length: float = HallLayout.section("hall")["length"]
	var width: float = HallLayout.section("hall")["width"]
	var apex: float = HallLayout.section("hall")["vault_apex_y"]
	var bounds: AABB = drips.global_transform * drips.visibility_aabb
	assert_lte(bounds.position.z, -length * 0.5)
	assert_gte(bounds.end.z, length * 0.5)
	assert_gte(bounds.size.x, width)
	assert_gte(bounds.end.y, apex)
	var process: ShaderMaterial = drips.process_material
	assert_eq(int(process.get_shader_parameter("places")), drips.amount, "every particle has its own place")
	assert_almost_eq(float(process.get_shader_parameter("half_length")), length * 0.5, 0.01)


## The lamps of the station are read in turns, but this one moves with her eyes.
func test_drops_take_the_light_of_the_player_in_every_frame() -> void:
	var drops: ShaderMaterial = _drips().draw_pass_1.surface_get_material(0)
	var spot: SpotLight3D = SpotLight3D.new()
	spot.add_to_group(ZoneAir.SPOT_GROUP)
	add_child(spot)
	for step: int in 5:
		spot.position.x += 1.0
		_atmosphere._process(1.0 / 60.0)
		var place: Vector4 = drops.get_shader_parameter(&"spot_place")
		assert_almost_eq(place.x, spot.position.x, 0.0001)
		assert_gt((drops.get_shader_parameter(&"spot_light") as Vector4).x, 0.0)
	spot.free()
	_atmosphere._process(1.0 / 60.0)
	assert_eq(drops.get_shader_parameter(&"spot_light"), Vector4.ZERO, "off")


func test_everything_lies_on_the_water_of_the_moment() -> void:
	for state: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.SURGE, WaterSystem.State.WORKING]:
		WaterSystem.set_state_immediately(state)
		_assert_on_water(WaterSystem.get_height())


func test_starts_from_the_current_height() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_atmosphere = ATMOSPHERE.instantiate()
	add_child_autofree(_atmosphere)
	_assert_on_water(WaterSystem.get_height())


func test_drought_is_darker_and_surge_is_denser() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	var working_fog: float = _environment().fog_density
	var working_mist: float = _mist_density()
	var working_ambient: float = _environment().ambient_light_energy
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_gt(_environment().fog_density, working_fog)
	assert_gt(_mist_density(), working_mist)
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	assert_lt(_environment().fog_density, working_fog)
	assert_lt(_mist_density(), working_mist)
	assert_lt(_environment().ambient_light_energy, working_ambient)
	var tint: Color = _environment().ambient_light_color
	assert_gt(tint.b, tint.r, "cold light")


func test_air_eases_with_the_water() -> void:
	WaterSystem.request_state(WaterSystem.State.SURGE)
	var previous: float = _environment().fog_density
	var start: float = previous
	var largest_step: float = 0.0
	for second: int in 41:
		WaterSystem.advance(1.0)
		var density: float = _environment().fog_density
		assert_gte(density, previous, "second %d" % second)
		largest_step = maxf(largest_step, density - previous)
		previous = density
	assert_false(WaterSystem.is_moving())
	assert_gt(previous, start)
	assert_lt(largest_step, (previous - start) * 0.1, "no jump")


func test_turning_the_water_around_brings_the_air_back() -> void:
	var before: float = _environment().fog_density
	WaterSystem.request_state(WaterSystem.State.SURGE)
	WaterSystem.advance(20.0)
	assert_ne(_environment().fog_density, before)
	WaterSystem.request_state(WaterSystem.State.WORKING)
	WaterSystem.advance(40.0)
	assert_almost_eq(_environment().fog_density, before, 0.0001)


## The mist fills the screen around a low eye, so the camera decides whether it is drawn.
func test_the_mist_stays_in_the_hall() -> void:
	var mist: MeshInstance3D = _atmosphere.find_child("Mist", true, false)
	var full: float = _mist_density()
	assert_gt(full, 0.0)
	var camera: Camera3D = _add_camera()
	for place: Vector3 in [Vector3(0, 1.9, 0), Vector3(-8, 1.9, 22), Vector3(0, 0.4, 26), Vector3(1, 0.4, -26)]:
		camera.position = place
		await wait_process_frames(2)
		assert_true(mist.visible, "in the hall at %s" % place)
		assert_eq(_mist_density(), full, "as before at %s" % place)
	for place: Vector3 in [
		Vector3(0, 4.7, 95), Vector3(0, 1.9, 38), Vector3(0, 1.9, 31),
		Vector3(0, 0.1, -30), Vector3(0, 0.1, -60), Vector3(5, 4.6, -90), Vector3(2.7, 7.2, -50),
	]:
		camera.position = place
		await wait_process_frames(2)
		assert_false(mist.visible, "in another zone at %s" % place)


func test_the_mist_does_not_jump_at_the_ends_of_the_hall() -> void:
	var camera: Camera3D = _add_camera()
	var previous: float = _mist_density()
	var full: float = previous
	for step: int in 41:
		camera.position = Vector3(0.0, 0.4, 26.0 + 0.1 * step)
		await wait_process_frames(2)
		assert_lte(_mist_density(), previous)
		assert_lt(previous - _mist_density(), full * 0.06, "a tenth of a metre at %.1f" % camera.position.z)
		previous = _mist_density()
	assert_eq(previous, 0.0)


func test_drips_dust_and_halos_stay_in_the_hall() -> void:
	var hall: Dictionary = HallLayout.section("hall")
	var room: AABB = AABB(
		Vector3(-float(hall["width"]) * 0.5, hall["canal_bed_y"], -float(hall["length"]) * 0.5),
		Vector3(hall["width"], float(hall["vault_apex_y"]) - float(hall["canal_bed_y"]), hall["length"])
	)
	var particles: GPUParticles3D = _drips()
	assert_true(room.grow(0.01).encloses(particles.global_transform * particles.visibility_aabb), "drips")
	for part: String in ["Motes", "LampHalos"]:
		var node: MultiMeshInstance3D = _atmosphere.find_child(part, true, false)
		assert_true(room.grow(0.01).encloses(node.global_transform * node.custom_aabb), part)


func test_flooded_hearth_gives_no_steam() -> void:
	var steam: GPUParticles3D = _atmosphere.find_child("CauldronSteam", true, false)
	assert_true(steam.emitting)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_false(steam.emitting)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	assert_true(steam.emitting)


func test_no_lamps_means_no_halos() -> void:
	assert_eq(_halos().visible_instance_count, 0)
	assert_gt(_environment().fog_light_color.get_luminance(), 0.0, "haze stays faintly visible")


func test_halo_follows_its_lamp() -> void:
	var dark_haze: float = _environment().fog_light_color.get_luminance()
	var lamp: OmniLight3D = _add_lamp(Vector3(3.0, 12.2, -5.0), 2.0)
	await wait_process_frames(ALL_READ)
	assert_eq(_halos().visible_instance_count, 1)
	if _renders():
		assert_eq(_halos().get_instance_transform(0).origin, lamp.global_position)
		assert_almost_eq(_halos().get_instance_custom_data(0).r, 2.0, 0.001)
	var lit_haze: float = _environment().fog_light_color.get_luminance()
	assert_gt(lit_haze, dark_haze, "lamps light the haze")
	lamp.light_energy = 0.2
	await wait_process_frames(ALL_READ)
	assert_lt(_environment().fog_light_color.get_luminance(), lit_haze, "dimmed lamp")
	lamp.visible = false
	await wait_process_frames(ALL_READ)
	assert_eq(_halos().visible_instance_count, 0, "hidden lamp")


func test_lamps_may_come_and_go() -> void:
	var lamps: Array[OmniLight3D] = []
	for index: int in 28:
		lamps.append(_add_lamp(Vector3(0.0, 5.0, float(index) - 14.0), 1.0))
	await wait_process_frames(ALL_READ)
	assert_eq(_halos().visible_instance_count, 28)
	for index: int in 20:
		lamps[index].free()
	await wait_process_frames(ALL_READ)
	assert_eq(_halos().visible_instance_count, 8)


func test_haze_fades_when_most_lamps_fail() -> void:
	var lamps: Array[OmniLight3D] = []
	for index: int in 8:
		lamps.append(_add_lamp(Vector3(0.0, 5.0, float(index)), 4.0))
	await wait_process_frames(ALL_READ)
	var bright: float = _environment().fog_light_color.get_luminance()
	for index: int in 7:
		lamps[index].visible = false
	await wait_process_frames(ALL_READ)
	assert_lt(_environment().fog_light_color.get_luminance(), bright)


## The Mobile renderer gives a mesh at most 8 lamps, and these meshes span the whole hall.
func test_engine_lights_no_atmosphere_node() -> void:
	var nodes: Array[Node] = _atmosphere.find_children("*", "GeometryInstance3D", true, false)
	assert_gt(nodes.size(), 0)
	for node: Node in nodes:
		var materials: Array[Material] = _materials(node as GeometryInstance3D)
		assert_gt(materials.size(), 0, "%s has a material" % node.name)
		for material: Material in materials:
			assert_true(_is_unshaded(material), "%s is lit by the engine" % node.name)


func test_dust_and_drips_get_every_burning_lamp_of_the_hall() -> void:
	var lamps: Array[OmniLight3D] = []
	var groups: Dictionary = HallLayout.section("lamps")
	for group: String in groups:
		for place: Array in groups[group]:
			var lamp: OmniLight3D = _add_lamp(HallLayout.vector(place), 1.0 + 0.1 * lamps.size())
			lamp.omni_range = 6.0 + 0.05 * lamps.size()
			lamps.append(lamp)
	var hidden: OmniLight3D = lamps.pop_back()
	hidden.visible = false
	await wait_process_frames(2)
	var materials: Array[ShaderMaterial] = _lamp_lit_materials()
	assert_eq(materials.size(), 3, "drops, rings and dust")
	for material: ShaderMaterial in materials:
		assert_eq(int(material.get_shader_parameter("lamp_count")), lamps.size(), "only the hidden lamp is missing")
		var places: PackedVector4Array = material.get_shader_parameter("lamp_places")
		var lights: PackedVector4Array = material.get_shader_parameter("lamp_lights")
		for lamp: OmniLight3D in lamps:
			var at: Vector3 = lamp.global_position
			var index: int = places.find(Vector4(at.x, at.y, at.z, lamp.omni_range))
			assert_between(index, 0, lamps.size() - 1, "lamp at %s" % at)
			assert_almost_eq(lights[index].x, lamp.light_energy, 0.001, "light of the lamp at %s" % at)
			assert_almost_eq(lights[index].w, lamp.omni_attenuation, 0.001, "falloff")


func test_dust_and_drips_dim_with_the_lamps() -> void:
	var lamp: OmniLight3D = _add_lamp(Vector3(3.0, 12.2, -5.0), 2.0)
	lamp.light_color = Color(1.0, 0.5, 0.25)
	await wait_process_frames(2)
	for energy: float in [2.0, 0.3]:
		lamp.light_energy = energy
		await wait_process_frames(2)
		var expected: Color = lamp.light_color.srgb_to_linear() * energy
		for material: ShaderMaterial in _lamp_lit_materials():
			var light: Vector4 = (material.get_shader_parameter("lamp_lights") as PackedVector4Array)[0]
			assert_almost_eq(light.x, expected.r, 0.001)
			assert_almost_eq(light.y, expected.g, 0.001)
			assert_almost_eq(light.z, expected.b, 0.001)
	lamp.visible = false
	await wait_process_frames(2)
	for material: ShaderMaterial in _lamp_lit_materials():
		assert_eq(int(material.get_shader_parameter("lamp_count")), 0, "lamp is out")


func test_lamp_list_of_the_shaders_holds_the_whole_station() -> void:
	var in_script: int = (_atmosphere.get_script() as Script).get_script_constant_map()["MAX_LAMPS"]
	var declaration: RegEx = RegEx.create_from_string("const int MAX_LAMPS = (\\d+);")
	var in_shader: RegExMatch = declaration.search((load(LAMP_LIST) as ShaderInclude).code)
	assert_not_null(in_shader)
	assert_eq(int(in_shader.get_string(1)), in_script)
	var hung: int = 0
	for group: Array in HallLayout.section("lamps").values():
		hung += group.size()
	assert_between(hung, 1, in_script)


func test_more_lamps_than_the_list_holds() -> void:
	var limit: int = (_atmosphere.get_script() as Script).get_script_constant_map()["MAX_LAMPS"]
	for index: int in limit + 5:
		_add_lamp(Vector3(0.0, 5.0, float(index) - 16.0), 1.0)
	await wait_process_frames(2)
	assert_eq(_halos().visible_instance_count, limit + 5, "halos have no limit")
	for material: ShaderMaterial in _lamp_lit_materials():
		assert_eq(int(material.get_shader_parameter("lamp_count")), limit)
		assert_eq((material.get_shader_parameter("lamp_places") as PackedVector4Array).size(), limit)


func test_the_brightness_of_the_settings_changes_the_picture_at_once() -> void:
	assert_true(_environment().adjustment_enabled)
	assert_eq(_environment().adjustment_brightness, 1.0, "as the pictures are made")
	for brightness: float in [1.5, 0.7]:
		Settings.brightness = brightness
		Settings.save()
		assert_almost_eq(_environment().adjustment_brightness, brightness, 0.001)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_almost_eq(_environment().adjustment_brightness, 0.7, 0.001, "the water leaves it alone")
	_atmosphere = ATMOSPHERE.instantiate()
	add_child_autofree(_atmosphere)
	assert_almost_eq(_environment().adjustment_brightness, 0.7, 0.001, "in a level that begins later")
	assert_eq((load("res://level/environments/hall_environment.tres") as Environment).adjustment_brightness, 1.0)


func test_shared_files_stay_untouched() -> void:
	var file: Environment = load("res://level/environments/hall_environment.tres")
	var before: float = file.fog_density
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_ne(_environment(), file)
	assert_eq(file.fog_density, before)


func test_can_be_freed_while_the_water_moves() -> void:
	var listeners: int = WaterSystem.water_level_changed.get_connections().size()
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	WaterSystem.advance(1.0)
	_atmosphere.free()
	WaterSystem.advance(1.0)
	await wait_process_frames(2)
	assert_eq(WaterSystem.water_level_changed.get_connections().size(), listeners - 1, "no longer listens")
	_atmosphere = Node3D.new()
	add_child_autofree(_atmosphere)


func _assert_on_water(height: float) -> void:
	var mist: MeshInstance3D = _atmosphere.find_child("Mist", true, false)
	var bounds: AABB = mist.global_transform * mist.get_aabb()
	assert_almost_eq(bounds.position.y, height, 0.01, "mist lies on the water")
	var process: ShaderMaterial = _drips().process_material
	assert_almost_eq(float(process.get_shader_parameter("water_height")), height, 0.001, "drops land on the water")


func _add_camera() -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	return camera


func _add_lamp(at: Vector3, energy: float) -> OmniLight3D:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.position = at
	lamp.light_energy = energy
	lamp.add_to_group(LAMP_GROUP)
	add_child_autofree(lamp)
	return lamp


## The dummy renderer of a headless run does not keep the data of single instances.
func _renders() -> bool:
	return DisplayServer.get_name() != "headless"


func _materials(node: GeometryInstance3D) -> Array[Material]:
	if node.material_override != null:
		return [node.material_override]
	var meshes: Array[Mesh] = []
	if node is MeshInstance3D:
		meshes.append((node as MeshInstance3D).mesh)
	elif node is MultiMeshInstance3D:
		meshes.append((node as MultiMeshInstance3D).multimesh.mesh)
	elif node is GPUParticles3D:
		var particles: GPUParticles3D = node
		for index: int in particles.draw_passes:
			meshes.append(particles.get_draw_pass_mesh(index))
	var materials: Array[Material] = []
	for mesh: Mesh in meshes:
		for surface: int in mesh.get_surface_count():
			materials.append(mesh.surface_get_material(surface))
	return materials


func _is_unshaded(material: Material) -> bool:
	if material is BaseMaterial3D:
		return (material as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	if not material is ShaderMaterial:
		return false
	var modes: RegExMatch = RegEx.create_from_string("(?m)^render_mode\\s([^;]*);").search((material as ShaderMaterial).shader.code)
	return modes != null and "unshaded" in Array(modes.get_string(1).split(",")).map(func(mode: String) -> String: return mode.strip_edges())


## The materials that work out the light of the lamps themselves. Those of ZoneAir get other
## lamps, see tests/test_zone_air.gd.
func _lamp_lit_materials() -> Array[ShaderMaterial]:
	var found: Array[ShaderMaterial] = []
	for node: Node in _atmosphere.find_children("*", "GeometryInstance3D", true, false):
		if _atmosphere.get_node("ZoneAir").is_ancestor_of(node):
			continue
		for material: Material in _materials(node as GeometryInstance3D):
			if material is ShaderMaterial and (material as ShaderMaterial).shader.code.contains(LAMP_LIST):
				found.append(material as ShaderMaterial)
	return found


func _environment() -> Environment:
	return (_atmosphere.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment


func _drips() -> GPUParticles3D:
	return _atmosphere.find_child("Drips", true, false)


func _halos() -> MultiMesh:
	return (_atmosphere.find_child("LampHalos", true, false) as MultiMeshInstance3D).multimesh


func _mist_density() -> float:
	var mist: MeshInstance3D = _atmosphere.find_child("Mist", true, false)
	return (mist.material_override as ShaderMaterial).get_shader_parameter("density")
