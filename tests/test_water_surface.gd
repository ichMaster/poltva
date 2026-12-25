extends GutTest
## The water surface follows WaterSystem and feeds its shader.

const SCENE: PackedScene = preload("res://level/water_surface.tscn")
const STEP_S: float = 0.1

var _surface: MeshInstance3D


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func after_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


func test_starts_at_the_current_height() -> void:
	for state: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.SURGE]:
		WaterSystem.set_state_immediately(state)
		_add_surface()
		assert_eq(_surface.global_position.y, WaterSystem.get_height())


func test_starts_at_the_current_height_during_a_transition() -> void:
	WaterSystem.request_state(WaterSystem.State.SURGE)
	WaterSystem.advance(13.0)
	_add_surface()
	assert_eq(_surface.global_position.y, WaterSystem.get_height())
	_run(5.0)
	assert_gt(_agitation(), 0.5, "the surface knows that the level is moving")


func test_every_signal_moves_the_plane_exactly_there() -> void:
	_add_surface()
	for height: float in [0.731, -1.25, 9.0, -20.0]:
		WaterSystem.water_level_changed.emit(height)
		assert_almost_eq(_surface.global_position.y, height, 0.00001)


func test_the_height_comes_from_the_level_signal_alone() -> void:
	_add_surface()
	WaterSystem.request_state(WaterSystem.State.SURGE)
	_run(10.0)
	assert_eq(_surface.global_position.y, 0.0, "a started transition does not move the plane")
	WaterSystem.water_level_changed.emit(0.4)
	_run(10.0)
	assert_almost_eq(_surface.global_position.y, 0.4, 0.00001, "time does not move the plane")


func test_a_parent_that_is_not_at_the_origin_does_not_shift_the_water() -> void:
	var parent: Node3D = Node3D.new()
	parent.position.y = 3.0
	add_child_autofree(parent)
	_surface = SCENE.instantiate()
	parent.add_child(_surface)
	assert_almost_eq(_surface.global_position.y, WaterSystem.get_height(), 0.00001)
	WaterSystem.water_level_changed.emit(1.5)
	assert_almost_eq(_surface.global_position.y, 1.5, 0.00001)


func test_covers_the_whole_level() -> void:
	_add_surface()
	var bounds: AABB = _surface.global_transform * _surface.get_aabb()
	assert_almost_eq(bounds.position, Vector3(-10.5, 0.0, -102.0), Vector3.ONE * 0.001)
	assert_almost_eq(bounds.end, Vector3(10.5, 0.0, 97.0), Vector3.ONE * 0.001)


func test_runs_faster_and_rougher_only_while_the_level_moves() -> void:
	_add_surface()
	_run(5.0)
	assert_eq(_agitation(), 0.0, "calm at rest")
	var calm_flow: float = _flow_in(1.0)
	assert_gt(calm_flow, 0.0, "the canal always flows")

	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	_run(10.0, true)
	assert_eq(_agitation(), 1.0, "rough while moving")
	assert_gt(_flow_in(1.0), calm_flow * 2.0, "faster while moving")

	while WaterSystem.is_moving():
		WaterSystem.advance(STEP_S)
	_run(20.0)
	assert_eq(_agitation(), 0.0, "calm again after the last signal")
	assert_almost_eq(_flow_in(1.0), calm_flow, 0.001)


func test_the_surface_changes_smoothly() -> void:
	_add_surface()
	WaterSystem.request_state(WaterSystem.State.SURGE)
	WaterSystem.advance(STEP_S)
	_surface._process(1.0 / 60.0)
	assert_between(_agitation(), 0.0001, 0.1, "it does not turn rough in one frame")


func test_setting_a_state_at_once_leaves_the_water_calm() -> void:
	_add_surface()
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_run(3.0)
	assert_eq(_agitation(), 0.0)


func test_works_without_lamps() -> void:
	_add_surface()
	_run(1.0)
	assert_eq(_parameter(&"lamp_count"), 0)
	assert_gt(_flow_in(1.0), 0.0)


func test_lamps_are_followed_as_they_change() -> void:
	_add_surface()
	var near: OmniLight3D = _add_lamp(Vector3(1, 5, 2), 2.0)
	var far: OmniLight3D = _add_lamp(Vector3(-3, 8, -9), 0.5)
	_run(STEP_S)
	assert_eq(_parameter(&"lamp_count"), 2)
	assert_eq(_lamp(0), Vector4(1, 5, 2, 2.0))
	near.light_energy = 0.25
	far.visible = false
	_run(STEP_S)
	assert_eq(_lamp(0).w, 0.25, "a weaker lamp")
	near.light_color = Color(0.5, 0.25, 0.1).linear_to_srgb()
	_run(STEP_S)
	assert_almost_eq(_lamp(0).w, 0.125, 0.001, "station lamps dim through their colour")
	assert_eq(_lamp(1).w, 0.0, "a hidden lamp gives no light")
	near.free()
	far.free()
	_run(STEP_S)
	assert_eq(_parameter(&"lamp_count"), 0, "removed lamps are forgotten")


func test_more_lamps_than_the_shader_holds_do_no_harm() -> void:
	_add_surface()
	for index: int in 40:
		_add_lamp(Vector3(index, 5, 0), 1.0)
	_run(STEP_S)
	assert_eq(_parameter(&"lamp_count"), 32)
	assert_eq((_parameter(&"lamps") as PackedVector4Array).size(), _constant("MAX_LAMPS") + _constant("MAX_ZONE_LAMPS"))


