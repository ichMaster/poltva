extends GutTest
## The sounds that never stop: the files are clean, long enough and without a rhythm, they stay
## below what the player has to hear, and in the level they follow the water, the people and the
## place. What is heard cannot be tested without a sound card, but the players do exist.

const BALANCE: Balance = preload("res://data/balance.tres")
const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const RATE: int = 44100
const PREFIX: String = "ambience_"
const LOOPS: Array[StringName] = [
	&"ambience_canal", &"ambience_trickle", &"ambience_rush", &"ambience_wind", &"ambience_rain",
	&"ambience_crowd", &"ambience_whispers",
]
## The single sounds with the number of their files.
const SINGLE: Dictionary[StringName, int] = {
	&"ambience_gurgle": 3, &"ambience_drop_water": 5, &"ambience_drop_stone": 4, &"ambience_call": 4,
	&"ambience_cough": 3, &"ambience_shuffle": 3, &"ambience_creak": 4, &"ambience_chain": 3,
	&"ambience_hammer": 2, &"ambience_pot": 3, &"ambience_paddle": 3,
}
## Eyes in each zone, by its number.
const EYES: Dictionary[int, Vector3] = {
	1: Vector3(0.0, 4.8, 94.0), 2: Vector3(0.0, 2.0, 32.0), 3: Vector3(5.0, 2.0, 4.0),
	4: Vector3(2.7, 7.3, 26.0), 5: Vector3(0.0, 0.2, -50.0), 6: Vector3(6.0, 4.7, -90.0),
	7: Vector3(2.7, 7.3, -45.0), WayBack.NUMBER: Vector3(-23.9, 7.8, -55.0),
}
const STEP_S: float = 0.1

static var _read: Dictionary[AudioStreamWAV, PackedFloat32Array] = {}
static var _means: Dictionary[AudioStreamWAV, float] = {}

var _level: Node3D
var _ambience: Ambience
var _camera: Camera3D
var _director: CrowdDirector


func before_each() -> void:
	seed(1893)
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WORKING)


func after_each() -> void:
	get_tree().paused = false
	WaterSystem.set_physics_process(true)
	WaterSystem.set_state_immediately(WORKING)


func after_all() -> void:
	_read.clear()
	_means.clear()


# --- The files ----------------------------------------------------------------------------------


func test_every_file_is_there_and_known() -> void:
	var known: PackedStringArray = PackedStringArray()
	var bytes: int = 0
	for name: StringName in LOOPS + SINGLE.keys():
		var files: Array[AudioStreamWAV] = _files(name)
		assert_eq(files.size(), SINGLE.get(name, 1), name)
		for file: AudioStreamWAV in files:
			known.append(file.resource_path)
			bytes += file.data.size()
			assert_eq(file.format, AudioStreamWAV.FORMAT_16_BITS, file.resource_path)
			assert_eq(file.mix_rate, RATE, file.resource_path)
			assert_false(file.stereo, "%s comes from a place" % file.resource_path)
	for file: String in DirAccess.get_files_at(Sounds.FOLDER):
		if file.begins_with(PREFIX) and file.ends_with(".wav"):
			assert_has(known, Sounds.FOLDER + file)
	assert_lt(bytes / 1048576.0, 8.0, "megabytes of all of them")


func test_single_sounds_are_clean() -> void:
	for name: StringName in SINGLE:
		for file: AudioStreamWAV in _files(name):
			var sound: PackedFloat32Array = _samples(file)
			assert_eq(file.loop_mode, AudioStreamWAV.LOOP_DISABLED, file.resource_path)
			# A drop is only a tick and a bubble. The echo comes from the zone and not from the file.
			var shortest_s: float = 0.05 if name.begins_with(PREFIX + "drop") else 0.2
			assert_between(file.get_length(), shortest_s, 1.3, file.resource_path)
			assert_eq(sound[0], 0.0, "begins in silence: %s" % file.resource_path)
			assert_lt(absf(sound[-1]), 0.0005, "ends in silence: %s" % file.resource_path)
			assert_between(linear_to_db(_peak(sound)), -30.0, -2.99, "peak of %s" % file.resource_path)


