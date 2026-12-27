extends PlayerTest
## What Myroslava says to herself: when each of her remarks comes, what it has to wait for, and what
## breaks it off. The player, her things, the lines and the VoicePlayer are real. The place is one
## floor that belongs to a zone, and the enemies stand still in the state that a test gives them.

const ASIDES: PackedScene = preload("res://level/asides/asides.tscn")
const FEELER: PackedScene = preload("res://actors/feeler.tscn")
const GUARD: PackedScene = preload("res://actors/mason_guard.tscn")
const BRICKWORK: PackedScene = preload("res://level/thin_brickwork.tscn")
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT

## No moment belongs to the footbridge alone.
const NOWHERE_SPECIAL: int = 2
const DRY_Y: float = 0.3
## No water comes up here after the choice either.
const HIGH_Y: float = 6.2
## A walkway before the inscription, over the floor and out of the water.
const ON_WALKWAY: Vector3 = Vector3(0.0, 3.5, -4.0)
## The longest line and a little more.
const LINE_S: float = 12.0
## Longer than any remark waits.
const LONG_S: float = 40.0


## Takes the place of the crowd: it does nothing but answer who is there.
class StandInDirector:
	extends CrowdDirector

	var people: Array[Resident] = []

	func _enter_tree() -> void:
		add_to_group(GROUP)

	func _ready() -> void:
		pass

	func _exit_tree() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func _physics_process(_delta: float) -> void:
		pass

	func get_residents() -> Array[Resident]:
		return people


var place: Node3D
var asides: Asides
var weapons: PlayerWeapons
## What she has said to herself, and in which physics tick each line began and ended.
var _said: Array[StringName] = []
## How many of them hear() has told of.
var _told: int = 0
var _began_at: Array[int] = []
var _ended_at: Array[int] = []
var _tick: int = 0
## Whether she may remark that nothing happens. In most tests she stands still for a long time.
var _gets_bored: bool = false
var _file: String = ScratchFiles.path_of("asides.json")


func before_each() -> void:
	WaterSystem.set_state_immediately(WORKING)
	for list: Array in [_said, _began_at, _ended_at]:
		list.clear()
	_told = 0
	_gets_bored = false
	# A test before may have ended while the bell rang.
	await until(func() -> bool: return not NoiseBus.is_masked(), 10.0)
	place = add_child_autofree(Node3D.new())
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)
	get_tree().physics_frame.connect(_on_tick)


func after_each() -> void:
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.line_ended.disconnect(_on_line_ended)
	get_tree().physics_frame.disconnect(_on_tick)
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	SaveGame.delete(_file)
	super()


func _on_tick() -> void:
	_tick += 1


func _on_line_began(id: StringName) -> void:
	if String(id).begins_with(Asides.PREFIX):
		_said.append(id)
		_began_at.append(_tick)


func _on_line_ended(id: StringName) -> void:
	if String(id).begins_with(Asides.PREFIX):
		_ended_at.append(_tick)


# The list of the moments


func test_every_line_belongs_to_exactly_one_moment_and_every_moment_has_lines() -> void:
	var used: Array[StringName] = []
	var names: Array[StringName] = []
	for moment: Asides.Moment in Asides.make_moments():
		assert_false(moment.name in names, "%s stands there once" % moment.name)
		names.append(moment.name)
		assert_gt(moment.lines.size(), 0, "%s has lines" % moment.name)
		assert_gt(moment.waits_s, 0.0, "%s can wait" % moment.name)
		if moment.kind == Asides.Kind.AGAIN:
			assert_eq(moment.lines.size(), 1, "%s has one line" % moment.name)
		elif moment.kind != Asides.Kind.ONCE:
			assert_gt(moment.lines.size(), 1, "%s has several lines" % moment.name)
		used.append_array(moment.lines)
	used.sort()
	var written: Array[StringName] = []
	for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(Lines.FILE)):
		if entry["kind"] == "aside":
			written.append(StringName(entry["id"] as String))
	written.sort()
	assert_eq(used, written)
	for name_of_list: Array[StringName] in [Asides.SHOUTS, Asides.TO_THE_END, Asides.SOON, Asides.AT_ONCE, Asides.AFTER_TALK, Asides.PLACES.keys()]:
		for name_in_list: StringName in name_of_list:
			assert_true(name_in_list in names, "%s is a moment" % name_in_list)


## A fact of this list that nobody teaches would leave a remark unsaid for ever.
func test_the_facts_are_those_that_she_learns_in_talks() -> void:
	var taught: String = FileAccess.get_file_as_string("res://data/talks.json")
	for fact: StringName in Asides.FIRST_TALKS.keys() + Asides.OSTAP_IS_KNOWN:
		assert_true(taught.contains('"%s"' % fact), "%s is taught" % fact)
	assert_gte(taught.count("_hides_the_tunnels"), Asides.HIDDEN_BY.max())


# Her thoughts about people


func test_after_the_first_talk_with_somebody() -> void:
	await begin()
	for fact: StringName in Asides.FIRST_TALKS:
		QuestState.learn(fact)
		assert_eq(await hear(LINE_S), line_of(Asides.FIRST_TALKS[fact]))
		await let_pause_pass()


## His last answer ends stage 1, and she says it behind the gate.
func test_what_she_thinks_of_the_guard_waits_for_his_gate() -> void:
	await begin(NOWHERE_SPECIAL, 1)
	QuestState.learn(&"water_mark_answered")
	assert_eq(await hear(5.0), &"")
	QuestState.set_checkpoint(2, Transform3D.IDENTITY)
	assert_eq(await hear(2.0), line_of(&"guard"))


func test_the_second_and_the_fourth_who_say_nothing_about_the_tunnels() -> void:
	await begin()
	for index: int in 5:
		QuestState.learn(StringName("somebody_%d_hides_the_tunnels" % index))
		var expected: StringName = &""
		if index + 1 in Asides.HIDDEN_BY:
			expected = line_of(&"hide", Asides.HIDDEN_BY.find(index + 1))
		assert_eq(await hear(10.0), expected, "after %d" % (index + 1))
		await let_pause_pass()


# The zones


## The bell rings every 20 s there, and she fits her sentences in between.
func test_the_three_lines_in_the_tunnel_come_one_after_another_between_the_rings() -> void:
	await begin(Asides.TUNNEL, 1)
	assert_eq(await hear(5.0), &"", "she listens to the bell first")
	QuestState.hear(Asides.ARRIVAL)
	QuestState.ring_bell()
	var rings_at: Array[int] = [_tick]
	var every: int = roundi(BALANCE.arrival_bell_every_s / TICK_S)
	while _ended_at.size() < 3 and _tick - rings_at[0] < every * 7:
		await ticks(1)
		if _tick - rings_at[-1] >= every:
			QuestState.ring_bell()
			rings_at.append(_tick)
	assert_eq(_said, lines_of(&"tunnel"))
	for ring: int in rings_at:
		for index: int in _ended_at.size():
			assert_false(_began_at[index] < ring and ring < _ended_at[index], "line %d, %d to %d, and the ring at %d" % [
					index, _began_at[index] - rings_at[0], _ended_at[index] - rings_at[0], ring - rings_at[0]])


func test_the_hall_on_the_first_visit_only() -> void:
	await begin(Asides.HALL)
	assert_eq(await hear(5.0), line_of(&"hall"))
	assert_eq(await hear(LINE_S), line_of(&"hall", 1))
	await let_pause_pass()
	assert_eq(await hear(5.0), &"")
	assert_false(line_of(&"wait") in _said, "she has not talked to everybody yet")


## A conversation has broken the first one off. What she wanted to say then is not said later.
func test_a_row_ends_with_a_talk() -> void:
	await begin(Asides.HALL)
	assert_eq(await hear(5.0), line_of(&"hall"))
	VoicePlayer.play(&"myroslava_arrival_01", player)
	assert_eq(await hear(30.0), &"")


func test_while_she_waits_for_the_drought() -> void:
	await begin(Asides.HALL)
	QuestState.hear(line_of(&"hall"))
	assert_eq(await hear(10.0), &"")
	QuestState.learn(Story.OFFER)
	assert_eq(await hear(5.0), line_of(&"hnat"), "about the last talk")
	assert_eq(await hear(LONG_S), line_of(&"wait"))
	assert_eq(await hear(LINE_S), line_of(&"wait", 1))


func test_the_dark_passage_and_its_water() -> void:
	await begin(Asides.PASSAGE, 3)
	assert_eq(await hear(6.0), line_of(&"passage"))
	await let_pause_pass()
	player.place_at(Vector3(0.0, water_y() - 0.5, 0.0))
	place.get_node("Zone").free()
	add_zone(Asides.PASSAGE, water_y() - 0.5)
	var word: StringName = await hear(5.0)
	assert_eq(word, line_of(&"water"), "depth %.2f, zone %d, %s, %s, %.1f, %.1f" % [player.get_depth(), asides._zone,
			QuestState.get_stage(), player.get_motion(), asides._quiet_s, asides._since_words_s])


