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


func test_no_spot_light_shows_without_a_lit_lamp() -> void:
	_add_surface()
	_run(STEP_S)
	assert_false(_parameter(&"has_spot"), "no lamp at all")
	var lamp: SpotLight3D = _add_spot()
	var holder: Node3D = Node3D.new()
	add_child_autofree(holder)
	lamp.reparent(holder)
	_run(STEP_S)
	assert_true(_parameter(&"has_spot"), "lit")
	lamp.visible = false
	_run(STEP_S)
	assert_false(_parameter(&"has_spot"), "switched off")
	lamp.visible = true
	_run(STEP_S)
	assert_true(_parameter(&"has_spot"), "on again")
	holder.visible = false
	_run(STEP_S)
	assert_false(_parameter(&"has_spot"), "hidden with its parent")
	holder.visible = true
	_run(STEP_S)
	holder.free()
	_run(STEP_S)
	assert_false(_parameter(&"has_spot"), "removed")


func test_other_lights_are_no_spot_light() -> void:
	_add_surface()
	var outsider: SpotLight3D = SpotLight3D.new()
	add_child_autofree(outsider)
	var round_light: OmniLight3D = OmniLight3D.new()
	round_light.add_to_group(&"shadow_lights")
	add_child_autofree(round_light)
	_run(STEP_S)
	assert_false(_parameter(&"has_spot"))


func test_the_spot_light_is_the_one_that_is_lit() -> void:
	_add_surface()
	var dark: SpotLight3D = _add_spot()
	dark.visible = false
	_add_spot().position = Vector3(3, 2, 1)
	_run(STEP_S)
	assert_true(_parameter(&"has_spot"))
	assert_almost_eq(_spot_place(), Vector3(3, 2, 1), Vector3.ONE * 0.0001)


func test_the_spot_light_dims_through_its_colour_and_its_energy() -> void:
	_add_surface()
	var lamp: SpotLight3D = _add_spot()
	lamp.light_energy = 4.0
	lamp.light_color = Color(1.0, 0.5, 0.25).linear_to_srgb()
	_run(STEP_S)
	assert_almost_eq(_parameter(&"spot_light"), Vector3(4, 2, 1), Vector3.ONE * 0.01)
	lamp.light_energy = 1.0
	_run(STEP_S)
	assert_almost_eq(_parameter(&"spot_light"), Vector3(1, 0.5, 0.25), Vector3.ONE * 0.01, "less energy")
	lamp.light_color = Color(0.5, 0.1, 0.0).linear_to_srgb()
	_run(STEP_S)
	assert_almost_eq(_parameter(&"spot_light"), Vector3(0.5, 0.1, 0.0), Vector3.ONE * 0.01, "redder")


func test_the_spot_light_is_followed_with_its_parent() -> void:
	_add_surface()
	var lamp: SpotLight3D = _add_spot()
	var eyes: Node3D = Node3D.new()
	add_child_autofree(eyes)
	eyes.position = Vector3(1, 2, -40)
	lamp.reparent(eyes, false)
	lamp.position = Vector3(-0.25, 0, 0)
	_run(STEP_S)
	assert_almost_eq(_spot_place(), Vector3(0.75, 2, -40), Vector3.ONE * 0.0001)
	assert_almost_eq(_spot_direction(), Vector3.FORWARD, Vector3.ONE * 0.0001)
	eyes.rotation_degrees.y = 90.0
	eyes.scale = Vector3.ONE * 2.0
	_run(STEP_S)
	assert_almost_eq(_spot_place(), Vector3(1, 2, -39.5), Vector3.ONE * 0.0001, "it turns with the eyes")
	assert_almost_eq(_spot_direction(), Vector3.LEFT, Vector3.ONE * 0.0001, "and stays of length 1")
	eyes.rotation_degrees = Vector3(-90, 0, 0)
	_run(STEP_S)
	assert_almost_eq(_spot_direction(), Vector3.DOWN, Vector3.ONE * 0.0001)