## Played by the engine itself for longer than one round.
func test_loops_go_on_without_a_click() -> void:
	for name: StringName in LOOPS:
		var file: AudioStreamWAV = Sounds.of(name)
		assert_eq(file.loop_mode, AudioStreamWAV.LOOP_FORWARD, name)
		var turn: int = file.loop_end - file.loop_begin
		var playback: AudioStreamPlayback = file.instantiate_playback()
		playback.start(float(turn - 4000) / RATE)
		var heard: PackedVector2Array = playback.mix_audio(RATE / AudioServer.get_mix_rate(), 8000)
		var around: float = 0.0
		var at_seam: float = 0.0
		for at: int in range(1, heard.size() - 1):
			# At a click the curve bends more sharply than anywhere near it.
			var bend: float = absf(heard[at + 1].x - 2.0 * heard[at].x + heard[at - 1].x)
			if absi(at - 4000) <= 8:
				at_seam = maxf(at_seam, bend)
			else:
				around = maxf(around, bend)
		assert_gt(around, 0.0, name)
		assert_lte(at_seam, around, "%s: where the end meets the start" % name)


## A stretch that comes back after some seconds, or an even beat, shows as a peak when the
## loudness over time is compared with itself a little later.
func test_loops_have_no_rhythm_and_are_long() -> void:
	var scene: Ambience = autofree((load("res://level/ambience.tscn") as PackedScene).instantiate())
	for player: AudioStreamPlayer3D in _players_of(scene):
		if player.stream != null:
			assert_gt(player.stream.get_length() / player.pitch_scale, 14.9, "seconds of a round of %s" % player.name)
	for title: String in ["Water/Canal1", "Water/Trickle1", "Water/Rush1", "Rain", "CrowdLeft", "WhispersUp"]:
		# In steps of a fiftieth of a second as it is played. A swell is like itself for up to a
		# second; what repeats sooner than that shows later as well.
		var player: AudioStreamPlayer3D = scene.get_node(title)
		var sound: PackedFloat32Array = _samples(player.stream as AudioStreamWAV)
		assert_lt(_likest_later(_loudness_over_time(sound, int(RATE * player.pitch_scale / 50.0)), 50), 0.35, title)
	var clock: PackedFloat32Array = PackedFloat32Array()
	for at: int in 13 * 40:
		clock.append(1.0 if at % 40 < 4 else 0.1)
	assert_gt(_likest_later(clock, 50), 0.9, "for comparison: the ticking of a clock")


## Bubbles and slaps stand out of water, a hiss does not: that is the difference between a brook
## and a radio without a station.
func test_water_is_no_noise() -> void:
	var noise: PackedFloat32Array = PackedFloat32Array()
	for at: int in 5 * RATE:
		noise.append(randfn(0.0, 0.1))
	var hiss: float = _spikes(noise)
	assert_between(hiss, 2.7, 3.3, "noise, for comparison")
	assert_gt(_spikes(_samples(_files(&"ambience_canal")[0])), 6.0, "canal")
	assert_gt(_spikes(_samples(_files(&"ambience_trickle")[0])), 6.0, "trickle")


# --- The loudness in the level --------------------------------------------------------------------


## Her own step when she walks is the measure: what she has to hear is as loud or louder.
func test_the_calm_level_is_quieter_than_a_step() -> void:
	_put_level()
	var step_db: float = PlayerSteps.LOUDNESS_DB[PlayerSteps.STEP] + _loudest_moment_db(_samples(_files(&"step_stone")[0]))
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		for zone: int in EYES:
			if state == SURGE and zone in [2, 5]:
				# Under water.
				continue
			_stand(EYES[zone], state)
			assert_lt(_loops_db(), step_db - 2.0, "zone %d, state %d" % [zone, state])


func test_nothing_covers_a_voice() -> void:
	_put_level()
	for state: WaterSystem.State in [DROUGHT, SURGE]:
		for zone: int in [3, 4, 6]:
			_stand(EYES[zone], WORKING)
			WaterSystem.request_state(state)
			var most: float = -80.0
			for step: int in 60:
				WaterSystem.advance(STEP_S)
				_ambience.update(STEP_S)
				most = maxf(most, _loops_db())
			assert_lt(most, -28.0, "a voice has -18 dB: zone %d, state %d" % [zone, state])


# --- Water --------------------------------------------------------------------------------------


func test_each_state_of_the_water_has_its_own_sound() -> void:
	_put_level()
	var sounds: Dictionary[WaterSystem.State, String] = {DROUGHT: "Trickle", WORKING: "Canal", SURGE: "Rush"}
	for state: WaterSystem.State in sounds:
		_stand(EYES[3], state)
		for player: AudioStreamPlayer3D in _ambience.get_node("Water").get_children():
			assert_eq(player.playing, player.name.begins_with(sounds[state]), "%s in state %d" % [player.name, state])


