extends GutTest
## The lights of the zones other than the hall: what each of them is, what it hangs on, and that
## those on the current of the water wheel follow the water like the lamps of the hall. Time is
## moved by hand. The grid of the level itself, with the hall, is measured in test_lamps_in_level.

const GRID: PackedScene = preload("res://level/light_grid.tscn")
const ZONES: Array[PackedScene] = [
	preload("res://level/zones/zone_1_tunnel.tscn"),
	preload("res://level/zones/zone_2_footbridge.tscn"),
	preload("res://level/zones/zone_4_bell_room.tscn"),
	preload("res://level/zones/zone_5_passage.tscn"),
	preload("res://level/zones/zone_6_sluice.tscn"),
	preload("res://level/zones/zone_7_walkway.tscn"),
]
const BALANCE: Balance = preload("res://data/balance.tres")
const TICK_S: float = 1.0 / 30.0
const GROUND: int = 1
## A light that belongs to no lamp: the hut of Ostap has it, and LightGrid does not know it.
const WITHOUT_GRID: String = "KeeperHut/OverRoof"
## Places of an eye in every zone, the first number is that of the zone.
const EYES: Dictionary[int, Array] = {
	1: [Vector3(0.4, 4.7, 94.8), Vector3(0.0, 3.1, 62.0), Vector3(-0.8, 1.95, 40.0)],
	2: [Vector3(0.4, 1.95, 35.0), Vector3(0.3, 1.95, 28.0)],
	4: [Vector3(0.4, 7.2, 24.2), Vector3(4.8, 7.2, 25.0)],
	5: [Vector3(-1.9, 4.7, -28.0), Vector3(0.4, 0.15, -32.4), Vector3(-0.3, 0.15, -53.5), Vector3(0.2, 0.15, -70.0)],
	6: [Vector3(8.6, 4.7, -79.2), Vector3(-4.4, 1.95, -81.4), Vector3(3.9, 4.7, -96.2), Vector3(0.3, 0.15, -77.2)],
	7: [Vector3(2.6, 7.2, -62.4), Vector3(3.2, 7.2, -46.5), Vector3(2.7, 7.2, -28.0)],
}
## The way after the great surge, from the controls of the gates to the door of the station.
const WAY_BACK: Array[Vector3] = [
	Vector3(5.0, 4.6, -91.0), Vector3(5.0, 4.6, -85.0), Vector3(4.3, 4.7, -79.5), Vector3(4.1, 6.4, -73.5),
	Vector3(3.4, 7.2, -68.0), Vector3(2.7, 7.2, -63.0), Vector3(2.7, 7.2, -57.0), Vector3(2.7, 7.2, -50.0),
	Vector3(2.7, 7.2, -44.0), Vector3(2.7, 7.2, -36.0), Vector3(2.7, 7.2, -29.0), Vector3(2.7, 7.2, -25.0),
]

var _grid: LightGrid
var _root: Node3D


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_root = add_child_autofree(Node3D.new())
	for scene: PackedScene in ZONES:
		_root.add_child(scene.instantiate())
	_grid = _add_grid()


func after_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


# --- What they are -------------------------------------------------------------------------

func test_every_light_of_a_zone_has_a_source() -> void:
	var wheel: Array[int] = []
	for zone: Zone in _zones():
		var lights: Array[ZoneLamp] = ZoneLamp.of(zone)
		assert_eq(lights.size(), zone.get_node("Lights").get_child_count(), "%s: only ZoneLamps" % zone.name)
		assert_gt(lights.size(), 0, zone.name)
		for light: ZoneLamp in lights:
			if light.source == ZoneLamp.Source.WHEEL and zone.number not in wheel:
				wheel.append(zone.number)
			assert_false(light.is_in_group(&"station_lamps"), "that group is the hall")
			assert_eq(light.global_basis, Basis.IDENTITY, "the box of a turned light would be too wide")
	assert_eq(wheel, [2, 4, 5, 6, 7] as Array[int], "no lamp of the station hangs in the tunnel from the street")


