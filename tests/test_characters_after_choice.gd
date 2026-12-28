extends CharactersLevelTest
## Where the named characters are in the level after the choice, how Ostap gets out of his hut after the truth
## and is not seen again, and that a failure, a loaded game and the final shot leave everybody where the
## choice has put them. How the water takes him with his hut is in test_ostap_in_the_hut.gd.

const TRUTH: StringName = QuestState.TRUTH
const SILENCE: StringName = QuestState.SILENCE
## Where Teofila always is.
const IN_BELL_ROOM: Vector3 = Vector3(4.5, MIDDLE_TIER_Y, 27.0)
const CHOICES: Array[StringName] = [TRUTH, SILENCE]
## Where she stands when she rings the bell.
const AT_HANDLE: Vector3 = Vector3(4.6, PLATFORM_Y, -83.0)
## Where Hnat meets her after the truth: she has come through the door of the upper walkway.
const BEFORE_HNAT: Vector3 = Vector3(2.75, MIDDLE_TIER_Y, -20.3)
## The gallery above the hut, for the feet. The opening in the wall of the hall begins where it ends.
const GALLERY: AABB = AABB(Vector3(-10.0, GALLERY_Y - 0.1, -93.4), Vector3(1.7, 0.2, 7.5))
## Above the stairs from the platform, before the upper walkway, and on that walkway.
const LANDING: Vector3 = Vector3(4.1, MIDDLE_TIER_Y, -71.0)
const ON_WALKWAY: Vector3 = Vector3(2.7, MIDDLE_TIER_Y, -60.0)
## Nobody goes farther than that in a tick, also not round a corner.
const STEP_M: float = 0.1
## The hut and the sluice hall end here, and the rooms beside it begin.
const WALL_X: float = -10.25
## In a surge the lowest tier hangs higher.
const LIFTED_TIER_Y: float = 3.1
## Where Ostap waits until she has chosen.
const AT_HOME: Vector3 = Vector3(-8.7, PLATFORM_Y, -93.45)
## What each choice leaves behind: who, the zone, and the middle of the free way beside them.
const PLACES: Dictionary[StringName, Array] = {
	TRUTH: [
		["Teofila", 3, Vector3(2.5, MIDDLE_TIER_Y, -14.1)],
		["Hnat", 3, Vector3(2.15, MIDDLE_TIER_Y, -18.6)],
		["Yurchyk", 3, Vector3(2.8, MIDDLE_TIER_Y, 16.6)],
		["Sych", 3, Vector3(-5.85, MIDDLE_TIER_Y, 19.2)],
	],
	SILENCE: [
		# In the bell room, as in any surge.
		["Teofila", 4, Vector3(2.7, MIDDLE_TIER_Y, 25.5)],
		# Where he gets her out of the water. The free way is that between the homes and the winch.
		["Hnat", 3, Vector3(5.0, LIFTED_TIER_Y, -19.4)],
		["Yurchyk", 3, Vector3(2.8, MIDDLE_TIER_Y, 16.6)],
		["Sych", 3, Vector3(-5.85, MIDDLE_TIER_Y, 19.2)],
	],
}


func after_each() -> void:
	super()
	QuestState.start_level(Transform3D.IDENTITY)


## The level and the player as the app makes them.
func _load_again() -> void:
	player.free()
	level.free()
	level = add_child_autofree(LEVEL.instantiate())
	player = add_child_autofree(PLAYER.instantiate())
	await wait_physics_frames(2)


## There is one choice in each level.
func _have_a_level_without_a_choice() -> void:
	if not QuestState.get_choice().is_empty():
		QuestState.prepare_new_game()
		await _load_again()


## The dam cracks, the water rises, and she decides so many seconds later.
func _choose(choice: StringName, after_s: float) -> void:
	# Ostap has told her, so his door is open.
	QuestState.learn(&"dam_will_break")
	QuestState.begin_stage(QuestState.LAST_STAGE)
	WaterSystem.request_state(SURGE)
	await wait_physics_frames(roundi(after_s * 60.0))
	assert_true(QuestState.choose(choice))