## UX.md: she hears a coming change by the water, wherever she is.
func test_a_change_is_heard_at_once_in_every_zone(zone: int = use_parameters([1, 2, 3, 4, 5, 6, 7])) -> void:
	_put_level()
	var change: AudioStreamPlayer3D = _ambience.get_node("Water/Change")
	for from: WaterSystem.State in [DROUGHT, WORKING]:
		_stand(EYES[zone], from)
		assert_false(change.playing, "while the water stands")
		var before: float = _loops_db()
		WaterSystem.request_state(SURGE)
		for step: int in 6:
			WaterSystem.advance(STEP_S)
			_ambience.update(STEP_S)
		assert_true(change.playing)
		assert_lt(change.global_position.distance_to(EYES[zone]), _ambience.change_within_m + 0.01)
		assert_gt(_loops_db(), before + 6.0, "after half a second, from state %d" % from)


## The engine itself brings the first update right after the signal, not at the next turn.
func test_the_level_reacts_in_the_next_step() -> void:
	_put_level()
	_stand(EYES[7], WORKING)
	_ambience.set_physics_process(true)
	_ambience._update_in_s = 5.0
	WaterSystem.request_state(SURGE)
	_ambience._physics_process(1.0 / 60.0)
	assert_true((_ambience.get_node("Water/Change") as AudioStreamPlayer3D).playing)


func test_the_roar_grows_with_the_speed_and_falling_water_is_quieter() -> void:
	_put_level()
	var up_fast: float = _roar_after(DROUGHT, SURGE)
	var up: float = _roar_after(WORKING, SURGE)
	var up_slowly: float = _roar_after(DROUGHT, WORKING)
	var down: float = _roar_after(SURGE, WORKING)
	assert_gt(up_fast, up + 0.5)
	assert_gt(up, up_slowly + 0.5)
	assert_gt(up_slowly, down + 1.0)
	assert_gt(down, -30.0, "but it is heard")


func test_the_roar_ends_when_the_water_stands() -> void:
	_put_level()
	_stand(EYES[3], WORKING)
	WaterSystem.request_state(SURGE)
	for step: int in ceili(BALANCE.water_transition_s / STEP_S) + 5:
		WaterSystem.advance(STEP_S)
		_ambience.update(STEP_S)
	assert_false(WaterSystem.is_moving())
	assert_true((_ambience.get_node("Water/Change") as AudioStreamPlayer3D).playing, "it dies away slowly")
	for step: int in 80:
		_ambience.update(STEP_S)
	assert_false((_ambience.get_node("Water/Change") as AudioStreamPlayer3D).playing)
	assert_true((_ambience.get_node("Water/Rush1") as AudioStreamPlayer3D).playing, "the surge rushes on")


## The table of the water in the script repeats sizes of the zones. Here they are compared.
func test_there_is_a_bed_under_all_water_that_is_heard() -> void:
	_put_level()
	await wait_physics_frames(2)
	var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
	var tables: Dictionary[Rect2, float] = Ambience.WATERS.duplicate()
	tables.merge(Ambience.SHAFT)
	for area: Rect2 in tables:
		# Things stand on the ground, and pools are deeper. Most of the places are right.
		var right: int = 0
		var all: int = 0
		for across: float in [0.1, 0.3, 0.5, 0.7, 0.9]:
			for along: float in [0.07, 0.21, 0.35, 0.49, 0.63, 0.77, 0.91]:
				var place: Vector2 = area.position + area.size * Vector2(across, along)
				var from: Vector3 = Vector3(place.x, tables[area] + 0.05, place.y)
				var ground: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.6, 1))
				all += 1
				right += 1 if not ground.is_empty() else 0
		assert_gt(right / float(all), 0.6, "ground at %.2f under %s" % [tables[area], area])
	for height: float in [0.5, 2.5]:
		_ambience._zone = 1
		var edge: Vector3 = _ambience._nearest_water(Vector3(0.0, 4.0, 95.0), height)
		var above: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(edge + Vector3.UP, edge + Vector3.DOWN, 1))
		assert_almost_eq((above["position"] as Vector3).y, height, 0.05, "the water ends on the slope of the tunnel")


## The players stay between her and the canal and glide along with her.
func test_the_water_goes_along_with_her() -> void:
	_put_level()
	_stand(Vector3(7.0, 2.0, 0.0), WORKING)
	var player: AudioStreamPlayer3D = _ambience.get_node("Water/Canal1")
	assert_lt(player.global_position.x, 5.0, "the canal is on her left")
	var last: Vector3 = player.global_position
	for step: int in 100:
		_camera.global_position.z -= 0.4
		_ambience.update(STEP_S)
		assert_lt(player.global_position.distance_to(last), 2.0, "no jump")
		last = player.global_position
	assert_lt(player.global_position.distance_to(_camera.global_position), 13.0)
	assert_false(is_nan(last.x))