func test_the_dry_canal_only_when_she_stands_in_it() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	var bed_y: float = HallLayout.section("hall")["canal_bed_y"]
	await begin(Asides.HALL, 3, bed_y)
	add_block(Vector3(6.0, DRY_Y, 0.0), Vector3(4.0, 0.3, 4.0))
	player.place_at(Vector3(6.0, DRY_Y, 0.0))
	assert_eq(await hear(5.0), &"", "not on the quay")
	player.place_at(Vector3(0.0, bed_y, 0.0))
	assert_eq(await hear(5.0), line_of(&"bed"))


func test_the_ring_that_is_one_too_many() -> void:
	await begin()
	QuestState.hear(line_of(&"teofila"))
	for ring: int in BALANCE.aside_bell_rings + 1:
		if ring == BALANCE.aside_bell_rings:
			QuestState.learn(&"bell_rings_by_itself")
		QuestState.ring_bell()
		var word: StringName = await hear(BALANCE.bell_mask_s + 5.0)
		assert_eq(word, line_of(&"bell") if ring == BALANCE.aside_bell_rings else &"", "ring %d" % ring)


func test_the_places_that_have_a_node(what: StringName = use_parameters([&"door", &"gate", &"wayback", &"dark"])) -> void:
	var node: Node3D = Marker3D.new()
	node.name = Asides.PLACES[what] + "2"
	node.position = Vector3(0.0, 1.6, -2.0)
	place.add_child(node)
	await begin(NOWHERE_SPECIAL, 4)
	assert_false(what in asides.get_missing_places())
	assert_eq(asides.get_missing_places().size(), Asides.PLACES.size() - 1)
	if what != &"dark":
		QuestState.report_failure(&"restart")
		player.turn_to(PI)
		assert_eq(await hear(5.0), line_of(&"again"), "she looks the other way")
		await let_pause_pass()
		player.turn_to(0.0)
	assert_eq(await hear(5.0), line_of(what))


## A level without the place on the walkway: she reads the inscription from below in the light of her lamp, and
## all lines follow one another, although she does not look there any more. Once in a game.
func test_the_inscription_on_the_sluice_without_a_walkway() -> void:
	_put_inscription()
	await begin(NOWHERE_SPECIAL, 4)
	assert_eq(await hear(20.0), &"", "she cannot read in the dark")
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(true)
	player.place_at(Vector3(0.0, DRY_Y, asides.sluice_read_at_m))
	assert_eq(await hear(5.0), &"", "the letters are too far away")
	player.place_at(Vector3(0.0, DRY_Y, 0.0))
	assert_eq(await hear(5.0), line_of(&"sluice"))
	player.turn_to(PI)
	for index: int in range(1, 5):
		assert_eq(await hear(LINE_S), line_of(&"sluice", index))
	await let_pause_pass()
	player.turn_to(0.0)
	assert_eq(await hear(5.0), &"", "she has read it")


## The owner's wish of Dec 27, 2026: when she has climbed up to the iron walkway she asks what it is, reads it,
## and at last asks where the sluice is opened. She needs no lamp, because a lantern burns there. In the water
## below she says nothing, whatever she looks at and however bright her lamp is.
func test_the_inscription_is_read_from_the_walkway() -> void:
	_put_walkway()
	await begin(NOWHERE_SPECIAL, 4)
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(true)
	assert_eq(await hear(20.0), &"", "from below")
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(false)
	player.place_at(ON_WALKWAY)
	var from: int = _tick
	assert_eq(await hear(5.0), line_of(&"sluice"))
	assert_between((_began_at[0] - from) * TICK_S, 0.5, 1.2, "she looks at it")
	for index: int in range(1, 5):
		assert_eq(await hear(LINE_S), line_of(&"sluice", index))
	for index: int in range(1, 5):
		assert_between((_began_at[index] - _ended_at[index - 1]) * TICK_S, asides.quiet_before_s - 0.1, asides.quiet_before_s + 0.2)
	await let_pause_pass()
	player.place_at(Vector3(0.0, DRY_Y, 0.0))
	await ticks(60)
	player.place_at(ON_WALKWAY)
	assert_eq(await hear(LONG_S), &"", "once in a game")


## She does not look at it, and goes on through the door at once. She speaks of it all the same.
func test_nobody_misses_the_inscription(how: String = use_parameters(["looks away", "goes on"])) -> void:
	_put_walkway()
	await begin(NOWHERE_SPECIAL, 4)
	player.place_at(ON_WALKWAY, PI * 0.5)
	var from: int = _tick
	if how == "goes on":
		press(KEY_W)
	assert_eq(await hear(5.0), line_of(&"sluice"))
	release(KEY_W)
	assert_between((_began_at[0] - from) * TICK_S, 1.2, 1.9)
	if how == "goes on":
		assert_lt(player.global_position.x, ON_WALKWAY.x - 2.0)
	for index: int in range(1, 5):
		assert_eq(await hear(LINE_S), line_of(&"sluice", index))


## She climbs up to it, and does not begin before she stands.
func test_the_inscription_waits_until_she_has_climbed_up() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	_put_walkway()
	add_rungs(ON_WALKWAY + Vector3(0.0, DRY_Y - ON_WALKWAY.y, 1.0), ON_WALKWAY.y - DRY_Y)
	await begin(NOWHERE_SPECIAL, 4)
	player.place_at(ON_WALKWAY + Vector3(0.0, DRY_Y - ON_WALKWAY.y, 1.9))
	press(KEY_W)
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.CLIMB, 5.0))
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.WALK, 10.0))
	release(KEY_W)
	assert_eq(_said, [] as Array[StringName], "not on the rungs")
	assert_eq(await hear(5.0), line_of(&"sluice"))
	assert_gt(player.global_position.y, ON_WALKWAY.y - 0.2)


## A talk cuts the row short. She goes on with it, where she stands or when she comes back.
func test_the_rest_of_the_inscription_is_not_lost(goes_away: bool = use_parameters([false, true])) -> void:
	_put_walkway()
	await begin(NOWHERE_SPECIAL, 4)
	player.place_at(ON_WALKWAY)
	assert_eq(await hear(5.0), line_of(&"sluice"))
	assert_eq(await hear(LINE_S), line_of(&"sluice", 1))
	if goes_away:
		player.place_at(Vector3(0.0, DRY_Y, 0.0))
	VoicePlayer.play(&"myroslava_arrival_01", player)
	await ticks(2)
	assert_eq(_ended_at.size(), 2)
	assert_true(await until(func() -> bool: return not VoicePlayer.is_talking(), LINE_S))
	if goes_away:
		assert_eq(await hear(20.0), &"", "not down there")
		player.place_at(ON_WALKWAY)
	for index: int in range(2, 5):
		assert_eq(await hear(LINE_S), line_of(&"sluice", index))


## What she has seen while the bell rang she speaks of afterwards, if she is still up there.
func test_on_the_walkway_she_waits_for_the_bell_and_for_whoever_hunts_her(what: String = use_parameters(["bell", "enemy"])) -> void:
	_put_walkway()
	await begin(NOWHERE_SPECIAL, 4)
	QuestState.hear(line_of(&"feeler"))
	for line: StringName in lines_of(&"hiding"):
		QuestState.hear(line)
	var feeler: Enemy = add_enemy(FEELER, ON_WALKWAY + Vector3(0.0, DRY_Y - ON_WALKWAY.y, asides.searched_within_m - 3.0))
	if what == "bell":
		QuestState.ring_bell()
	else:
		feeler._state = Enemy.State.SEARCH
	player.place_at(ON_WALKWAY)
	assert_eq(await hear(BALANCE.bell_mask_s - 0.5), &"")
	feeler._state = Enemy.State.IDLE
	assert_eq(await hear(4.0), line_of(&"sluice"))


## The year below the inscription comes after it: not before, not in the middle, and not if she has read only a part.
func test_the_year_on_the_gate_waits_for_the_inscription() -> void:
	_put_walkway()
	var node: Node3D = Marker3D.new()
	node.name = Asides.PLACES[&"gate"]
	node.position = Vector3(0.0, 1.6, -5.0)
	place.add_child(node)
	await begin(NOWHERE_SPECIAL, 4)
	assert_eq(await hear(LONG_S), &"", "she looks at it, but has not been up there")
	player.place_at(ON_WALKWAY)
	assert_eq(await hear(5.0), line_of(&"sluice"))
	VoicePlayer.play(&"myroslava_arrival_01", player)
	player.place_at(Vector3(0.0, DRY_Y, 0.0))
	assert_eq(await hear(LONG_S), &"", "nor has she read the rest")
	player.place_at(ON_WALKWAY)
	for index: int in range(1, 5):
		assert_eq(await hear(LINE_S), line_of(&"sluice", index))
	player.place_at(Vector3(0.0, DRY_Y, 0.0))
	assert_eq(await hear(LINE_S), line_of(&"gate"))


