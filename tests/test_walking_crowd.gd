extends GutTest
## The crowd of the technical probe: where people walk, how near they come to each other,
## which detail level is shown and the monitor that reports the time of the scripts.

const CROWD: PackedScene = preload("res://actors/walking_crowd.tscn")
const STEP_S: float = 1.0 / 30.0
## Shoulders of two people touch at about this distance between their centres.
const TOUCHING_M: float = 0.45
const LIFT_M: float = preload("res://data/balance.tres").lowest_tier_lift_m

var _crowd: WalkingCrowd
var _figures: Array[Figure] = []


func before_each() -> void:
	_crowd = _add_crowd(_crowd_seed())


func _crowd_seed() -> int:
	return 1893


func _add_crowd(random_seed: int) -> WalkingCrowd:
	var crowd: WalkingCrowd = CROWD.instantiate()
	crowd.random_seed = random_seed
	add_child_autofree(crowd)
	# The tests move the crowd themselves instead of waiting for real time.
	crowd.set_process(false)
	_figures = _figures_of(crowd)
	return crowd


func _figures_of(crowd: Node) -> Array[Figure]:
	var result: Array[Figure] = []
	for node: Node in crowd.get_children():
		if node.is_in_group("figures"):
			result.append(node as Figure)
	return result


func _places() -> PackedVector3Array:
	var result: PackedVector3Array = []
	for figure: Figure in _figures:
		result.append(figure.global_position)
	return result


## The walkways of the brief: galleries at |x| 1.6 to 3.8 and bridges 1.5 m wide.
func _is_on_walkway(place: Vector3) -> bool:
	var tiers: Dictionary = HallLayout.section("tiers")
	var walkway: Array = tiers["walkway_x"]
	if absf(place.x) >= float(walkway[0]):
		return absf(place.x) <= float(walkway[1]) and absf(place.z) <= 20.0
	for z: float in tiers["bridge_z"]:
		if absf(place.z - z) <= float(tiers["bridge_width"]) * 0.5:
			return true
	return false


func test_five_figures_start_on_each_gallery() -> void:
	assert_eq(_figures.size(), 30)
	for deck_y: float in HallLayout.section("tiers")["deck_y"]:
		for side: float in [-1.0, 1.0]:
			var here: int = 0
			for place: Vector3 in _places():
				if is_equal_approx(place.y, deck_y) and signf(place.x) == side:
					here += 1
			assert_eq(here, 5, "deck %.1f, side %d" % [deck_y, side])


func test_people_stay_on_their_decks_and_apart_for_minutes() -> void:
	var decks: PackedFloat32Array = []
	for place: Vector3 in _places():
		decks.append(place.y)
	var outside: int = 0
	var left_deck: int = 0
	var nearest: float = INF
	var crossed: Dictionary[int, bool] = {}
	var stood: Dictionary[int, bool] = {}
	var walking: int = 0
	var longest_wait_s: float = 0.0
	var waits: PackedFloat32Array = []
	waits.resize(_figures.size())
	var before: PackedVector3Array = _places()
	var start: PackedVector3Array = before
	var steps: int = roundi(180.0 / STEP_S)
	for step: int in steps:
		_crowd.advance(STEP_S)
		var now: PackedVector3Array = _places()
		for index: int in now.size():
			var place: Vector3 = now[index]
			outside += 0 if _is_on_walkway(place) else 1
			left_deck += 0 if is_equal_approx(place.y, decks[index]) else 1
			var speed: float = place.distance_to(before[index]) / STEP_S
			if speed > 0.05:
				walking += 1
				waits[index] = 0.0
			else:
				waits[index] += STEP_S
				stood[index] = true
				longest_wait_s = maxf(longest_wait_s, waits[index])
			if signf(place.x) != signf(start[index].x):
				crossed[index] = true
			for other: int in range(index + 1, now.size()):
				if decks[other] == decks[index]:
					nearest = minf(nearest, place.distance_to(now[other]))
		before = now
	assert_eq(outside, 0, "steps outside the galleries and bridges")
	assert_eq(left_deck, 0, "steps off the deck")
	assert_gt(nearest, TOUCHING_M, "smallest distance between two people")
	assert_gt(crossed.size(), 5, "people who crossed a bridge")
	assert_gt(stood.size(), 5, "people who paused")
	assert_gt(float(walking) / (steps * _figures.size()), 0.85, "share of time spent walking")
	assert_lt(longest_wait_s, _crowd.pause_s.y + 5.0, "nobody is stuck")