func test_the_cone_and_the_fading_come_from_the_spot_light() -> void:
	_add_surface()
	var lamp: SpotLight3D = _add_spot()
	lamp.spot_range = 20.0
	lamp.spot_angle = 60.0
	lamp.spot_attenuation = 0.5
	lamp.spot_angle_attenuation = 4.0
	lamp.light_specular = 0.3
	_run(STEP_S)
	assert_almost_eq((_parameter(&"spot_place") as Vector4).w, 0.05, 0.0001, "1 / range")
	assert_almost_eq((_parameter(&"spot_direction") as Vector4).w, 2.0, 0.0001, "1 / (1 - cosine)")
	assert_almost_eq(_parameter(&"spot_fading"), Vector2(0.5, 0.25), Vector2.ONE * 0.0001, "the engine inverts the second")
	assert_almost_eq(_parameter(&"spot_specular"), 0.3, 0.0001)


## The player's camera moves in _process as well, and the player comes later in the tree.
func test_the_spot_light_does_not_lag_behind_what_moves_it() -> void:
	_add_surface()
	_surface.set_process(true)
	var lamp: SpotLight3D = _add_spot()
	var mover: Mover = Mover.new()
	add_child_autofree(mover)
	lamp.reparent(mover)
	for frame: int in 3:
		await get_tree().process_frame
	assert_gt(mover.position.x, 1.0, "it moves")
	assert_almost_eq(_spot_place().x, mover.position.x, 0.0001)


func test_the_spot_light_changes_nothing_about_the_other_lamps() -> void:
	_add_surface()
	_add_camera(Vector3(0, 1, -40))
	_add_lamp(Vector3(1, 5, 2), 2.0)
	_add_zone_lamp(_add_zone(), Vector3(0, 2, -50), 0.5)
	_run(STEP_S)
	var before: Array = _lamp_parameters()
	var lamp: SpotLight3D = _add_spot()
	_run(STEP_S)
	assert_true(_parameter(&"has_spot"))
	assert_eq(_lamp_parameters(), before)
	lamp.visible = false
	_run(STEP_S)
	assert_eq(_lamp_parameters(), before)


func test_the_lamp_of_the_player_is_such_a_spot_light() -> void:
	var player: Node = (load("res://player/player.tscn") as PackedScene).instantiate()
	var found: Array[Node] = player.find_children("*", "SpotLight3D", true, false).filter(
		func(light: Node) -> bool: return light.is_in_group(&"shadow_lights")
	)
	assert_eq(found.size(), 1)
	player.free()


## A material keeps a value under any name, so a wrong name would go unnoticed.
func test_the_shader_has_every_parameter_of_the_spot_light() -> void:
	_add_surface()
	var code: String = (_surface.material_override as ShaderMaterial).shader.code
	for uniform: String in [
		"bool has_spot", "vec3 spot_light", "vec4 spot_place", "vec4 spot_direction",
		"vec2 spot_fading", "float spot_specular",
	]:
		assert_string_contains(code, "uniform %s = " % uniform)


class Mover extends Node3D:
	func _process(_delta: float) -> void:
		position.x += 1.0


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


func _add_spot() -> SpotLight3D:
	var lamp: SpotLight3D = SpotLight3D.new()
	lamp.add_to_group(&"shadow_lights")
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


func _lamp_parameters() -> Array:
	return [&"lamps", &"lamp_count", &"lamp_color", &"zone_lamp_count", &"zone_lamp_color"].map(_parameter)


func _spot_place() -> Vector3:
	var place: Vector4 = _parameter(&"spot_place")
	return Vector3(place.x, place.y, place.z)


func _spot_direction() -> Vector3:
	var direction: Vector4 = _parameter(&"spot_direction")
	return Vector3(direction.x, direction.y, direction.z)


func _constant(constant: String) -> int:
	return (_surface.get_script() as Script).get_script_constant_map()[constant]


func _parameter(parameter: StringName) -> Variant:
	return (_surface.material_override as ShaderMaterial).get_shader_parameter(parameter)
