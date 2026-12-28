extends GutTest
## The lamps follow the water and share six shadows with the lights of others. Time is moved by
## hand, so that the water and the lamps go through a transition at once.
##
## This grid is not the one of the level: what level/dry_ford.tscn sets is in test_lamps_in_level.

const GRID: PackedScene = preload("res://level/light_grid.tscn")
const TICK_S: float = 1.0 / 30.0
const BALANCE: Balance = preload("res://data/balance.tres")

var _grid: LightGrid


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func after_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


func test_a_lamp_hangs_at_every_position() -> void:
	_add_grid()
	var positions: Array[Vector3] = HallLayout.lamp_positions()
	var lamps: Array[OmniLight3D] = _lights()
	assert_eq(lamps.size(), positions.size())
	for index: int in positions.size():
		var hanger: Vector3 = (lamps[index].get_parent() as Node3D).global_position
		assert_almost_eq(hanger, positions[index], Vector3.ONE * 0.001)
		assert_between(hanger.y - lamps[index].global_position.y, 0.3, 0.55, "light in the glass")


func test_wall_lamps_have_their_bracket_against_the_wall() -> void:
	_add_grid()
	var half_width: float = float(HallLayout.section("hall")["width"]) / 2.0
	var on_wall: int = 0
	for light: OmniLight3D in _lights():
		var bracket: MeshInstance3D = light.get_parent().find_child("LampBracket", true, false)
		if bracket.visible:
			on_wall += 1
			var bounds: AABB = bracket.global_transform * bracket.get_aabb()
			var reach: float = maxf(absf(bounds.position.x), absf(bounds.end.x))
			assert_almost_eq(reach, half_width, 0.02, "the plate touches the wall")
	assert_eq(on_wall, (HallLayout.section("lamps")["wall"] as Array).size())


func test_brightness_grows_with_the_water_state() -> void:
	_add_grid()
	var working: Array[float] = _brightness()
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	_run(0.1)
	var drought: Array[float] = _brightness()
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_run(0.1)
	var surge: Array[float] = _brightness()
	var surge_height: float = WaterSystem.get_height()
	for index: int in working.size():
		assert_gt(drought[index], 0.0, "still glows in a drought")
		assert_lt(drought[index], working[index] * 0.25, "barely glows in a drought")
		if _lights()[index].global_position.y > surge_height:
			assert_gt(surge[index], working[index] * 1.3, "bright in a surge")
		else:
			assert_eq(surge[index], 0.0, "a lamp under water is out")


func test_brightness_follows_the_moving_water() -> void:
	_add_grid()
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	var previous: float = _total()
	for step: int in 4:
		_run(9.9)
		var now: float = _average_over(1.0)
		assert_lt(now, previous, "dimmer after step %d" % step)
		previous = now
	WaterSystem.request_state(WaterSystem.State.SURGE)
	for step: int in 3:
		_run(12.0)
		var now: float = _average_over(1.0)
		assert_gt(now, previous, "brighter after step %d" % step)
		previous = now


func test_nothing_jumps_when_a_transition_starts() -> void:
	_add_grid()
	_run(1.0)
	var before: float = _total()
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	_run(TICK_S)
	assert_almost_eq(_total(), before, before * 0.03)


func test_the_lamps_fail_only_after_the_bright_phase() -> void:
	_add_grid()
	var working: float = _total()
	WaterSystem.request_state(WaterSystem.State.SURGE)
	_run(40.5)
	assert_false(WaterSystem.is_moving())
	var peak: float = _total()
	assert_gt(peak, working * 1.3, "bright when the water has arrived")
	_run(BALANCE.surge_bright_s - 1.0)
	assert_gt(_total(), peak * 0.75, "still bright before the delay is over")
	_run(1.0 + BALANCE.surge_failing_s + 1.0)
	_assert_failed_look()