func test_only_the_people_of_the_lowest_tier_rise_with_it() -> void:
	var decks: Array = HallLayout.section("tiers")["deck_y"]
	var body: Node3D = add_child_autofree(Node3D.new())
	body.add_to_group(LowestTier.BODY_GROUP)
	for lift: float in [0.0, 0.35, 0.7, 0.0]:
		body.position.y = lift
		_crowd.advance(STEP_S)
		var on_deck: Array[int] = [0, 0, 0]
		for place: Vector3 in _places():
			for tier: int in decks.size():
				if is_equal_approx(place.y, float(decks[tier]) + (lift if tier == 0 else 0.0)):
					on_deck[tier] += 1
		assert_eq(on_deck, [10, 10, 10] as Array[int], "people per deck at a lift of %.2f m" % lift)


## Measured on the real meshes: how low a lamp hangs over the lifted deck, how wide it is there,
## and how far a head reaches from the middle of its figure at that height.
func test_no_head_touches_a_lamp_on_the_lifted_tier() -> void:
	var deck_y: float = float(HallLayout.section("tiers")["deck_y"][0]) + LIFT_M
	var grid: Node3D = add_child_autofree((load("res://level/light_grid.tscn") as PackedScene).instantiate())
	var axes: Array[Vector2] = []
	for place: Array in HallLayout.section("lamps")["under_tier_2"]:
		axes.append(Vector2(float(place[0]), float(place[2])))
	var lowest: float = INF
	var lamp_reach: float = 0.0
	for mesh: MeshInstance3D in grid.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree():
			continue
		for corner: Vector3 in mesh.global_transform * mesh.mesh.get_faces():
			var from_axis: float = Vector2(corner.x, corner.z).distance_to(axes[0])
			if from_axis < 0.5 and corner.y > deck_y and corner.y < deck_y + 1.9:
				lowest = minf(lowest, corner.y - deck_y)
				lamp_reach = maxf(lamp_reach, from_axis)
	var head_reach: float = 0.0
	for figure: Figure in _figures:
		for corner: Vector3 in (figure.get_child(0) as MeshInstance3D).mesh.get_faces():
			if corner.y * figure.scale.y > lowest:
				head_reach = maxf(head_reach, Vector2(corner.x, corner.z).length() * figure.scale.y)
	assert_gt(head_reach, 0.0, "somebody is taller than the lamps are high")
	var nearest: float = INF
	for random_seed: int in [1893, 1895]:
		_add_crowd(random_seed)
		for step: int in roundi(300.0 / STEP_S):
			for index: int in 10:
				var place: Vector3 = _figures[index].global_position
				for axis: Vector2 in axes:
					nearest = minf(nearest, axis.distance_to(Vector2(place.x, place.z)))
			(_figures[0].get_parent() as WalkingCrowd).advance(STEP_S)
	gut.p("lamp %.2f m over the deck, reach of lamp %.3f and head %.3f, nearest %.3f m" % [
			lowest, lamp_reach, head_reach, nearest])
	assert_gt(nearest, lamp_reach + head_reach)


func test_everybody_walks_in_the_first_second_with_any_seed() -> void:
	for random_seed: int in 12:
		var crowd: WalkingCrowd = _add_crowd(random_seed)
		var before: PackedVector3Array = _places()
		for step: int in 30:
			crowd.advance(STEP_S)
		var now: PackedVector3Array = _places()
		var slowest: float = INF
		for index: int in now.size():
			slowest = minf(slowest, before[index].distance_to(now[index]))
		assert_gt(slowest, 0.4, "shortest way in a second, seed %d" % random_seed)


