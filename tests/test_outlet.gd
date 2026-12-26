extends GutTest
## The canal leaves the station through the outlet in the side wall of zone 2: the current of the
## water turns aside into it, and what is heard there follows the water, the guard and the bell.
## The mouth itself is checked by test_zone_2_look.gd.

const BALANCE: Balance = preload("res://data/balance.tres")
const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const SURFACE: PackedScene = preload("res://level/water_surface.tscn")
const SOUND: PackedScene = preload("res://level/outlet_sound.tscn")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const RATE: int = 44100
const TICK_S: float = 1.0 / 60.0
## The face of the wall at x < 0, the middle of the mouth and half its width.
const WALL_X: float = -3.0
const MOUTH_Z: float = 33.7
const MOUTH_HALF: float = 1.1
const END_WALL_Z: float = 36.5
## The heroine's ears at the guard, and where he stands.
const EAR: Vector3 = Vector3(0.0, 1.95, 31.2)
const GUARD: Vector3 = Vector3(1.5, 1.9, 30.55)
## What test_voice_player.gd and tools/sounds/README.md say of a voice in its loud parts.
const VOICE_DB: float = -18.0

var _table: Image
## The first corner of the table, x and z, and corners in a metre.
var _corner: Vector3


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WORKING)


func after_each() -> void:
	VoicePlayer.break_off()
	WaterSystem.set_state_immediately(WORKING)
	WaterSystem.set_physics_process(true)


# --- The current --------------------------------------------------------------------------------


## The shader reads the table at the corners of the mesh, so each of its cells has to be one.
func test_the_table_lies_on_the_corners_of_the_mesh() -> void:
	var surface: MeshInstance3D = _read_table()
	var plane: PlaneMesh = surface.mesh as PlaneMesh
	var step: Vector2 = plane.size / Vector2(plane.subdivide_width + 1, plane.subdivide_depth + 1)
	assert_almost_eq(step, Vector2.ONE / _corner.z, Vector2.ONE * 0.0001, "metres between two corners")
	var first: Vector2 = Vector2(plane.center_offset.x, plane.center_offset.z) - plane.size / 2.0
	var cell: Vector2 = (Vector2(_corner.x, _corner.y) - first) * _corner.z
	assert_almost_eq(cell, cell.round(), Vector2.ONE * 0.0001)
	var size: Vector2i = _parameter(surface, &"outlet_size")
	assert_eq(_table.get_size(), Vector2i(size.x * 2, size.y))
	assert_almost_eq(_corner.x + (size.x - 1) / _corner.z, -WALL_X, 0.0001, "up to the other wall")
	assert_gte(_corner.y + (size.y - 1) / _corner.z, END_WALL_Z, "up to the end of the canal")


## Where the table begins, the water runs straight on, as everywhere before it. So there is no seam.
func test_the_bend_begins_without_a_seam() -> void:
	_read_table()
	for x: float in [-2.5, -1.0, 0.0, 1.5, 3.0]:
		var place: Vector2 = Vector2(x, _corner.y)
		var line: Color = _line_at(place)
		assert_almost_eq(Vector2(line.r, line.g), Vector2.ZERO, Vector2.ONE * 0.001, "carried on at %s" % place)
		assert_almost_eq(Vector2(line.b, line.a), Vector2(0.0, 1.0), Vector2.ONE * 0.001, "straight on at %s" % place)
		assert_almost_eq(_look_at(place).r, 0.0, 0.001, "no lower at %s" % place)
		assert_almost_eq(_look_at(place).b, 1.0, 0.001, "as light at %s" % place)


## What floats on any place of the canal ends in the drain, and none of it at the wall below the
## entrance tunnel or in the bricked-up arch.
func test_whatever_floats_goes_into_the_outlet() -> void:
	_read_table()
	for start: int in 11:
		var place: Vector2 = Vector2(-2.6 + start * 0.52, 28.0)
		var went_in_at: float = NAN
		for step: int in 600:
			var line: Color = _line_at(place)
			place += Vector2(line.b, line.a).normalized() * 0.04
			if place.x < WALL_X:
				went_in_at = place.y
				break
			if place.y > END_WALL_Z or place.x > -WALL_X:
				break
		assert_almost_eq(went_in_at, MOUTH_Z, MOUTH_HALF + 0.1, "from x = %.2f it is at %s" % [-2.6 + start * 0.52, place])


