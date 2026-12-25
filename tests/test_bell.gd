extends GutTest
## The sound of the bell: the right sound at the right place, and set so that it is heard
## through the whole level. What is heard cannot be tested without a sound card.

const BALANCE: Balance = preload("res://data/balance.tres")
const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const BELL: PackedScene = preload("res://level/bell.tscn")

var _stream: AudioStreamWAV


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


func _sound_of(bell: Node) -> AudioStreamPlayer3D:
	return bell.get_node("Sound") as AudioStreamPlayer3D


func _loudness(sound: AudioStreamPlayer3D, distance_m: float) -> float:
	return minf(sound.volume_db + linear_to_db(sound.unit_size / distance_m), sound.max_db)
