extends GutTest
## The bell: the right sound at the right place, set so that it is heard through the whole level,
## and a swing whose blows fall together with those of the sound. What is heard cannot be tested
## without a sound card.

const BALANCE: Balance = preload("res://data/balance.tres")
const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const BELL: PackedScene = preload("res://level/bell.tscn")
const SOUND_FILE: String = "res://audio/effects/bell.wav"
const TICK_S: float = 1.0 / 60.0
## The ball of the clapper is so far from the wall that it hits, at most, when it hits it.
const TOUCH_M: float = 0.012
const FLOOR_Y: float = 5.6

var _stream: AudioStreamWAV
var _wall: TriangleMesh
var _ball: PackedVector3Array


## A sound of its own, so that the test does not depend on the files.
func before_each() -> void:
	_stream = AudioStreamWAV.new()
	_stream.data = PackedByteArray([0, 0, 0, 0])
	_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_stream.loop_end = 4
	Sounds._streams[&"bell"] = _stream


func after_each() -> void:
	Sounds._streams.erase(&"bell")


func test_it_sounds_at_every_ring_and_not_before() -> void:
	var sound: AudioStreamPlayer3D = _sound_of(add_child_autofree(BELL.instantiate()))
	assert_eq(sound.stream, _stream)
	assert_eq(sound.bus, &"World")
	assert_gt(AudioServer.get_bus_index(sound.bus), 0, "the bus exists")
	assert_false(sound.playing)
	QuestState.ring_bell()
	assert_true(sound.playing)
	sound.stop()
	QuestState.ring_bell()
	assert_true(sound.playing, "again")


## The end of the sound tells her that her steps are heard again.
func test_the_sound_ends_when_the_ring_no_longer_drowns_out_noises() -> void:
	var bell: Bell = add_child_autofree(BELL.instantiate())
	var sound: AudioStreamPlayer3D = _sound_of(bell)
	var volume_db: float = sound.volume_db
	QuestState.ring_bell()
	bell.set_physics_process(false)
	var ring_s: float = BALANCE.bell_mask_s
	bell._physics_process(ring_s - bell.fade_s - 0.01)
	assert_eq(sound.volume_db, volume_db, "as loud as before until then")
	bell._physics_process(bell.fade_s * 0.5)
	assert_between(sound.volume_db, Bell.SILENT_DB, volume_db - 10.0)
	assert_true(sound.playing)
	bell._physics_process(bell.fade_s * 0.5 + 0.02)
	assert_false(sound.playing)
	QuestState.ring_bell()
	assert_true(sound.playing)
	assert_eq(sound.volume_db, volume_db, "the next ring is loud again")


func test_a_ring_without_a_file_is_no_error() -> void:
	Sounds._streams[&"bell"] = null
	var sound: AudioStreamPlayer3D = _sound_of(add_child_autofree(BELL.instantiate()))
	QuestState.ring_bell()
	assert_false(sound.playing)


func test_it_hangs_where_the_bell_hangs() -> void:
	var level: Node3D = add_child_autofree(LEVEL.instantiate())
	var bells: Array[Node] = level.find_children("*", "Bell", true, false)
	assert_eq(bells.size(), 1, "one bell sounds")
	var body: Block = level.find_child("BellBody", true, false) as Block
	assert_true(body.bounds().has_point(_sound_of(bells[0]).global_position), "inside the bell of zone 4")