func test_every_light_hangs_on_something_solid() -> void:
	await wait_physics_frames(2)
	for zone: Zone in _zones():
		for light: ZoneLamp in ZoneLamp.of(zone):
			var hanger: Vector3 = light.global_position + light.hanger
			var way: Vector3 = Vector3.UP * 0.2
			if light.source == ZoneLamp.Source.OIL:
				way = Vector3.FORWARD.rotated(Vector3.UP, light.turn) * 0.25
			elif light.source == ZoneLamp.Source.STREET:
				hanger = light.global_position
			elif light.mount == StationLamp.Mount.ROPE:
				way = Vector3.UP * (light.rope_m + 0.03)
				assert_false(_is_solid(hanger, hanger + Vector3.UP * (light.rope_m - 0.03)), "%s: the rope is free" % light.name)
			elif light.mount == StationLamp.Mount.WALL:
				way = Vector3.FORWARD.rotated(Vector3.UP, light.turn) * 0.43
			elif light.mount == StationLamp.Mount.NAIL:
				way = Vector3.FORWARD.rotated(Vector3.UP, light.turn) * 0.15
			assert_true(_is_solid(hanger, hanger + way), "%s in %s" % [light.name, zone.name])


func test_a_lamp_of_the_station_is_seen_around_every_light_on_the_current() -> void:
	var on_wheel: Array[ZoneLamp] = _on_wheel()
	var hung: Array[StationLamp] = _models()
	assert_eq(hung.size(), on_wheel.size())
	for index: int in hung.size():
		assert_eq(hung[index].light, on_wheel[index])
		var glass: MeshInstance3D = hung[index].find_child("LampGlass", true, false)
		var place: Vector3 = (glass.global_transform * glass.get_aabb()).get_center()
		assert_lt(place.distance_to(on_wheel[index].global_position), 0.35, "%s: light at the glass" % on_wheel[index].name)
		assert_lt(place.distance_to(on_wheel[index].get_flame()), 0.1, "%s: lit air around the glass" % on_wheel[index].name)
	var lantern: ZoneLamp = _root.find_child("Lantern", true, false)
	var panes: MeshInstance3D = _root.find_child("LanternPanes", true, false)
	var middle: Vector3 = (panes.global_transform * panes.get_aabb()).get_center()
	assert_lt(middle.distance_to(lantern.get_flame()), 0.05, "lit air around the panes")


## The captions tell by this group that lamps go out near the player.
func test_all_lamps_on_the_current_are_in_one_group() -> void:
	var lights: Array[Node] = get_tree().get_nodes_in_group(LightGrid.WHEEL_GROUP)
	assert_eq(lights.size(), HallLayout.lamp_positions().size() + _on_wheel().size())
	for light: ZoneLamp in ZoneLamp.all(get_tree()):
		assert_eq(light in lights, light.source == ZoneLamp.Source.WHEEL, light.name)


# --- Criterion 5.5 -------------------------------------------------------------------------

func test_lamps_of_every_zone_barely_glow_in_drought_and_are_bright_in_the_surge() -> void:
	var working: Dictionary[ZoneLamp, float] = _average_light(4.0)
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	var drought: Dictionary[ZoneLamp, float] = _average_light(4.0)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	var surge: Dictionary[ZoneLamp, float] = _average_light(4.0)
	for light: ZoneLamp in _on_wheel():
		var normal: float = working[light]
		assert_gt(normal, 0.0, "%s burns in the working state" % light.name)
		assert_between(drought[light], normal * 0.01, normal * 0.2, "%s barely glows in drought" % light.name)
		if _is_flooded(light):
			assert_eq(surge[light], 0.0, "%s is under the water" % light.name)
		else:
			assert_gt(surge[light], normal * 1.3, "%s burns bright in the surge" % light.name)


func test_lamps_of_every_zone_fail_in_the_surge_and_come_back() -> void:
	var working: Dictionary[ZoneLamp, float] = _average_light(4.0)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	while WaterSystem.is_moving():
		_run(1.0)
	_run(BALANCE.surge_bright_s - 0.5)
	for light: ZoneLamp in _on_wheel():
		assert_eq(light.visible, not _is_flooded(light), "%s in the bright phase" % light.name)
	_run(BALANCE.surge_failing_s + 1.0)
	var failed: Dictionary[ZoneLamp, float] = _average_light(4.0)
	for light: ZoneLamp in _on_wheel():
		if light.survives:
			assert_between(failed[light], working[light] * 0.1, working[light] * 0.5, "%s glows on" % light.name)
		else:
			assert_eq(failed[light], 0.0, "%s has failed" % light.name)
	WaterSystem.request_state(WaterSystem.State.WORKING)
	while WaterSystem.is_moving():
		_run(1.0)
	var again: Dictionary[ZoneLamp, float] = _average_light(4.0)
	for light: ZoneLamp in _on_wheel():
		assert_gt(again[light], working[light] * 0.7, "%s works again" % light.name)