## The inscription hangs over the floor on which begin() puts her, and before it is the walkway.
func _put_walkway() -> void:
	add_block(ON_WALKWAY, Vector3(12.0, 0.1, 1.6))
	var up: Node3D = Marker3D.new()
	up.name = Asides.READING_PLACE
	up.position = ON_WALKWAY
	place.add_child(up)
	var letters: Node3D = Marker3D.new()
	letters.name = Asides.PLACES[&"sluice"]
	letters.position = ON_WALKWAY + Vector3(0.0, 2.0, -2.0)
	place.add_child(letters)


## She has read it and turns away while the bell rings. After the ring she speaks of it, if she has not gone away.
func test_the_inscription_waits_for_the_bell(goes_away: bool = use_parameters([false, true])) -> void:
	_put_inscription()
	await begin(NOWHERE_SPECIAL, 4)
	QuestState.ring_bell()
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(true)
	assert_eq(await hear(2.0), &"")
	if goes_away:
		player.place_at(Vector3(0.0, DRY_Y, asides.sluice_read_at_m))
	player.turn_to(PI)
	assert_eq(await hear(BALANCE.bell_mask_s + 2.0), &"" if goes_away else line_of(&"sluice"))


## An enemy keeps her from it. A second look counts, as long as she has said nothing.
func test_the_inscription_waits_until_nobody_hunts_her() -> void:
	_put_inscription()
	await begin(NOWHERE_SPECIAL, 4)
	QuestState.hear(line_of(&"feeler"))
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(true)
	var feeler: Enemy = add_enemy(FEELER, Vector3(0.0, DRY_Y, 7.0))
	feeler._state = Enemy.State.SEARCH
	assert_eq(await hear(20.0), &"")
	feeler.free()
	assert_eq(await hear(5.0), line_of(&"sluice"))


func test_the_inscription_says_nothing_to_her_once_she_knows_ostap() -> void:
	_put_inscription()
	await begin(NOWHERE_SPECIAL, 4)
	QuestState.learn(Asides.OSTAP_IS_KNOWN[0])
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(true)
	assert_eq(await hear(LONG_S), &"")


func _put_inscription() -> void:
	_put_mark(&"sluice", -2.0)


func _put_mark(what: StringName, z: float) -> void:
	var node: Node3D = Marker3D.new()
	node.name = Asides.PLACES[what]
	node.position = Vector3(0.0, 1.6, z)
	place.add_child(node)


## The end of the way back is a surprise: she curses in the light of her lamp, also when all other jokes are
## over, and comes nearer. Then she sees what kind of wall it is. Once in a game.
func test_the_wall_at_the_end_of_the_way_back(stage: int = use_parameters([4, QuestState.LAST_STAGE])) -> void:
	_put_mark(&"bricked", -3.0)
	await begin(NOWHERE_SPECIAL, stage)
	assert_eq(await hear(5.0), &"", "she does not see it in the dark")
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(true)
	assert_eq(await hear(2.0), line_of(&"bricked"))
	player.place_at(Vector3(0.0, DRY_Y, -2.6))
	assert_eq(await hear(LINE_S), line_of(&"bricked", 1))
	assert_between(_began_at[1] - _ended_at[0], roundi(asides.bricked_looked_at_s * 60.0) - 2, roundi(asides.bricked_looked_at_s * 60.0) + 8)
	await let_pause_pass()
	assert_eq(await hear(5.0), &"", "she has said it")


func test_the_wall_that_she_runs_into_in_the_dark() -> void:
	_put_mark(&"bricked", -1.0)
	await begin(NOWHERE_SPECIAL, 4)
	player.turn_to(PI)
	assert_eq(await hear(3.0), line_of(&"bricked"))
	player.place_at(Vector3(0.0, DRY_Y, 5.0))
	assert_eq(await hear(LINE_S), &"", "she has gone away from it")
	assert_eq(await hear(20.0), &"")
	player.place_at(Vector3(0.0, DRY_Y, 0.0))
	assert_eq(await hear(5.0), line_of(&"bricked", 1), "what the wall is like she says when she comes back")


## Whoever comes through the brickwork again finds nothing to remark on. Nor does she go on once it is open.
func test_there_is_nothing_to_say_about_a_brickwork_that_is_broken(breaks_after: int = use_parameters([0, 1])) -> void:
	var brickwork: ThinBrickwork = BRICKWORK.instantiate()
	brickwork.name = "ThinBrickwork"
	brickwork.position = Vector3(0.0, DRY_Y, -4.0)
	place.add_child(brickwork)
	_put_mark(&"bricked", -1.0)
	await begin(NOWHERE_SPECIAL, 4)
	if breaks_after > 0:
		assert_eq(await hear(5.0), line_of(&"bricked"))
	brickwork._skip()
	assert_true(brickwork.is_open())
	assert_eq(await hear(LINE_S), &"")


## She runs through the tunnel, and any pause between two remarks would be longer than that.
func test_the_two_remarks_about_the_tunnel_follow_one_another_at_once() -> void:
	_put_mark(&"wayback", -2.0)
	_put_mark(&"bricked", 3.0)
	await begin(NOWHERE_SPECIAL, 4)
	assert_eq(await hear(5.0), line_of(&"wayback"))
	await let_end()
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(true)
	player.turn_to(PI)
	assert_eq(await hear(asides.quiet_before_s + 1.0), line_of(&"bricked"))


func test_when_she_comes_back_to_a_fork() -> void:
	var fork: Node3D = Marker3D.new()
	fork.name = "AsideLost3"
	place.add_child(fork)
	await begin(NOWHERE_SPECIAL, 4)
	assert_eq(await hear(5.0), &"", "the first time")
	for index: int in 2:
		player.place_at(Vector3(8.0, DRY_Y, 0.0))
		assert_eq(await hear(asides.back_after_s + 1.0), &"")
		await let_pause_pass()
		player.place_at(Vector3(0.5, DRY_Y, 0.0))
		assert_eq(await hear(5.0), line_of(&"lost", index))
	player.place_at(Vector3(8.0, DRY_Y, 0.0))
	await ticks(60)
	player.place_at(Vector3(0.5, DRY_Y, 0.0))
	assert_eq(await hear(LINE_S), &"", "a few steps are no way")


# Her hands and feet


func test_cold_water_at_the_knees_and_deep_water() -> void:
	await begin(NOWHERE_SPECIAL, 1, water_y() - 0.6)
	assert_eq(await hear(1.5), line_of(&"wade"))
	await let_pause_pass()
	place.get_node("Zone").free()
	add_zone(NOWHERE_SPECIAL, water_y() - 4.0)
	assert_eq(await hear(8.0), line_of(&"swim"))


## The owner's wish of Dec 27, 2026: after the silence the water stands between her and the dam, and in it she
## is afraid. Soon after she is in it, and again only after a pause. No other remark is left there.
func test_the_deep_water_after_the_silence() -> void:
	await _begin_in_deep_water(Asides.SLUICE, QuestState.SILENCE)
	var from: int = _tick
	assert_eq(await hear(5.0), line_of(&"deep"))
	assert_between((_began_at[0] - from) * TICK_S, 0.5, 2.5)
	for time: int in 2:
		assert_eq(await hear(LONG_S), line_of(&"deep"))
		assert_between((_began_at[time + 1] - _ended_at[time]) * TICK_S, BALANCE.aside_pause_s, BALANCE.aside_pause_s + 1.0)
	await let_end()
	var other_floor: Node = place.get_node("Zone")
	other_floor.free()
	add_zone(Asides.SLUICE, water_y() + 0.1)
	player.place_at(Vector3(0.0, water_y() + 0.1, 0.0))
	assert_eq(await hear(LONG_S), &"", "she has come out")
	hit_her_from(add_enemy(FEELER, Vector3(1.0, water_y(), 0.0)))
	assert_eq(await hear(1.0), line_of(&"bitten"), "pain still makes her cry out")


## She says something else first. Then she need not wait long.
func test_the_deep_water_waits_for_what_is_said() -> void:
	await _begin_in_deep_water(Asides.SLUICE, QuestState.SILENCE, &"myroslava_silence_01")
	assert_eq(await hear(3.0), &"")
	assert_true(await until(func() -> bool: return not VoicePlayer.is_talking(), LINE_S))
	assert_eq(await hear(asides.quiet_before_s + 0.5), line_of(&"deep"))


func test_only_there_and_only_after_the_silence(where: String = use_parameters(["truth", "before", "hall", "shallow"])) -> void:
	var choice: StringName = {"truth": QuestState.TRUTH, "before": &""}.get(where, QuestState.SILENCE)
	await _begin_in_deep_water(Asides.HALL if where == "hall" else Asides.SLUICE, choice, &"",
			0.9 if where == "shallow" else 4.0)
	assert_eq(await hear(LONG_S), &"")