func test_the_current_points_into_the_mouth() -> void:
	_read_table()
	for z: float in [33.0, 33.5, 34.0, 34.5]:
		var line: Color = _line_at(Vector2(WALL_X, z))
		assert_lt(line.b, -0.9, "between the jambs at z = %.1f" % z)
	# On both sides of the mouth it runs toward it.
	assert_gt(_line_at(Vector2(-2.5, 31.5)).a, 0.7, "from the hall")
	assert_lt(_line_at(Vector2(-2.5, 35.5)).a, -0.2, "back from the end wall")
	# And behind the bars it goes around the bend of the drain, the way the canal had.
	assert_gt(_line_at(Vector2(-6.0, 34.5)).a, 0.4)


## The lines of the current lie closer and closer together toward the mouth: what the canal carries
## beside each other over its whole width has to go through between the jambs.
func test_the_water_of_the_whole_canal_is_drawn_together() -> void:
	_read_table()
	var before: float = INF
	for z: float in [32.5, 33.0, 33.5, 34.0, 34.5, 35.0]:
		var line_x: float = WALL_X + _line_at(Vector2(WALL_X, z)).r
		assert_between(line_x, -3.3, 3.3, "a line of the canal at z = %.1f" % z)
		if is_finite(before):
			assert_gt(line_x, before, "each of them farther from this wall, at z = %.1f" % z)
		before = line_x
	assert_gt(before, 1.5, "beside the far jamb is the water of the other side")


func test_foam_gathers_at_the_bars_and_the_drain_is_dark() -> void:
	_read_table()
	var bars: Color = _look_at(Vector2(WALL_X, MOUTH_Z - 0.2))
	assert_gt(bars.g, 0.8, "foam")
	assert_lt(_look_at(Vector2(-0.5, MOUTH_Z)).g, 0.05, "no foam below the deck")
	assert_gt(bars.b, 1.4, "pale from air")
	assert_lt(_look_at(Vector2(-6.5, 35.5)).b, 0.3 * bars.b, "dark behind the bend")
	assert_almost_eq(_look_at(Vector2(-2.0, 31.0)).a, 0.0, 0.05, "the way to it is not")


## The shader draws the eddy only where the water is calm, so a part of it elsewhere would be cut off.
func test_the_eddy_turns_in_the_corner_beside_the_outlet() -> void:
	var eddy: Vector4 = _parameter(_read_table(), &"outlet_eddy")
	assert_gt(eddy.x - eddy.z, WALL_X - 0.05, "in the canal")
	assert_lt(eddy.y + eddy.z, END_WALL_Z, "before the end wall")
	assert_gt(eddy.y - eddy.z, MOUTH_Z + 0.8, "beside the mouth, not in front of it")
	assert_lt(eddy.x + eddy.z, -1.2, "not below the deck")
	assert_between(eddy.w, 0.02, 0.12, "turns in a second")
	for turn: int in 24:
		var edge: Vector2 = Vector2(eddy.x, eddy.y) + Vector2.from_angle(turn * TAU / 24.0) * eddy.z
		assert_gt(_look_at(edge).a, 0.02, "calm at its edge, %s" % edge)
	assert_gt(_look_at(Vector2(eddy.x, eddy.y)).a, 0.8, "calm in the middle")
	assert_lt(_look_at(Vector2(WALL_X, MOUTH_Z)).a, 0.05, "but not in the mouth")


## The surface drops a little into the drain, but never by more than a swimmer or the ground under a
## drought would notice.
func test_the_water_drops_into_the_drain() -> void:
	_read_table()
	for row: int in _table.get_height():
		var last: float = 0.0
		for column: int in range(_table.get_width() / 2 - 1, -1, -1):
			var drop: float = _table.get_pixel(column * 2 + 1, row).r
			assert_between(drop, 0.0, 0.14)
			if column * 0.5 + _corner.x >= WALL_X:
				assert_gte(drop, last - 0.0001, "lower and lower toward the mouth")
				last = drop
	assert_gt(_look_at(Vector2(-4.0, MOUTH_Z)).r, _look_at(Vector2(-2.0, MOUTH_Z)).r + 0.05)


# --- The sound ----------------------------------------------------------------------------------


