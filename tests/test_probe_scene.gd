extends GutTest
## Criterion 0.1: what the probe scene holds.

const PROBE: PackedScene = preload("res://level/probe.tscn")

var _probe: Node3D


func before_each() -> void:
	_probe = PROBE.instantiate()
	add_child_autofree(_probe)
	await wait_process_frames(5)


func test_hall_has_its_size() -> void:
	var bounds: AABB = HallParts.bounds(_probe)["HallShell"]
	var quay_y: float = HallLayout.section("hall")["quay_y"]
	assert_almost_eq(bounds.size.x, 18.0, 0.2, "width")
	assert_almost_eq(bounds.size.z, 45.0, 0.2, "length")
	assert_almost_eq(bounds.end.y - quay_y, 14.0, 0.2, "height of the vault above the quay")
	var parts: Array[Node] = _probe.find_children("HallShell*", "MeshInstance3D", true, false)
	assert_gt(parts.size(), 0)
	for part: MeshInstance3D in parts:
		assert_true(part.is_visible_in_tree(), "%s can be seen" % part.name)


func test_three_tiers_hang_at_their_heights() -> void:
	var heights: Array = HallLayout.section("tiers")["deck_y"]
	for index: int in 3:
		var deck: MeshInstance3D = _probe.find_child("Tier%d" % (index + 1), true, false)
		assert_not_null(deck, "Tier%d" % (index + 1))
		var bounds: AABB = deck.global_transform * deck.get_aabb()
		assert_almost_eq(bounds.end.y, float(heights[index]), 0.1, "top of the deck")
		assert_true(deck.is_visible_in_tree(), "the deck can be seen")


func test_water_fills_the_hall_and_follows_the_level() -> void:
	var surface: MeshInstance3D = get_tree().get_first_node_in_group("water_surface")
	assert_not_null(surface, "water surface")
	var bounds: AABB = surface.global_transform * surface.get_aabb()
	assert_true(surface.is_visible_in_tree(), "the water can be seen")
	assert_gte(bounds.size.x, 18.0)
	assert_gte(bounds.size.z, 45.0)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_almost_eq(surface.global_position.y, 2.5, 0.01)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	assert_almost_eq(surface.global_position.y, 0.0, 0.01)


func test_exactly_six_lamps_cast_shadows() -> void:
	var lamps: Array[Node] = get_tree().get_nodes_in_group("station_lamps")
	assert_eq(lamps.size(), HallLayout.lamp_positions().size(), "all lamps of the layout")
	var with_shadow: int = 0
	for light: Node in _probe.find_children("*", "Light3D", true, false):
		var lamp: Light3D = light
		if lamp.shadow_enabled and lamp.is_visible_in_tree():
			assert_gt(lamp.light_energy * lamp.light_color.srgb_to_linear().get_luminance(), 0.1, "the lamp gives light")
			with_shadow += 1
	assert_eq(with_shadow, 6)


## Whoever sleeps behind a curtain is not seen, everybody else is, and life goes on.
func test_thirty_figures_live_in_the_hall() -> void:
	var figures: Array[Node] = get_tree().get_nodes_in_group("figures")
	assert_eq(figures.size(), 30)
	var before: Array[Vector3] = []
	var awake: int = 0
	for figure: Node3D in figures:
		before.append(figure.global_position)
		if not figure.visible:
			continue
		awake += 1
		var seen: int = 0
		for body: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
			seen += int(body.is_visible_in_tree()
					and body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		assert_eq(seen, 1, "%s can be seen" % figure.name)
	assert_gt(awake, 15, "most people are awake")
	var clock: WalkClock = WalkClock.new()
	clock.speed_up()
	await wait_physics_frames(60 * 60)
	clock.restore()
	var moved: int = 0
	for index: int in figures.size():
		moved += int(before[index].distance_to((figures[index] as Node3D).global_position) > 1.0)
	assert_gt(moved, 5, "people who went somewhere within a minute")