# --- What comes from above ------------------------------------------------------------------------


## Also for the camera of the introduction, which may stand where she never gets.
func test_rain_and_wind_are_heard_at_the_grate_only() -> void:
	_put_level()
	for place: Vector3 in [EYES[1], Vector3(0.0, 4.6, 97.05), Vector3(0.0, 7.5, 99.0)]:
		_stand(place, WORKING)
		for title: String in ["Wind", "Rain"]:
			assert_true((_ambience.get_node(title) as AudioStreamPlayer3D).playing, "%s at %s" % [title, place])
	for zone: int in range(3, 8):
		_stand(EYES[zone], WORKING)
		for title: String in ["Wind", "Rain"]:
			assert_false((_ambience.get_node(title) as AudioStreamPlayer3D).playing, "%s in zone %d" % [title, zone])


func test_a_place_in_no_zone_sounds_like_the_nearest_one() -> void:
	_put_level()
	_stand(EYES[6], WORKING)
	_stand(Vector3(0.0, 2.0, 25.5), WORKING)
	assert_eq(Zone.number_at(get_tree(), Vector3(0.0, 2.0, 25.5)), 0, "in the arch between the hall and the footbridge")
	assert_eq(_ambience._zone, 2)
	assert_true(_murmurs(), "and not like the sluice, where she was before")


# --- Drops --------------------------------------------------------------------------------------


func test_drops_fall_by_chance_on_what_is_there() -> void:
	_put_level()
	await wait_physics_frames(2)
	for zone: int in [1, 5, 7]:
		_stand(EYES[zone], WORKING if zone != 5 else DROUGHT)
		var times: PackedFloat32Array = PackedFloat32Array()
		var kinds: Dictionary[StringName, int] = {}
		for step: int in 1200:
			_ambience.update(STEP_S)
			for single: AudioStreamPlayer3D in _take_singles():
				for kind: StringName in [&"ambience_drop_water", &"ambience_drop_stone"]:
					if single.stream == Sounds.of(kind):
						kinds[kind] = kinds.get(kind, 0) + 1
						times.append(step * STEP_S)
		assert_eq(kinds.size(), 2, "zone %d: into water and on stone" % zone)
		assert_between(times.size(), 40, 200, "drops in two minutes in zone %d" % zone)
		var gaps: PackedFloat32Array = PackedFloat32Array()
		for at: int in range(1, times.size()):
			gaps.append(times[at] - times[at - 1])
		assert_gt(_spread(gaps) / _mean(gaps), 0.6, "no rhythm in zone %d: chance has 1, a clock 0" % zone)


func test_a_drop_into_the_canal_sounds_on_its_surface() -> void:
	_put_level()
	await wait_physics_frames(2)
	_stand(Vector3(0.0, 1.2, 8.0), WORKING)
	var hits: int = 0
	for step: int in 2000:
		_ambience._let_drops_fall(STEP_S)
		for single: AudioStreamPlayer3D in _take_singles():
			assert_gte(single.global_position.y, -0.001, "nothing sounds below the water")
			if single.global_position.y < 0.01:
				assert_eq(single.stream, Sounds.of(&"ambience_drop_water"))
				hits += 1
	assert_gt(hits, 5)


# --- The station ----------------------------------------------------------------------------------


func test_the_murmur_ends_when_somebody_sees_a_weapon_and_comes_back_slowly() -> void:
	_put_level()
	_stand(EYES[3], WORKING)
	var resident: Resident = _director.get_residents()[0]
	assert_true(_murmurs())
	resident.mood = Resident.Mood.HUSHED
	var shuffles: int = 0
	for step: int in 8:
		_ambience.update(STEP_S)
	assert_false(_murmurs(), "silence within a second")
	for step: int in 200:
		_ambience.update(STEP_S)
		for single: AudioStreamPlayer3D in _take_singles():
			assert_does_not_have([&"ambience_cough", &"ambience_pot", &"ambience_hammer", &"ambience_call"].map(Sounds.of), single.stream)
			shuffles += 1 if single.stream == Sounds.of(&"ambience_shuffle") else 0
	assert_gt(shuffles, 5, "but they step back")
	resident.mood = Resident.Mood.ROUTINE
	_ambience.update(STEP_S)
	var crowd: Ambience.Loop = _ambience._crowd[0]
	assert_true(_murmurs())
	assert_lt(crowd.share, 0.1, "one after another")
	for step: int in 60:
		_ambience.update(STEP_S)
	assert_gt(crowd.share, 0.5)