func test_walking_speed_stays_in_its_range() -> void:
	var fastest: float = 0.0
	var before: PackedVector3Array = _places()
	var averages: PackedFloat32Array = []
	averages.resize(_figures.size())
	for step: int in 30:
		_crowd.advance(STEP_S)
		var now: PackedVector3Array = _places()
		for index: int in now.size():
			var speed: float = before[index].distance_to(now[index]) / STEP_S
			fastest = maxf(fastest, speed)
			averages[index] += speed / 30.0
		before = now
	assert_lte(fastest, 1.4 + 0.01)
	var sorted: Array = Array(averages)
	sorted.sort()
	assert_gt(float(sorted[-1]) - float(sorted[0]), 0.3, "people walk at different speeds")


func test_people_turn_smoothly() -> void:
	var sharpest: float = 0.0
	var before: PackedFloat32Array = []
	for figure: Figure in _figures:
		before.append(figure.rotation.y)
	for step: int in 1800:
		_crowd.advance(STEP_S)
		for index: int in _figures.size():
			var heading: float = _figures[index].rotation.y
			sharpest = maxf(sharpest, absf(angle_difference(before[index], heading)) / STEP_S)
			before[index] = heading
	assert_lt(sharpest, PI * 1.1, "radians per second")


func test_the_same_seed_gives_the_same_walk() -> void:
	for step: int in 900:
		_crowd.advance(STEP_S)
	var first: PackedVector3Array = _places()
	var again: WalkingCrowd = _add_crowd(_crowd_seed())
	for step: int in 900:
		again.advance(STEP_S)
	assert_eq(_places(), first)
	var different: WalkingCrowd = _add_crowd(_crowd_seed() + 1)
	for step: int in 900:
		different.advance(STEP_S)
	assert_ne(_places(), first)


func test_heights_and_looks_vary() -> void:
	var looks: Dictionary[Mesh, bool] = {}
	for figure: Figure in _figures:
		var body: MeshInstance3D = figure.get_child(0)
		var height: float = body.mesh.get_aabb().size.y * figure.scale.y
		assert_between(height, 1.5, 1.9, "height of %s" % figure.name)
		looks[body.mesh] = true
	assert_gte(looks.size(), 3, "variants of build and clothing")


func test_near_and_far_bodies_stay_within_their_triangles() -> void:
	for figure: Figure in _figures.slice(0, 8):
		var triangles: Array[int] = []
		for body: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
			var count: int = 0
			for surface: int in body.mesh.get_surface_count():
				count += (body.mesh as ArrayMesh).surface_get_array_index_len(surface) / 3
			triangles.append(count)
		assert_lt(triangles[0], 2500, "near body")
		assert_lt(triangles[1], 500, "silhouette")


func test_a_figure_turns_into_a_silhouette_beyond_20_m() -> void:
	var figure: Figure = _figures[0]
	var away: Vector3 = Vector3(0.6, 0.0, 0.8)
	figure.look_from(figure.global_position + away * 19.0)
	assert_eq(figure.detail, Figure.Detail.NEAR, "19 m")
	assert_false(_silhouette_is_seen(figure))
	figure.look_from(figure.global_position + away * 21.0)
	assert_eq(figure.detail, Figure.Detail.SILHOUETTE, "21 m")
	assert_true(_silhouette_is_seen(figure))
	for body: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if body.visible:
			assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow from afar")
	figure.look_from(figure.global_position + away * 19.0)
	assert_eq(figure.detail, Figure.Detail.NEAR, "back at 19 m")