## The one beside the long ladder would lead her away from Hnat, whose lantern alone shows her the way then.
func test_after_the_silence_one_lamp_does_not_glow_on() -> void:
	_add_grid()
	var place: Vector3 = _grid.dark_after_silence
	var astray: OmniLight3D = _lights()[0]
	for light: OmniLight3D in _lights():
		if light.global_position.distance_to(place) < astray.global_position.distance_to(place):
			astray = light
	assert_lt(astray.global_position.distance_to(place), 0.5, "it hangs there")
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_run(BALANCE.surge_bright_s + BALANCE.surge_failing_s + 1.0)
	_assert_failed_look()
	assert_true(astray.visible, "in any other surge it glows on")
	var glowed: int = _lit_count()
	QuestState.start_level(Transform3D.IDENTITY)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(QuestState.SILENCE))
	_run(5.0)
	assert_false(astray.visible, "now it is out")
	assert_eq(_lit_count(), glowed - 1, "and no other")
	# The water comes only after the choice.
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_run(5.0)
	assert_true(astray.visible)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_run(BALANCE.surge_bright_s + _grid.stutter_s + 1.0)
	assert_false(astray.visible, "it is the first that goes out")
	assert_gt(_lit_count(), _lights().size() / 2, "while most of the others still work")
	QuestState.start_level(Transform3D.IDENTITY)


## She has rung the bell when the surge had stood for a while. The water rushes up to its highest and says at its end that
## it stands: no lamp that has gone out burns again by that.
func test_after_the_bell_the_rushing_flood_lights_no_lamp_again() -> void:
	_add_grid()
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_run(BALANCE.surge_bright_s + BALANCE.surge_failing_s + 1.0)
	_assert_failed_look()
	var lit: Array[bool] = []
	for light: OmniLight3D in _lights():
		lit.append(light.visible)
	QuestState.start_level(Transform3D.IDENTITY)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(QuestState.TRUTH))
	assert_true(WaterSystem.is_moving())
	WaterSystem.let_flood_rush()
	for part: int in 40:
		_run(0.5)
		for index: int in lit.size():
			assert_true(lit[index] or not _lights()[index].visible, "lamp %d after %.1f s" % [index, 0.5 * (part + 1)])
	assert_false(WaterSystem.is_moving())
	QuestState.start_level(Transform3D.IDENTITY)


func test_a_surge_that_turns_back_early_puts_no_lamp_out() -> void:
	_add_grid()
	WaterSystem.request_state(WaterSystem.State.SURGE)
	_run(30.0)
	WaterSystem.request_state(WaterSystem.State.WORKING)
	_run(42.0)
	assert_eq(_lit_count(), _lights().size())


func test_the_lamps_come_back_when_the_water_falls() -> void:
	_add_grid()
	var working: float = _total()
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_run(BALANCE.surge_bright_s + BALANCE.surge_failing_s + 1.0)
	_assert_failed_look()
	WaterSystem.request_state(WaterSystem.State.WORKING)
	_run(1.0)
	assert_lt(_lit_count(), _lights().size() / 2, "not at once")
	_run(41.0)
	assert_eq(_lit_count(), _lights().size())
	assert_almost_eq(_average_over(4.0), working, working * 0.1)


func test_a_second_surge_before_the_water_is_down_has_its_own_bright_phase() -> void:
	_add_grid()
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_run(BALANCE.surge_bright_s + BALANCE.surge_failing_s + 1.0)
	_assert_failed_look()
	WaterSystem.request_state(WaterSystem.State.WORKING)
	_run(20.0)
	var relit: Array[int] = _bright_lamps()
	assert_between(relit.size(), 8, _lights().size() - 1, "some lamps work again")
	WaterSystem.request_state(WaterSystem.State.SURGE)
	_run(40.5)
	assert_false(WaterSystem.is_moving())
	_run(BALANCE.surge_bright_s - 1.5)
	var dry: Array[int] = relit.filter(func(index: int) -> bool:
		return _lights()[index].global_position.y > WaterSystem.get_height())
	var burning: Array[int] = _bright_lamps()
	dry.sort()
	burning.sort()
	assert_gt(dry.size(), 4, "lamps above the water that work again")
	assert_eq(burning, dry, "they burn through the bright phase, and the others stay out")
	_run(1.5 + BALANCE.surge_failing_s + 1.0)
	_assert_failed_look()


