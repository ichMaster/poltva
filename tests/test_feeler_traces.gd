extends FeelerTest
## The wet trail and the drops of the feelers: they are there when one comes out of the water, they
## lie where it has crawled, and they do not outlast their time or a failure.

var traces: FeelerTraces
var feeler: Feeler


func before_each() -> void:
	await super()
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([Rect2(-0.7, -3.2, 1.4, 6.4)], -1.5)
	add_floor([Rect2(-0.7, -11.7, 2.4, 23.4)], FLOOR_M)
	var home: Node3D = Node3D.new()
	add_child_autofree(home)
	feeler = FEELER.instantiate()
	feeler.position = Vector3(0.0, -1.5, 2.0)
	home.add_child(feeler)
	traces = FeelerTraces.new()
	for title: String in ["Trail", "Spray"]:
		var drawn: MeshInstance3D = MeshInstance3D.new()
		drawn.name = title
		traces.add_child(drawn)
	home.add_child(traces)
	await ticks(3)


func test_nothing_is_drawn_while_all_of_them_swim() -> void:
	await ticks(120)
	assert_eq(traces.count_pieces(), 0)
	assert_false(traces.is_spraying())
	assert_false((traces.get_node("Trail") as MeshInstance3D).visible)
	assert_false((traces.get_node("Spray") as MeshInstance3D).visible)


func test_it_breaks_out_with_drops_and_leaves_a_trail_where_it_crawls() -> void:
	await crawl()
	var trail: MeshInstance3D = traces.get_node("Trail")
	assert_true(trail.visible)
	assert_gt(traces.count_pieces(), 3)
	assert_lt(trail.custom_aabb.size.length(), 12.0, "no larger than the trail")
	for index: int in FeelerTraces.PIECES:
		var end: Vector4 = traces._ends[index]
		if end.w > 0.0:
			assert_almost_eq(end.y, FLOOR_M, 0.03, "on the bed")
			assert_true(trail.custom_aabb.has_point(Vector3(end.x, end.y, end.z)))
			assert_lt(Vector3(end.x, 0.0, end.z).distance_to(
				Vector3(traces._begins[index].x, 0.0, traces._begins[index].z)), FeelerTraces.PIECE_M * 2.0)


func test_drops_fly_when_it_comes_out() -> void:
	var is_spraying: Array[bool] = []
	feeler.came_out.connect(func() -> void: is_spraying.append(traces.is_spraying()))
	await crawl()
	assert_eq(is_spraying, [true] as Array[bool])
	await ticks(roundi(1.3 / TICK_S))
	feeler.free()
	await ticks(5)
	assert_false(traces.is_spraying(), "they have fallen")


func test_a_failure_takes_all_of_it_away() -> void:
	await crawl()
	QuestState.checkpoint_restored.emit(4, Transform3D.IDENTITY)
	assert_eq(traces.count_pieces(), 0)
	await ticks(2)
	assert_false((traces.get_node("Trail") as MeshInstance3D).visible)


## The shaders work with the same numbers as the script.
func test_the_shaders_know_as_many_pieces_and_splashes() -> void:
	assert_string_contains(FeelerTraces.TRAIL.shader.code, "const int PIECES = %d;" % FeelerTraces.PIECES)
	assert_string_contains(FeelerTraces.SPRAY.shader.code, "const int SPLASHES = %d;" % FeelerTraces.SPLASHES)


## Out of the pool after her, some metres over the bed.
func crawl() -> void:
	var victim: Target = add_target(Vector3(0.5, FLOOR_M, 10.5))
	await make_attack(feeler, Vector3(0.5, FLOOR_M, 8.0))
	assert_true(await until(feeler.is_ashore, 5.0))
	assert_true(await until(func() -> bool:
		NoiseBus.emit_noise(victim.position, 14.0, &"player_run")
		return feeler.global_position.z > 7.0, 5.0))