func test_light_from_the_street_and_the_oil_lantern_do_not_know_the_water() -> void:
	var before: Dictionary[ZoneLamp, float] = _average_light(4.0)
	for state: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.SURGE]:
		WaterSystem.set_state_immediately(state)
		_run(BALANCE.surge_bright_s + BALANCE.surge_failing_s + 1.0)
		var now: Dictionary[ZoneLamp, float] = _average_light(4.0)
		var steady: int = 0
		for light: ZoneLamp in now:
			if light.source == ZoneLamp.Source.WHEEL:
				continue
			steady += 1
			var margin: float = 0.0001 if light.source == ZoneLamp.Source.STREET else before[light] * 0.15
			assert_almost_eq(now[light], before[light], margin, light.name)
		assert_gt(steady, 1)


## Between lamps that have failed, the next one that glows is always in sight.
## The panes of a lantern glow by themselves, so they have to go dark with the light.
func test_the_panes_of_a_lantern_go_dark_when_the_flood_covers_it() -> void:
	var covered: int = 0
	for zone: Zone in _zones():
		for light: ZoneLamp in ZoneLamp.of(zone):
			if zone.number != 6 or light.source != ZoneLamp.Source.OIL or light.get_flame().y > BALANCE.sluice_flood_full_m:
				continue
			covered += 1
			assert_not_null(light.panes, "%s has panes" % light.name)
			if light.panes == null:
				continue
			var middle: Vector3 = (light.panes.global_transform * light.panes.get_aabb()).get_center()
			assert_lt(middle.distance_to(light.get_flame()), 0.1, "%s: its own ones" % light.name)
			light.set_brightness(0.0)
			assert_false(light.panes.visible, "%s is dark" % light.name)
			light.set_brightness(1.0)
			assert_true(light.panes.visible, "%s burns" % light.name)
	assert_gt(covered, 4, "lanterns below the flood")


func test_the_lamps_that_glow_on_show_the_way_back_after_the_great_surge() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_grid.skip_to_failed()
	_run(0.5)
	await wait_physics_frames(2)
	for eye: Vector3 in WAY_BACK:
		var seen: int = 0
		for light: ZoneLamp in ZoneLamp.all(get_tree()):
			var way: Vector3 = light.global_position - eye
			if light.visible and way.length() < 20.0 and not _is_solid(eye, eye + way * 0.97):
				seen += 1
		assert_gt(seen, 0, "a light in sight at %.1v" % eye)


# --- Cost ----------------------------------------------------------------------------------

func test_never_more_than_six_shadows_at_any_place() -> void:
	var camera: Camera3D = _add_camera()
	var hand_lamp: SpotLight3D = SpotLight3D.new()
	hand_lamp.shadow_enabled = true
	hand_lamp.add_to_group(LightGrid.OTHER_SHADOWS_GROUP)
	camera.add_child(hand_lamp)
	for zone: int in EYES:
		for eye: Vector3 in EYES[zone]:
			camera.position = eye
			for is_on: bool in [false, true]:
				hand_lamp.visible = is_on
				_run(0.8)
				var places: int = _grid.shadow_lamp_limit - int(is_on)
				var used: int = _shadows().size()
				assert_lte(used, places, "zone %d at %.1v, hand lamp %s" % [zone, eye, is_on])
				_assert_nearest_have_shadows(eye, places)


func test_every_zone_has_shadows() -> void:
	var camera: Camera3D = _add_camera()
	for zone: int in EYES:
		var of_zone: Array[ZoneLamp] = ZoneLamp.of(_zones().filter(func(node: Zone) -> bool: return node.number == zone)[0])
		var with_shadow: int = 0
		for eye: Vector3 in EYES[zone]:
			camera.position = eye
			_run(0.8)
			with_shadow += of_zone.filter(func(light: ZoneLamp) -> bool: return light.shadow_enabled).size()
		assert_gt(with_shadow, 0, "zone %d" % zone)


## Switching a shadow on, or changing its reach, makes the engine draw its map again.
func test_a_camera_that_stands_still_switches_no_shadow() -> void:
	var camera: Camera3D = _add_camera()
	camera.position = EYES[6][0]
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	_run(1.0)
	var before: Array[OmniLight3D] = _shadows()
	var ranges: Array = before.map(func(light: OmniLight3D) -> float: return light.omni_range)
	assert_gt(before.size(), 0)
	for tick: int in 90:
		_run(TICK_S)
		assert_eq(_shadows(), before, "tick %d" % tick)
	assert_eq(before.map(func(light: OmniLight3D) -> float: return light.omni_range), ranges)