## Lamps with more light than a survivor of the failure. Dips do not count as failures.
func _bright_lamps() -> Array[int]:
	var seen: Dictionary[int, bool] = {}
	for step: int in 20:
		_run(TICK_S)
		var values: Array[float] = _brightness()
		for index: int in values.size():
			if values[index] > 0.6:
				seen[index] = true
	var result: Array[int] = []
	result.assign(seen.keys())
	return result


## In the game the lamps change in two halves, one in each frame.
func test_no_lamp_lags_behind_in_the_frames_of_the_game() -> void:
	_add_grid()
	_grid.set_process(false)
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	var at_once: LightGrid = GRID.instantiate()
	add_child_autofree(at_once)
	at_once.set_process(false)
	var others: Array[Node] = at_once.find_children("*", "StationLamp", true, false)
	var lamps: Array[Node] = _grid.find_children("*", "StationLamp", true, false)
	assert_eq(others.size(), lamps.size())
	var steps: int = 0
	while WaterSystem.is_moving() or steps % 600 != 0:
		WaterSystem.advance(1.0 / 60.0)
		_grid._process(1.0 / 60.0)
		at_once.advance(1.0 / 60.0)
		steps += 1
		if steps % 50 == 0:
			for index: int in lamps.size():
				var shown: float = (lamps[index] as StationLamp).get_brightness()
				assert_almost_eq(shown, (others[index] as StationLamp).get_brightness(), 0.03, lamps[index].name)


func test_a_state_set_at_once_shows_its_settled_look_at_once() -> void:
	var fresh: Dictionary[WaterSystem.State, float] = {}
	for state: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.WORKING, WaterSystem.State.SURGE]:
		WaterSystem.set_state_immediately(state)
		_add_grid()
		fresh[state] = _total()
		_grid.free()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_add_grid()
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.DROUGHT, WaterSystem.State.WORKING]:
		WaterSystem.set_state_immediately(state)
		_grid.advance(TICK_S)
		assert_almost_eq(_total(), fresh[state], fresh[state] * 0.05)


func test_setting_the_surge_again_starts_the_bright_phase_again() -> void:
	_add_grid()
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	var peak: float = _run(TICK_S)
	_grid.skip_to_failed()
	_run(TICK_S)
	_assert_failed_look()
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_almost_eq(_run(TICK_S), peak, peak * 0.1)


func test_the_bright_phase_can_be_held() -> void:
	_add_grid()
	_grid.hold_bright_phase = true
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	var peak: float = _run(TICK_S)
	_run(BALANCE.surge_bright_s + BALANCE.surge_failing_s + 5.0)
	assert_gt(_average_over(1.0), peak * 0.85)


func test_the_flicker_is_the_same_for_the_same_seed() -> void:
	_add_grid()
	var first: Array[float] = []
	for step: int in 20:
		first.append(_run(0.5))
	_grid.free()
	_add_grid()
	for step: int in 20:
		assert_eq(_run(0.5), first[step])


func test_shadows_never_exceed_the_limit_and_follow_the_camera() -> void:
	_add_grid()
	var camera: Camera3D = _add_camera(Vector3(0.0, 1.95, 21.0))
	var most: int = 0
	var fewest: int = 100
	for step: int in 900:
		var t: float = step / 899.0
		camera.position = Vector3(sin(t * 9.0) * 3.0, lerpf(1.95, 10.5, absf(sin(t * 5.0))), lerpf(21.0, -20.0, t))
		_grid.advance(TICK_S)
		most = maxi(most, _shadow_lamps().size())
		fewest = mini(fewest, _shadow_lamps().size())
	assert_eq(most, 6)
	assert_eq(fewest, 6)
	for step: int in 60:
		_grid.advance(TICK_S)
	_assert_nearest_have_shadows(camera.position, _grid.shadow_switch_margin_m)


