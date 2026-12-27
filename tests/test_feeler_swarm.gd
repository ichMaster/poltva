extends GutTest
## The swarm: how many there are, that they stay in their water in every state, how all of them answer
## to a noise and to the bell, and what happens to somebody who stands among them.

const SWARM: PackedScene = preload("res://actors/feeler_swarm.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const STEP_S: float = 1.0 / 60.0
const GROUND_M: float = -2.6

var _swarm: FeelerSwarm
var _heard: Array[Array] = []


func before_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	await wait_until(func() -> bool: return not NoiseBus.is_masked(), 10.0)
	_swarm = SWARM.instantiate()
	_swarm.count = 28
	_swarm.size = Vector2(6.0, 3.0)
	_swarm.position = Vector3(10.0, GROUND_M, -5.0)
	_swarm.rotation.y = 0.5
	add_child_autofree(_swarm)
	_swarm.set_process(false)
	_swarm.set_physics_process(false)
	_heard.clear()
	NoiseBus.noise_emitted.connect(_on_noise)


func after_each() -> void:
	NoiseBus.noise_emitted.disconnect(_on_noise)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func _on_noise(place: Vector3, radius: float, source: StringName) -> void:
	_heard.append([place, radius, source])


func _let_go_by(seconds: float) -> void:
	for step: int in roundi(seconds / STEP_S):
		_swarm._process(STEP_S)
		_swarm._physics_process(STEP_S)


## How far the heads are from a place on average, in plan.
func _distance_to(place: Vector3) -> float:
	var sum: float = 0.0
	for index: int in _swarm.count:
		sum += (_swarm.get_head(index) - place).slide(Vector3.UP).length()
	return sum / _swarm.count


func test_all_are_one_draw_call_with_few_triangles() -> void:
	var many: MultiMesh = (_swarm.get_node("Bodies") as MultiMeshInstance3D).multimesh
	assert_eq(many.instance_count, 28)
	assert_eq(many.mesh.get_surface_count(), 1)
	var indices: PackedInt32Array = many.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	assert_lt(indices.size() / 3 * FeelerSwarm.MOST, 20000, "triangles of the largest swarm")


func test_they_stay_in_their_water_whatever_they_do() -> void:
	var outside: PackedStringArray = []
	for state: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.WORKING, WaterSystem.State.SURGE]:
		WaterSystem.set_state_immediately(state)
		for second: int in 40:
			if second == 10:
				NoiseBus.emit_noise(Vector3(13.0, GROUND_M, -5.0), 10.0, &"player_run")
			elif second == 20:
				NoiseBus.emit_noise(Vector3(13.0, GROUND_M, -5.0), 10.0, &"player_shot")
			_let_go_by(1.0)
			for index: int in _swarm.count:
				var head: Vector3 = _swarm.to_local(_swarm.get_head(index))
				if absf(head.x) > 3.0 or absf(head.z) > 1.5 or head.y > _swarm.get_water_m() or head.y < 0.05:
					outside.append("%.1v" % head)
	assert_eq(outside, PackedStringArray())


## For a picture of the ending: no sound, and nobody can rouse them or touch them.
func test_those_that_are_only_seen_are_silent_and_hear_nothing() -> void:
	var shown: FeelerSwarm = SWARM.instantiate()
	shown.is_only_seen = true
	shown.deeper_m = 0.1
	shown.count = 8
	shown.size = _swarm.size
	shown.transform = _swarm.transform
	add_child_autofree(shown)
	assert_false((shown.get_node("Sound") as AudioStreamPlayer3D).playing)
	assert_false(shown.is_physics_processing())
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	NoiseBus.emit_noise(shown.global_position, 10.0, &"player_run")
	QuestState.bell_rang.emit(5.0)
	shown._process(STEP_S)
	assert_eq(shown.get_gathered(), 0.0)
	assert_false(shown.is_silent())
	assert_almost_eq(shown.to_local(shown.get_head(0)).y, shown.get_water_m() - FeelerSwarm.HANGS_M - 0.1, 0.001)


func test_they_are_spread_over_their_water_and_move() -> void:
	var quarters: Dictionary[Vector2i, bool] = {}
	var before: PackedVector3Array = []
	for index: int in _swarm.count:
		var head: Vector3 = _swarm.to_local(_swarm.get_head(index))
		quarters[Vector2i(signi(roundi(head.x * 10.0)), signi(roundi(head.z * 10.0)))] = true
		before.append(_swarm.get_head(index))
	assert_gte(quarters.size(), 4)
	_let_go_by(1.0)
	for index: int in _swarm.count:
		assert_gt(_swarm.get_head(index).distance_to(before[index]), 0.05, "number %d" % index)