## As after a failure: everybody is there at once.
func _choose_and_fail(choice: StringName) -> void:
	await _choose(choice, 0.1)
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)


func _place_of(character_name: String, choice: StringName) -> Vector3:
	var character: Character = _find(character_name)
	if choice == SILENCE and character_name == "Teofila":
		assert_null(character.after_silence, "nothing takes her out of the bell room")
		return IN_BELL_ROOM
	return (character.after_truth if choice == TRUTH else character.after_silence).global_position


func _assert_at_places(choice: StringName, title: String) -> void:
	assert_eq(_find("Teofila").global_position, _place_of("Teofila", choice), "Teofila, %s" % title)
	_assert_ostap_is_gone(title)
	var hnat: Hnat = _find("Hnat") as Hnat
	assert_eq(hnat.global_position, _place_of("Hnat", choice), "Hnat, %s" % title)
	assert_true(hnat.is_shining(), "the raised lantern, %s" % title)
	assert_true(hnat.get_beam().is_visible_in_tree(), "the cone of light, %s" % title)
	for character: Character in _all():
		assert_false(character.is_on_the_way(), "%s, %s" % [character.name, title])


## Nothing is left of him in the level: no figure, no light, nobody to talk to.
func _assert_ostap_is_gone(title: String) -> void:
	var ostap: Ostap = _find("Ostap") as Ostap
	assert_true(ostap.is_gone(), "gone, %s" % title)
	assert_false(ostap.is_visible_in_tree(), "seen, %s" % title)
	assert_false(ostap in _all(), "among the characters, %s" % title)
	assert_false(ostap.can_talk(), title)
	assert_false((ostap.get_node("Interactable") as Interactable).enabled, title)


# Places


func test_the_places_are_dry_and_beside_the_way() -> void:
	var places: Array[CrowdSchedule.Place] = CrowdSchedule.new().get_places()
	for choice: StringName in CHOICES:
		await _have_a_level_without_a_choice()
		await _choose_and_fail(choice)
		_assert_at_places(choice, choice)
		for place: Array in PLACES[choice]:
			var character: Character = _find(place[0] as String)
			var name_of: String = "%s after %s" % [place[0], choice]
			var feet: Vector3 = character.global_position
			assert_gt(feet.y, WaterSystem.get_height_at(feet) + 0.1, "%s is dry" % name_of)
			assert_almost_eq(_ground_below(feet), feet.y, 0.05, "%s stands on the ground" % name_of)
			assert_eq(_touched(feet, BODY_M - 0.02), PackedStringArray(), "%s is in nothing solid" % name_of)
			assert_eq(Zone.number_at(get_tree(), feet), place[1] as int, "the zone of %s" % name_of)
			var free: Vector3 = place[2]
			assert_eq(_touched(free, FREE_M * 0.5), PackedStringArray(), "free beside %s" % name_of)
			assert_gt(_level_distance(free, feet), FREE_M * 0.5 + BODY_M, "%s leaves the way free" % name_of)
			for thing: CrowdSchedule.Place in places:
				if absf(thing.position.y - feet.y) < 1.5 and _level_distance(thing.position, feet) < FREE_M:
					fail_test("%s stands at the place %s" % [name_of, thing.id])
			for shelter: Vector3 in CrowdWays.get_shelters(SURGE):
				if shelter.distance_to(feet) < FREE_M:
					fail_test("%s stands where somebody waits for the water to fall, at %.1v" % [name_of, shelter])
		assert_eq(_lanterns().size(), 2, "Hnat and the guard")
		assert_eq(_lamps_lost_to_lanterns(), PackedStringArray(), "the light after %s" % choice)


