extends GutTest
## Criterion 1.8, second half: a debug key switches the water state. All keys arrive as real
## events, the way the engine delivers them. A game that was started without --debug-keys has none
## of them; test_start.gd checks what the argument does.

const KEYS: PackedScene = preload("res://level/debug_keys.tscn")
const PLAYER: PackedScene = preload("res://player/player.tscn")
const STATES: Dictionary[Key, WaterSystem.State] = {
	KEY_F1: WaterSystem.State.DROUGHT,
	KEY_F3: WaterSystem.State.SURGE,
	KEY_F2: WaterSystem.State.WORKING,
}
## Where she comes back to after the choice.
const LANDING: Vector3 = Vector3(4.1, 5.6, -71.0)

var _keys: DebugKeys
var _clock: WalkClock = WalkClock.new()


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.start_level(Transform3D.IDENTITY)
	_keys = add_child_autofree(KEYS.instantiate())


func after_each() -> void:
	DebugKeys.are_on = true
	_clock.restore()
	VoicePlayer.break_off()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)
	Settings.reset()
	QuestState.start_level(Transform3D.IDENTITY)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func test_function_keys_ask_for_a_slow_change_of_the_water() -> void:
	for key: Key in STATES:
		var height: float = WaterSystem.get_height()
		_press(key)
		assert_eq(WaterSystem.get_state(), STATES[key])
		assert_true(WaterSystem.is_moving())
		assert_eq(WaterSystem.get_height(), height, "no jump")
		WaterSystem.advance(WaterSystem.BALANCE.water_transition_s)
		assert_eq(WaterSystem.get_height(), WaterSystem.level_of(STATES[key]))


func test_with_shift_the_water_is_there_at_once() -> void:
	for key: Key in STATES:
		_press(key, true)
		assert_eq(WaterSystem.get_state(), STATES[key])
		assert_false(WaterSystem.is_moving())
		assert_eq(WaterSystem.get_height(), WaterSystem.level_of(STATES[key]))


func test_shift_ends_a_transition_that_has_begun() -> void:
	_press(KEY_F3)
	WaterSystem.advance(10.0)
	_press(KEY_F3, true)
	assert_false(WaterSystem.is_moving())
	assert_eq(WaterSystem.get_height(), WaterSystem.level_of(WaterSystem.State.SURGE))


func test_the_text_shows_state_height_and_the_time_left() -> void:
	assert_eq(_text(), "Вода: +0,00 м, робочий рівень")
	_press(KEY_F3)
	assert_eq(_text(), "Вода: +0,00 м, перехід до стану «приплив», ще 40 с", "at once")
	WaterSystem.advance(20.0)
	_keys._process(_keys.status_interval_s)
	assert_eq(_text(), "Вода: +1,25 м, перехід до стану «приплив», ще 20 с")
	_press(KEY_F1, true)
	assert_eq(_text(), "Вода: −1,50 м, посуха")


func test_the_text_shows_the_stage_and_the_time_in_the_level() -> void:
	QuestState._played_s = 0.0
	_keys._process(_keys.status_interval_s)
	assert_eq(_progress(), "Етап 1, у рівні 0:00")
	QuestState._played_s = 754.9
	QuestState.begin_stage(3)
	_keys._process(_keys.status_interval_s)
	assert_eq(_progress(), "Етап 3, у рівні 12:34")


func test_h_hides_the_text_and_the_keys_go_on_working() -> void:
	assert_true(_keys.visible)
	_press(KEY_H)
	assert_false(_keys.visible)
	_press(KEY_F1)
	assert_eq(WaterSystem.get_state(), WaterSystem.State.DROUGHT)
	assert_false(_keys.visible)
	_press(KEY_H)
	assert_true(_keys.visible)
	assert_string_contains(_text(), "посуха", "not the text from before")