## The whole way: the player draws her weapon beside a resident, the crowd sees it, the murmur ends.
func test_the_crowd_and_the_murmur_fall_silent_together() -> void:
	_put_level()
	_stand(EYES[3], WORKING)
	_director.set_physics_process(true)
	_ambience.set_physics_process(true)
	var awake: Array[Resident] = _director.get_residents().filter(func(who: Resident) -> bool: return not who.is_hidden)
	var player: Target = Target.new()
	player.is_player = true
	_level.add_child(player)
	player.global_position = awake[0].get_position() + Vector3(0.0, 0.0, 1.2)
	player.eyes = player.global_position + Vector3.UP * 1.6
	await wait_physics_frames(5)
	assert_true(_murmurs())
	player.holds_weapon = true
	await wait_physics_frames(60)
	assert_true(_director.get_residents().any(func(who: Resident) -> bool: return who.mood == Resident.Mood.HUSHED))
	assert_false(_murmurs())


## One after the other sees that the water runs away, and with them the talk and the work end.
func test_the_station_falls_silent_while_everybody_looks_at_the_water() -> void:
	_put_level()
	_stand(EYES[3], WORKING)
	var usual: float = _ambience.get_murmur()
	var awake: Array[Resident] = _director.get_residents().filter(func(who: Resident) -> bool: return not who.is_hidden)
	var before: float = usual
	for share: float in [0.4, 0.6, 1.0]:
		for resident: Resident in awake.slice(0, roundi(awake.size() * share)):
			resident.mood = Resident.Mood.LOOKING
			resident.wait_s = 0.0
		_ambience._ask_residents()
		assert_lt(_ambience.get_murmur(), before, "%d of 100 look" % roundi(share * 100.0))
		before = _ambience.get_murmur()
	assert_eq(before, 0.0)
	for step: int in 50:
		_ambience.update(STEP_S)
	assert_false(_murmurs())
	_take_singles()
	for step: int in 200:
		_ambience.update(STEP_S)
		for single: AudioStreamPlayer3D in _take_singles():
			assert_does_not_have([&"ambience_cough", &"ambience_pot", &"ambience_hammer", &"ambience_call"].map(Sounds.of), single.stream)
	for resident: Resident in awake.slice(1):
		resident.mood = Resident.Mood.ROUTINE
	_ambience._ask_residents()
	assert_almost_eq(_ambience.get_murmur(), usual, 0.001, "one who looks down changes nothing")


func test_the_station_is_quieter_in_a_drought() -> void:
	_put_level()
	_stand(EYES[3], WORKING)
	var usual: float = _ambience.get_murmur()
	_stand(EYES[3], WaterSystem.State.DROUGHT)
	assert_between(_ambience.get_murmur(), 0.3 * usual, 0.6 * usual)


func test_a_murmur_of_whispers_rises_stays_and_fades() -> void:
	_put_level()
	_stand(EYES[3], WORKING)
	var up: AudioStreamPlayer3D = _ambience.get_node("WhispersUp")
	var down: AudioStreamPlayer3D = _ambience.get_node("WhispersDown")
	assert_false(up.playing or down.playing)
	var whispers: Whispers = _director.get_node("Whispers")
	whispers._is_going_on = true
	_ambience._ask_residents()
	var loop: Ambience.Loop = _ambience._whispers[0]
	_hear_for(_ambience.whispers_rise_s * 0.5)
	assert_true(up.playing and down.playing)
	assert_between(loop.share, 0.3, 0.7, "it rises")
	_hear_for(_ambience.whispers_rise_s)
	assert_eq(loop.share, 1.0)
	assert_gt(up.global_position.z, EYES[3].z, "on both sides of her")
	assert_lt(down.global_position.z, EYES[3].z)
	QuestState.ring_bell()
	_hear_for(1.0)
	assert_false(up.playing, "the bell silences them")
	_ambience._physics_process(BALANCE.bell_mask_s)
	_hear_for(_ambience.whispers_rise_s + 1.0)
	assert_true(up.playing)
	whispers._is_going_on = false
	_ambience._ask_residents()
	_hear_for(_ambience.whispers_fade_s * 0.5)
	assert_between(loop.share, 0.3, 0.7, "it fades")
	_hear_for(_ambience.whispers_fade_s)
	assert_false(up.playing or down.playing)


