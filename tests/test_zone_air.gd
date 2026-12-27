extends GutTest
## The air of the zones other than the hall: each has its own share of light and haze, the air
## changes evenly with the camera, and nothing is drawn far from it.

const ATMOSPHERE: PackedScene = preload("res://level/hall_atmosphere.tscn")
const ZONES: Array[PackedScene] = [
	preload("res://level/zones/zone_1_tunnel.tscn"),
	preload("res://level/zones/zone_2_footbridge.tscn"),
	preload("res://level/zones/zone_3_hall.tscn"),
	preload("res://level/zones/zone_4_bell_room.tscn"),
	preload("res://level/zones/zone_5_passage.tscn"),
	preload("res://level/zones/zone_6_sluice.tscn"),
	preload("res://level/zones/zone_7_walkway.tscn"),
	preload("res://level/way_back.tscn"),
]
const DRIP_SHADER: String = "res://shaders/atmosphere_zone_drip.gdshader"
const LAMP_LIST: String = "res://shaders/atmosphere_lamps.gdshaderinc"
const GROUND: int = 1
const TICK_S: float = 1.0 / 30.0
## An eye in every zone.
const EYES: Dictionary[int, Vector3] = {
	1: Vector3(0.0, 3.1, 62.0),
	2: Vector3(0.3, 1.95, 33.0),
	3: Vector3(-8.0, 1.9, 5.0),
	4: Vector3(2.0, 7.2, 26.0),
	5: Vector3(0.2, 0.15, -50.0),
	6: Vector3(5.0, 4.7, -90.0),
	7: Vector3(2.7, 7.2, -45.0),
	WayBack.NUMBER: Vector3(-23.9, 7.8, -55.0),
}

var _root: Node3D
var _atmosphere: Node3D
var _air: ZoneAir
var _camera: Camera3D


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_root = add_child_autofree(Node3D.new())
	for scene: PackedScene in ZONES:
		_root.add_child(scene.instantiate())
	_camera = Camera3D.new()
	_root.add_child(_camera)
	_camera.make_current()
	_atmosphere = ATMOSPHERE.instantiate()
	_root.add_child(_atmosphere)
	_atmosphere.set_process(false)
	_air = _atmosphere.get_node("ZoneAir")


func after_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


func test_the_air_of_the_hall_is_its_own() -> void:
	_look_from(EYES[3])
	assert_eq(_air.ambient, 1.0)
	assert_eq(_air.density, 1.0)
	assert_eq(_air.haze, 1.0)
	assert_eq(_air.hall_lamps, 1.0)
	assert_eq(_air.lamp_light, Color.BLACK)


func test_every_zone_has_its_share_of_the_light_and_the_haze() -> void:
	_look_from(EYES[3])
	var hall: Environment = _environment().duplicate()
	var zones: Array[int] = []
	for look: ZoneLook in _air.looks:
		zones.append(look.zone)
		_look_from(EYES[look.zone])
		var now: Environment = _environment()
		assert_almost_eq(now.ambient_light_energy, hall.ambient_light_energy * look.ambient, 0.0001, "zone %d" % look.zone)
		assert_almost_eq(now.fog_density, hall.fog_density * look.density, 0.0001, "zone %d" % look.zone)
		assert_eq(_air.hall_lamps, 0.0, "the lamps of the hall do not light this haze")
	assert_eq(zones, [1, 2, 4, 5, 6, 7, WayBack.NUMBER] as Array[int])
	_look_from(EYES[3])
	assert_almost_eq(_environment().ambient_light_energy, hall.ambient_light_energy, 0.0001, "back in the hall")