## She stands before the door, and he before her, not too near and not too far for what he has to say.
func test_hnat_meets_her_behind_the_door_after_the_truth() -> void:
	await _choose_and_fail(TRUTH)
	var hnat: Character = _find("Hnat")
	assert_almost_eq(_ground_below(BEFORE_HNAT), MIDDLE_TIER_Y, 0.05)
	assert_eq(_touched(BEFORE_HNAT, BALANCE.body_radius_m), PackedStringArray(), "she is in nothing solid")
	assert_between(_level_distance(hnat.global_position, BEFORE_HNAT), 1.5, 1.9)
	var to_her: Vector3 = BEFORE_HNAT - hnat.global_position
	assert_lt(rad_to_deg((-hnat.after_truth.global_basis.z).angle_to(to_her)), 3.0, "he faces her")
	var door: Vector3 = (level.get_node("Characters/PlacesAfterChoice/LooksAtDoor") as Node3D).global_position
	(level.find_child("DoorToHall", true, false) as OneWayDoor).open()
	await wait_physics_frames(roundi(BALANCE.door_open_s * 60.0) + 5)
	for eyes: Vector3 in [BEFORE_HNAT + Vector3.UP * 1.65, hnat.global_position + Vector3.UP * 1.6] as Array[Vector3]:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eyes, door + (door - eyes).normalized(), SOLID)
		assert_true(player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "the open doorway is seen from %.2v" % eyes)


# On foot


## Nobody knows yet what has happened. Whoever is asked says what they say in any surge, and Hnat only calls.
func test_after_the_silence_the_others_speak_of_the_water_only() -> void:
	await _choose_and_fail(SILENCE)
	assert_false((_find("Hnat").get_node("Interactable") as Interactable).enabled, "nobody can speak to Hnat")
	# Rescue would take her to him soon. When she comes into the hall it ends the calls of Ostap.
	(level.get_node("Rescue") as Rescue).process_mode = Node.PROCESS_MODE_DISABLED
	(level.get_node("OstapCalls") as OstapCalls).fall_silent()
	var said: Array[StringName] = []
	for asked: Array in [
			["Teofila", Vector3(3.6, MIDDLE_TIER_Y, 26.2), &"teofila_surge_1"],
			["Yurchyk", Vector3(2.8, MIDDLE_TIER_Y, 16.6), &"yurchyk_surge_1"],
			["Sych", Vector3(-4.8, MIDDLE_TIER_Y, 19.2), &"sych_surge"]]:
		player.place_at(asked[1] as Vector3)
		await wait_physics_frames(10)
		_heard.clear()
		var result: WalkResult = await walker.walk([_silence(), _talk_to(asked[0] as String), _silence()])
		assert_true(result.is_ok(), "%s: %s" % [asked[0], result.describe()])
		assert_eq(_heard, Talks.find(asked[2] as StringName).lines, "%s" % asked[0])
		said.append_array(_heard)
	assert_false(said.any(func(id: StringName) -> bool: return &"gates_were_closed" in Lines.find(id).requires))


# Ostap's way out


## What has gone wrong while he goes, and what she has seen of him.
class Watch:
	var problems: PackedStringArray = []
	## Seconds since the choice: when he is out of the hut, when the water takes it, and when he is gone.
	var left_hut_s: float = INF
	var hut_broke_s: float = INF
	var gone_s: float = INF
	## For how long she has seen him on the gallery, when she saw him last at all, and where he was then.
	var on_gallery_s: float = 0.0
	var last_seen_s: float = 0.0
	var last_seen_at: Vector3
	## How long he has been under water where he goes.
	var under_water_s: float = 0.0
	var nearest_to_her: float = INF
	var was_at: Vector3


