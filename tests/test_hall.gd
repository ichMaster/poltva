extends GutTest
## The hall scene reacts to the water where something floats.

const HALL: PackedScene = preload("res://level/hall.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")


func after_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func test_boat_floats_at_every_level_and_lies_on_the_bed_in_a_drought() -> void:
	var hall: Node3D = HALL.instantiate()
	add_child_autofree(hall)
	var boat: MeshInstance3D = hall.find_child("Boat", true, false)
	assert_almost_eq(boat.global_position.y, 0.0, 0.01, "floats in the working state")
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	var bounds: AABB = boat.global_transform * boat.get_aabb()
	var bed_y: float = HallLayout.section("hall")["canal_bed_y"]
	assert_almost_eq(bounds.position.y, bed_y, 0.15, "lies on the canal bed")
	WaterSystem.set_physics_process(false)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	var afloat: bool = false
	while WaterSystem.is_moving():
		WaterSystem.advance(1.0)
		var height: float = WaterSystem.get_height()
		afloat = afloat or height > bed_y + 0.2
		if afloat:
			assert_almost_eq(boat.global_position.y, height, 0.001, "floats at %.2f m" % height)
	assert_almost_eq(boat.global_position.y, BALANCE.water_level_surge_m, 0.001, "floats in the surge")
	WaterSystem.set_physics_process(true)


func test_the_current_turns_the_wheel() -> void:
	var hall: Node3D = add_child_autofree(HALL.instantiate())
	hall.set_process(false)
	assert_between(_wheel_speed(hall), 0.1, 0.5, "working: the lower side goes with the current")
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	assert_between(_wheel_speed(hall), 0.01, 0.1, "drought: hardly turns")
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_gt(_wheel_speed(hall), 0.5, "surge: fast while the lamps are bright")


func test_a_surge_stops_the_wheel_until_it_stands_out_of_the_water() -> void:
	var hall: Node3D = add_child_autofree(HALL.instantiate())
	hall.set_process(false)
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_turn(hall, BALANCE.surge_bright_s + BALANCE.surge_failing_s)
	assert_almost_eq(_wheel_speed(hall), 0.0, 0.005, "stands once the lamps have failed")
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_gt(_wheel_speed(hall), 0.5, "a new surge starts from the beginning, as the lamps do")
	_turn(hall, BALANCE.surge_bright_s + BALANCE.surge_failing_s)
	WaterSystem.request_state(WaterSystem.State.WORKING)
	WaterSystem.advance(5.0)
	assert_almost_eq(_wheel_speed(hall), 0.0, 0.005, "at %.1f m still under water" % WaterSystem.get_height())
	WaterSystem.advance(5.0)
	assert_gt(_wheel_speed(hall), 0.1, "at %.1f m its top is out" % WaterSystem.get_height())
	WaterSystem.set_physics_process(true)


func _turn(hall: Node3D, seconds: float) -> void:
	for step: int in roundi(seconds * 60.0):
		hall.turn_wheel(1.0 / 60.0)


## The angle by which the lower side of the wheel moves toward +z in a second, once the wheel
## has taken on its speed.
func _wheel_speed(hall: Node3D) -> float:
	var wheel: MeshInstance3D = hall.find_child("WaterWheel", true, false)
	_turn(hall, 7.0)
	var before: Vector3 = wheel.global_basis.y
	_turn(hall, 1.0)
	return before.signed_angle_to(wheel.global_basis.y, Vector3.LEFT)


func test_the_pattern_moves_with_boat_and_wheel() -> void:
	var hall: Node3D = add_child_autofree(HALL.instantiate())
	for part: String in ["Boat", "WaterWheel"]:
		var mesh: MeshInstance3D = hall.find_child(part, true, false)
		for surface: int in mesh.mesh.get_surface_count():
			var material: ShaderMaterial = mesh.get_surface_override_material(surface)
			assert_eq(material.get_shader_parameter(&"moves"), true, part)
			assert_eq(material.resource_path, "", "%s has a material of its own" % part)


## The Mobile renderer lights a mesh with 8 omni lights. Of the lamps whose range overlaps the
## mesh it takes those with the least distance from its centre, divided by range and energy
## (measured with Godot 4.7.2). One of the 8 can be the lamp of the player.
func test_every_mesh_is_lit_by_the_lamps_that_reach_it() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	var hall: Node3D = add_child_autofree(HALL.instantiate())
	var grid: LightGrid = add_child_autofree((load("res://level/light_grid.tscn") as PackedScene).instantiate())
	var lights: Array[OmniLight3D] = []
	lights.assign(grid.find_children("*", "OmniLight3D", true, false))
	assert_eq(lights.size(), HallLayout.lamp_positions().size())
	var meshes: Array[Node] = hall.find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 100)
	var unlit: PackedStringArray = PackedStringArray()
	for mesh: MeshInstance3D in meshes:
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		var candidates: Array[OmniLight3D] = lights.filter(func(light: OmniLight3D) -> bool:
			return (light.global_transform * light.get_aabb()).intersects(box))
		candidates.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
			return _rank(a, box) < _rank(b, box))
		for light: OmniLight3D in candidates.slice(7):
			var place: Vector3 = light.global_position
			# The last part of the range gives too little light to be seen.
			if place.distance_to(place.clamp(box.position, box.end)) < light.omni_range * 0.85:
				unlit.append("%s at %s" % [mesh.name, place])
	gut.p("%d meshes, unlit: %s" % [meshes.size(), ", ".join(unlit)])
	assert_eq(unlit.size(), 0)


func _rank(light: OmniLight3D, box: AABB) -> float:
	return light.global_position.distance_to(box.get_center()) / (light.omni_range * light.light_energy)