func test_the_bell_silences_everybody_for_as_long_as_it_rings() -> void:
	_put_level()
	_stand(EYES[3], WORKING)
	QuestState.ring_bell()
	for step: int in 8:
		_ambience.update(STEP_S)
	assert_false(_murmurs())
	_ambience._physics_process(BALANCE.bell_mask_s - 0.5)
	assert_eq(_ambience.get_murmur(), 0.0, "still")
	_ambience._physics_process(0.6)
	assert_gt(_ambience.get_murmur(), 0.0, "then they talk again")


func test_an_alarm_is_louder_than_work_and_sleep_is_quieter() -> void:
	_put_level()
	_stand(EYES[3], WORKING)
	var work: float = _ambience.get_murmur()
	for resident: Resident in _director.get_residents():
		resident.is_hidden = true
	_ambience._ask_residents()
	assert_lt(_ambience.get_murmur(), 0.5 * work)
	assert_gt(_ambience.get_murmur(), 0.0, "somebody is always awake")
	for resident: Resident in _director.get_residents():
		resident.is_hidden = false
		resident.mood = Resident.Mood.FLEEING
	_ambience._ask_residents()
	assert_gt(_ambience.get_murmur(), 1.3 * work)
	var calls: int = 0
	for step: int in 150:
		_ambience.update(STEP_S)
		for single: AudioStreamPlayer3D in _take_singles():
			calls += 1 if single.stream == Sounds.of(&"ambience_call") else 0
	assert_gt(calls, 3)


func test_the_station_is_not_heard_behind_the_brickwork_of_the_sluice() -> void:
	_put_level()
	_stand(EYES[6], WORKING)
	assert_lt((_ambience.get_node("CrowdLeft") as AudioStreamPlayer3D).volume_db, -60.0)
	for step: int in 300:
		_ambience.update(STEP_S)
		for single: AudioStreamPlayer3D in _take_singles():
			assert_does_not_have([&"ambience_cough", &"ambience_pot", &"ambience_creak", &"ambience_chain"].map(Sounds.of), single.stream)


## Close to the thin brickwork the hall behind it is heard, muffled. With the first bricks it gets clearer and
## louder, and in the hall itself nothing sounds from there.
func test_the_hall_is_heard_through_the_thin_brickwork() -> void:
	_put_level()
	var brickwork: ThinBrickwork = _level.find_child("ThinBrickwork", true, false)
	var people: AudioStreamPlayer3D = _ambience.get_node("BehindBrickwork/People")
	var water: AudioStreamPlayer3D = _ambience.get_node("BehindBrickwork/Water")
	_stand(Vector3(-7.4, 4.7, -20.0), WORKING)
	for player: AudioStreamPlayer3D in [people, water] as Array[AudioStreamPlayer3D]:
		assert_false(player.playing, "%s from the hall" % player.name)
	_stand(Vector3(-7.4, 4.7, -23.4), WORKING)
	var muffled: Dictionary[AudioStreamPlayer3D, float] = {}
	for player: AudioStreamPlayer3D in [people, water] as Array[AudioStreamPlayer3D]:
		assert_true(player.playing, player.name)
		assert_gt(player.volume_db, -30.0, player.name)
		assert_lt(player.attenuation_filter_db, -20.0, "%s is muffled" % player.name)
		assert_almost_eq(player.global_position, Vector3(-7.4, 4.3, -22.5), Vector3.ONE * 0.2)
		assert_lt(player.max_distance, 8.0, "%s is not heard from far away" % player.name)
		muffled[player] = player.volume_db
	(brickwork.get_node("Solid") as Block).struck.emit()
	_hear_for(3.0)
	for player: AudioStreamPlayer3D in muffled:
		assert_gt(player.volume_db, muffled[player] + 1.0, "%s is louder through the hole" % player.name)
		assert_gt(player.attenuation_filter_db, -30.0, "%s is clearer through the hole" % player.name)


## The lowest tier goes up on its chains, and the boards complain all the way.
func test_the_tiers_creak_more_while_the_lowest_one_moves() -> void:
	_put_level()
	_stand(EYES[3], WORKING)
	var tier: Node3D = get_tree().get_first_node_in_group(Ambience.TIER_BODY) as Node3D
	var at_rest: int = _creaks_in(300, tier, 0.0)
	var on_its_way: int = _creaks_in(300, tier, 0.001)
	assert_gt(at_rest, 0)
	assert_gt(on_its_way, 5 * at_rest)


# --- The wheel ----------------------------------------------------------------------------------