func test_water_over_her_chest_is_deep_for_whoever_still_walks() -> void:
	await _begin_in_deep_water(Asides.SLUICE, QuestState.SILENCE, &"", 1.15)
	assert_eq(player.get_motion(), Player.Motion.WALK)
	assert_eq(await hear(5.0), line_of(&"deep"))


## The choice lets the water rise, so she is put into it when it stands.
func _begin_in_deep_water(zone: int, choice: StringName, says: StringName = &"", depth_m: float = 4.0) -> void:
	await begin(zone, 4, HIGH_Y + 3.0)
	choose(choice)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	await ticks(2)
	place.get_node("Zone").free()
	var surface_y: float = WaterSystem.get_height_at(player.global_position)
	add_zone(zone, surface_y - depth_m)
	if not says.is_empty():
		VoicePlayer.play(says, player)
	player.place_at(Vector3(0.0, surface_y - minf(depth_m, 1.3), 0.0))
	await ticks(2)


## Whoever has jumped into deep water has not felt it at the knees first.
func test_after_swimming_the_cold_is_no_news() -> void:
	await begin(NOWHERE_SPECIAL, 1, water_y() - 4.0)
	assert_eq(await hear(8.0), line_of(&"swim"))
	place.get_node("Zone").free()
	add_zone(NOWHERE_SPECIAL, water_y() - 0.6)
	player.place_at(Vector3(0.0, water_y() - 0.6, 0.0))
	assert_eq(await hear(LONG_S), &"")


func test_the_lamp_that_goes_out_and_the_crank() -> void:
	await begin()
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	lamp.set_charge_s(BALANCE.aside_lamp_below_s + 2.0)
	assert_eq(await hear(5.0), &"", "switched off")
	lamp.set_switched_on(true)
	assert_eq(await hear(1.5), &"")
	assert_eq(await hear(5.0), line_of(&"lamp"))
	await let_pause_pass()
	lamp.set_switched_on(false)
	press(KEY_R)
	assert_eq(await hear(5.0), line_of(&"crank"))
	release(KEY_R)


func test_the_map_the_matches_and_the_stove() -> void:
	await begin()
	(player.get_node("Purse") as PlayerPurse).set_map(WORKING)
	(player.get_node("Map") as PlayerMap).unfold()
	assert_eq(await hear(5.0), line_of(&"map"))
	(player.get_node("Map") as PlayerMap).fold()
	await let_pause_pass()
	await use_thing(&"matches")
	assert_eq(await hear(5.0), line_of(&"matches"))
	await let_pause_pass()
	await use_thing(&"dry_gun")
	assert_eq(await hear(5.0), &"", "the gun is dry")
	weapons.set_damp(true)
	await ticks(10)
	await use_thing(&"dry_gun")
	assert_eq(await hear(5.0), line_of(&"stove"))


## The owner's wish of Dec 27, 2026: once, and what she says depends on the map that came second.
func test_her_two_maps_differ(second: StringName = use_parameters([PlayerPurse.FREE_MAP, PlayerPurse.TRUE_MAP])) -> void:
	await begin()
	QuestState.hear(line_of(&"map"))
	var purse: PlayerPurse = player.get_node("Purse")
	var map: PlayerMap = player.get_node("Map")
	var is_free: bool = second == PlayerPurse.FREE_MAP
	var first: StringName = PlayerPurse.TRUE_MAP if is_free else PlayerPurse.FREE_MAP
	purse.set_map(WORKING, first)
	map.unfold()
	assert_eq(await hear(LONG_S), &"", "with one map there is nothing to compare")
	map.fold()
	purse.set_map(WORKING, second)
	assert_eq(await hear(LONG_S), &"", "she looks at none")
	assert_false(QuestState.knows(Asides.MAPS_DIFFER))
	# As when somebody has just given it to her.
	purse.map_taken.emit(second)
	assert_eq(map.get_kind(), second)
	assert_eq(await hear(5.0), line_of(&"maps_differ", 0 if is_free else 1))
	assert_true(QuestState.knows(Asides.MAPS_DIFFER))
	await let_pause_pass()
	for kind: StringName in PlayerPurse.MAPS:
		purse.set_map(DROUGHT, kind)
		map.unfold(kind)
		assert_eq(await hear(LONG_S), &"", "only once, and the other line never")


func test_she_compares_her_maps_after_a_talk_and_with_the_new_one_in_her_hands() -> void:
	await begin()
	QuestState.hear(line_of(&"map"))
	var purse: PlayerPurse = player.get_node("Purse")
	var map: PlayerMap = player.get_node("Map")
	purse.set_map(WORKING, PlayerPurse.FREE_MAP)
	purse.set_map(WORKING, PlayerPurse.TRUE_MAP)
	map.unfold(PlayerPurse.FREE_MAP)
	assert_eq(await hear(LONG_S), &"", "the one that she knows already")
	VoicePlayer.play(&"myroslava_arrival_01", null)
	map.unfold(PlayerPurse.TRUE_MAP)
	await ticks(60)
	assert_eq(await hear(1.0), &"", "somebody talks")
	map.fold()
	VoicePlayer.break_off()
	assert_eq(await hear(5.0), &"", "she has put it away")
	assert_false(QuestState.knows(Asides.MAPS_DIFFER))
	VoicePlayer.play(&"myroslava_arrival_01", null)
	map.unfold(PlayerPurse.TRUE_MAP)
	await ticks(60)
	VoicePlayer.break_off()
	assert_eq(await hear(5.0), line_of(&"maps_differ", 1), "after the talk")


func test_her_two_maps_differ_only_once_also_after_loading() -> void:
	await begin()
	QuestState.hear(line_of(&"map"))
	var purse: PlayerPurse = player.get_node("Purse")
	purse.set_map(WORKING, PlayerPurse.TRUE_MAP)
	purse.set_map(WORKING, PlayerPurse.FREE_MAP)
	(player.get_node("Map") as PlayerMap).unfold(PlayerPurse.FREE_MAP)
	assert_eq(await hear(5.0), line_of(&"maps_differ"))
	QuestState.save_file = _file
	QuestState.save_game()
	assert_true(QuestState.prepare_saved_game())
	QuestState.save_file = ""
	asides.free()
	player.free()
	await begin_again()
	var map: PlayerMap = player.get_node("Map")
	for kind: StringName in PlayerPurse.MAPS:
		map.unfold(kind)
		assert_eq(map.get_kind(), kind, "she still has both")
		assert_eq(await hear(LONG_S), &"")


func test_the_second_long_ladder() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	add_block(Vector3(0.0, 6.0, -5.0), Vector3(10.0, 5.5, 10.0))
	add_rungs(Vector3(0.0, DRY_Y, 0.0), 5.7)
	await begin(NOWHERE_SPECIAL, 1)
	for climb: int in asides.tired_of_climbs:
		player.place_at(Vector3(0.0, DRY_Y, 1.0))
		press(KEY_W)
		var word: StringName = await hear(6.0)
		release(KEY_W)
		assert_eq(word, line_of(&"ladder") if climb == asides.tired_of_climbs - 1 else &"")


## As HangingLoad does it: it strikes from above, and nobody is there whom she could scold.
func test_a_load_that_falls_on_her_is_no_bite() -> void:
	await begin(NOWHERE_SPECIAL, 3)
	add_enemy(FEELER, Vector3(20.0, DRY_Y, 0.0))
	player.get_target_body().hit(player.global_position + Vector3.UP * 3.0)
	assert_eq(await hear(5.0), &"")
	hit_her_from(add_enemy(FEELER, Vector3(1.0, DRY_Y, 0.0)))
	assert_eq(await hear(1.0), line_of(&"bitten"))


## The harpoon goes through the glass and on into the wall.
func test_a_shot_through_a_lamp_is_no_miss() -> void:
	await begin(Asides.PASSAGE, 1)
	QuestState.hear(line_of(&"passage"))
	add_block(Vector3(0.0, 4.0, -6.0), Vector3(8.0, 4.0, 0.5))
	var glass: Shootable = add_child_autofree(Shootable.new())
	glass.size = Vector3(4.0, 4.0, 0.2)
	glass.global_position = Vector3(0.0, DRY_Y + 1.5, -3.0)
	watch_signals(glass)
	weapons.set_harpoons(1)
	await click_once()
	await ticks(60)
	await click_once()
	assert_eq(await hear(2.5), &"")
	assert_signal_emitted(glass, "was_struck")