## By the rules of the engine: 6 dB less with each doubling of the distance beyond unit_size,
## never more than max_db, and nothing at all beyond max_distance.
func test_it_is_heard_everywhere_and_grows_louder_on_the_way_to_it() -> void:
	var level: Node3D = add_child_autofree(LEVEL.instantiate())
	var sound: AudioStreamPlayer3D = _sound_of(level.find_children("*", "Bell", true, false)[0])
	assert_eq(sound.attenuation_model, AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE)
	assert_eq(sound.max_distance, 0.0, "without a limit")
	var farthest_m: float = 0.0
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		var bounds: AABB = (node as Zone).get_floor_bounds()
		for corner: int in 8:
			farthest_m = maxf(farthest_m, bounds.get_endpoint(corner).distance_to(sound.global_position))
	gut.p("the farthest place is %.0f m away and hears it at %.1f dB" % [farthest_m, _loudness(sound, farthest_m)])
	assert_between(farthest_m, 120.0, 140.0, "the far end of zone 6")
	assert_gt(_loudness(sound, farthest_m), -15.0, "clearly heard there")
	var start: float = _loudness(sound, Vector3(0.0, 4.7, 95.0).distance_to(sound.global_position))
	assert_lt(start, _loudness(sound, 10.0) - 6.0, "less than half as loud at the start as near the bell")
	assert_gt(start, _loudness(sound, farthest_m) + 3.0)


# --- The swing ----------------------------------------------------------------------------

func test_the_clapper_hits_the_wall_with_every_blow_of_the_sound() -> void:
	var bell: Bell = _hanging_bell()
	assert_gt(_clapper_gap(bell), 0.04, "at rest the clapper hangs free")
	QuestState.ring_bell()
	var gaps: Dictionary[float, float] = {}
	var time_s: float = 0.0
	gaps[time_s] = _clapper_gap(bell)
	while time_s < BALANCE.bell_mask_s:
		_advance(bell, TICK_S)
		time_s += TICK_S
		gaps[time_s] = _clapper_gap(bell)
	var last_s: float = 0.0
	for blow_s: float in Bell.BLOWS_S:
		assert_lt(_least(gaps, blow_s - TICK_S, blow_s + TICK_S), TOUCH_M, "the blow at %.2f s" % blow_s)
		if blow_s > 0.0:
			assert_gt(_least(gaps, last_s + 0.3, blow_s - 0.3), 0.04, "off the wall before %.2f s" % blow_s)
		last_s = blow_s
	assert_gt(_least(gaps, last_s + 0.3, BALANCE.bell_mask_s), 0.02, "no blow after the last one")


## Both come from other files: the moments in the script and the sound of tools/sounds/.
func test_the_blows_are_where_the_sound_file_has_them() -> void:
	var file: AudioStreamWAV = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(SOUND_FILE))
	assert_not_null(file)
	assert_eq(file.format, AudioStreamWAV.FORMAT_16_BITS)
	var bytes: int = 4 if file.stereo else 2
	var loudness: Callable = func(from_s: float, to_s: float) -> float:
		var sum: float = 0.0
		var first: int = maxi(0, int(from_s * file.mix_rate))
		var last: int = int(to_s * file.mix_rate)
		var before: float = file.data.decode_s16(first * bytes) / 32768.0
		for i: int in range(first + 1, last):
			# The differences: a blow is bright, what still rings from the last one is not.
			var now: float = file.data.decode_s16(i * bytes) / 32768.0
			sum += (now - before) ** 2
			before = now
		return sum / (last - first)
	for blow_s: float in Bell.BLOWS_S:
		if blow_s > 0.0:
			assert_gt(loudness.call(blow_s, blow_s + 0.05) as float, 2.0 * (loudness.call(blow_s - 0.06, blow_s - 0.01) as float),
					"it grows loud at %.2f s" % blow_s)


func test_it_swings_and_hangs_still_again() -> void:
	var bell: Bell = _hanging_bell()
	var body: Node3D = _body_of(bell)
	var clapper: Node3D = body.get_node("Clapper") as Node3D
	var rest: Vector2 = Vector2(body.rotation.x, clapper.rotation.x)
	assert_eq(rest.x, 0.0)
	assert_false(bell.is_physics_processing(), "it costs nothing while it hangs still")
	QuestState.ring_bell()
	var widest: float = 0.0
	var time_s: float = 0.0
	var before: float = 0.0
	while bell.is_physics_processing() and time_s < 60.0:
		_advance(bell, TICK_S)
		time_s += TICK_S
		assert_almost_eq(body.rotation.x, before, 0.03, "without a jump at %.2f s" % time_s)
		before = body.rotation.x
		widest = maxf(widest, absf(before))
	assert_between(rad_to_deg(widest), 8.0, 20.0, "it is seen to swing")
	assert_between(time_s, BALANCE.bell_mask_s, 30.0, "then it comes to rest")
	assert_almost_eq(Vector2(body.rotation.x, clapper.rotation.x), rest, Vector2.ONE * 0.0001)