func test_the_air_eases_on_the_way_and_jumps_with_a_cut() -> void:
	_look_from(Vector3(0.0, 1.95, 25.0))
	var largest: float = 0.0
	var before: float = _air.ambient
	var start: float = before
	var z: float = 25.0
	while z < 60.0:
		z += 3.5 * TICK_S
		_camera.position = Vector3(0.0, 1.95, z)
		_atmosphere.call(&"_process", TICK_S)
		largest = maxf(largest, absf(_air.ambient - before))
		before = _air.ambient
	assert_almost_eq(_air.ambient, _look_of(1).ambient, 0.01)
	assert_lt(largest, absf(start - _look_of(1).ambient) * 0.1, "no step")
	_camera.position = EYES[7]
	_atmosphere.call(&"_process", TICK_S)
	assert_almost_eq(_air.ambient, _look_of(7).ambient, 0.0001, "at once")


func test_the_air_and_the_zones_agree_where_a_place_is() -> void:
	var found: Array[int] = []
	for x: float in [-24.0, -15.0, -9.0, -7.4, -5.0, -1.0, 0.5, 2.7, 5.0, 8.0]:
		for y: float in [-1.0, 0.15, 1.9, 4.7, 7.2]:
			for z: int in range(-104, 100, 3):
				var place: Vector3 = Vector3(x, y, z)
				var zone: int = WayBack.number_at(get_tree(), place)
				if _air._zone_at(place) != zone:
					fail_test("at %.1v: %d and not %d" % [place, _air._zone_at(place), zone])
				if zone not in found:
					found.append(zone)
	found.sort()
	assert_eq(found, [0, 1, 2, 3, 4, 5, 6, 7, WayBack.NUMBER] as Array[int], "every zone was asked for")


## Small levels in tests have such a zone.
func test_a_zone_without_a_floor_does_not_disturb() -> void:
	var zone: Zone = Zone.new()
	_root.add_child(zone)
	var atmosphere: Node3D = ATMOSPHERE.instantiate()
	_root.add_child(atmosphere)
	atmosphere.call(&"_process", TICK_S)
	_look_from(EYES[7])
	assert_almost_eq(_air.ambient, _look_of(7).ambient, 0.0001)


func test_only_what_is_near_the_camera_is_drawn() -> void:
	for zone: int in EYES:
		_look_from(EYES[zone])
		for node: Node in _air.find_children("DripsOfZone*", "GPUParticles3D", true, false):
			var of_zone: int = int(String(node.name).trim_prefix("DripsOfZone"))
			# The long tunnel lies between no zones.
			var is_near: bool = absi(of_zone - zone) <= 1 and zone != WayBack.NUMBER
			assert_eq((node as Node3D).visible, is_near, "%s from zone %d" % [node.name, zone])
		assert_eq((_air.get_node("Motes") as Node3D).visible, zone != 3, "dust, zone %d" % zone)
		assert_eq((_air.get_node("Spray") as Node3D).visible, zone == 6, "spray, zone %d" % zone)
		var look: ZoneLook = _look_of(zone)
		assert_eq((_air.get_node("Mist") as Node3D).visible, look != null and look.mist_density > 0.0, "mist, zone %d" % zone)


## Walls hide the sluice hall from the first three zones. From the middle tier of the
## hall it shows through the door and along the upper walkway, and from the zones beside it as well.
func test_the_sluice_hall_is_not_drawn_from_where_walls_hide_it() -> void:
	var sluice: Zone = _zone_of(6)
	for zone: int in EYES:
		_look_from(EYES[zone])
		assert_eq(sluice.visible, zone > 3, "from zone %d" % zone)
	var at_the_door: Vector3 = Vector3(3.1, 7.3, -22.2)
	assert_eq(Zone.number_at(get_tree(), at_the_door), 3)
	_look_from(EYES[3])
	_look_from(at_the_door)
	assert_true(sluice.visible, "through the door on the middle tier")
	_look_from(at_the_door + Vector3.DOWN * 0.9)
	assert_true(sluice.visible, "crouching there")
	_look_from(EYES[3])
	assert_false(sluice.visible, "again behind the walls")
	for zone: int in EYES:
		if zone not in [6, WayBack.NUMBER]:
			assert_true(_zone_of(zone).visible, "zone %d is not left out in the hall" % zone)