func test_only_people_within_4_5_m_cast_a_shadow() -> void:
	var figure: Figure = _figures[0]
	var away: Vector3 = Vector3(0.6, 0.0, 0.8)
	for step: Array in [[3.0, 1], [4.4, 1], [4.6, 0], [4.3, 0], [3.9, 1], [19.0, 0], [25.0, 0], [3.0, 1]]:
		var distance: float = step[0]
		figure.look_from(figure.global_position + away * distance)
		assert_eq(_shadow_meshes(figure), int(step[1]), "%.1f m" % distance)


func _shadow_meshes(figure: Figure) -> int:
	var count: int = 0
	for body: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if body.visible and body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			count += 1
	return count


## True when only the cheap mesh is drawn, false when only the detailed one is.
func _silhouette_is_seen(figure: Figure) -> bool:
	var seen: Array[int] = []
	for body: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if body.visible and body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			seen.append(body.mesh.get_surface_count())
	assert_eq(seen.size(), 1, "one body is drawn")
	return seen[0] == 1


func test_detail_does_not_flicker_at_the_border() -> void:
	var figure: Figure = _figures[0]
	var changes: int = 0
	var shown: Figure.Detail = figure.detail
	for step: int in 100:
		var distance: float = 20.0 + (0.1 if step % 2 == 0 else -0.1)
		figure.look_from(figure.global_position + Vector3(0.0, 0.0, distance))
		if figure.detail != shown:
			changes += 1
			shown = figure.detail
	assert_eq(changes, 1)


func test_detail_follows_the_active_camera() -> void:
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	_crowd.set_process(true)
	for z: float in [18.0, -18.0]:
		camera.global_position = Vector3(0.0, 6.0, z)
		await wait_process_frames(3)
		var near: int = 0
		for figure: Figure in _figures:
			var distance: float = figure.global_position.distance_to(camera.global_position)
			if distance < 19.0:
				assert_eq(figure.detail, Figure.Detail.NEAR, "%.1f m" % distance)
				near += 1
			elif distance > 21.0:
				assert_eq(figure.detail, Figure.Detail.SILHOUETTE, "%.1f m" % distance)
		assert_between(near, 1, 29)


func test_standing_foot_does_not_slide() -> void:
	var model: FigureModel = FigureModel.new()
	for clip_name: StringName in [&"stroll", &"walk"]:
		var clip: FigureModel.Clip = model.clips[clip_name]
		assert_gt(clip.stride_m, 0.5, "%s moves the body on" % clip_name)
		var ball: Vector3 = Vector3(-0.09, 0.0, -0.12)
		var places: PackedFloat32Array = []
		for frame: int in range(roundi(clip.frames * 0.12), roundi(clip.frames * 0.55)):
			var travelled: float = clip.stride_m * frame / clip.frames
			var point: Vector3 = model.posed_point("foot_l", clip_name, frame, ball)
			assert_almost_eq(point.y, 0.0, 0.01, "%s frame %d on the deck" % [clip_name, frame])
			places.append(point.z - travelled)
		var sorted: Array = Array(places)
		sorted.sort()
		assert_lt(float(sorted[-1]) - float(sorted[0]), 0.015, "%s slides, metres" % clip_name)


func test_monitor_reports_time_and_goes_away_with_the_crowd() -> void:
	const MONITOR: StringName = &"poltva/crowd_usec"
	assert_true(Performance.has_custom_monitor(MONITOR))
	_crowd.set_process(true)
	await wait_process_frames(3)
	assert_gt(int(Performance.get_custom_monitor(MONITOR)), 0)
	remove_child(_crowd)
	assert_false(Performance.has_custom_monitor(MONITOR))
	add_child(_crowd)
	assert_true(Performance.has_custom_monitor(MONITOR), "back in the tree")
	assert_eq(_figures_of(_crowd).size(), 30, "nobody is added twice")


func test_nothing_stays_in_memory_after_the_crowd() -> void:
	var crowd: WalkingCrowd = CROWD.instantiate()
	add_child(crowd)
	crowd.set_process(false)
	for step: int in 600:
		crowd.advance(STEP_S)
	var walker: WeakRef = weakref(crowd._walkers[0])
	crowd.free()
	assert_null(walker.get_ref())