func test_the_text_lets_the_mouse_through() -> void:
	for control: Node in _keys.find_children("*", "Control", true, false):
		assert_eq((control as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, control.name)


func test_keys_work_with_a_ukrainian_layout() -> void:
	var event: InputEventKey = _event(KEY_H, false)
	event.keycode = "Р".unicode_at(0) as Key
	_send(event)
	assert_false(_keys.visible)


func test_shift_and_a_number_put_the_player_at_the_start_of_a_zone() -> void:
	var player: Player = _add_player()
	_add_zone(4, Vector3(2.7, 5.5, 26.5), {"Entry": Vector3(2.7, 5.6, 24.2)})
	_add_zone(6, Vector3(0.0, -1.55, -89.0), {"Entry": Vector3(0.0, -1.45, -78.0)})
	_press(KEY_4, true)
	assert_almost_eq(player.global_position, Vector3(2.7, 5.6, 24.2), Vector3.ONE * 0.01)
	assert_almost_eq(_view_of(player), Vector3.BACK, Vector3.ONE * 0.01, "looks into the zone")
	_press(KEY_6, true)
	assert_almost_eq(player.global_position, Vector3(0.0, -1.45, -78.0), Vector3.ONE * 0.01)
	assert_almost_eq(_view_of(player), Vector3.FORWARD, Vector3.ONE * 0.01)


func test_the_start_of_a_zone_depends_on_the_water() -> void:
	var player: Player = _add_player()
	var below: Vector3 = Vector3(0.0, -1.45, -27.8)
	var above: Vector3 = Vector3(-3.0, 3.1, -28.0)
	_add_zone(5, Vector3(0.0, -1.55, -51.5), {"Entry": below, "EntrySurge": above})
	_press(KEY_5, true)
	assert_almost_eq(player.global_position, below, Vector3.ONE * 0.01)
	_press(KEY_F3)
	_press(KEY_5, true)
	assert_almost_eq(player.global_position, above, Vector3.ONE * 0.01, "from the start of the surge")


func test_the_keys_reach_the_zones_of_the_game() -> void:
	_keys.free()
	var game: Node3D = add_child_autofree((load("res://level/game.tscn") as PackedScene).instantiate())
	var player: Player = game.find_children("*", "CharacterBody3D", true, false)[0]
	player.set_physics_process(false)
	var reached: int = 0
	for key: Key in STATES:
		_press(key, true)
		for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
			var zone: Zone = node
			_press((KEY_0 + zone.number) as Key, true)
			var entry: Vector3 = zone.get_entry(STATES[key])
			assert_almost_eq(player.global_position, entry, Vector3.ONE * 0.01, zone.name)
			var ahead: Vector3 = zone.get_floor_bounds().get_center() - player.global_position
			assert_gt(_view_of(player).dot(ahead), 0.0, "%s lies ahead" % zone.name)
			reached += 1
	assert_eq(reached, 7 * STATES.size())


## Whoever checks a zone comes back to it after a failure, in the water that was set for it.
func test_a_failure_leads_back_to_the_zone_that_was_asked_for() -> void:
	var player: Player = _add_player()
	var entry: Vector3 = Vector3(2.7, 5.6, 24.2)
	_add_zone(4, Vector3(2.7, 5.5, 26.5), {"Entry": entry})
	_press(KEY_F1, true)
	_press(KEY_4, true)
	assert_eq(QuestState.get_stage(), 2)
	player.place_at(Vector3(5.0, 1.0, 0.0), 1.0)
	_press(KEY_F3, true)
	QuestState.report_failure(&"hits")
	assert_almost_eq(player.global_position, entry, Vector3.ONE * 0.01)
	assert_almost_eq(_view_of(player), Vector3.BACK, Vector3.ONE * 0.01, "looks into the zone")
	assert_eq(WaterSystem.get_state(), WaterSystem.State.DROUGHT)


## In the real level and in all states: nobody comes back to a place where she drowns.
func test_a_failure_after_every_zone_key_leaves_her_above_the_water() -> void:
	var player: Player = _open_game()
	_clock.speed_up()
	for key: Key in STATES:
		_press(key, true)
		for number: int in range(1, 8):
			var title: String = "zone %d, %s" % [number, WaterSystem.State.keys()[STATES[key]]]
			_press((KEY_0 + number) as Key, true)
			var place: Vector3 = player.global_position
			await _ticks(3)
			player.place_at(Vector3(5.0, 5.6, 0.0))
			await _ticks(3)
			QuestState.report_failure(&"hits")
			await _ticks(60)
			assert_false(player.is_under_water(), title)
			assert_eq(WaterSystem.get_state(), STATES[key], title)
			# In a surge zone 6 begins on the platform. Its checkpoint counts at once.
			assert_lt(player.global_position.distance_to(place), 3.0, title)
	_clock.restore()


## The keys must not set a stage so late that a checkpoint on the way ahead does not count.
func test_after_every_zone_key_the_next_checkpoint_counts() -> void:
	const NEXT: Dictionary[int, int] = {1: 2, 2: 2, 3: 4, 4: 4}
	var player: Player = _open_game()
	_press(KEY_F1, true)
	for number: int in NEXT:
		_press((KEY_0 + number) as Key, true)
		await _ticks(3)
		assert_lt(QuestState.get_stage(), NEXT[number], "zone %d" % number)
		for node: Node in get_tree().root.find_children("*", "Area3D", true, false):
			var checkpoint: Checkpoint = node as Checkpoint
			if checkpoint != null and checkpoint.stage == NEXT[number] and checkpoint.step == 0:
				player.place_at(checkpoint.get_place().origin)
		await _ticks(3)
		assert_eq(QuestState.get_stage(), NEXT[number], "zone %d" % number)


## Nobody has to go back and talk to Teofila, Hnat or the guard before the story goes on.
func test_the_story_goes_on_after_every_zone_key() -> void:
	const FROM_THE_STATION: Array[StringName] = [
		&"bell_was_seen_ringing", &"bell_rings_by_itself", &"hnat_pays_for_the_answer"]
	const STAGE_OF: Dictionary[int, int] = {1: 1, 2: 1, 3: 2, 4: 2, 5: 4, 6: 4, 7: 4}
	_open_game()
	_press(KEY_F1, true)
	for number: int in STAGE_OF:
		QuestState.start_level(Transform3D.IDENTITY)
		_press((KEY_0 + number) as Key, true)
		var title: String = "zone %d" % number
		assert_eq(QuestState.get_stage(), STAGE_OF[number], title)
		assert_eq(QuestState.knows(&"water_mark_answered"), number > 2, title)
		assert_eq(FROM_THE_STATION.all(QuestState.knows), number > 4, title)
		assert_false(QuestState.knows(&"dam_will_break"), title + ": Ostap still has to tell her")
	# In the sluice hall the rest of the story needs only his word.
	WaterSystem.set_physics_process(true)
	_press(KEY_6, true)
	QuestState.learn(&"dam_will_break")
	_clock.speed_up()
	(get_tree().get_first_node_in_group(&"player") as Player).place_at(LastWays.FAR_GALLERY)
	await _ticks(roundi((WaterSystem.BALANCE.dam_cracks_out_there_s + 1.0) * 60.0))
	_clock.restore()
	assert_eq(QuestState.get_stage(), 5)


## Whoever looks at what the choice has changed goes from zone to zone in the last stage.
func test_after_the_choice_the_zone_keys_keep_the_last_stage() -> void:
	_open_game()
	_press(KEY_F4)
	assert_true(QuestState.choose(QuestState.SILENCE))
	for number: int in range(1, 8):
		_press((KEY_0 + number) as Key, true)
		assert_eq(QuestState.get_stage(), 5, "zone %d" % number)
		assert_eq(QuestState.get_choice(), QuestState.SILENCE)


func test_f4_begins_the_great_surge_from_every_stage_and_again() -> void:
	var player: Player = _open_game()
	watch_signals(QuestState)
	for zone: Key in [KEY_1, KEY_4, KEY_6]:
		_press(zone, true)
		_press(KEY_F4)
		_assert_stage_5_begins(player, "from zone %s" % OS.get_keycode_string(zone))
	WaterSystem.advance(10.0)
	player.place_at(Vector3(5.0, 5.6, 0.0))
	_press(KEY_F4)
	_assert_stage_5_begins(player, "in the middle of it")
	assert_true(QuestState.knows(&"dam_will_break"))
	assert_true(QuestState.knows(&"ostap_is_known"), "his name is in the subtitles")


func test_f4_does_not_take_the_choice_back() -> void:
	var player: Player = _open_game()
	_press(KEY_F4)
	assert_true(QuestState.choose(QuestState.TRUTH))
	player.place_at(Vector3(5.0, 5.6, 0.0))
	_press(KEY_F4)
	assert_eq(QuestState.get_choice(), QuestState.TRUTH)
	assert_false(QuestState.can_choose())
	assert_lt(player.global_position.distance_to(LANDING), 0.1, "the sluice hall is under water then")


func test_b_rings_the_bell_in_every_state_and_while_she_runs() -> void:
	watch_signals(QuestState)
	var rings: int = 0
	for key: Key in STATES:
		_press(key, true)
		for shift: bool in [false, true]:
			_press(KEY_B, shift)
			rings += 1
			assert_signal_emit_count(QuestState, "bell_rang", rings)
	assert_signal_emitted_with_parameters(QuestState, "bell_rang", [6.0])


func test_without_the_argument_no_key_works_and_nothing_is_shown() -> void:
	_keys.free()
	DebugKeys.are_on = false
	_keys = add_child_autofree(KEYS.instantiate())
	var player: Player = _add_player()
	_add_zone(4, Vector3(2.7, 5.5, 26.5), {"Entry": Vector3(2.7, 5.6, 24.2)})
	var before: Transform3D = player.global_transform
	watch_signals(QuestState)
	assert_false(_keys.visible)
	for key: Key in [KEY_F1, KEY_F3, KEY_F4, KEY_B, KEY_H, KEY_4]:
		for shift: bool in [false, true]:
			_press(key, shift)
	await wait_process_frames(2)
	assert_false(_keys.visible, "H does not show it either")
	assert_eq(WaterSystem.get_state(), WaterSystem.State.WORKING)
	assert_false(WaterSystem.is_moving())
	assert_eq(QuestState.get_stage(), 1)
	assert_eq(player.global_transform, before)
	assert_signal_not_emitted(QuestState, "bell_rang")
	assert_signal_not_emitted(QuestState, "checkpoint_restored")
	var zone: Zone = DebugKeys.find_zone(get_tree(), _event(KEY_4, true))
	assert_true(zone != null and zone.number == 4, "the free camera of the probe goes on using this")


func test_the_text_names_every_key() -> void:
	var help: String = (_keys.get_node("Panel/Rows/Help") as Label).text
	for key: String in ["F1", "F2", "F3", "F4 –", "Shift + 1 … 7", "B –", "H –"]:
		assert_string_contains(help, key)


func test_other_keys_do_nothing() -> void:
	var player: Player = _add_player()
	_add_zone(5, Vector3(0.0, -1.55, -51.5), {"Entry": Vector3(0.0, -1.45, -27.8)})
	var before: Transform3D = player.global_transform
	watch_signals(QuestState)
	_press(KEY_5)
	_press(KEY_9, true)
	_press(KEY_7, true)
	_press(KEY_F5)
	_press(KEY_V)
	var echo: InputEventKey = _event(KEY_F3, false)
	echo.echo = true
	_send(echo)
	var held: InputEventKey = _event(KEY_B, false)
	held.echo = true
	_send(held)
	assert_signal_not_emitted(QuestState, "bell_rang")
	assert_eq(QuestState.get_stage(), 1)
	assert_eq(player.global_transform, before)
	assert_eq(WaterSystem.get_state(), WaterSystem.State.WORKING)
	assert_true(_keys.visible)


## Otherwise she would ring the bell whenever she switches her lamp on.
func test_a_key_that_the_player_has_given_to_an_action_is_no_debug_key() -> void:
	var player: Player = _add_player()
	var entries: Dictionary[int, Vector3] = {1: Vector3(0.0, 3.1, 95.0), 2: Vector3(0.0, 0.3, 38.0), 5: Vector3(0.0, -1.45, -27.8)}
	for number: int in entries:
		_add_zone(number, entries[number] + Vector3(0.0, -0.1, -10.0), {"Entry": entries[number]})
	watch_signals(QuestState)
	Settings.set_key(&"lamp", _event(KEY_B, false))
	Settings.set_key(&"map", _event(KEY_H, false))
	Settings.set_key(&"crouch", _event(KEY_5, false))
	Settings.set_key(&"interact", _event(KEY_2, false))
	# The settings menu does not offer these.
	for key: Key in [KEY_F1, KEY_F4]:
		InputMap.action_add_event(&"strike", _event(key, false))
	var before: Vector3 = player.global_position
	for key: Key in [KEY_B, KEY_H, KEY_F1, KEY_F4]:
		_press(key)
	for key: Key in [KEY_5, KEY_2, KEY_F1]:
		_press(key, true)
	assert_signal_not_emitted(QuestState, "bell_rang")
	assert_signal_not_emitted(QuestState, "checkpoint_restored")
	assert_true(_keys.visible)
	assert_eq(player.global_position, before)
	assert_eq(WaterSystem.get_state(), WaterSystem.State.WORKING)
	_press(KEY_1, true)
	assert_almost_eq(player.global_position, entries[1], Vector3.ONE * 0.01, "1 is still the answer of the project")
	_press(KEY_F3)
	assert_eq(WaterSystem.get_state(), WaterSystem.State.SURGE, "the other keys work")
	Settings.reset()
	_press(KEY_2, true)
	assert_almost_eq(player.global_position, entries[2], Vector3.ONE * 0.01, "with the usual keys again")
	_press(KEY_B)
	assert_signal_emit_count(QuestState, "bell_rang", 1)


func test_after_the_end_of_the_level_the_text_is_gone_and_no_key_works() -> void:
	var player: Player = _add_player()
	_add_zone(4, Vector3(2.7, 5.5, 26.5), {"Entry": Vector3(2.7, 5.6, 24.2)})
	QuestState.begin_stage(5)
	assert_true(QuestState.choose(QuestState.SILENCE))
	assert_true(_keys.visible, "not before the end")
	var state: WaterSystem.State = WaterSystem.get_state()
	var before: Vector3 = player.global_position
	QuestState.end_level()
	assert_false(_keys.visible)
	watch_signals(QuestState)
	for key: Key in [KEY_H, KEY_F1, KEY_F4, KEY_B]:
		_press(key)
		assert_false(_keys.visible)
	_press(KEY_4, true)
	assert_eq(WaterSystem.get_state(), state)
	assert_eq(player.global_position, before)
	assert_signal_not_emitted(QuestState, "bell_rang")
	assert_signal_not_emitted(QuestState, "checkpoint_restored")


func _text() -> String:
	return (_keys.get_node("%Status") as Label).text


func _progress() -> String:
	return (_keys.get_node("%Progress") as Label).text


func _assert_stage_5_begins(player: Player, title: String) -> void:
	assert_eq(QuestState.get_stage(), 5, title)
	assert_true(QuestState.can_choose(), title)
	assert_almost_eq(QuestState.get_choice_left_s(), WaterSystem.BALANCE.choice_time_s, 0.1, title)
	assert_eq(WaterSystem.get_height(), WaterSystem.level_of(WaterSystem.State.DROUGHT), title)
	assert_eq(WaterSystem.get_state(), WaterSystem.State.SURGE, title)
	assert_eq(Zone.number_at(get_tree(), player.global_position), 6, title)
	assert_gt(player.global_position.y, 2.9, title + ": on the platform")


## The scene that the app starts, with the keys that belong to it. Its player moves.
func _open_game() -> Player:
	_keys.free()
	var game: Node3D = add_child_autofree((load("res://level/game.tscn") as PackedScene).instantiate())
	return game.find_children("*", "CharacterBody3D", true, false)[0]


func _add_player() -> Player:
	var player: Player = PLAYER.instantiate()
	add_child_autofree(player)
	player.set_physics_process(false)
	return player


func _view_of(player: Player) -> Vector3:
	return -player.global_basis.z


## A zone with a floor of 4 x 20 metres and the given markers.
func _add_zone(number: int, floor_middle: Vector3, markers: Dictionary[String, Vector3]) -> void:
	var zone: Zone = Zone.new()
	zone.number = number
	var parts: Dictionary[String, Node3D] = {}
	for part: String in ["Floor", "Markers"]:
		parts[part] = Node3D.new()
		parts[part].name = part
		zone.add_child(parts[part])
	var ground: Block = Block.new()
	ground.size = Vector3(4.0, 0.2, 20.0)
	ground.position = floor_middle
	parts["Floor"].add_child(ground)
	for marker_name: String in markers:
		var marker: Marker3D = Marker3D.new()
		marker.name = marker_name
		marker.position = markers[marker_name]
		parts["Markers"].add_child(marker)
	add_child_autofree(zone)


func _ticks(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


func _press(key: Key, shift: bool = false) -> void:
	_send(_event(key, shift))
	var release: InputEventKey = _event(key, shift)
	release.pressed = false
	_send(release)


func _event(key: Key, shift: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.shift_pressed = shift
	event.pressed = true
	return event


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