func test_script_and_shader_agree_on_the_room_for_lamps() -> void:
	_add_surface()
	var code: String = (_surface.material_override as ShaderMaterial).shader.code
	for constant: String in ["MAX_LAMPS", "MAX_ZONE_LAMPS"]:
		var found: RegExMatch = RegEx.create_from_string("const int %s = (\\d+);" % constant).search(code)
		assert_not_null(found, constant)
		assert_eq(int(found.get_string(1)), _constant(constant), constant)


func test_the_water_of_the_zones_takes_the_nearest_lamps_of_the_zones() -> void:
	_add_surface()
	var camera: Camera3D = _add_camera(Vector3(0, 1, -40))
	_add_lamp(Vector3(1, 5, 2), 2.0)
	var zone: Zone = _add_zone()
	for index: int in 12:
		_add_zone_lamp(zone, Vector3(0, 2, -50 - 3 * index), 0.5 + 0.1 * index)
	_add_zone_lamp(zone, Vector3(0, 2, -41), 9.0).visible = false
	_run(STEP_S)
	assert_eq(_parameter(&"lamp_count"), 1, "the hall keeps to the station lamps")
	assert_eq(_lamp(0), Vector4(1, 5, 2, 2.0))
	assert_eq(_parameter(&"zone_lamp_count"), 8)
	assert_almost_eq(_zone_lamp(0), Vector4(0, 2, -50, 0.5), Vector4.ONE * 0.001, "the nearest that burns")
	assert_almost_eq(_zone_lamp(7), Vector4(0, 2, -71, 1.2), Vector4.ONE * 0.001)
	camera.position.z = -95.0
	_run(STEP_S)
	assert_almost_eq(_zone_lamp(0), Vector4(0, 2, -83, 1.6), Vector4.ONE * 0.001, "after a move of the camera")
	assert_eq(_parameter(&"lamp_count"), 1)


func test_the_lamps_of_the_zones_need_no_station_lamps() -> void:
	_add_surface()
	_add_camera(Vector3(0, 1, -40))
	_add_zone_lamp(_add_zone(), Vector3(0, 2, -50), 1.0).light_color = Color(0.5, 0.25, 0.1).linear_to_srgb()
	_run(STEP_S)
	assert_eq(_parameter(&"lamp_count"), 0)
	assert_eq(_parameter(&"zone_lamp_count"), 1)
	assert_almost_eq(_zone_lamp(0), Vector4(0, 2, -50, 0.5), Vector4.ONE * 0.001)
	var color: Color = (_parameter(&"zone_lamp_color") as Color).srgb_to_linear()
	assert_almost_eq(Vector3(color.r, color.g, color.b), Vector3(1.0, 0.5, 0.2), Vector3.ONE * 0.005)


## The hall's look is approved, so its water must go on taking all station lamps and nothing else.
func test_the_whole_hall_with_its_tunnel_stubs_counts_as_the_hall() -> void:
	_add_surface()
	var hall: Dictionary = HallLayout.section("hall")
	var end_z: float = float(hall["length"]) / 2.0 + float(hall["tunnel_depth"])
	var ends: Vector2 = _parameter(&"hall_ends")
	assert_lte(ends.x, -end_z)
	assert_gte(ends.y, end_z)
	assert_gt(ends.x, -27.0, "zone 5 begins behind its brickwork")
	assert_lt(ends.y, 30.0, "zone 1 and the footbridge lie before the gate")


func _add_surface() -> void:
	_surface = SCENE.instantiate()
	add_child_autofree(_surface)
	_surface.set_process(false)


func _add_lamp(place: Vector3, energy: float) -> OmniLight3D:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_energy = energy
	lamp.position = place
	lamp.add_to_group(&"station_lamps")
	add_child_autofree(lamp)
	return lamp


func _add_camera(place: Vector3) -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	camera.position = place
	add_child_autofree(camera)
	camera.make_current()
	return camera


func _add_zone() -> Zone:
	var zone: Zone = Zone.new()
	var lights: Node3D = Node3D.new()
	lights.name = "Lights"
	zone.add_child(lights)
	add_child_autofree(zone)
	return zone


func _add_zone_lamp(zone: Zone, place: Vector3, energy: float) -> OmniLight3D:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_energy = energy
	lamp.position = place
	zone.get_node("Lights").add_child(lamp)
	return lamp


## Lets time pass for the surface, and for the water as well when asked.
func _run(seconds: float, with_water: bool = false) -> void:
	for step: int in roundi(seconds / STEP_S):
		if with_water:
			WaterSystem.advance(STEP_S)
		_surface._process(STEP_S)


func _flow_in(seconds: float) -> float:
	var before: float = _parameter(&"flow_distance")
	_run(seconds)
	return float(_parameter(&"flow_distance")) - before


func _agitation() -> float:
	return _parameter(&"agitation")


func _lamp(index: int) -> Vector4:
	return (_parameter(&"lamps") as PackedVector4Array)[index]


func _zone_lamp(index: int) -> Vector4:
	return _lamp(_constant("MAX_LAMPS") + index)


func _constant(constant: String) -> int:
	return (_surface.get_script() as Script).get_script_constant_map()[constant]


func _parameter(parameter: StringName) -> Variant:
	return (_surface.material_override as ShaderMaterial).get_shader_parameter(parameter)