## Follows him until he is gone, but not longer than so many seconds after the choice. "each_tick" moves her.
func _watch_ostap(within_s: float, each_tick: Callable = Callable()) -> Watch:
	var ostap: Ostap = _find("Ostap") as Ostap
	var hut: KeeperHut = level.get_node("SluiceHall/Props/KeeperHut") as KeeperHut
	var watch: Watch = Watch.new()
	for tick: int in roundi(within_s * 60.0):
		if each_tick.is_valid():
			each_tick.call()
		var now_s: float = tick / 60.0
		var is_seen: bool = _sees(ostap.global_position)
		await get_tree().physics_frame
		if hut.is_broken() and is_inf(watch.hut_broke_s):
			watch.hut_broke_s = now_s
		if ostap.is_gone():
			watch.gone_s = now_s
			return watch
		var feet: Vector3 = ostap.global_position
		if tick > 0 and feet.distance_to(watch.was_at) > STEP_M:
			watch.problems.append("put from %.2v to %.2v" % [watch.was_at, feet])
		watch.was_at = feet
		watch.nearest_to_her = minf(watch.nearest_to_her, feet.distance_to(player.global_position))
		if is_seen:
			watch.last_seen_s = now_s
			watch.last_seen_at = feet
			watch.on_gallery_s += 1.0 / 60.0 if GALLERY.has_point(feet) else 0.0
		if feet.x < WALL_X and is_inf(watch.left_hut_s):
			watch.left_hut_s = now_s
		if feet.x > AT_HOME.x + 0.1:
			watch.problems.append("toward the gangway at %.2v" % feet)
		watch.under_water_s += 1.0 / 60.0 if feet.y < WaterSystem.get_height_at(feet) - 0.01 else 0.0
		if tick % 4 != 0:
			continue
		if absf(_ground_below(feet) - feet.y) > 0.1:
			watch.problems.append("not on the ground at %.2v" % feet)
		var touched: PackedStringArray = _touched(feet, 0.2)
		if not touched.is_empty():
			watch.problems.append("in %s at %.2v" % [touched, feet])
	return watch


## Whether something of him is in her picture and nothing solid hides it.
func _sees(at: Vector3) -> bool:
	var camera: Camera3D = player.get_viewport().get_camera_3d()
	var right: Vector3 = camera.global_basis.x
	for height_m: float in [0.2, 0.6, 1.0, 1.4, 1.7] as Array[float]:
		for side_m: float in [-0.2, 0.0, 0.2] as Array[float]:
			var point: Vector3 = at + Vector3.UP * height_m + right * side_m
			if not camera.is_position_in_frustum(point):
				continue
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(camera.global_position, point, SOLID)
			if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				return true
	return false


func _look_at(point: Vector3) -> void:
	var way: Vector3 = point - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


## He has had time to get up and stands where he waits.
func _choose_with_ostap_waiting() -> void:
	_clock.speed_up()
	await _choose(TRUTH, 5.0)
	_clock.restore()
	assert_almost_eq(_find("Ostap").global_position, AT_HOME, Vector3.ONE * 0.02, "he waits in his hut")


func _assert_way_out(watch: Watch) -> void:
	assert_eq(watch.problems, PackedStringArray())
	assert_lt(watch.left_hut_s, watch.hut_broke_s, "he is out of the hut before the water takes it")
	assert_lt(watch.gone_s, INF, "he is gone, and not still at %.2v" % watch.was_at)
	gut.p("out of the hut %.1f s after the choice, seen on the gallery for %.1f s, gone after %.1f s at %.1v"
			% [watch.left_hut_s, watch.on_gallery_s, watch.gone_s, watch.was_at])


