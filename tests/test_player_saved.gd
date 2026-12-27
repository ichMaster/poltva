extends PlayerTest
## Criterion 4.5 where it concerns the player: what she carries goes into the saved game and comes
## out of it again in a new level, the way QuestState does it, and without anything being told to
## her a second time.

const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const MAP_CRATE: PackedScene = preload("res://level/trade/map_crate.tscn")
const MAP_BOARD: PackedScene = preload("res://level/trade/map_offer.tscn")
const PLACE: Vector3 = Vector3(3.0, 0.0, 2.0)
const PLACE_YAW: float = 1.1

var lamp: PlayerLamp
var weapons: PlayerWeapons
var purse: PlayerPurse


func before_each() -> void:
	add_block(Vector3.ZERO, Vector3(40.0, 0.5, 40.0))
	for stage: int in [2, 3, 4, 5]:
		QuestState.set_place(stage, Transform3D(Basis(Vector3.UP, PLACE_YAW), PLACE))


func after_each() -> void:
	super()
	QuestState._to_load = null
	QuestState.start_level(Transform3D.IDENTITY)


## A level begins with this saved game, or without one, and nobody puts her anywhere.
func _start_level(save: SaveGame = null) -> void:
	if is_instance_valid(player):
		remove_child(player)
	QuestState._to_load = save
	player = PLAYER.instantiate()
	add_child_autofree(player)
	lamp = player.get_node("Camera/Lamp")
	weapons = player.get_node("Camera/Weapons")
	purse = player.get_node("Purse")


func _save_now() -> SaveGame:
	var save: SaveGame = SaveGame.new()
	save.stage = QuestState.get_stage()
	save.water = WaterSystem.get_state()
	QuestState.saving.emit(save)
	return save


## A game in which she has got something of everything.
func _rich_save(stage: int = 4) -> SaveGame:
	var save: SaveGame = SaveGame.new()
	save.stage = stage
	save.harpoons = 5
	save.lamp_charge_s = 123.5
	save.gun_is_damp = true
	save.matches = 7
	save.rags = 2
	save.has_map = true
	save.map_water = SURGE
	save.has_free_map = true
	save.free_map_water = DROUGHT
	return save


func _poor_save() -> SaveGame:
	var save: SaveGame = SaveGame.new()
	save.stage = 2
	save.has_wrench = false
	return save


func _hers_in(save: SaveGame) -> Dictionary[String, Variant]:
	return {
		"harpoons": save.harpoons, "wrench": save.has_wrench, "lamp": save.lamp_charge_s, "damp": save.gun_is_damp,
		"matches": save.matches, "rags": save.rags, "map": save.has_map, "map water": save.map_water,
		"free map": save.has_free_map, "free map water": save.free_map_water,
	}


func _hers() -> Dictionary[String, Variant]:
	return {
		"harpoons": weapons.get_harpoons(), "wrench": weapons.has_wrench(),
		# The file keeps thousandths of a second.
		"lamp": snappedf(lamp.get_charge_s(), 0.001),
		"damp": weapons.is_damp(), "matches": purse.get_matches(), "rags": purse.get_rags(),
		"map": purse.has_map(PlayerPurse.TRUE_MAP), "map water": purse.get_map_state(PlayerPurse.TRUE_MAP),
		"free map": purse.has_map(PlayerPurse.FREE_MAP), "free map water": purse.get_map_state(PlayerPurse.FREE_MAP),
	}


func test_every_field_there_and_back() -> void:
	for save: SaveGame in [_rich_save(), _poor_save(), _rich_save(2)]:
		_start_level(save)
		assert_eq(_hers(), _hers_in(save), "taken out of the saved game")
		assert_eq(_hers_in(_save_now()), _hers_in(save), "and written into the next one")