## Between the zones there is no floor. Whoever goes on from the hall sees the next room in time.
func test_the_sluice_hall_is_drawn_before_one_enters_it() -> void:
	var sluice: Zone = _zone_of(6)
	for way: Array in [[Vector3(0.2, 0.15, -20.0), Vector3(0.2, 0.15, -78.0)], [Vector3(2.7, 7.2, -20.0), Vector3(2.7, 7.2, -66.0)]]:
		var eye: Vector3 = way[0]
		_look_from(eye)
		while eye.z > (way[1] as Vector3).z:
			eye = eye.move_toward(way[1], 0.5)
			_camera.position = eye
			_atmosphere.call(&"_process", TICK_S)
			if eye.z < -30.0 and not sluice.visible:
				fail_test("not drawn from %.1v" % eye)
		assert_true(sluice.visible)


func test_drips_fall_from_a_ceiling_to_a_floor() -> void:
	await wait_physics_frames(2)
	var checked: int = 0
	for look: ZoneLook in _air.looks:
		assert_eq(look.drip_areas.size(), look.drip_heights.size())
		for index: int in look.drip_areas.size():
			var area: Vector4 = look.drip_areas[index]
			var height: Vector4 = look.drip_heights[index]
			for along: float in [0.02, 0.3, 0.7, 0.98]:
				for x: float in [area.x, (area.x + area.y) * 0.5, area.y]:
					var top: float = lerpf(height.x, height.y, along)
					var bottom: float = lerpf(height.z, height.w, along)
					var place: Vector3 = Vector3(x, top - 0.3, lerpf(area.z, area.w, along))
					checked += 1
					var where: String = "zone %d, area %d at %.1v" % [look.zone, index, place]
					assert_almost_eq(_hit_y(place, Vector3.UP * 3.0), top, 0.2, "ceiling: " + where)
					var ground: float = _hit_y(place, Vector3.DOWN * 16.0)
					assert_lte(ground, top - 1.0, "room to fall: " + where)
					assert_gte(ground, bottom - 0.2, "never below the floor: " + where)
	assert_gt(checked, 50)


func test_the_lists_of_the_shaders_are_long_enough() -> void:
	assert_eq(_number_in((load(LAMP_LIST) as ShaderInclude).code, "MAX_LAMPS"), ZoneAir.MAX_LAMPS)
	assert_eq(_number_in((load(DRIP_SHADER) as Shader).code, "MAX_AREAS"), ZoneAir.MAX_DRIP_AREAS)
	assert_lte(ZoneLamp.all(get_tree()).size(), ZoneAir.MAX_LAMPS)
	for look: ZoneLook in _air.looks:
		assert_lte(look.drip_areas.size(), ZoneAir.MAX_DRIP_AREAS)
		if look.drip_count > 0:
			assert_almost_eq(look.get_drip_shares()[-1], 1.0, 0.0001)


## The lit air of a lamp close to a wall would be seen through that wall.
func test_the_lit_air_of_a_lamp_is_not_seen_from_behind_its_wall() -> void:
	var lantern: ZoneLamp = _root.find_child("Lantern", true, false)
	assert_ne(lantern.halo_seen_from, Vector3.ZERO)
	var halos: MultiMesh = (_air.get_node("LampHalos") as MultiMeshInstance3D).multimesh
	var ahead: Vector3 = lantern.global_position + lantern.halo_seen_from * 0.5
	var behind: Vector3 = lantern.global_position - lantern.halo_seen_from * 0.1
	for light: ZoneLamp in ZoneLamp.all(get_tree()):
		light.visible = light == lantern
	_look_from(ahead)
	assert_eq(halos.visible_instance_count, 1)
	_look_from(behind)
	assert_eq(halos.visible_instance_count, 0)