func test_a_cut_to_another_viewpoint_gives_shadows_at_once() -> void:
	_add_grid()
	var camera: Camera3D = _add_camera(Vector3.ZERO)
	for view: Dictionary in HallLayout.viewpoints():
		camera.position = HallLayout.vector(view["position"])
		_grid.advance(TICK_S)
		_assert_nearest_have_shadows(camera.position, 0.0)
		for light: OmniLight3D in _shadow_lamps():
			assert_eq(light.shadow_opacity, 1.0, "no fade after a cut")


func test_a_camera_between_two_lamps_does_not_flip_the_shadows() -> void:
	_add_grid()
	var border: Vector3 = Vector3(0.0, 5.0, 0.0)
	while _nearest_six(border - Vector3(0, 0, 0.15)) == _nearest_six(border + Vector3(0, 0, 0.15)):
		border.z += 0.1
	assert_lt(border.z, 10.0, "found a place where the six nearest lamps change")
	var camera: Camera3D = _add_camera(border)
	_run(2.0)
	var before: Array[OmniLight3D] = _shadow_lamps()
	for step: int in 120:
		camera.position.z = border.z + 0.15 * (1 if step % 32 < 16 else -1)
		_grid.advance(TICK_S)
		if _shadow_lamps() != before:
			break
	assert_eq(_shadow_lamps(), before)


## The player walks through zones without station lamps. Their walls hide the hall, so the
## shadows of its lamps would only cost time there.
func test_no_lamp_casts_a_shadow_for_a_camera_away_from_the_hall() -> void:
	_add_grid()
	var camera: Camera3D = _add_camera(Vector3(0.0, 1.9, 21.0))
	for place: Vector3 in [
		Vector3(0.0, 4.7, 95.0), Vector3(0.0, 2.2, 45.0), Vector3(0.0, 0.1, -50.0), Vector3(5.0, 4.6, -90.0),
	]:
		camera.position = place
		_grid.advance(TICK_S)
		assert_eq(_shadow_lamps().size(), 0, "at once after a jump to %s" % place)
		camera.position = Vector3(0.0, 1.9, 21.0)
		_grid.advance(TICK_S)
		assert_eq(_shadow_lamps().size(), 6, "and all are back in the hall")
		_assert_nearest_have_shadows(camera.position, 0.0)


func test_shadows_fade_on_the_walk_through_the_entrance_tunnel() -> void:
	_add_grid()
	var camera: Camera3D = _add_camera(Vector3(0.0, 1.9, 60.0))
	_grid.advance(TICK_S)
	assert_eq(_shadow_lamps().size(), 0)
	var opacity: Dictionary[OmniLight3D, float] = {}
	var largest_step: float = 0.0
	while camera.position.z > 21.0:
		camera.position.z -= BALANCE.run_speed_m_s * TICK_S
		_grid.advance(TICK_S)
		assert_lte(_shadow_lamps().size(), 6)
		for light: OmniLight3D in _shadow_lamps():
			largest_step = maxf(largest_step, light.shadow_opacity - float(opacity.get(light, 0.0)))
			opacity[light] = light.shadow_opacity
		if camera.position.z < 36.0:
			assert_eq(_shadow_lamps().size(), 6, "on the footbridge at z %.1f" % camera.position.z)
	assert_lt(largest_step, 0.2, "no shadow jumps in")


func test_every_place_in_the_hall_is_near_enough_for_shadows() -> void:
	_add_grid()
	var furthest: float = 0.0
	for x: float in range(-8, 9, 2):
		for y: float in range(-1, 14, 3):
			for z: float in range(-22, 23, 4):
				var nearest: float = INF
				for light: OmniLight3D in _lights():
					nearest = minf(nearest, light.global_position.distance_to(Vector3(x, y, z)))
				furthest = maxf(furthest, nearest)
	assert_lt(furthest, _grid.shadow_reach_m * 0.75)