func test_shots() -> void:
	await begin(Asides.PASSAGE, 1)
	QuestState.hear(line_of(&"passage"))
	add_block(Vector3(0.0, 4.0, -6.0), Vector3(8.0, 4.0, 0.5))
	weapons.set_harpoons(2)
	await click_once()
	await ticks(60)
	await click_once()
	assert_eq(await hear(2.5), line_of(&"miss"), "into the wall")
	assert_eq(await hear(LONG_S), &"", "the last harpoon was loaded while she spoke, and that is old now")
	await click_once()
	await ticks(60)
	await let_pause_pass()
	await click_once()
	assert_eq(await hear(3.5), line_of(&"empty"))
	await let_pause_pass()
	weapons.set_harpoons(2)
	await ticks(roundi((BALANCE.harpoon_reload_s + 0.5) / TICK_S))
	weapons.sounded.emit(&"gun_misfire")
	assert_eq(await hear(2.0), line_of(&"misfire"))


func test_the_last_harpoon() -> void:
	await begin(Asides.PASSAGE, 1)
	QuestState.hear(line_of(&"passage"))
	weapons.set_harpoons(2)
	await click_once()
	await ticks(60)
	player.turn_to(0.0, 0.8)
	await click_once()
	assert_eq(await hear(BALANCE.harpoon_reload_s + 4.0), line_of(&"last"))


func test_people_who_are_afraid_of_her_weapon() -> void:
	var director: StandInDirector = StandInDirector.new()
	var somebody: Resident = Resident.new()
	somebody.figure = Figure.new()
	place.add_child(somebody.figure)
	somebody.figure.position = Vector3(2.0, DRY_Y, -2.0)
	director.people = [somebody]
	place.add_child(director)
	await begin(Asides.HALL)
	QuestState.hear(line_of(&"hall"))
	await click_once()
	assert_eq(await hear(5.0), &"", "nobody has seen it")
	somebody.mood = Resident.Mood.HUSHED
	assert_eq(await hear(5.0), line_of(&"weapon"))
	director.people = []


## Whoever stands and looks for a while gets one line, and another one only much later.
func test_when_nothing_happens() -> void:
	_gets_bored = true
	await begin()
	assert_eq(await hear(BALANCE.aside_idle_after_s - 2.0), &"")
	assert_eq(await hear(5.0), line_of(&"idle"))
	assert_eq(await hear(LONG_S * 2.0), &"", "not again while she stands")
	for time: int in BALANCE.aside_turns_every:
		player.turn_to(0.3 * (time + 1))
		var word: StringName = await hear(BALANCE.aside_idle_after_s + 5.0)
		assert_eq(word, line_of(&"idle", 1) if time == BALANCE.aside_turns_every - 1 else &"", "time %d" % time)


func test_after_a_failure_but_not_after_loading() -> void:
	await begin()
	QuestState.report_failure(&"hits")
	assert_eq(await hear(5.0), line_of(&"again"))
	await let_pause_pass()
	QuestState.save_file = _file
	QuestState.save_game()
	assert_true(QuestState.prepare_saved_game())
	QuestState.save_file = ""
	QuestState.start_level(Transform3D.IDENTITY)
	assert_eq(await hear(20.0), &"")


# Enemies


func test_the_first_feeler_is_seen_in_the_light_or_heard() -> void:
	await begin(NOWHERE_SPECIAL, 3)
	var feeler: Feeler = add_enemy(FEELER, Vector3(0.0, DRY_Y, -6.0)) as Feeler
	assert_eq(await hear(5.0), &"", "in the dark")
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(true)
	assert_eq(await hear(5.0), line_of(&"feeler"))
	feeler.free()


func test_a_bite_a_blow_and_what_follows() -> void:
	await begin(NOWHERE_SPECIAL, 3)
	var feeler: Feeler = add_enemy(FEELER, Vector3(1.0, DRY_Y, 0.0)) as Feeler
	feeler._state = Enemy.State.ATTACK
	hit_her_from(feeler)
	assert_eq(await hear(1.0), line_of(&"bitten"))
	await let_end()
	feeler._is_dead = true
	assert_eq(await hear(2.0), &"", "8 s between two shouts, and 3 s after the kill it is old")
	await ticks(480)
	feeler.free()
	var guard: MasonGuard = add_enemy(GUARD, Vector3(-1.0, DRY_Y, 0.0)) as MasonGuard
	guard._state = Enemy.State.ATTACK
	hit_her_from(guard)
	assert_eq(await hear(1.0), line_of(&"struck"))
	await let_end()
	await ticks(480)
	guard._state = Enemy.State.RETREAT
	assert_eq(await hear(1.0), line_of(&"flees"))
	await let_end()
	await ticks(480)
	var other: Feeler = add_enemy(FEELER, Vector3(0.0, DRY_Y, 6.0)) as Feeler
	await ticks(20)
	other._is_dead = true
	assert_eq(await hear(1.0), line_of(&"killed"))


func test_a_guard_who_comes_and_one_who_searches() -> void:
	await begin(NOWHERE_SPECIAL, 3)
	var guard: MasonGuard = add_enemy(GUARD, Vector3(0.0, DRY_Y, 9.0)) as MasonGuard
	guard._state = Enemy.State.ATTACK
	assert_eq(await hear(2.0), line_of(&"mason"))
	await let_pause_pass()
	guard._state = Enemy.State.SEARCH
	assert_eq(await hear(5.0), line_of(&"hiding"))


func test_many_feelers_and_the_water_with_them(depth_m: float = use_parameters([0.0, 0.6])) -> void:
	await begin(Asides.SLUICE, 4, water_y() - depth_m if depth_m > 0.0 else DRY_Y)
	QuestState.hear(line_of(&"feeler"))
	QuestState.hear(line_of(&"wade"))
	for index: int in asides.swarm_from:
		add_enemy(FEELER, Vector3(index, DRY_Y, 9.0))
		if index == 0:
			assert_eq(await hear(5.0), line_of(&"pool") if depth_m > 0.0 else &"")
			await let_pause_pass()
	assert_eq(await hear(5.0), line_of(&"swarm"))


# What she waits for


func test_never_over_a_talk_a_question_or_the_bell(what: String = use_parameters(["talk", "question", "bell", "rumour"])) -> void:
	await begin()
	match what:
		"talk":
			VoicePlayer.play(&"myroslava_arrival_01", null)
		"question":
			VoicePlayer.ask(["1", "2"])
		"bell":
			QuestState.ring_bell()
		"rumour":
			VoicePlayer.play_rumour(&"resident_1_boat_01", null)
	QuestState.learn(&"sych_sells_maps")
	hit_her_from(add_enemy(FEELER, Vector3(1.0, DRY_Y, 0.0)))
	assert_eq(await hear(1.4), &"", "not even a cry")
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	await until(func() -> bool: return not NoiseBus.is_masked(), 10.0)
	var over_at: int = _tick
	if what != "bell":
		assert_eq(await hear(5.0), line_of(&"sych"))
		assert_gte((_began_at[0] - over_at) * TICK_S, asides.quiet_before_s - 0.05, "and not at once")


## Nobody has to wait for her: a conversation begins at once, and the rest of her line is not said.
func test_a_talk_breaks_her_remark_off() -> void:
	await begin()
	QuestState.learn(&"sych_sells_maps")
	await hear(5.0)
	assert_false(VoicePlayer.is_talking(), "what blocks a talk with E")
	VoicePlayer.play(&"myroslava_arrival_01", player)
	await ticks(2)
	assert_eq(_ended_at.size(), 1)
	assert_true(VoicePlayer.is_talking())
	assert_eq(await hear(LONG_S), &"")


func test_so_long_between_two_remarks_and_what_is_old_is_not_said() -> void:
	await begin()
	QuestState.learn(&"sych_sells_maps")
	await hear(5.0)
	await let_end()
	await use_thing(&"matches")
	assert_eq(await hear(BALANCE.aside_pause_s + 10.0), &"", "too late for the matches")
	QuestState.learn(&"maps_get_old")
	await hear(5.0)
	await let_end()
	await ticks(roundi((BALANCE.aside_pause_s - 5.0) / TICK_S))
	QuestState.learn(&"hnat_pays_for_the_answer")
	assert_eq(await hear(10.0), line_of(&"hnat"))
	assert_almost_eq((_began_at[2] - _ended_at[1]) * TICK_S, BALANCE.aside_pause_s, 0.2)


func test_so_long_between_two_shouts_which_need_no_quiet() -> void:
	await begin(NOWHERE_SPECIAL, 3)
	var feeler: Enemy = add_enemy(FEELER, Vector3(1.0, DRY_Y, 0.0))
	feeler._state = Enemy.State.ATTACK
	QuestState.learn(&"sych_sells_maps")
	assert_eq(await hear(5.0), &"", "an enemy is about to strike")
	feeler._state = Enemy.State.IDLE
	assert_eq(await hear(5.0), line_of(&"sych"), "what she thinks of people waits for 8 s")
	hit_her_from(feeler)
	assert_eq(await hear(0.5), line_of(&"bitten"), "in the middle of her own remark")
	await let_end()
	weapons.sounded.emit(&"harpoon_wall")
	assert_eq(await hear(3.0), &"")
	await ticks(roundi((BALANCE.aside_shout_pause_s - 3.5) / TICK_S))
	weapons.sounded.emit(&"harpoon_wall")
	assert_eq(await hear(2.0), line_of(&"miss"))
	assert_almost_eq((_began_at[2] - _ended_at[1]) * TICK_S, BALANCE.aside_shout_pause_s, 0.2)