## She stays at the handle of the bell and looks at the gallery above his hut. In the slowest case nobody has said
## his line, and he sets out later.
func test_from_the_platform_she_sees_ostap_get_away(says_it: bool = use_parameters([true, false])) -> void:
	if not says_it:
		QuestState.hear(Ostap.LEAVES_WITH)
	player.place_at(AT_HANDLE)
	await _choose_with_ostap_waiting()
	_clock.speed_up()
	var watch: Watch = await _watch_ostap(40.0, func() -> void: _look_at(GALLERY.get_center() + Vector3.UP))
	_clock.restore()
	_assert_way_out(watch)
	assert_eq(watch.under_water_s, 0.0, "he keeps his feet dry")
	assert_gt(watch.on_gallery_s, 1.0, "seconds in which she sees him on the gallery")
	assert_lt(watch.was_at.x, WALL_X, "he has left the hall")
	assert_gt(watch.gone_s - watch.last_seen_s, 1.0, "he does not vanish before her eyes")
	_assert_ostap_is_gone("after his way")
	# She goes up at last, and the water rushes to its height.
	player.place_at(LANDING)
	await wait_physics_frames(5)
	assert_true(WaterSystem.is_moving())
	player.place_at(ON_WALKWAY)
	_clock.speed_up()
	for tick: int in 60 * 15:
		await get_tree().physics_frame
		if not WaterSystem.is_moving():
			break
	await wait_physics_frames(5)
	_clock.restore()
	assert_eq(WaterSystem.get_height(), BALANCE.sluice_flood_full_m, "the water stands")
	_assert_at_places(TRUTH, "when the water stands")


## She runs to the hall at once, as she is told. He is not on her way, neither on the stairs nor on the walkway. The
## water rushes up behind her, but not before he is out of his hut. If it catches him he is gone, because she does not
## see him, and if it comes to rest while he is still on his way, that puts him nowhere and he goes on.
func test_she_does_not_meet_ostap_on_the_way_to_the_hall() -> void:
	player.place_at(AT_HANDLE)
	await _choose_with_ostap_waiting()
	var ostap: Ostap = _find("Ostap") as Ostap
	var rested_at: Array[Vector3] = []
	var on_rest: Callable = func(_state: WaterSystem.State) -> void:
		if not WaterSystem.is_moving():
			rested_at.append(ostap.global_position)
	WaterSystem.water_state_changed.connect(on_rest)
	var went: Array[WalkStep] = platform_to_hall().slice(0, 6)
	for step: WalkStep in went:
		if step.kind == WalkStep.Kind.GO:
			step.gait = WalkStep.Gait.RUN
	went.append(WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -22.0)).near(0.45))
	went.append(WalkStep.wait(20.0))
	var results: Array[WalkResult] = []
	var walk: Callable = func() -> void: results.append(await walker.walk(went))
	walk.call()
	var watch: Watch = await _watch_ostap(40.0)
	while results.is_empty():
		await get_tree().physics_frame
	WaterSystem.water_state_changed.disconnect(on_rest)
	assert_true(results[0].is_ok(), results[0].describe())
	_assert_way_out(watch)
	assert_eq(rested_at.size(), 1)
	assert_lt(watch.under_water_s, 1.0, "he does not walk under water")
	gut.p("the water has come to rest when he was at %.1v, and he was under it for %.1f s" % [rested_at[0], watch.under_water_s])
	assert_gt(watch.nearest_to_her, 10.0, "metres between them")
	assert_eq(_find("Hnat").global_position, _place_of("Hnat", TRUTH))
	_assert_ostap_is_gone("when she is in the hall")