func test_it_sounds_at_the_bars() -> void:
	var level: Node3D = add_child_autofree(LEVEL.instantiate())
	var sounds: Array[Node] = level.find_children("*", "OutletSound", true, false)
	assert_eq(sounds.size(), 1)
	var player: AudioStreamPlayer3D = _player_of(sounds[0])
	assert_true(player.playing)
	assert_eq(player.bus, &"World", "with the echo of the place, and dull under water")
	assert_almost_eq(player.global_position, Vector3(WALL_X - 0.2, 0.0, MOUTH_Z), Vector3.ONE * 0.01)
	var file: AudioStreamWAV = player.stream as AudioStreamWAV
	assert_eq(file.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_gt(file.get_length() / player.pitch_scale, 11.0, "seconds of a round")


## A thin stream sounds weaker and higher, and what is left of it below a surge weak and dull.
func test_the_sound_follows_the_state_of_the_water() -> void:
	var player: AudioStreamPlayer3D = _player_of(_add_sound())
	var loudness: Dictionary[WaterSystem.State, float] = {}
	var pitch: Dictionary[WaterSystem.State, float] = {}
	for state: WaterSystem.State in [WORKING, DROUGHT, SURGE]:
		WaterSystem.set_state_immediately(state)
		loudness[state] = player.volume_db
		pitch[state] = player.pitch_scale
		assert_true(player.playing, "it goes on")
	assert_lt(loudness[DROUGHT], loudness[WORKING] - 3.0)
	assert_lt(loudness[SURGE], loudness[DROUGHT] - 2.0)
	assert_gt(pitch[DROUGHT], pitch[WORKING] * 1.2)
	assert_lt(pitch[SURGE], pitch[WORKING] * 0.8)


func test_it_changes_smoothly_with_the_height_and_stays_at_the_mouth() -> void:
	var player: AudioStreamPlayer3D = _player_of(_add_sound())
	for state: WaterSystem.State in [SURGE, DROUGHT, WORKING]:
		WaterSystem.request_state(state)
		while WaterSystem.is_moving():
			var volume_db: float = player.volume_db
			var pitch: float = player.pitch_scale
			WaterSystem.advance(0.1)
			assert_almost_eq(player.volume_db, volume_db, 0.2)
			assert_almost_eq(player.pitch_scale, pitch, 0.01)
			assert_almost_eq(player.global_position.y, minf(WaterSystem.get_height(), 2.1), 0.001)


## The guard explains at the footbridge what she has to do.
func test_it_steps_back_while_somebody_speaks() -> void:
	var sound: OutletSound = _add_sound()
	var player: AudioStreamPlayer3D = _player_of(sound)
	var full_db: float = player.volume_db
	VoicePlayer.play(&"guard_story_01", sound)
	assert_true(VoicePlayer.is_talking())
	sound._physics_process(TICK_S)
	assert_between(player.volume_db, full_db - 1.0, full_db - 0.01, "not at once")
	for _tick: int in 60:
		sound._physics_process(TICK_S)
	assert_almost_eq(player.volume_db, full_db - 6.0, 0.01)
	WaterSystem.set_state_immediately(DROUGHT)
	assert_lt(player.volume_db, full_db - 6.0 - 3.0, "and still follows the water")
	WaterSystem.set_state_immediately(WORKING)
	VoicePlayer.break_off()
	for _tick: int in 60:
		sound._physics_process(TICK_S)
	assert_almost_eq(player.volume_db, full_db, 0.01, "and comes back")


## By the rules of the engine: 6 dB less with each doubling of the distance beyond unit_size, never
## more than max_db, and an even fall to nothing at max_distance.
func test_it_covers_neither_the_guard_nor_the_bell_nor_her_steps() -> void:
	var level: Node3D = add_child_autofree(LEVEL.instantiate())
	var sound: OutletSound = level.find_children("*", "OutletSound", true, false)[0]
	var player: AudioStreamPlayer3D = _player_of(sound)
	var file_db: float = _strength_db(player.stream as AudioStreamWAV, 0.0, player.stream.get_length())
	var story: AudioStreamPlayer3D = autofree(VoicePlayer.PARTS.instantiate()).get_node("StorySound")
	var voice_db: float = VOICE_DB + minf(story.volume_db + linear_to_db(story.unit_size / GUARD.distance_to(EAR)), story.max_db)
	var at_guard_db: float = file_db + _loudness(player, EAR)
	gut.p("at the guard %.1f dB, beside his voice with %.1f dB" % [at_guard_db, voice_db])
	assert_lt(at_guard_db + sound.under_voices_db, voice_db - 20.0, "his voice")
	# From every place on the deck, also right at the outlet.
	var bell: AudioStreamPlayer3D = level.find_children("*", "Bell", true, false)[0].get_node("Sound")
	var rings: AudioStreamWAV = Sounds.of(&"bell")
	var ring_db: float = 0.0
	for second: int in int(BALANCE.bell_mask_s):
		ring_db = minf(ring_db, _strength_db(rings, second, second + 1.0))
	var step_db: float = PlayerSteps.LOUDNESS_DB[PlayerSteps.STEP] + _strength_db(_first_of(&"step_wood"), 0.0, 0.1)
	for z: float in [27.0, 30.0, 33.5, 36.0]:
		var ear: Vector3 = Vector3(-1.1, 1.95, z)
		var heard_db: float = file_db + _loudness(player, ear)
		assert_lt(heard_db, ring_db + _loudness(bell, ear) - 15.0, "the bell, at z = %.1f" % z)
		assert_lt(heard_db, step_db - 3.0, "her steps, at z = %.1f" % z)
	# But it is heard there, over the canal itself.
	var canal: AudioStreamPlayer3D = level.get_node("Ambience/Water/Canal1")
	var canal_db: float = _strength_db(canal.stream as AudioStreamWAV, 0.0, canal.stream.get_length()) + canal.volume_db
	assert_gt(file_db + _loudness(player, Vector3(-1.1, 1.95, MOUTH_Z)), canal_db + 3.0, "at the outlet")


func test_the_water_goes_on_when_the_level_has_left() -> void:
	var sound: OutletSound = SOUND.instantiate()
	add_child(sound)
	remove_child(sound)
	WaterSystem.set_state_immediately(DROUGHT)
	assert_almost_eq(_player_of(sound).pitch_scale, 0.5, 0.001, "it no longer listens")
	sound.free()


# --- Help ---------------------------------------------------------------------------------------


func _read_table() -> MeshInstance3D:
	var surface: MeshInstance3D = SURFACE.instantiate()
	add_child_autofree(surface)
	_table = (_parameter(surface, &"outlet_current") as Texture2D).get_image()
	_corner = _parameter(surface, &"outlet_corner")
	return surface


func _parameter(surface: MeshInstance3D, parameter: StringName) -> Variant:
	return (surface.material_override as ShaderMaterial).get_shader_parameter(parameter)


## How far the line of the water here lies beside it, x and z, and the direction of the water, x and z.
func _line_at(place: Vector2) -> Color:
	return _between_corners(place, 0)


## How far the water drops here, its foam, its light, and how calm it is.
func _look_at(place: Vector2) -> Color:
	return _between_corners(place, 1)


func _between_corners(place: Vector2, texel: int) -> Color:
	var at: Vector2 = (place - Vector2(_corner.x, _corner.y)) * _corner.z
	var last: Vector2 = Vector2(_table.get_width() / 2.0 - 1.0, _table.get_height() - 1.0)
	at = at.clamp(Vector2.ZERO, last)
	var low: Vector2i = Vector2i(at.min(last - Vector2.ONE))
	var part: Vector2 = at - Vector2(low)
	var upper: Color = _table.get_pixel(low.x * 2 + texel, low.y).lerp(_table.get_pixel(low.x * 2 + 2 + texel, low.y), part.x)
	var lower: Color = _table.get_pixel(low.x * 2 + texel, low.y + 1).lerp(_table.get_pixel(low.x * 2 + 2 + texel, low.y + 1), part.x)
	return upper.lerp(lower, part.y)


func _add_sound() -> OutletSound:
	var sound: OutletSound = SOUND.instantiate()
	add_child_autofree(sound)
	return sound


func _player_of(sound: Node) -> AudioStreamPlayer3D:
	return sound.get_node("Sound")


func _loudness(sound: AudioStreamPlayer3D, ear: Vector3) -> float:
	var metres: float = sound.global_position.distance_to(ear)
	var fall_db: float = linear_to_db(1.0 - metres / sound.max_distance) if sound.max_distance > 0.0 else 0.0
	return minf(sound.volume_db + linear_to_db(sound.unit_size / metres), sound.max_db) + fall_db


func _first_of(name: StringName) -> AudioStreamWAV:
	return (Sounds.of(name) as AudioStreamRandomizer).get_stream(0) as AudioStreamWAV


func _strength_db(file: AudioStreamWAV, from_s: float, to_s: float) -> float:
	var data: PackedByteArray = file.data
	var sum: float = 0.0
	var last: int = mini(int(to_s * RATE), data.size() / 2)
	for at: int in range(int(from_s * RATE), last):
		var value: float = data.decode_s16(at * 2) / 32768.0
		sum += value * value
	return linear_to_db(sqrt(sum / (last - int(from_s * RATE))))