## The first time at once, then every third time, and none again before all have been heard.
func test_turns() -> void:
	await begin(NOWHERE_SPECIAL, 3)
	var turns: int = lines_of(&"bitten").size()
	var bites: int = 0
	var feeler: Enemy = add_enemy(FEELER, Vector3(0.0, DRY_Y, 12.0))
	var spoken_at: Array[int] = []
	for time: int in BALANCE.aside_turns_every * (turns + 1) + 1:
		bites += 1
		# Not through the player, who would fail at the third.
		asides._happens(&"bitten")
		if await hear(1.0) != &"":
			spoken_at.append(bites)
		await let_end()
		await ticks(roundi((BALANCE.aside_shout_pause_s + 0.2) / TICK_S))
	var expected: Array[int] = []
	for index: int in turns + 2:
		expected.append(1 + index * BALANCE.aside_turns_every)
	assert_eq(spoken_at, expected)
	assert_eq(_said.slice(0, turns), lines_of(&"bitten"))
	assert_eq(_said.slice(turns), lines_of(&"bitten").slice(0, 2))
	feeler.free()


## Then it is serious. Only pain is left.
func test_no_jokes_once_she_has_talked_to_ostap(because: String = use_parameters(["he is known", "stage 5"])) -> void:
	await begin(NOWHERE_SPECIAL, 4)
	if because == "stage 5":
		QuestState.set_checkpoint(QuestState.LAST_STAGE, Transform3D.IDENTITY)
	else:
		QuestState.learn(Asides.OSTAP_IS_KNOWN[0])
	weapons.sounded.emit(&"harpoon_wall")
	QuestState.learn(&"sych_sells_maps")
	assert_eq(await hear(10.0), &"")
	hit_her_from(add_enemy(FEELER, Vector3(1.0, DRY_Y, 0.0)))
	assert_eq(await hear(1.0), line_of(&"bitten"))


func test_she_does_not_begin_before_a_ring_that_would_drown_it_out() -> void:
	await begin(NOWHERE_SPECIAL, 3)
	QuestState.ring_bell()
	await ticks(roundi((BALANCE.bell_interval_s - 2.0) / TICK_S))
	QuestState.learn(&"sych_sells_maps")
	assert_eq(await hear(1.8), &"")
	QuestState.ring_bell()
	assert_eq(await hear(BALANCE.bell_mask_s + 3.0), line_of(&"sych"), "it waits while the bell rings")


# The mantra


## The first time after a walk of 10 to 20 s, then after every pause, and never the same verses twice.
func test_in_the_dark_she_whispers_her_mantra_and_the_next_verses_after_a_pause() -> void:
	await begin(Asides.TUNNEL)
	assert_eq(await hear(LONG_S), &"", "she stands")
	var walked_from: int = _tick
	assert_eq(await stroll(30.0), mantra(1))
	assert_between((_began_at[0] - walked_from) * TICK_S, asides.mantra_first_s.x, asides.mantra_first_s.y + 0.5)
	assert_false(VoicePlayer.is_busy(), "nobody has to wait for it")
	for time: int in 3:
		assert_eq(await stroll(260.0), mantra(2 if time % 2 == 0 else 1))
		assert_almost_eq((_ended_at[time] - _began_at[time]) * TICK_S, asides._length_of(_said[time]) + 0.15, 0.1, "to its end")
		assert_between((_began_at[time + 1] - _ended_at[time]) * TICK_S, asides.mantra_pause_s.x,
				asides.mantra_pause_s.y + asides.mantra_walk_s + 1.0)


## Outside of all zones lies the long tunnel back to the hall.
func test_where_it_comes_in_the_dark(zone: int = use_parameters([0, 1, 5, 6])) -> void:
	await begin(zone if zone > 0 else NOWHERE_SPECIAL)
	if zone == 0:
		(place.get_node("Zone") as Zone).remove_from_group(Zone.GROUP)
	QuestState.hear(line_of(&"passage"))
	assert_eq(await stroll(30.0), mantra(1))


## The owner's wish of Dec 27, 2026: also while she walks about in the settlement, and there in any light.
func test_among_people_it_comes_in_any_light(zone: int = use_parameters([2, 3, 4, 7])) -> void:
	await begin(zone)
	for line: StringName in lines_of(&"hall"):
		QuestState.hear(line)
	_put_lamp()
	assert_gt((player.get_node("Camera/Lamp") as PlayerLamp).get_light_at(player.get_eyes()),
			(player.get_node("Camera/Lamp") as PlayerLamp).dark_below)
	assert_eq(await stroll(30.0), mantra(1))
	for time: int in 2:
		assert_eq(await stroll(260.0), mantra(2 if time == 0 else 1))
		assert_gt((_began_at[time + 1] - _ended_at[time]) * TICK_S, asides.mantra_pause_s.x)


## Among people she holds no weapon while she whispers, does not run, and is silent while somebody tells something.
func test_among_people_it_does_not_come(why: String = use_parameters(["weapon", "runs", "stands", "rumours", "bell"])) -> void:
	await begin(Asides.HALL)
	for line: StringName in lines_of(&"hall") + lines_of(&"weapon") + lines_of(&"miss") + lines_of(&"last"):
		QuestState.hear(line)
	match why:
		"weapon":
			await click_once()
			assert_true(player.get_target_body().holds_weapon)
		"runs":
			press(KEY_SHIFT)
		"stands":
			assert_eq(await hear(LONG_S), &"")
			return
	var disturb: Callable = func() -> void:
		if why == "rumours" and not VoicePlayer.is_busy() and asides._since_talk_s > asides.mantra_after_words_s - 1.0:
			VoicePlayer.play_rumour(&"resident_1_boat_01", null)
		elif why == "bell" and asides._since_ring_s > BALANCE.bell_mask_s - 0.5:
			QuestState.ring_bell()
	get_tree().physics_frame.connect(disturb)
	assert_eq(await stroll(LONG_S), &"")
	get_tree().physics_frame.disconnect(disturb)


## The residents tell a rumour every 12 to 25 s. She begins so soon after one that the next cannot cut her off,
## and not while it may come. If nobody speaks for longer than that, nobody is near.
func test_among_people_she_ends_before_the_next_rumour() -> void:
	await begin(Asides.HALL)
	for line: StringName in lines_of(&"hall"):
		QuestState.hear(line)
	asides._mantra_after_walk_s = 0.0
	asides._since_talk_s = BALANCE.rumour_shortest_pause_s - asides._length_of(mantra(1)) + 0.1
	var from: int = _tick
	var left_s: float = BALANCE.rumour_longest_pause_s - asides._since_talk_s
	assert_eq(await stroll(30.0), mantra(1))
	assert_almost_eq((_began_at[0] - from) * TICK_S, left_s, 0.3, "too late for this pause")
	await until(func() -> bool: return _ended_at.size() == 1, LINE_S)
	asides._mantra_pause_left_s = 0.0
	assert_true(VoicePlayer.play_rumour(&"resident_1_boat_01", null))
	await ticks(2)
	VoicePlayer.break_off_rumour()
	from = _tick
	assert_eq(await stroll(30.0), mantra(2))
	assert_almost_eq((_began_at[-1] - from) * TICK_S, asides.mantra_after_words_s, 0.3)
	await until(func() -> bool: return _ended_at.size() == 2, LINE_S)
	assert_lt((_ended_at[-1] - from) * TICK_S, BALANCE.rumour_shortest_pause_s)


## She draws the weapon in the middle of a verse.
func test_a_weapon_among_people_breaks_it_off() -> void:
	await begin(Asides.HALL)
	for line: StringName in lines_of(&"hall") + lines_of(&"weapon"):
		QuestState.hear(line)
	assert_eq(await stroll(30.0), mantra(1))
	await ticks(60)
	await click_once()
	assert_true(await until(func() -> bool: return _ended_at.size() == 1, 0.5))


## Bright enough for the whole floor, as a lamp of the station.
func _put_lamp() -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.omni_range = 60.0
	light.light_energy = 100.0
	light.position = Vector3(0.0, 8.0, 0.0)
	light.add_to_group(PlayerLamp.LAMP_GROUP)
	place.add_child(light)
	return light


func test_not_in_the_light_of_a_lamp_of_the_station() -> void:
	await begin(Asides.TUNNEL)
	var light: OmniLight3D = _put_lamp()
	assert_eq(await stroll(LONG_S), &"")
	light.hide()
	(player.get_node("Camera/Lamp") as PlayerLamp).set_charge_s(BALANCE.lamp_charge_s)
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(true)
	assert_eq(await stroll(30.0), mantra(1), "her own lamp does not count")