func test_every_blade_of_the_wheel_is_heard_as_it_turns() -> void:
	_put_level()
	_stand(Vector3(2.0, 2.0, -16.0), WORKING)
	var wheel: Node3D = _level.find_child(Ambience.WHEEL, true, false) as Node3D
	assert_not_null(wheel)
	assert_eq(_paddles_in(100, wheel, 0.0), 0, "it stands still")
	assert_false((_ambience.get_node("WheelWater") as AudioStreamPlayer3D).playing)
	assert_almost_eq(_paddles_in(100, wheel, TAU / 100.0), Ambience.BLADES, 1, "one turn")
	assert_almost_eq(_paddles_in(100, wheel, 0.4 * TAU / 100.0), int(0.4 * Ambience.BLADES), 1, "slower")
	assert_true((_ambience.get_node("WheelWater") as AudioStreamPlayer3D).playing)
	_stand(Vector3(2.0, 2.0, -16.0), DROUGHT)
	assert_eq(_paddles_in(100, wheel, TAU / 100.0), 0, "the water does not reach the blades")


# --- Everything -----------------------------------------------------------------------------------


func test_all_players_are_muffled_under_water() -> void:
	var scene: Ambience = autofree((load("res://level/ambience.tscn") as PackedScene).instantiate())
	var players: Array[AudioStreamPlayer3D] = _players_of(scene)
	assert_gt(players.size(), 15)
	for player: AudioStreamPlayer3D in players:
		assert_eq(player.bus, &"World", player.name)
		assert_eq(player.area_mask, 0, "%s asks for no areas, which would cost time" % player.name)


func test_the_sounds_stop_while_the_game_is_paused() -> void:
	_put_level()
	_stand(EYES[3], WORKING)
	var player: AudioStreamPlayer3D = _ambience.get_node("Water/Canal1")
	await wait_seconds(0.3)
	get_tree().paused = true
	# The waiting of GUT stands still in a pause, these timers do not.
	await get_tree().create_timer(0.2).timeout
	var at_pause: float = player.get_playback_position()
	await get_tree().create_timer(0.4).timeout
	var later: float = player.get_playback_position()
	get_tree().paused = false
	assert_almost_eq(later, at_pause, 0.02)
	await wait_seconds(0.5)
	assert_ne(player.get_playback_position(), later, "and go on")


## Everything moves by the clock of the tests, apart from the one or the other that a test starts.
func _put_level() -> void:
	_level = add_child_autofree(LEVEL.instantiate())
	_camera = Camera3D.new()
	_level.add_child(_camera)
	_camera.make_current()
	_ambience = _level.get_node("Ambience")
	_ambience.set_physics_process(false)
	_director = _level.get_node("CrowdDirector")
	_director.set_physics_process(false)


## Puts the listener somewhere and lets the sounds settle.
func _stand(place: Vector3, state: WaterSystem.State) -> void:
	WaterSystem.set_state_immediately(state)
	_camera.global_position = place
	for step: int in 100:
		_ambience.update(STEP_S)
	_take_singles()


func _hear_for(seconds: float) -> void:
	for step: int in roundi(seconds / STEP_S):
		_ambience.update(STEP_S)


func _murmurs() -> bool:
	return (_ambience.get_node("CrowdLeft") as AudioStreamPlayer3D).playing


## The roar in decibels three seconds after the water has begun to move.
func _roar_after(from: WaterSystem.State, to: WaterSystem.State) -> float:
	_stand(EYES[3], from)
	WaterSystem.request_state(to)
	for step: int in 40:
		WaterSystem.advance(STEP_S)
		_ambience.update(STEP_S)
	return (_ambience.get_node("Water/Change") as AudioStreamPlayer3D).volume_db


## The players of single sounds that have begun, ready to be used again.
func _take_singles() -> Array[AudioStreamPlayer3D]:
	var begun: Array[AudioStreamPlayer3D] = []
	for player: AudioStreamPlayer3D in _ambience.get_node("Singles").get_children():
		if player.playing:
			begun.append(player)
			player.stop()
	return begun


func _creaks_in(steps: int, tier: Node3D, step_m: float) -> int:
	var count: int = 0
	for step: int in steps:
		tier.position.y += step_m
		_ambience.update(STEP_S)
		for single: AudioStreamPlayer3D in _take_singles():
			# The axle of the wheel creaks as well.
			if absf(single.global_position.x) > 1.0:
				count += 1 if single.stream in [Sounds.of(&"ambience_creak"), Sounds.of(&"ambience_chain")] else 0
	return count