## She runs back over the gangway, waits in his door until he sets out, and follows him two steps behind. He goes on
## before her through all rooms and the long tunnel, and is not gone before she looks away from him.
func test_ostap_does_not_vanish_before_the_eyes_of_whoever_follows_him() -> void:
	const BEHIND_M: float = 1.8
	const IN_HIS_DOOR: Vector3 = LastWays.BESIDE_OSTAP + Vector3.RIGHT
	player.place_at(Vector3(3.4, PLATFORM_Y, -94.85))
	await _choose_with_ostap_waiting()
	var there: WalkResult = await walker.walk([WalkStep.run_to(IN_HIS_DOOR)] as Array[WalkStep])
	assert_true(there.is_ok(), there.describe())
	var ostap: Ostap = _find("Ostap") as Ostap
	var trail: Array[Vector3] = [ostap.global_position]
	_clock.speed_up()
	var watch: Watch = await _watch_ostap(120.0, func() -> void:
			if trail[-1].distance_to(ostap.global_position) > 0.1:
				trail.append(ostap.global_position)
			var from: Vector3 = player.global_position
			while trail.size() > 1 and (_level_distance(from, trail[0]) < 0.3 or _level_distance(from, trail[1]) < _level_distance(from, trail[0])):
				trail.pop_front()
			var is_behind: bool = player.global_position.distance_to(ostap.global_position) > BEHIND_M
			var is_near: bool = _sees(ostap.global_position) and not is_behind
			_look_at((ostap.global_position if is_near else trail[mini(4, trail.size() - 1)]) + Vector3.UP * 1.4)
			if is_behind:
				Input.action_press(&"move_forward")
				Input.action_press(&"run")
			else:
				Input.action_release(&"move_forward")
				Input.action_release(&"run"))
	_clock.restore()
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	assert_eq(watch.problems, PackedStringArray())
	assert_eq(watch.under_water_s, 0.0, "he keeps his feet dry")
	assert_false(WaterSystem.is_moving(), "the flood has come to its end meanwhile")
	assert_eq(watch.gone_s, INF, "he is still there, last seen after %.1f s at %.1v" % [watch.last_seen_s, watch.last_seen_at])
	assert_gt(watch.was_at.z, LastWays.TURN.z - 1.0, "she has followed him through the long tunnel, to its end")
	player.turn_to(player.rotation.y, PI * 0.45)
	# As long as he is right before her his head is still in her picture.
	for tick: int in 60 * 10:
		await get_tree().physics_frame
		if ostap.is_gone():
			break
	_assert_ostap_is_gone("when she has looked up to the vault")


## She stands in the middle of his way. In the tank room and in the tunnel he goes round her, and where it is too
## narrow for two he waits a moment and squeezes past.
func test_ostap_gets_past_her_wherever_she_stands() -> void:
	await _choose(TRUTH, 0.1)
	var ostap: Ostap = _find("Ostap") as Ostap
	_clock.speed_up()
	const NARROW: Array[Vector3] = [
		Vector3(-10.95, PLATFORM_Y, -95.9), Vector3(-13.3, 4.15, -95.1), Vector3(-9.5, GALLERY_Y, -91.6),
		Vector3(-11.1, GALLERY_Y, -85.0), Vector3(-22.0, LastWays.TUNNEL_Y, -79.0)]
	const WIDE: Array[Vector3] = [Vector3(-16.0, GALLERY_Y, -79.0), Vector3(-23.9, LastWays.TUNNEL_Y, -74.0)]
	for place: Vector3 in NARROW.slice(0, 4) + [WIDE[0], NARROW[4], WIDE[1]] as Array[Vector3]:
		player.place_at(place)
		var nearest: float = INF
		var was_near: bool = false
		for tick: int in 60 * 30:
			await get_tree().physics_frame
			_look_at(ostap.global_position + Vector3.UP)
			var distance: float = ostap.global_position.distance_to(player.global_position)
			nearest = minf(nearest, distance)
			was_near = was_near or distance < 1.0
			if was_near and distance > 1.3:
				break
		assert_true(was_near and ostap.global_position.distance_to(player.global_position) > 1.3, "he has passed her at %.1v" % place)
		if place in WIDE:
			assert_gt(nearest, 0.4, "not through her at %.1v" % place)
		assert_false(ostap.is_gone(), "at %.1v" % place)
	_clock.restore()


## The renderer lights a mesh with 8 lamps at most. His lantern takes the place of none behind the hut, where he lights
## it, nor on the gallery when the water has taken the hut with its fire.
func test_the_lantern_of_ostap_takes_no_light_from_the_walls() -> void:
	player.place_at(AT_HANDLE)
	await _choose_with_ostap_waiting()
	var hut: KeeperHut = level.get_node("SluiceHall/Props/KeeperHut") as KeeperHut
	_clock.speed_up()
	for place: Vector3 in [Vector3(-13.3, PLATFORM_Y, -97.0), Vector3(-9.5, GALLERY_Y, -92.0), Vector3(-9.5, GALLERY_Y, -87.5)] as Array[Vector3]:
		for tick: int in 60 * 20:
			await get_tree().physics_frame
			if _find("Ostap").global_position.distance_to(place) < 0.1:
				break
		await get_tree().process_frame
		assert_eq(_lanterns().size(), 3, "Hnat, the guard and Ostap")
		assert_eq(_lamps_lost_to_lanterns(), PackedStringArray(), "at %.1v" % place)
		hut.break_away()
	_clock.restore()