func test_dimming_leaves_the_energy_alone() -> void:
	var before: Dictionary[ZoneLamp, float] = {}
	for light: ZoneLamp in ZoneLamp.all(get_tree()):
		assert_almost_eq(light.light_energy, StationLamp.energy_of(light.strength), 0.001)
		before[light] = light.light_energy
	for state: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.SURGE]:
		WaterSystem.set_state_immediately(state)
		_run(1.0)
		for light: ZoneLamp in before:
			assert_eq(light.light_energy, before[light], light.name)


## A level that begins again, or a second grid in a test, must not make them stronger.
func test_a_second_grid_does_not_make_the_lamps_stronger() -> void:
	var before: float = _light_of(_on_wheel()[0])
	assert_gt(before, 0.0)
	_grid.free()
	_grid = _add_grid()
	assert_almost_eq(_light_of(_on_wheel()[0]), before, before * 0.05)


# --- Helpers -------------------------------------------------------------------------------

func _add_grid() -> LightGrid:
	var grid: LightGrid = GRID.instantiate()
	_root.add_child(grid)
	grid.set_process(false)
	return grid


func _add_camera() -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	_root.add_child(camera)
	camera.make_current()
	return camera


func _run(seconds: float) -> void:
	for step: int in maxi(roundi(seconds / TICK_S), 1):
		WaterSystem.advance(TICK_S)
		_grid.advance(TICK_S)


func _zones() -> Array[Zone]:
	var found: Array[Zone] = []
	found.assign(_root.get_children().filter(func(node: Node) -> bool: return node is Zone))
	return found


func _on_wheel() -> Array[ZoneLamp]:
	return ZoneLamp.all(get_tree()).filter(func(light: ZoneLamp) -> bool: return light.source == ZoneLamp.Source.WHEEL)


## The lamps that the grid has hung in the zones.
func _models() -> Array[StationLamp]:
	var found: Array[StationLamp] = []
	found.assign(_grid.get_children().filter(func(node: Node) -> bool: return node is StationLamp and (node as StationLamp).light is ZoneLamp))
	return found


func _is_flooded(light: ZoneLamp) -> bool:
	return light.global_position.y < BALANCE.water_level_surge_m


static func _light_of(light: OmniLight3D) -> float:
	return light.light_color.srgb_to_linear().get_luminance() * light.light_energy if light.visible else 0.0


## What every light of the zones gives, in the middle of its flicker.
func _average_light(seconds: float) -> Dictionary[ZoneLamp, float]:
	var sums: Dictionary[ZoneLamp, float] = {}
	var steps: int = roundi(seconds / TICK_S)
	for step: int in steps:
		_run(TICK_S)
		for light: ZoneLamp in ZoneLamp.all(get_tree()):
			sums[light] = sums.get(light, 0.0) + _light_of(light) / steps
	return sums


func _shadows() -> Array[OmniLight3D]:
	var found: Array[OmniLight3D] = []
	for node: Node in _root.find_children("*", "OmniLight3D", true, false):
		if (node as OmniLight3D).shadow_enabled:
			found.append(node as OmniLight3D)
	return found


## Of all lamps that burn near enough and may have one, those of the hall included.
func _assert_nearest_have_shadows(eye: Vector3, places: int) -> void:
	var near: Array[OmniLight3D] = []
	for node: Node in _root.find_children("*", "OmniLight3D", true, false):
		var light: OmniLight3D = node as OmniLight3D
		if str(_root.get_path_to(light)).ends_with(WITHOUT_GRID) or light is ZoneLamp and not (light as ZoneLamp).casts_shadow:
			assert_false(light.shadow_enabled, "%s has no shadow" % light.name)
			continue
		if light.visible and light.global_position.distance_to(eye) < _grid.shadow_reach_m - 1.0:
			near.append(light)
	near.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_to(eye) < b.global_position.distance_to(eye))
	for light: OmniLight3D in near.slice(0, mini(places, 4)):
		assert_true(light.shadow_enabled, "%s at %.1v, seen from %.1v" % [light.name, light.global_position, eye])


func _is_solid(from: Vector3, to: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, GROUND)
	query.hit_from_inside = true
	for attempt: int in 4:
		var hit: Dictionary = _root.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return false
		var body: Node = hit["collider"]
		# The blocks of the lamps themselves, which stay in the zones for their places.
		if not (body.name.begins_with("Lamp") or body.name.begins_with("Lantern")):
			return true
		query.exclude = query.exclude + ([hit["rid"]] as Array[RID])
	return false
