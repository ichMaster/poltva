extends LevelWalkTest
## The lamps that a harpoon can break: which ones they are, what is seen and heard, that the light
## stays away in every state of the water, that a guard finds her in the darkness only from near,
## and what a failure and a loaded game do with it.

const TICK_S: float = WalkClock.STEP_S
const ZONES: Array[int] = [5, 6, 7]
## In these of them a few lamps glow on after a surge. Zone 5 has none: its corridor is dark to the wall.
const SHOW_THE_WAY: Array[int] = [6, 7]
const MIDDLE: String = "WalledUpPassage/Lights/Middle"
## Another one, over the walkway.
const OTHER: String = "UpperWalkway/Lights/LedgeLamp1"

var _clock: WalkClock = WalkClock.new()
var _file: String = ScratchFiles.path_of("lamps_shot_out.json")


func has_enemies() -> bool:
	return true


func before_each() -> void:
	super()
	WaterSystem.set_state_immediately(DROUGHT)
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.set_physics_process(false)
		(enemy as Node3D).global_position += Vector3.UP * 60.0
	player.place_at(START)
	_clock.speed_up()
	await _ticks(3)


func after_each() -> void:
	_clock.restore()
	super()
	SaveGame.delete(_file)
	QuestState.save_file = ""
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)


func _ticks(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


func _until(condition: Callable, seconds: float) -> bool:
	for index: int in ceili(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


func _lamp(path: String) -> ZoneLamp:
	return level.get_node(path)


func _strike(lamp: ZoneLamp) -> void:
	(lamp.get_node("Glass") as Shootable).strike(Vector3.ZERO)


func _look_at(place: Vector3) -> void:
	var way: Vector3 = place - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


func _shoot_at(place: Vector3) -> void:
	_look_at(place)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _ticks(40)


func _model_of(lamp: ZoneLamp) -> StationLamp:
	for model: StationLamp in level.get_node("LightGrid").find_children("*", "StationLamp", true, false):
		if model.light == lamp:
			return model
	return null


func test_only_where_nobody_lives_and_never_those_that_show_the_way() -> void:
	var by_zone: Dictionary[int, int] = {}
	var stay_by_zone: Dictionary[int, int] = {}
	for zone: Zone in get_tree().get_nodes_in_group(Zone.GROUP):
		for lamp: ZoneLamp in ZoneLamp.of(zone):
			var can_break: bool = zone.number in ZONES and lamp.source == ZoneLamp.Source.WHEEL and not lamp.survives
			assert_eq(lamp.can_break(), can_break, "%d/%s" % [zone.number, lamp.name])
			assert_eq(lamp.get_node_or_null("Glass") != null, can_break, "%d/%s" % [zone.number, lamp.name])
			if can_break:
				by_zone[zone.number] = by_zone.get(zone.number, 0) + 1
			elif lamp.source == ZoneLamp.Source.WHEEL:
				stay_by_zone[zone.number] = stay_by_zone.get(zone.number, 0) + 1
	gut.p("can be broken: %s, cannot: %s" % [by_zone, stay_by_zone])
	for number: int in ZONES:
		# In the sluice hall burn only lanterns, and the lamp at the landing that shows the way.
		if number != 6:
			assert_gt(by_zone.get(number, 0), 0, "zone %d has lamps to shoot out" % number)
		assert_eq(stay_by_zone.get(number, 0) > 0, number in SHOW_THE_WAY, "zone %d keeps lamps that show the way" % number)


## With the gun. The harpoon goes on through the glass into the wall, and she can take it back.
func test_a_harpoon_breaks_the_glass() -> void:
	var lamp: ZoneLamp = _lamp(MIDDLE)
	var model: StationLamp = _model_of(lamp)
	var sound: AudioStreamPlayer3D = level.get_node("LightGrid/Break/Sound")
	assert_true(lamp.is_visible_in_tree())
	player.place_at(Vector3(0.6, BED_Y, -45.5))
	await _ticks(3)
	await _shoot_at(lamp.get_flame())
	assert_false(lamp.is_broken(), "the first click takes the gun out")
	await _shoot_at(lamp.get_flame())
	assert_true(lamp.is_broken())
	assert_false(lamp.visible)
	assert_same(sound.stream, Sounds.of(&"lamp_break"))
	assert_almost_eq(sound.global_position, lamp.get_flame(), Vector3.ONE * 0.01)
	assert_true(model.is_visible_in_tree(), "its frame hangs there")
	assert_false(model._glass.visible, "without the glass")
	var harpoons: Array[Node] = player.get_node("Camera/Weapons").find_children("*", "Harpoon", false, false)
	assert_true(harpoons.any(func(harpoon: Harpoon) -> bool: return harpoon.is_out()), "the harpoon is not lost")


func test_a_lamp_that_shows_the_way_does_not_break() -> void:
	var tried: int = 0
	for zone: Zone in get_tree().get_nodes_in_group(Zone.GROUP):
		for lamp: ZoneLamp in ZoneLamp.of(zone):
			if zone.number == 7 and lamp.survives:
				player.place_at(Vector3(2.7, 5.6, lamp.global_position.z + 3.0))
				await _ticks(3)
				await _shoot_at(lamp.get_flame())
				await _shoot_at(lamp.get_flame())
				assert_false(lamp.is_broken(), lamp.name)
				tried += 1
	assert_gt(tried, 0)


func test_it_stays_dark_in_every_state_of_the_water() -> void:
	var lamp: ZoneLamp = _lamp(MIDDLE)
	_strike(lamp)
	for state: WaterSystem.State in [WORKING, SURGE, DROUGHT, WORKING] as Array[WaterSystem.State]:
		WaterSystem.set_state_immediately(state)
		for look: int in 20:
			await _ticks(30)
			assert_false(lamp.visible, "state %d" % state)
	assert_true(_lamp(OTHER).visible, "the others burn")


# The darkness


func test_she_is_in_the_dark_only_where_its_light_is_missing() -> void:
	var lamp: ZoneLamp = _lamp(MIDDLE)
	var body: Target = player.get_target_body()
	var below: Vector3 = Vector3(0.6, BED_Y, lamp.global_position.z + 1.0)
	player.place_at(below)
	await _ticks(20)
	assert_false(body.is_in_dark, "a drought alone is no darkness")
	_strike(lamp)
	await _ticks(20)
	assert_true(body.is_in_dark)
	player.place_at(Vector3(0.1, BED_Y, -31.0))
	await _ticks(20)
	assert_false(body.is_in_dark, "far from it nothing has changed")


## A real guard with his own senses, before her under the lamp. His lantern does not count for it.
func test_a_guard_does_not_find_her_under_a_broken_lamp() -> void:
	var lamp: ZoneLamp = _lamp(MIDDLE)
	var guard: MasonGuard = level.get_node("Enemies/GuardPassage")
	guard.route = []
	var here: Vector3 = Vector3(0.6, BED_Y, lamp.global_position.z + 0.5)
	for distance: float in [BALANCE.guard_sees_in_dark_m + 0.7, BALANCE.guard_sees_in_dark_m - 0.7]:
		assert_lt(distance, BALANCE.guard_sees_crouching_m, "in the light he sees her there")
		for is_broken: bool in [false, true]:
			for with_lamp: bool in [false, true]:
				if is_broken:
					_strike(lamp)
				else:
					QuestState.checkpoint_restored.emit(1, player.global_transform)
				player.place_at(here)
				var hers: PlayerLamp = player.get_node("Camera/Lamp")
				if hers.is_lit() != with_lamp:
					Input.action_press(&"lamp")
					await _ticks(3)
					Input.action_release(&"lamp")
				await _ticks(20)
				# As if she sneaked past him, which she cannot do while she is held in one place.
				player.get_target_body().velocity = Vector3.RIGHT
				player.get_target_body().is_crouching = true
				guard._state = Enemy.State.IDLE
				guard._since_contact_s = INF
				guard.global_transform = Transform3D(Basis.IDENTITY, here + Vector3.BACK * distance)
				guard._sense()
				var is_seen: bool = guard.get_state() != Enemy.State.IDLE
				var wanted: bool = not is_broken or with_lamp or distance < BALANCE.guard_sees_in_dark_m
				assert_eq(is_seen, wanted, "at %.1f m, broken: %s, her lamp: %s" % [distance, is_broken, with_lamp])
				guard.global_position += Vector3.UP * 60.0


# After a failure, and in a loaded game


func test_a_failure_brings_back_what_was_broken_after_the_checkpoint() -> void:
	var before: ZoneLamp = _lamp(MIDDLE)
	var after: ZoneLamp = _lamp(OTHER)
	_strike(before)
	QuestState.checkpoint_reached.emit(3)
	_strike(after)
	await _ticks(10)
	assert_false(after.visible)
	QuestState.checkpoint_restored.emit(3, player.global_transform)
	await _ticks(30)
	assert_true(before.is_broken())
	assert_false(before.visible)
	assert_false(after.is_broken())
	assert_true(after.visible)
	# And it can break again.
	_strike(after)
	await _ticks(3)
	assert_true(after.is_broken())


func test_a_loaded_game_finds_the_broken_ones_dark() -> void:
	QuestState.save_file = _file
	_strike(_lamp(MIDDLE))
	QuestState.begin_stage(3)
	_strike(_lamp(OTHER))
	assert_eq(SaveGame.read_from(_file).things_taken, [StringName(MIDDLE)] as Array[StringName])
	walker.free()
	player.free()
	level.free()
	assert_true(QuestState.prepare_saved_game())
	level = add_child_autofree(LEVEL.instantiate())
	player = add_child_autofree(PLAYER.instantiate())
	walker = add_child_autofree(ScriptedWalker.new(player))
	await _ticks(30)
	assert_true(_lamp(MIDDLE).is_broken())
	assert_false(_lamp(MIDDLE).visible)
	assert_false(_lamp(OTHER).is_broken())
	assert_true(_lamp(OTHER).visible)
	assert_false((level.get_node("LightGrid/Break/Sound") as AudioStreamPlayer3D).playing, "nothing breaks again")
	QuestState.save_game()
	assert_eq(SaveGame.read_from(_file).things_taken, [StringName(MIDDLE)] as Array[StringName])