func test_what_she_has_got_in_the_game_is_there_in_the_next_level() -> void:
	_start_level()
	await ticks(3)
	assert_eq(weapons.get_harpoons(), BALANCE.harpoon_start_count)
	for gift: StringName in [&"harpoon", &"matches", &"rag", &"true_map", &"free_map"]:
		var thing: Interactable = Interactable.new()
		thing.position = Vector3(0.0, 1.5, -1.2)
		thing.gives = gift
		thing.amount = 3
		add_child_autofree(thing)
		await ticks(2)
		await tap(KEY_E)
		thing.enabled = false
		if (player.get_node("Map") as PlayerMap).is_unfolded():
			# Otherwise she cannot reach for the next thing.
			await tap(KEY_M)
	await tap(KEY_F)
	await ticks(300)
	weapons.set_damp(true)
	var before: Dictionary[String, Variant] = _hers()
	assert_eq([before["harpoons"], before["matches"], before["rags"]], [BALANCE.harpoon_start_count + 3, BALANCE.matches_at_start + 3, 3])
	assert_eq([before["map"], before["map water"], before["free map"], before["free map water"]], [true, WORKING, true, WORKING])
	assert_lt(float(before["lamp"]), BALANCE.lamp_start_charge_s - 4.0)
	var save: SaveGame = _save_now()
	_start_level()
	assert_ne(_hers(), before, "a new game begins with nothing of it")
	assert_eq(weapons.get_harpoons(), BALANCE.harpoon_start_count)
	_start_level(save)
	assert_eq(_hers(), before)


func test_a_loaded_game_begins_at_its_place_unhurt_and_with_free_hands() -> void:
	_start_level()
	var condition: PlayerCondition = player.get_node("Condition")
	player.get_target_body().hit(Vector3.ZERO)
	assert_eq(condition.get_hits(), 1)
	await tap(KEY_F)
	await tap(KEY_Q)
	assert_true(weapons.is_drawn())
	_start_level(_rich_save())
	assert_almost_eq(feet(), PLACE, Vector3.ONE * 0.001)
	assert_almost_eq(player.rotation.y, PLACE_YAW, 0.001)
	await ticks(10)
	assert_eq((player.get_node("Condition") as PlayerCondition).get_hits(), 0)
	assert_true(player.takes_keys())
	assert_false(weapons.is_drawn())
	assert_true(weapons.is_loaded(), "one of the harpoons is in the gun")
	assert_false(lamp.is_lit())


## A game saved before there was such a fact has the map and not the fact. The one from Yurchyk has no tunnels.
func test_a_map_of_sych_in_a_loaded_game_shows_her_the_tunnels() -> void:
	var only_the_free_one: SaveGame = _poor_save()
	only_the_free_one.has_free_map = true
	for save: SaveGame in [_rich_save(), _poor_save(), only_the_free_one]:
		assert_false(PlayerPurse.ON_THE_MAP in save.facts_known)
		_start_level(save)
		assert_eq(QuestState.knows(PlayerPurse.ON_THE_MAP), save.has_map)


## Notes, numbers, hints and sounds are for what changes while she plays.
func test_nothing_is_told_or_heard_again() -> void:
	_start_level(_rich_save())
	for index: int in 30:
		for text: Node in player.find_children("*", "Label", true, false):
			assert_false((text as Label).is_visible_in_tree(), "%s, tick %d" % [text.name, index])
		for sound: Node in player.find_children("*", "AudioStreamPlayer", true, false):
			assert_false((sound as AudioStreamPlayer).playing, sound.name)
		await ticks(1)


## In the first stage a loaded game is as good as a new one.
func test_the_hints_of_the_lamp_come_only_in_the_first_stage() -> void:
	for stage: int in [1, 2, 4]:
		var save: SaveGame = _rich_save(stage)
		save.lamp_charge_s = BALANCE.lamp_dims_below_s * 0.5
		_start_level(save)
		var hint: Label = lamp.get_node("Hints/Hint")
		var is_told: bool = await until(func() -> bool: return hint.visible, lamp.dark_before_hint_s + 2.0)
		assert_eq(is_told, stage == 1, "in the dark, stage %d" % stage)
		await tap(KEY_F)
		assert_true(lamp.is_lit())
		await ticks(5)
		assert_eq(hint.visible, stage == 1, "with a weak lamp, stage %d" % stage)