func _paddles_in(steps: int, wheel: Node3D, turn: float) -> int:
	var count: int = 0
	for step: int in steps:
		wheel.rotate_x(-turn)
		_ambience.update(STEP_S)
		for single: AudioStreamPlayer3D in _take_singles():
			count += 1 if single.stream == Sounds.of(&"ambience_paddle") else 0
	return count


## How loud all loops together are at her ear, in decibels: the mean strength of the file, the
## loudness of the player and the distance.
func _loops_db() -> float:
	var power: float = 0.0
	for player: AudioStreamPlayer3D in _players_of(_ambience):
		if player.playing and player.get_parent().name != &"Singles":
			var metres: float = maxf(player.global_position.distance_to(_camera.global_position), 0.01)
			var at_ear: float = minf(player.volume_db + linear_to_db(player.unit_size / metres), player.max_db)
			power += db_to_linear(2.0 * (at_ear + _mean_db(player.stream as AudioStreamWAV)))
	return 0.5 * linear_to_db(maxf(power, 1e-12))


func _players_of(scene: Node) -> Array[AudioStreamPlayer3D]:
	var players: Array[AudioStreamPlayer3D] = []
	players.assign(scene.find_children("*", "AudioStreamPlayer3D", true, false))
	return players


func _files(name: StringName) -> Array[AudioStreamWAV]:
	var found: Array[AudioStreamWAV] = []
	var stream: AudioStream = Sounds.of(name)
	if stream is AudioStreamWAV:
		found.append(stream)
	elif stream is AudioStreamRandomizer:
		for number: int in (stream as AudioStreamRandomizer).streams_count:
			found.append((stream as AudioStreamRandomizer).get_stream(number))
	return found


func _samples(file: AudioStreamWAV) -> PackedFloat32Array:
	if not _read.has(file):
		var sound: PackedFloat32Array = PackedFloat32Array()
		var data: PackedByteArray = file.data
		sound.resize(data.size() / 2)
		for at: int in sound.size():
			sound[at] = data.decode_s16(at * 2) / 32768.0
		_read[file] = sound
	return _read[file]


func _peak(sound: PackedFloat32Array) -> float:
	var peak: float = 0.0
	for value: float in sound:
		peak = maxf(peak, absf(value))
	return peak


## The strength of a whole sound. It is asked often, so the answer is kept.
func _mean_db(file: AudioStreamWAV) -> float:
	if not _means.has(file):
		var sound: PackedFloat32Array = _samples(file)
		_means[file] = linear_to_db(_strength(sound, 0, sound.size()))
	return _means[file]


func _strength(sound: PackedFloat32Array, from: int, to: int) -> float:
	var sum: float = 0.0
	for at: int in range(from, to):
		sum += sound[at] * sound[at]
	return sqrt(sum / maxi(to - from, 1))


func _loudest_moment_db(sound: PackedFloat32Array) -> float:
	var most: float = 0.0
	for value: float in _loudness_over_time(sound, RATE / 10):
		most = maxf(most, value)
	return linear_to_db(most)


func _loudness_over_time(sound: PackedFloat32Array, wide: int) -> PackedFloat32Array:
	var loudness: PackedFloat32Array = PackedFloat32Array()
	for from: int in range(0, maxi(sound.size() - wide, 1), wide):
		loudness.append(_strength(sound, from, mini(from + wide, sound.size())))
	return loudness


## How much the loudness is like itself some steps later, at the likest moment: 1 is the same.
func _likest_later(loudness: PackedFloat32Array, least_steps: int) -> float:
	var middle: float = _mean(loudness)
	var size: int = loudness.size()
	var whole: float = 0.0
	for value: float in loudness:
		whole += (value - middle) ** 2
	var most: float = 0.0
	for later: int in range(least_steps, size / 2):
		var sum: float = 0.0
		for at: int in size:
			sum += (loudness[at] - middle) * (loudness[(at + later) % size] - middle)
		most = maxf(most, sum / whole)
	return most


## How much single moments stand out: the mean fourth power of the samples by the square of the
## mean power. Noise has 3.
func _spikes(sound: PackedFloat32Array) -> float:
	var second: float = 0.0
	var fourth: float = 0.0
	for value: float in sound:
		second += value ** 2
		fourth += value ** 4
	return fourth * sound.size() / (second * second)


func _mean(values: PackedFloat32Array) -> float:
	var sum: float = 0.0
	for value: float in values:
		sum += value
	return sum / maxi(values.size(), 1)


func _spread(values: PackedFloat32Array) -> float:
	var middle: float = _mean(values)
	var sum: float = 0.0
	for value: float in values:
		sum += (value - middle) ** 2
	return sqrt(sum / maxi(values.size(), 1))