## The three rings of the truth follow each other before the bell has come to rest, and at the
## end of the hall a player can ring whenever they like.
func test_a_ring_while_it_still_swings_goes_on_from_there() -> void:
	for pause_s: float in [0.1, 0.4, 0.75, 1.5, 2.2, 5.3, 11.0, 17.5]:
		var bell: Bell = _hanging_bell()
		var body: Node3D = _body_of(bell)
		QuestState.ring_bell()
		for i: int in roundi(pause_s / TICK_S):
			_advance(bell, TICK_S)
		var before: float = body.rotation.x
		QuestState.ring_bell()
		assert_almost_eq(body.rotation.x, before, 0.0001, "no jump after %.2f s" % pause_s)
		assert_lt(_clapper_gap(bell), TOUCH_M, "and a blow at once")
		var widest: float = 0.0
		var fastest: float = 0.0
		for i: int in roundi(5.0 / TICK_S):
			_advance(bell, TICK_S)
			widest = maxf(widest, absf(body.rotation.x))
			fastest = maxf(fastest, absf(body.rotation.x - before))
			before = body.rotation.x
		assert_lt(rad_to_deg(widest), 20.0, "after %.2f s" % pause_s)
		assert_lt(fastest, 0.03, "after %.2f s" % pause_s)
		QuestState.bell_rang.disconnect(bell._on_bell_rang)


func test_a_short_ring_has_no_blow_that_is_not_heard() -> void:
	var bell: Bell = _hanging_bell()
	QuestState.bell_rang.emit(3.0)
	var gaps: Dictionary[float, float] = {}
	var time_s: float = 0.0
	while time_s < 10.0:
		_advance(bell, TICK_S)
		time_s += TICK_S
		gaps[time_s] = _clapper_gap(bell)
	assert_lt(_least(gaps, 1.4, 1.6), TOUCH_M, "the second blow is still loud")
	assert_gt(_least(gaps, 1.9, 10.0), 0.02, "the sound was gone before the third")


## Whoever leaves for the menu during a ring takes the bell away while it moves.
func test_it_can_go_away_while_it_rings() -> void:
	var bell: Bell = BELL.instantiate()
	add_child(bell)
	QuestState.ring_bell()
	_advance(bell, TICK_S)
	bell.free()
	await wait_physics_frames(2)
	assert_engine_error_count(0)


## It hangs over the way through the room and between the timbers of the ceiling.
func test_it_swings_clear_of_heads_and_timbers() -> void:
	var bell: Bell = _hanging_bell()
	var body: MeshInstance3D = _body_of(bell)
	var room: Node = add_child_autofree((load("res://level/zones/zone_4_bell_room.tscn") as PackedScene).instantiate())
	var ceiling: TriangleMesh = (room.find_child("Ceiling*", true, false) as MeshInstance3D).mesh.generate_triangle_mesh()
	var points: PackedVector3Array = _outline(body)
	assert_gt(points.size(), 100)
	QuestState.ring_bell()
	var lowest: float = INF
	var struck: PackedStringArray = PackedStringArray()
	var last: PackedVector3Array = body.global_transform * points
	for i: int in 100:
		_advance(bell, 0.06)
		var now: PackedVector3Array = body.global_transform * points
		for k: int in now.size():
			lowest = minf(lowest, now[k].y)
			# What turns into a timber crosses its surface on the way.
			if not now[k].is_equal_approx(last[k]) and not ceiling.intersect_segment(last[k], now[k]).is_empty():
				struck.append("%.2f s at %s" % [i * 0.06, now[k]])
		last = now
	assert_gt(lowest, FLOOR_Y + 2.2)
	assert_eq(struck.size(), 0, ", ".join(struck.slice(0, 5)))