## The first map tells its key, and this is not the first one any more.
func test_the_key_of_the_map_is_not_told_again() -> void:
	var save: SaveGame = _rich_save()
	save.matches = 3
	save.has_free_map = false
	_start_level(save)
	player.place_at(Vector3.ZERO)
	await _offer_map()
	await tap(KEY_E)
	assert_eq(purse.get_map_state(), WaterSystem.State.DROUGHT, "stage 4 begins in the drought")
	assert_eq((purse.get_node("Screen/Note") as Label).text, "Сірники: 0")


## Right after loading, before the water moves for the first time.
func test_what_she_does_not_need_is_known_at_once() -> void:
	for map_water: WaterSystem.State in [DROUGHT, WORKING]:
		var save: SaveGame = _rich_save()
		save.water = DROUGHT
		save.map_water = map_water
		_start_level(save)
		assert_eq(WaterSystem.get_state(), DROUGHT)
		player.place_at(Vector3.ZERO)
		var offer: Interactable = await _offer_map()
		var reach: Label = player.get_node("Screen/Reach")
		assert_eq(reach.text, "Мапа на цю воду вже є" if map_water == DROUGHT else "E – Мапа – 3 сірники")
		# Both are solid.
		remove_child(offer)
		offer = await _offer_map(MAP_BOARD)
		assert_eq(reach.text, "Мапа на цю воду вже є", "her map from Yurchyk is for the drought in both")
		# Both are solid.
		remove_child(offer)
		var sheet: MapSheet = player.get_node("Map/Paper/Sheet")
		assert_true(sheet.is_true_one(), "the first one lies ready")
		assert_eq(sheet.get_state(), map_water, "the sheet is drawn for it")
	# The same for the stove, which dries the gun.
	for is_damp: bool in [true, false]:
		var save: SaveGame = _rich_save()
		save.gun_is_damp = is_damp
		_start_level(save)
		player.place_at(Vector3.ZERO)
		var stove: Interactable = Interactable.new()
		stove.position = Vector3(0.0, 1.5, -1.2)
		stove.gives = &"dry_gun"
		stove.prompt = "Висушити"
		stove.prompt_without_need = "Сухо"
		add_child_autofree(stove)
		await ticks(3)
		assert_eq((player.get_node("Screen/Reach") as Label).text, "E – Висушити" if is_damp else "Сухо")
		stove.enabled = false


func _offer_map(scene: PackedScene = MAP_CRATE) -> Interactable:
	var offer: Interactable = scene.instantiate()
	offer.position = Vector3(0.0, 0.0, -1.3)
	offer.rotation.y = PI
	add_child_autofree(offer)
	player.turn_to(0.0, -0.55)
	await ticks(3)
	return offer


## With one exception: she never has fewer harpoons than at the last checkpoint.
func test_a_failure_does_not_bring_back_what_the_file_held() -> void:
	_start_level(_rich_save())
	await ticks(3)
	assert_true(purse.pay(4))
	purse.add_rags(-1)
	weapons.set_harpoons(3)
	weapons.set_damp(false)
	lamp.set_charge_s(50.0)
	var before: Dictionary[String, Variant] = _hers()
	QuestState.report_failure(&"hits")
	await ticks(3)
	before["harpoons"] = 5
	assert_eq(_hers(), before)


func test_without_the_wrench_there_is_no_blow() -> void:
	for has_wrench: bool in [true, false]:
		var save: SaveGame = _poor_save()
		save.has_wrench = has_wrench
		_start_level(save)
		await ticks(3)
		for pressed: bool in [true, false]:
			var event: InputEventMouseButton = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_RIGHT
			event.pressed = pressed
			Input.parse_input_event(event)
		Input.flush_buffered_events()
		await ticks(2)
		assert_eq(weapons.is_drawn(), has_wrench)