# What stays


## She fails while he is still in the hut, while he is on his way, or when he is gone already.
func test_a_failure_after_the_choice_puts_everybody_to_the_end() -> void:
	const WAITS_S: Dictionary[StringName, Array] = {TRUTH: [0.5, 11.0, 30.0], SILENCE: [0.5]}
	for choice: StringName in CHOICES:
		for waits_s: float in WAITS_S[choice]:
			await _have_a_level_without_a_choice()
			_clock.speed_up()
			await _choose(choice, 0.1)
			await wait_physics_frames(roundi(waits_s * 60.0))
			QuestState.report_failure(&"drowned")
			await wait_physics_frames(2)
			_clock.restore()
			_assert_at_places(choice, "%s, a failure after %.1f s" % [choice, waits_s])
	# Another ring and a new beginning of his line change nothing any more.
	VoicePlayer.play(&"ostap_truth_01", _find("Ostap"))
	await wait_physics_frames(60)
	_assert_at_places(SILENCE, "later")


func test_a_loaded_game_has_everybody_at_the_end() -> void:
	for choice: StringName in CHOICES:
		var save: SaveGame = SaveGame.new()
		save.stage = QuestState.LAST_STAGE
		save.water = SURGE
		save.choice = choice
		save.facts_known = [QuestState.CHOICE_FACTS[choice]]
		QuestState._to_load = save
		await _load_again()
		assert_eq(QuestState.get_choice(), choice)
		_assert_at_places(choice, "%s, loaded" % choice)


## The choice of the game before is still there while the level is being made.
func test_a_new_game_knows_nothing_of_the_last_choice() -> void:
	await _choose_and_fail(TRUTH)
	QuestState.prepare_new_game()
	await _load_again()
	assert_eq(QuestState.get_choice(), &"")
	assert_eq(_find("Teofila").global_position, Vector3(4.5, MIDDLE_TIER_Y, 27.0))
	assert_almost_eq(_find("Hnat").global_position.y, QUAY_Y, 0.01)
	assert_almost_eq(_find("Ostap").global_position, Vector3(-8.6, PLATFORM_Y, -93.6), Vector3.ONE * 0.01)


## The picture is dark while the water goes back at once. After the truth he lowers the lantern just before, because
## then the water need not change.
func test_in_the_final_shot_they_stay_and_only_hnat_goes_down() -> void:
	for choice: StringName in CHOICES:
		await _have_a_level_without_a_choice()
		await _choose_and_fail(choice)
		QuestState.end_level()
		if choice == TRUTH:
			await wait_seconds(Ending.GOES_DARK_S)
		WaterSystem.set_state_immediately(WORKING)
		await wait_physics_frames(2)
		assert_eq(_find("Teofila").global_position, _place_of("Teofila", choice), "Teofila after %s" % choice)
		assert_false((_find("Hnat") as Hnat).is_shining(), "the lantern of Hnat after %s" % choice)
		_assert_ostap_is_gone("%s, in the final shot" % choice)
		if choice == TRUTH:
			assert_eq(_find("Hnat").global_position, _place_of("Hnat", TRUTH))
		else:
			assert_almost_eq(_find("Hnat").global_position, Vector3(-3.75, QUAY_Y, -19.0), Vector3.ONE * 0.01, "on the quay again")
		for character: Character in _all():
			assert_false(character.can_talk(), "%s after %s" % [character.name, choice])