func test_not_while_she_runs_or_swims(how: String = use_parameters(["runs", "swims"])) -> void:
	await begin(Asides.TUNNEL, 2, water_y() - 4.0 if how == "swims" else DRY_Y)
	QuestState.hear(line_of(&"swim"))
	QuestState.hear(line_of(&"wade"))
	if how == "runs":
		press(KEY_SHIFT)
	assert_eq(await stroll(LONG_S), &"")
	if how == "runs":
		release(KEY_SHIFT)
		assert_eq(await stroll(30.0), mantra(1))
		press(KEY_W)
		press(KEY_SHIFT)
		await ticks(40)
		assert_eq(_ended_at.size(), 1, "she needs her breath")


func test_not_near_an_enemy(what: String = use_parameters(["feeler", "guard", "hunter"])) -> void:
	await begin(Asides.TUNNEL)
	var enemy: Enemy = add_enemy(FEELER if what == "feeler" else GUARD, Vector3.ZERO)
	var is_there: Callable = func() -> void:
		match what:
			"feeler":
				enemy.global_position = player.global_position + Vector3(asides.mantra_begins_m - 0.5, 0.0, 0.0)
			"guard":
				enemy.global_position = player.global_position + Vector3(BALANCE.guard_sees_lamp_m - 1.0, 0.0, 0.0)
			"hunter":
				enemy.global_position = player.global_position + Vector3(asides.mantra_hunted_m - 1.0, 0.0, 0.0)
				enemy._state = Enemy.State.SEARCH
	get_tree().physics_frame.connect(is_there)
	QuestState.hear(line_of(&"hiding"))
	assert_eq(await stroll(LONG_S), &"")
	get_tree().physics_frame.disconnect(is_there)
	enemy._state = Enemy.State.IDLE
	enemy.global_position = Vector3(0.0, -60.0, 0.0)
	assert_eq(await stroll(5.0), mantra(1), "and as soon as it has gone")


## Before the end of the verses she would come too near to an enemy who is still far enough away, if it is
## ahead of her. It does not matter behind her.
func test_not_on_the_way_to_an_enemy() -> void:
	await begin(Asides.TUNNEL)
	for line: StringName in lines_of(&"hiding"):
		QuestState.hear(line)
	var enemy: Enemy = add_enemy(FEELER, Vector3(0.0, -60.0, 0.0))
	var away: Array[float] = [asides.mantra_begins_m + 3.0]
	var is_there: Callable = func() -> void:
		# Where she walks, which is for a moment not where she looks when she turns round.
		var way: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z)
		enemy.global_position = player.global_position + (way.normalized() if way.length() > 0.1 else -player.global_basis.z) * away[0]
	get_tree().physics_frame.connect(is_there)
	assert_eq(await stroll(LONG_S), &"")
	away[0] = -away[0]
	assert_eq(await stroll(5.0), mantra(1))
	get_tree().physics_frame.disconnect(is_there)


## She falls silent in the middle of a word, and it does not come again for a long time.
func test_an_enemy_who_comes_breaks_it_off(what: String = use_parameters(["feeler", "guard", "blow"])) -> void:
	await begin(Asides.TUNNEL)
	assert_eq(await stroll(30.0), mantra(1))
	await ticks(120)
	var from: int = _tick
	match what:
		"feeler":
			add_enemy(FEELER, player.global_position + Vector3(asides.mantra_ends_m - 0.5, 0.0, 0.0))
		"guard":
			add_enemy(GUARD, player.global_position + Vector3(BALANCE.guard_sees_lamp_m - 1.0, 0.0, 0.0))
		"blow":
			player.get_target_body().hit(player.global_position + Vector3.UP * 3.0)
	var sound: AudioStreamPlayer3D = VoicePlayer._mantra_sound
	assert_true(await until(func() -> bool: return _ended_at.size() == 1, 0.2))
	assert_true(sound.playing, "it dies away")
	assert_true(await until(func() -> bool: return not sound.playing, 1.0))
	assert_lte((_tick - from) * TICK_S, 0.35)
	# So little of it was heard that the short pause counts, but danger makes that longer too.
	assert_between(asides._mantra_pause_left_s, asides.mantra_again_s + asides.mantra_after_danger_s - 1.0,
			asides.mantra_again_s + asides.mantra_after_danger_s)


func test_after_danger_it_does_not_come_for_a_while(what: String = use_parameters(["hunter", "blow"])) -> void:
	await begin(Asides.TUNNEL)
	for line: StringName in lines_of(&"hiding"):
		QuestState.hear(line)
	if what == "hunter":
		var hunter: Enemy = add_enemy(FEELER, player.global_position + Vector3(asides.searched_within_m - 1.0, 0.0, 0.0))
		hunter._state = Enemy.State.SEARCH
		await ticks(20)
		hunter.free()
	else:
		player.get_target_body().hit(player.global_position + Vector3.UP * 3.0)
	assert_eq(await stroll(asides.mantra_after_danger_s - 1.0), &"")
	assert_eq(await stroll(30.0), mantra(1))


## Whoever fails again and again hears it all the same: a failure does not begin the whole pause anew. But it
## does not come at once either.
func test_a_failure_does_not_put_it_off_for_ever() -> void:
	await begin(Asides.TUNNEL)
	QuestState.hear(line_of(&"again"))
	QuestState.hear(line_of(&"again", 1))
	QuestState.hear(line_of(&"again", 2))
	assert_eq(await stroll(30.0), mantra(1))
	await until(func() -> bool: return _ended_at.size() == 1, LINE_S)
	var left_s: float = asides.mantra_after_danger_s + 50.0
	asides._mantra_pause_left_s = left_s
	await ticks(roundi(40.0 / TICK_S))
	QuestState.report_failure(&"hits")
	await ticks(2)
	assert_almost_eq(asides._mantra_pause_left_s, left_s - 40.0, 0.5)
	asides._mantra_pause_left_s = 5.0
	QuestState.report_failure(&"hits")
	await ticks(2)
	assert_almost_eq(asides._mantra_pause_left_s, asides.mantra_after_danger_s, 0.5)


## Whoever wants to speak begins at once, and so does the bell.
func test_whatever_else_is_said_breaks_it_off(
		what: String = use_parameters(["talk", "question", "rumour", "whisper", "bell", "shot"])) -> void:
	await begin(Asides.TUNNEL)
	assert_eq(await stroll(30.0), mantra(1))
	await ticks(120)
	match what:
		"talk":
			VoicePlayer.play(&"myroslava_arrival_01", player)
			await ticks(1)
			assert_true(VoicePlayer.is_talking())
		"question":
			VoicePlayer.ask(["1", "2"])
		"rumour":
			assert_true(VoicePlayer.play_rumour(&"resident_1_boat_01", null))
		"whisper":
			assert_gt(VoicePlayer.play_whisper(&"resident_1_whisper_01", null), 0.0)
		"bell":
			QuestState.ring_bell()
		"shot":
			weapons.sounded.emit(&"harpoon_shot")
	assert_eq(_ended_at.size(), 1, "at once")
	VoicePlayer.break_off()
	assert_eq(await stroll(asides.mantra_again_s - 1.0), &"", "and the rest of it is not said")


## A rumour that cuts it off at the first words must not cost her the whole pause. At the last ones it has been
## heard, and does not come again before its time.
func test_cut_off_at_once_it_soon_comes_again(share: float = use_parameters([0.2, 0.8])) -> void:
	await begin(Asides.TUNNEL)
	assert_eq(await stroll(30.0), mantra(1))
	await ticks(roundi(asides._length_of(mantra(1)) * share / TICK_S))
	assert_true(VoicePlayer.play_rumour(&"resident_1_boat_01", null))
	assert_eq(_ended_at.size(), 1)
	VoicePlayer.break_off_rumour()
	assert_eq(await stroll(260.0), mantra(2), "the other verses all the same")
	var pause_s: float = (_began_at[-1] - _ended_at[0]) * TICK_S
	if share < asides.mantra_heard_from:
		assert_between(pause_s, asides.mantra_again_s, asides.mantra_again_s + asides.mantra_walk_s + 1.0)
	else:
		assert_gt(pause_s, asides.mantra_pause_s.x)


## Her own remark comes after a breath, and the pause after a remark does not begin with the mantra. If the
## remark can wait, she whispers the verses to their end, and stops in the middle if it cannot.
func test_a_remark_comes_after_the_mantra_or_breaks_it_off(can_wait: bool = use_parameters([true, false])) -> void:
	await begin(Asides.TUNNEL)
	assert_eq(await stroll(30.0), mantra(1))
	await ticks(120)
	QuestState.learn(&"sych_sells_maps")
	if not can_wait:
		asides._moments[&"sych"].left_s = 2.0
	assert_eq(await hear(LINE_S), line_of(&"sych"))
	var sounded_s: float = (_ended_at[0] - _began_at[0]) * TICK_S
	if can_wait:
		assert_almost_eq(sounded_s, asides._length_of(mantra(1)) + 0.15, 0.1, "to its end")
	else:
		assert_lt(sounded_s, 2.5)
	assert_almost_eq((_began_at[1] - _ended_at[0]) * TICK_S, asides.quiet_before_s, 0.2)