func test_the_cable_goes_from_the_bell_to_the_hole_in_the_wall() -> void:
	var bell: Bell = _hanging_bell()
	var cable: MeshInstance3D = bell.get_node("Model/Bell/PullCable") as MeshInstance3D
	var pin: Node3D = _body_of(bell).get_node("CablePin") as Node3D
	var hole: Node3D = bell.get_node("Model/Bell/CableHole") as Node3D
	QuestState.ring_bell()
	for i: int in 40:
		_advance(bell, 0.1)
		assert_almost_eq(cable.global_position, pin.global_position, Vector3.ONE * 0.001)
		var way: Vector3 = hole.global_position - pin.global_position
		assert_almost_eq((-cable.global_basis.z).angle_to(way), 0.0, 0.002)
		assert_gt(-cable.mesh.get_aabb().position.z, way.length(), "long enough to end inside the wall")


## The bell without the clock of the engine.
func _hanging_bell() -> Bell:
	return add_child_autofree(BELL.instantiate()) as Bell


func _advance(bell: Bell, delta: float) -> void:
	if bell.is_physics_processing():
		bell._physics_process(delta)


func _body_of(bell: Bell) -> MeshInstance3D:
	return bell.get_node("Model/Bell/BronzeBell") as MeshInstance3D


## The way from the ball of the clapper to the wall of the bell, in the model as it is seen.
func _clapper_gap(bell: Bell) -> float:
	var body: MeshInstance3D = _body_of(bell)
	var clapper: MeshInstance3D = body.get_node("Clapper") as MeshInstance3D
	if _wall == null:
		_wall = _wall_of(body)
		# The upper end hangs in its staple and always touches it. Only the ball is meant to hit.
		var hangs_to: float = clapper.mesh.get_aabb().position.y
		for corner: Vector3 in clapper.mesh.get_faces():
			if corner.y < hangs_to * 0.6:
				_ball.append(corner)
	assert(not _ball.is_empty())
	var nearest: float = 1.0
	# The clapper hits toward the door.
	for i: int in range(0, _ball.size(), 7):
		var from: Vector3 = clapper.transform * _ball[i]
		var hit: Dictionary = _wall.intersect_ray(from, Vector3.FORWARD)
		if not hit.is_empty():
			nearest = minf(nearest, from.distance_to(hit["position"] as Vector3))
	return nearest


## The cast body of the bell with its worn place, without the staple, the chain and the headstock.
func _wall_of(body: MeshInstance3D) -> TriangleMesh:
	var corners: PackedVector3Array = PackedVector3Array()
	for i: int in body.mesh.get_surface_count():
		if not body.mesh.surface_get_material(i).resource_name in ["zone_4_bronze", "brass"]:
			continue
		var arrays: Array = body.mesh.surface_get_arrays(i)
		for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			corners.append((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[index])
	var wall: TriangleMesh = TriangleMesh.new()
	assert_true(wall.create_from_faces(corners), "the bell has a wall")
	return wall


func _least(gaps: Dictionary[float, float], from_s: float, to_s: float) -> float:
	var least: float = INF
	for time_s: float in gaps:
		if time_s >= from_s and time_s <= to_s:
			least = minf(least, gaps[time_s])
	return least


## Every twentieth corner of the bell without its clapper.
func _outline(body: MeshInstance3D) -> PackedVector3Array:
	var faces: PackedVector3Array = body.mesh.get_faces()
	var result: PackedVector3Array = PackedVector3Array()
	for i: int in range(0, faces.size(), 61):
		result.append(faces[i])
	return result


func _sound_of(bell: Node) -> AudioStreamPlayer3D:
	return bell.get_node("Sound") as AudioStreamPlayer3D


func _loudness(sound: AudioStreamPlayer3D, distance_m: float) -> float:
	return minf(sound.volume_db + linear_to_db(sound.unit_size / distance_m), sound.max_db)