func test_the_limit_can_be_lowered() -> void:
	_add_grid()
	var camera: Camera3D = _add_camera(Vector3(2.0, 7.0, 3.0))
	_run(1.0)
	_grid.shadow_lamp_limit = 5
	assert_eq(_shadow_lamps().size(), 5, "freed at once")
	_assert_nearest_have_shadows(camera.position, 0.0)
	_grid.shadow_lamp_limit = 6
	_run(1.0)
	assert_eq(_shadow_lamps().size(), 6)


## Such as the lamp of the player. The group is all that the grid knows about it.
func test_every_light_of_the_group_takes_a_shadow_place_while_it_burns() -> void:
	_add_grid()
	var camera: Camera3D = _add_camera(Vector3(2.0, 7.0, 3.0))
	_run(1.0)
	var brightness: Array[float] = _brightness()
	var first: SpotLight3D = _add_other_light()
	_grid.advance(0.0)
	assert_eq(_shadow_lamps().size(), 5, "freed in the same frame")
	_assert_nearest_have_shadows(camera.position, 0.0)
	assert_eq(_brightness(), brightness, "the lamps burn as before")
	var second: SpotLight3D = _add_other_light()
	_grid.advance(0.0)
	assert_eq(_shadow_lamps().size(), 4)
	_run(1.0)
	assert_eq(_shadow_lamps().size(), 4)
	_assert_nearest_have_shadows(camera.position, _grid.shadow_switch_margin_m)
	first.hide()
	second.free()
	_run(1.0)
	assert_eq(_shadow_lamps().size(), 6)
	_assert_nearest_have_shadows(camera.position, _grid.shadow_switch_margin_m)


func test_a_light_of_the_group_without_a_shadow_takes_no_place() -> void:
	_add_grid()
	_add_camera(Vector3(2.0, 7.0, 3.0))
	var light: SpotLight3D = _add_other_light()
	light.shadow_enabled = false
	_run(1.0)
	assert_eq(_shadow_lamps().size(), 6)
	light.shadow_enabled = true
	_grid.advance(TICK_S)
	assert_eq(_shadow_lamps().size(), 5)
	(light.get_parent() as Node3D).hide()
	_run(1.0)
	assert_eq(_shadow_lamps().size(), 6, "hidden together with its owner")


func test_more_lights_than_places_leave_the_grid_without_shadows() -> void:
	_add_grid()
	_add_camera(Vector3(2.0, 7.0, 3.0))
	for index: int in 8:
		_add_other_light()
	_run(1.0)
	assert_eq(_shadow_lamps().size(), 0)


func test_a_light_that_goes_on_and_off_never_makes_a_seventh_shadow() -> void:
	_add_grid()
	var camera: Camera3D = _add_camera(Vector3(0.0, 1.95, 21.0))
	var light: SpotLight3D = _add_other_light()
	var most: int = 0
	var wrong: int = 0
	for step: int in 900:
		camera.position.z = lerpf(21.0, -20.0, step / 899.0)
		light.visible = step % 97 < 41
		_grid.advance(TICK_S)
		most = maxi(most, _shadow_lamps().size() + int(light.visible))
		if step % 97 == 40 or step % 97 == 96:
			wrong += int(_shadow_lamps().size() != (5 if light.visible else 6))
	assert_eq(most, 6)
	assert_eq(wrong, 0, "five beside the light, and six without it")


func test_failed_lamps_leave_their_shadows_to_lit_ones() -> void:
	_add_grid()
	_add_camera(Vector3(0.0, 7.0, 3.0))
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_run(BALANCE.surge_bright_s + BALANCE.surge_failing_s + 2.0)
	assert_eq(_shadow_lamps().size(), 6)
	for light: OmniLight3D in _shadow_lamps():
		assert_true(light.visible)