func test_dust_and_drips_are_lit_by_the_lamps_that_burn_and_by_the_hand_lamp() -> void:
	_look_from(EYES[6])
	var near: int = 0
	for light: ZoneLamp in ZoneLamp.all(get_tree()):
		near += int(light.global_position.distance_to(EYES[6]) <= _air.sight_m)
	var materials: Array[ShaderMaterial] = _lamp_lit_materials()
	assert_eq(materials.size(), 3, "drops, rings and dust")
	for material: ShaderMaterial in materials:
		assert_eq(int(material.get_shader_parameter("lamp_count")), near)
		assert_eq(material.get_shader_parameter("spot_light"), Vector4.ZERO, "her lamp is off")
	var hand_lamp: SpotLight3D = SpotLight3D.new()
	hand_lamp.add_to_group(ZoneAir.SPOT_GROUP)
	hand_lamp.light_energy = 3.0
	_camera.add_child(hand_lamp)
	for light: ZoneLamp in ZoneLamp.all(get_tree()):
		if light.global_position.distance_to(EYES[6]) <= _air.sight_m:
			light.visible = false
			break
	_look_from(EYES[6])
	for material: ShaderMaterial in materials:
		assert_eq(int(material.get_shader_parameter("lamp_count")), near - 1)
		assert_gt((material.get_shader_parameter("spot_light") as Vector4).x, 0.0)


func test_the_gates_spray_with_the_water() -> void:
	var spray: GPUParticles3D = _air.get_node("Spray")
	var share: Dictionary[WaterSystem.State, float] = {}
	for state: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.WORKING, WaterSystem.State.SURGE]:
		WaterSystem.set_state_immediately(state)
		share[state] = spray.amount_ratio
		assert_almost_eq(spray.global_position.y, WaterSystem.get_height(), 0.001, "on the water")
	assert_lt(share[WaterSystem.State.DROUGHT], share[WaterSystem.State.WORKING])
	assert_lt(share[WaterSystem.State.WORKING], share[WaterSystem.State.SURGE])
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	WaterSystem.advance(1.0)
	assert_gt(spray.amount_ratio, share[WaterSystem.State.WORKING], "while the gates move")


# --- Helpers -------------------------------------------------------------------------------

func _look_from(eye: Vector3) -> void:
	_camera.position = Vector3(0.0, 500.0, 0.0)
	_atmosphere.call(&"_process", TICK_S)
	_camera.position = eye
	_atmosphere.call(&"_process", TICK_S)


func _look_of(zone: int) -> ZoneLook:
	for look: ZoneLook in _air.looks:
		if look.zone == zone:
			return look
	return null


func _zone_of(number: int) -> Zone:
	for zone: Zone in get_tree().get_nodes_in_group(Zone.GROUP):
		if zone.number == number:
			return zone
	return null


func _environment() -> Environment:
	return (_atmosphere.get_node("WorldEnvironment") as WorldEnvironment).environment


func _hit_y(from: Vector3, way: Vector3) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + way, GROUND)
	var hit: Dictionary = _root.get_world_3d().direct_space_state.intersect_ray(query)
	return INF if hit.is_empty() else (hit["position"] as Vector3).y


func _number_in(code: String, constant: String) -> int:
	var found: RegExMatch = RegEx.create_from_string("const int %s = (\\d+);" % constant).search(code)
	return int(found.get_string(1)) if found != null else -1


func _lamp_lit_materials() -> Array[ShaderMaterial]:
	var found: Array[ShaderMaterial] = []
	var meshes: Array[Mesh] = [(_air.get_node("Motes") as MultiMeshInstance3D).multimesh.mesh]
	var drips: GPUParticles3D = _air.find_child("DripsOfZone6", true, false)
	for index: int in drips.draw_passes:
		meshes.append(drips.get_draw_pass_mesh(index))
	for mesh: Mesh in meshes:
		var material: ShaderMaterial = mesh.surface_get_material(0)
		if material.shader.code.contains(LAMP_LIST):
			found.append(material)
	return found