func test_steps_draw_all_of_them_and_a_shot_drives_them_away_first() -> void:
	var place: Vector3 = _swarm.to_global(Vector3(3.5, 1.1, 0.0))
	var calm: float = _distance_to(place)
	NoiseBus.emit_noise(place, BALANCE.step_noise_radius_m, &"player_step")
	_let_go_by(3.0)
	assert_eq(_swarm.get_gathered(), 1.0)
	assert_lt(_distance_to(place), calm * 0.6)
	NoiseBus.emit_noise(place, BALANCE.shot_noise_radius_m, &"player_shot")
	_let_go_by(1.0)
	assert_eq(_swarm.get_gathered(), -1.0)
	assert_gt(_distance_to(place), calm * 0.95)
	_let_go_by(5.0)
	assert_gt(_swarm.get_gathered(), 0.5, "then they come")
	_let_go_by(12.0)
	assert_eq(_swarm.get_gathered(), 0.0, "and forget it")


func test_a_noise_that_does_not_reach_their_water_does_nothing() -> void:
	NoiseBus.emit_noise(_swarm.to_global(Vector3(7.5, 1.1, 0.0)), 4.0, &"player_step")
	_let_go_by(1.0)
	assert_eq(_swarm.get_gathered(), 0.0)
	NoiseBus.emit_noise(_swarm.to_global(Vector3(6.5, 1.1, 0.0)), 4.0, &"player_step")
	_let_go_by(1.0)
	assert_gt(_swarm.get_gathered(), 0.5)


func test_while_the_bell_rings_they_are_silent_and_below() -> void:
	NoiseBus.emit_noise(_swarm.global_position, 4.0, &"player_step")
	_let_go_by(2.0)
	var sound: AudioStreamPlayer3D = _swarm.get_node("Sound")
	assert_true(sound.playing)
	assert_gt(sound.volume_db, 0.0, "roused they are louder")
	QuestState.ring_bell()
	_let_go_by(1.5)
	assert_true(_swarm.is_silent())
	assert_lt(sound.volume_db, -30.0)
	assert_lt(_swarm.get_head(0).y, WaterSystem.get_height() - 0.8)
	_let_go_by(BALANCE.bell_mask_s)
	assert_false(_swarm.is_silent())
	assert_gt(sound.volume_db, -5.0)
	assert_gt(_swarm.get_head(0).y, WaterSystem.get_height() - 0.3)


## Then the hunting ones know where she is, also if she does not move.
func test_whoever_stands_in_their_water_makes_a_noise() -> void:
	var player: Target = Target.new()
	player.is_player = true
	player.position = _swarm.to_global(Vector3(3.6, 1.1, 0.0))
	add_child_autofree(player)
	_let_go_by(2.0)
	assert_eq(_heard, [] as Array[Array], "beside it")
	player.position = _swarm.to_global(Vector3(2.5, 0.6, 0.0))
	_let_go_by(2.0)
	assert_between(_heard.size(), 3, 5)
	assert_eq(_heard[0], [player.global_position, BALANCE.wade_noise_radius_m, FeelerSwarm.NOISE])
	assert_gt(_swarm.get_gathered(), 0.9)
	_heard.clear()
	player.position = _swarm.to_global(Vector3(2.5, 1.3, 0.0))
	_let_go_by(2.0)
	assert_eq(_heard, [] as Array[Array], "on something that stands in it")


func test_nothing_is_heard_when_the_level_has_ended() -> void:
	QuestState.level_ended.emit(QuestState.TRUTH)
	assert_false((_swarm.get_node("Sound") as AudioStreamPlayer3D).playing)


func test_script_and_shader_agree() -> void:
	var skin: ShaderMaterial = (_swarm.get_node("Bodies") as MultiMeshInstance3D).material_override
	var code: String = skin.shader.code
	assert_string_contains(code, "const int MOST = %d;" % FeelerSwarm.MOST)
	assert_string_contains(code, "const float SPEED = %s;" % FeelerSwarm.SPEED_M_S)
	assert_string_contains(code, "const float HANGS = %s;" % FeelerSwarm.HANGS_M)
	assert_string_contains(code, "const float GATHERED = %s;" % FeelerSwarm.GATHERED)
	for name: StringName in [&"loops", &"turns", &"half", &"heard", &"clock", &"water"] as Array[StringName]:
		assert_not_null(skin.get_shader_parameter(name), name)
	assert_eq((skin.get_shader_parameter(&"loops") as PackedVector4Array).size(), FeelerSwarm.MOST)
	assert_eq(FeelerSwarm.HANGS_M, Feeler.HANGS_M)