## The renderer chooses the lamps of a mesh by their energy, see StationLamp.set_brightness().
func test_dimming_changes_the_light_but_not_the_energy() -> void:
	_add_grid()
	var energies: Array[float] = []
	for light: OmniLight3D in _lights():
		energies.append(light.light_energy)
	for state: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.SURGE]:
		WaterSystem.set_state_immediately(state)
		_run(1.0)
		for index: int in energies.size():
			var light: OmniLight3D = _lights()[index]
			assert_eq(light.light_energy, energies[index])
			var brightness: float = (light.get_parent() as StationLamp).get_brightness()
			var emitted: float = light.light_color.srgb_to_linear().r * light.light_energy
			if light.visible:
				var strength: float = 1.3 if light.global_position.y > 11.0 else 1.0
				assert_almost_eq(emitted, 4.0 * strength * brightness, 0.02, "light of lamp %d" % index)


func _assert_failed_look() -> void:
	assert_between(_lit_count(), 6, _lights().size() / 2, "a few lamps are left")
	for value: float in _brightness():
		assert_lt(value, 0.6, "and glow weakly")


func _assert_nearest_have_shadows(place: Vector3, margin: float) -> void:
	var furthest_with: float = 0.0
	var nearest_without: float = INF
	for light: OmniLight3D in _lights():
		var distance: float = light.global_position.distance_to(place)
		if light.shadow_enabled:
			furthest_with = maxf(furthest_with, distance)
		else:
			nearest_without = minf(nearest_without, distance)
	assert_lte(furthest_with, nearest_without + margin + 0.001, "the nearest lamps cast shadows")


func _nearest_six(place: Vector3) -> Array[OmniLight3D]:
	var lamps: Array[OmniLight3D] = _lights()
	lamps.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool:
		return a.global_position.distance_to(place) < b.global_position.distance_to(place))
	var nearest: Array[OmniLight3D] = lamps.slice(0, 6)
	nearest.sort()
	return nearest


func _add_grid() -> void:
	_grid = GRID.instantiate()
	add_child_autofree(_grid)
	_grid.set_process(false)


func _add_camera(place: Vector3) -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.position = place
	camera.make_current()
	return camera


## A light that casts a shadow and belongs to somebody else.
func _add_other_light() -> SpotLight3D:
	var holder: Node3D = add_child_autofree(Node3D.new())
	var light: SpotLight3D = SpotLight3D.new()
	light.shadow_enabled = true
	light.add_to_group(&"shadow_lights")
	holder.add_child(light)
	return light


## Moves the water and the lamps; returns the light they give together.
func _run(seconds: float) -> float:
	for step: int in maxi(roundi(seconds / TICK_S), 1):
		WaterSystem.advance(TICK_S)
		_grid.advance(TICK_S)
	return _total()


func _average_over(seconds: float) -> float:
	var sum: float = 0.0
	var steps: int = roundi(seconds / TICK_S)
	for step: int in steps:
		sum += _run(TICK_S)
	return sum / steps


func _lights() -> Array[OmniLight3D]:
	var result: Array[OmniLight3D] = []
	result.assign(_grid.find_children("*", "OmniLight3D", true, false))
	return result


func _brightness() -> Array[float]:
	var result: Array[float] = []
	for light: OmniLight3D in _lights():
		result.append((light.get_parent() as StationLamp).get_brightness() if light.visible else 0.0)
	return result


func _total() -> float:
	var sum: float = 0.0
	for value: float in _brightness():
		sum += value
	return sum


func _lit_count() -> int:
	return _lights().filter(func(light: OmniLight3D) -> bool: return light.visible).size()


func _shadow_lamps() -> Array[OmniLight3D]:
	return _lights().filter(func(light: OmniLight3D) -> bool: return light.shadow_enabled)
