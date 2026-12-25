extends GutTest
## The hall scene reacts to the water: the real models move with the boat, the lowest tier and
## the wheel. The details of boat and tier are in test_ferry.gd and test_lowest_tier.gd.

const ZONE: PackedScene = preload("res://level/zones/zone_3_hall.tscn")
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


## The solid hull is built from the numbers of the layout, the mesh by a Blender script.
func test_the_solid_hull_fits_the_real_boat() -> void:
	var hall: Node3D = add_child_autofree(HALL.instantiate())
	var boat: MeshInstance3D = hall.find_child("Boat", true, false)
	var corners: PackedVector3Array = boat.global_transform * boat.mesh.get_faces()
	await wait_physics_frames(2)
	var space: PhysicsDirectSpaceState3D = hall.get_world_3d().direct_space_state
	var half_length: float = float(HallLayout.section("ferry")["boat_length"]) * 0.5
	# The frames of the mesh stand at these shares of its length.
	for share: float in [-0.8, -0.6, -0.4, -0.2, 0.0, 0.2, 0.4, 0.6, 0.8]:
		var middle: Vector3 = boat.global_position + Vector3(0.0, 0.25, share * half_length)
		for side: float in [-1.0, 1.0]:
			var seen: float = 0.0
			for corner: Vector3 in corners:
				if absf(corner.z - middle.z) < 0.01:
					seen = maxf(seen, (corner.x - middle.x) * side)
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					middle + Vector3(side * 0.9, 0.0, 0.0), middle, 1 << 1)
			var hit: Dictionary = space.intersect_ray(ray)
			var solid: float = NAN if hit.is_empty() else ((hit["position"] as Vector3).x - middle.x) * side
			assert_gt(seen, 0.2, "the mesh has a frame at %.1f" % share)
			assert_almost_eq(solid, seen, 0.05, "half width at %.1f, side %d" % [share, int(side)])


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


func test_the_real_lowest_tier_rises_in_both_models() -> void:
	var hall: Node3D = add_child_autofree(HALL.instantiate())
	var parts: Array[Node] = hall.find_children("LowestTier", "Node3D", true, false)
	assert_eq(parts.size(), 2, "one node in hall_tiers.glb, one in hall_props.glb")
	var ropes: Array[Node] = hall.find_children("WinchRope_*", "MeshInstance3D", true, false)
	assert_eq(ropes.size(), 4, "a rope for every winch")
	var before: Array[AABB] = []
	for rope: MeshInstance3D in ropes:
		before.append(rope.global_transform * rope.get_aabb())
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	for part: Node3D in parts:
		assert_gt(part.find_children("*", "MeshInstance3D", true, false).size(), 0, "holds meshes")
		assert_almost_eq(part.global_position.y, BALANCE.lowest_tier_lift_m, 0.001)
	for index: int in ropes.size():
		var rope: MeshInstance3D = ropes[index]
		var box: AABB = rope.global_transform * rope.get_aabb()
		assert_almost_eq(box.position.y, before[index].position.y + BALANCE.lowest_tier_lift_m, 0.001, "lower end")
		assert_almost_eq(box.end.y, before[index].end.y, 0.001, "upper end")


func test_the_solid_ground_of_the_hall_moves_with_the_models() -> void:
	var zone: Node3D = add_child_autofree(ZONE.instantiate())
	var bodies: Array[Node] = get_tree().get_nodes_in_group(LowestTier.BODY_GROUP)
	assert_eq(bodies.size(), 1, "one body carries whoever stands on the lowest tier")
	# The ladders from the quay are in the group too.
	var lids: Array[Node] = get_tree().get_nodes_in_group(LowestTier.LIDS_GROUP).filter(func(node: Node) -> bool: return node is StairLid)
	assert_eq(lids.size(), 3, "a lid over each stair from the lowest tier")
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.WORKING]:
		WaterSystem.set_state_immediately(state)
		var is_surge: bool = state == WaterSystem.State.SURGE
		var lift: float = BALANCE.lowest_tier_lift_m if is_surge else 0.0
		for body: AnimatableBody3D in bodies:
			assert_almost_eq(body.position.y, lift, 0.001)
			assert_true(zone.is_ancestor_of(body))
		for lid: Node in lids:
			assert_eq(lid.call(&"is_shut"), is_surge, "lid %s" % lid.name)


func test_the_pattern_moves_with_what_moves() -> void:
	var hall: Node3D = add_child_autofree(HALL.instantiate())
	var moving: Array[Node] = [hall.find_child("Boat", true, false), hall.find_child("WaterWheel", true, false)]
	moving.append_array(hall.find_children("MooringRopes_*", "MeshInstance3D", true, false))
	moving.append_array(hall.find_children("WinchRope_*", "MeshInstance3D", true, false))
	for part: Node in hall.find_children("LowestTier", "Node3D", true, false):
		moving.append_array(part.find_children("*", "MeshInstance3D", true, false))
	assert_gt(moving.size(), 8, "boat, wheel, the ropes of both berths and four winches, the tier")
	for mesh: MeshInstance3D in moving:
		for surface: int in mesh.mesh.get_surface_count():
			var material: ShaderMaterial = mesh.get_surface_override_material(surface)
			assert_eq(material.get_shader_parameter(&"moves"), true, mesh.name)
			assert_eq(material.resource_path, "", "%s has a material of its own" % mesh.name)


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