## The bell rings there every 20 s, and is silent for 14 of them.
func test_in_the_entrance_tunnel_it_fits_between_two_rings() -> void:
	await begin(Asides.TUNNEL, 1)
	QuestState.hear(Asides.ARRIVAL)
	for line: StringName in lines_of(&"tunnel"):
		QuestState.hear(line)
	var every: int = roundi(BALANCE.arrival_bell_every_s / TICK_S)
	var rings_at: Array[int] = []
	var ring: Callable = func() -> void:
		if rings_at.is_empty() or _tick - rings_at[-1] >= every:
			rings_at.append(_tick)
			QuestState.ring_bell()
	get_tree().physics_frame.connect(ring)
	assert_eq(await stroll(90.0), mantra(1))
	await stroll(30.0)
	get_tree().physics_frame.disconnect(ring)
	assert_almost_eq((_ended_at[0] - _began_at[0]) * TICK_S, asides._length_of(mantra(1)) + 0.15, 0.1, "no ring has cut it off")


func test_not_from_the_talk_with_ostap_until_the_choice_and_not_after_the_bell(
		when: String = use_parameters(["he is known", "stage 5", "truth"])) -> void:
	await begin(Asides.WALKWAY, 4, HIGH_Y)
	if when == "he is known":
		QuestState.learn(Asides.OSTAP_IS_KNOWN[0])
	else:
		choose(QuestState.TRUTH if when == "truth" else &"")
	assert_eq(await stroll(LONG_S * 2.0), &"")


## After the silence once more, on the way back alone.
func test_once_after_the_silence(zone: int = use_parameters([0, 7])) -> void:
	await begin(Asides.SLUICE, 4, HIGH_Y)
	choose(QuestState.SILENCE)
	assert_eq(await stroll(LONG_S), &"", "not while she gets away")
	var ground: Zone = place.get_node("Zone")
	ground.number = Asides.WALKWAY
	if zone == 0:
		ground.remove_from_group(Zone.GROUP)
	assert_eq(await stroll(LONG_S), mantra(1))
	assert_eq(await stroll(260.0), &"", "never again")
	assert_almost_eq((_ended_at[0] - _began_at[0]) * TICK_S, asides._length_of(mantra(1)) + 0.15, 0.1, "to its end")


## Whatever hunts by sound does not hear it. She stands still, because her steps are a noise.
func test_it_is_no_noise() -> void:
	await begin(Asides.TUNNEL)
	assert_eq(await stroll(30.0), mantra(1))
	await ticks(60)
	watch_signals(NoiseBus)
	await ticks(roundi(3.0 / TICK_S))
	assert_eq(_ended_at.size(), 0, "she still whispers")
	assert_signal_not_emitted(NoiseBus, "noise_emitted")


func test_after_loading_it_does_not_come_at_once() -> void:
	await begin(Asides.TUNNEL)
	assert_eq(await stroll(30.0), mantra(1))
	await ticks(60)
	QuestState.save_file = _file
	QuestState.save_game()
	assert_true(QuestState.prepare_saved_game())
	QuestState.save_file = ""
	asides.free()
	player.free()
	await begin_again()
	var from: int = _tick
	assert_eq(await stroll(260.0), mantra(2), "another one than before")
	assert_gte((_began_at[1] - from) * TICK_S, asides.mantra_pause_s.x)


# The saved game


func test_what_she_has_said_is_not_said_again_after_a_failure_or_loading() -> void:
	await begin()
	(player.get_node("Purse") as PlayerPurse).set_map(WORKING)
	var map: PlayerMap = player.get_node("Map")
	map.unfold()
	assert_eq(await hear(5.0), line_of(&"map"))
	await let_pause_pass()
	QuestState.save_file = _file
	QuestState.save_game()
	QuestState.report_failure(&"hits")
	await hear(5.0)
	await let_pause_pass()
	map.fold()
	await ticks(20)
	map.unfold()
	assert_eq(await hear(LINE_S), &"", "after a failure")
	assert_true(line_of(&"map") in SaveGame.read_from(_file).lines_heard)
	assert_true(QuestState.prepare_saved_game())
	QuestState.save_file = ""
	asides.free()
	player.free()
	await begin_again()
	(player.get_node("Map") as PlayerMap).unfold()
	assert_true((player.get_node("Map") as PlayerMap).is_unfolded())
	assert_eq(await hear(LINE_S), &"", "after loading")


## The VoicePlayer outlives the level.
func test_she_falls_silent_when_the_level_goes() -> void:
	await begin()
	QuestState.learn(&"sych_sells_maps")
	await hear(5.0)
	asides.free()
	assert_false(VoicePlayer.is_busy())


# Helpers


func line_of(moment: StringName, index: int = 0) -> StringName:
	return StringName("%s%s_%02d" % [Asides.PREFIX, moment, index + 1])


func lines_of(moment: StringName) -> Array[StringName]:
	for found: Asides.Moment in Asides.make_moments():
		if found.name == moment:
			return found.lines
	return []


func water_y() -> float:
	return WaterSystem.get_height()


func add_zone(number: int, floor_y: float) -> void:
	var zone: Zone = Zone.new()
	zone.name = "Zone"
	zone.number = number
	var ground: Node3D = Node3D.new()
	ground.name = "Floor"
	zone.add_child(ground)
	var block: Block = Block.new()
	block.size = Vector3(40.0, 0.5, 40.0)
	block.position.y = floor_y - 0.25
	ground.add_child(block)
	place.add_child(zone)


## She stands on the floor of a zone, in a stage, and has said nothing yet.
func begin(zone: int = NOWHERE_SPECIAL, stage: int = 2, floor_y: float = DRY_Y) -> void:
	add_zone(zone, floor_y)
	await start_at(Vector3(0.0, floor_y, 0.0))
	QuestState.set_checkpoint(stage, Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y, 0.0)))
	if not _gets_bored:
		QuestState.hear(line_of(&"idle"))
	await _listen()


## The player tells QuestState herself that the level begins.
func begin_again() -> void:
	await start_at(Vector3(0.0, DRY_Y, 0.0))
	await _listen()


func _listen() -> void:
	weapons = player.get_node("Camera/Weapons")
	asides = ASIDES.instantiate()
	place.add_child(asides)
	await ticks(2)


## Her mantra. The recordings are counted from 1.
func mantra(number: int) -> StringName:
	return line_of(Asides.MANTRA, number - 1)


## She walks to and fro on the floor until she begins a line, or for so long. The same as hear().
func stroll(seconds: float) -> StringName:
	press(KEY_W)
	for index: int in ceili(seconds / TICK_S):
		if _said.size() > _told:
			break
		if absf(player.global_position.z) > 12.0:
			player.turn_to(0.0 if player.global_position.z > 0.0 else PI)
		await get_tree().physics_frame
	release(KEY_W)
	return await hear(0.0)


## The dam has cracked, and she has done this, or nothing yet.
func choose(choice: StringName) -> void:
	QuestState.learn(Asides.OSTAP_IS_KNOWN[0])
	QuestState.begin_stage(QuestState.LAST_STAGE)
	if not choice.is_empty():
		assert_true(QuestState.choose(choice))


## The next line that she says to herself, if it has begun by then, or empty. So no line goes
## unnoticed.
func hear(seconds: float) -> StringName:
	await until(func() -> bool: return _said.size() > _told, seconds)
	if _said.size() == _told:
		return &""
	_told += 1
	return _said[_told - 1]


func let_end() -> void:
	assert_true(await until(func() -> bool: return not VoicePlayer.is_busy(), LINE_S))


## Until she may make another remark.
func let_pause_pass() -> void:
	await let_end()
	await ticks(roundi((BALANCE.aside_pause_s + 0.2) / TICK_S))


## An enemy that does nothing by itself.
func add_enemy(scene: PackedScene, at: Vector3) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.position = at
	place.add_child(enemy)
	enemy.set_physics_process(false)
	# A feeler has gone down to the water, below the floor.
	enemy.global_position = at
	return enemy


func hit_her_from(enemy: Enemy) -> void:
	player.get_target_body().hit(enemy.global_position)


func use_thing(gives: StringName) -> void:
	var thing: Interactable = Interactable.new()
	thing.gives = gives
	place.add_child(thing)
	thing.global_position = player.get_eyes() + Vector3(0.0, -0.1, -1.2)
	player.turn_to(0.0)
	await ticks(3)
	await tap(KEY_E)
	thing.free()


func click_once() -> void:
	click()
	await ticks(2)
