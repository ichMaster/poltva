extends PlayerTest
## What becomes of a harpoon after the shot: it stays in the wall or lies on the ground until she
## takes it with E, one that has met somebody is lost, and none vanishes before she can fetch it.
## After a failure and in a loaded game she never has fewer than at the last checkpoint.
##
## And what is heard of it: the noise where it strikes comes after the one of the shot. That a feeler
## goes there and not to her is in test_harpoon_lure.gd.

const PICKUPS: PackedScene = preload("res://level/pickups.tscn")
const IN_WALL: String = "E – Витягти гарпун"
const ON_GROUND: String = "E – Підняти гарпун"
const START: int = 5

var weapons: PlayerWeapons
var _noises: Array[Dictionary] = []
var _sounds: Array[StringName] = []


func before_each() -> void:
	_noises.clear()
	_sounds.clear()
	NoiseBus.noise_emitted.connect(_on_noise)


func after_each() -> void:
	NoiseBus.noise_emitted.disconnect(_on_noise)
	QuestState.start_level(Transform3D.IDENTITY)
	super()


func _on_noise(place: Vector3, radius: float, source: StringName) -> void:
	_noises.append({"place": place, "radius": radius, "source": source})


func _begin(feet_at: Vector3 = Vector3.ZERO) -> void:
	add_block(Vector3.ZERO, Vector3(80.0, 0.5, 80.0))
	await _stand_at(feet_at)


## The gun is in her hands and loaded.
func _stand_at(feet_at: Vector3) -> void:
	await start_at(feet_at)
	weapons = player.get_node("Camera/Weapons")
	weapons.sounded.connect(func(sound: StringName) -> void: _sounds.append(sound))
	await tap(KEY_Q)
	await ticks(40)
	_noises.clear()
	_sounds.clear()


func _look_at(place: Vector3) -> void:
	var way: Vector3 = place - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


## A shot, and enough time for the harpoon to come to rest and for the next one to be in the gun.
func _shoot_at(place: Vector3) -> void:
	_look_at(place)
	click()
	await ticks(ceili(BALANCE.harpoon_reload_s / TICK_S) + 10)


func _out() -> Array[Harpoon]:
	var result: Array[Harpoon] = []
	for node: Node in weapons.get_children():
		if node is Harpoon and (node as Harpoon).is_out():
			result.append(node as Harpoon)
	return result


func _prompt() -> String:
	var label: Label = player.get_node("Screen/Reach")
	return label.text if label.visible else ""


func _strikes() -> Array[Dictionary]:
	return _noises.filter(func(noise: Dictionary) -> bool: return noise["source"] == Harpoon.NOISE)


# Taking it back


func test_begins_with_several_and_reloads_in_two_seconds() -> void:
	assert_eq(BALANCE.harpoon_start_count, START)
	assert_eq(BALANCE.harpoon_reload_s, 2.0)
	await _begin()
	var spares: Array[Node] = weapons.get_node("View/Gun/Spares").get_children()
	for left: int in range(START, -1, -1):
		assert_eq(weapons.get_harpoons(), left)
		var seen: int = spares.filter(func(spare: Node3D) -> bool: return spare.visible).size()
		assert_eq(seen, clampi(left - 1, 0, spares.size()), "one is in the gun, the others on its side")
		assert_eq(weapons.is_loaded(), left > 0)
		await _shoot_at(Vector3(0.0, 1.0, -60.0))


## Out of brickwork, wood and the floor. The number is right in every moment.
func test_pulls_a_harpoon_out_of_what_it_sticks_in() -> void:
	await _begin()
	var kinds: Dictionary[String, Block.Kind] = {
		"brick": Block.Kind.BRICK, "wood": Block.Kind.WOOD, "iron": Block.Kind.METAL,
	}
	for kind: String in kinds:
		var wall: Block = add_block(Vector3(0.0, 3.0, -1.7), Vector3(4.0, 3.0, 0.4))
		wall.kind = kinds[kind]
		await ticks(2)
		await _pull_out(Vector3(0.0, 1.4, -1.5), kind)
		wall.free()
	await _pull_out(Vector3(0.0, 0.0, -1.0), "floor")


func _pull_out(place: Vector3, where: String) -> void:
	_sounds.clear()
	await _shoot_at(place)
	assert_eq(weapons.get_harpoons(), START - 1, where)
	assert_eq(_out().size(), 1, where)
	assert_eq(_prompt(), IN_WALL, where)
	await tap(KEY_E)
	assert_eq(weapons.get_harpoons(), START, where)
	assert_eq(_out().size(), 0, "%s: it is not there any more" % where)
	assert_true(&"harpoon_out" in _sounds, "%s: it is heard" % where)
	assert_eq((weapons.get_node("Screen/Count") as Label).text, "%d" % START, where)
	assert_true((weapons.get_node("Screen/Count") as Label).visible, where)
	await ticks(2)
	assert_eq(_prompt(), "", where)
	await tap(KEY_E)
	assert_eq(weapons.get_harpoons(), START, "%s: only once" % where)


func test_only_within_reach() -> void:
	await _begin()
	add_block(Vector3(0.0, 3.0, -8.2), Vector3(4.0, 3.0, 0.4))
	await _shoot_at(Vector3(0.0, 1.4, -8.0))
	assert_eq(_prompt(), "")
	await tap(KEY_E)
	assert_eq(weapons.get_harpoons(), START - 1)
	player.place_at(Vector3(0.0, 0.0, -6.6))
	_look_at(Vector3(0.0, 1.4, -8.0))
	await ticks(3)
	assert_eq(_prompt(), IN_WALL)


## What has flown as far as it can lies on the ground, and is picked up there.
func test_picks_up_one_that_has_fallen() -> void:
	await _begin()
	await _shoot_at(Vector3(0.0, player.get_eyes().y, -60.0))
	var harpoon: Harpoon = _out()[0]
	assert_true(harpoon.is_stuck())
	assert_almost_eq(harpoon.global_position.y, 0.0, 0.05)
	player.place_at(harpoon.global_position + Vector3(0.0, 0.0, 1.4))
	_look_at(harpoon.global_position + Vector3(0.0, 0.0, 0.3))
	await ticks(3)
	assert_eq(_prompt(), ON_GROUND)
	await tap(KEY_E)
	assert_eq(weapons.get_harpoons(), START)
	assert_eq(_out().size(), 0)


func test_one_that_has_met_somebody_is_lost() -> void:
	await _begin()
	var target: Target = Target.new()
	target.position = Vector3(0.0, 0.0, -3.0)
	add_child_autofree(target)
	watch_signals(target)
	await _shoot_at(target.get_middle())
	assert_signal_emit_count(target, "was_hit", 1)
	assert_eq(weapons.get_harpoons(), START - 1)
	assert_eq(_out().size(), 0)


## She can never have shot more than those she began with and those that lie in the level, and for so
## many there is room. So the oldest never vanishes to make room for a new one.
func test_none_vanishes_while_she_could_fetch_it() -> void:
	var pickups: Node = add_child_autofree(PICKUPS.instantiate())
	var most: int = BALANCE.harpoon_start_count
	for pickup: HarpoonPickup in pickups.get_children():
		most += pickup.amount
	pickups.free()
	assert_lte(most, PlayerWeapons.MOST_HARPOONS_OUT)
	await _begin()
	var wall: Block = add_block(Vector3(0.0, 3.0, -4.2), Vector3(8.0, 3.0, 0.4))
	for index: int in most:
		weapons.set_harpoons(1)
		_look_at(Vector3(-3.0 + 6.0 * index / most, 1.4, -4.0))
		click()
		await ticks(20)
	assert_eq(_out().size(), most, "all are still in the wall")
	wall.position.y += 0.2
	await ticks(2)
	for harpoon: Harpoon in _out():
		assert_true(harpoon.is_stuck() and harpoon.visible)
	assert_eq(_out().size(), most)


## Brickwork that she knocks out, and the heap of a load that hangs again, go in this way.
func test_it_falls_when_what_it_was_in_is_gone() -> void:
	await _begin()
	var wall: Block = add_block(Vector3(0.0, 3.0, -4.2), Vector3(8.0, 3.0, 0.4))
	await _shoot_at(Vector3(0.0, 1.4, -4.0))
	var harpoon: Harpoon = _out()[0]
	assert_true(harpoon.is_stuck())
	wall.process_mode = Node.PROCESS_MODE_DISABLED
	await ticks(90)
	assert_true(harpoon.is_out() and harpoon.is_stuck() and harpoon.visible)
	assert_almost_eq(harpoon.global_position.y, 0.0, 0.1, "it lies on the ground")
	var noises: int = _strikes().size()
	assert_eq(noises, 1, "its fall is not another strike")


# After a failure, and in a loaded game


func test_a_failure_leaves_her_no_fewer_than_the_checkpoint() -> void:
	await _begin()
	add_block(Vector3(0.0, 3.0, -4.2), Vector3(8.0, 3.0, 0.4))
	await _shoot_at(Vector3(-1.0, 1.4, -4.0))
	QuestState.checkpoint_reached.emit(2)
	assert_eq(weapons.get_harpoons(), START - 1)
	await _shoot_at(Vector3(0.0, 1.4, -4.0))
	await _shoot_at(Vector3(1.0, 1.4, -4.0))
	assert_eq([weapons.get_harpoons(), _out().size()], [START - 3, 3])
	QuestState.checkpoint_restored.emit(2, player.global_transform)
	assert_eq(weapons.get_harpoons(), START - 1, "those two are hers again")
	assert_eq(_out().size(), 1, "and are not in the wall as well")
	assert_almost_eq(_out()[0].global_position.x, -1.0, 0.1, "the one from before the checkpoint is")
	assert_true(weapons.is_loaded())


## The choice has a place of its own to come back to, and the game is saved then.
func test_a_failure_after_the_choice_gives_back_what_she_had_at_the_choice() -> void:
	await _begin()
	add_block(Vector3(0.0, 3.0, -4.2), Vector3(8.0, 3.0, 0.4))
	QuestState.checkpoint_reached.emit(5)
	await _shoot_at(Vector3(-1.0, 1.4, -4.0))
	QuestState.choice_made.emit(QuestState.TRUTH)
	await _shoot_at(Vector3(0.0, 1.4, -4.0))
	QuestState.checkpoint_restored.emit(5, player.global_transform)
	assert_eq([weapons.get_harpoons(), _out().size()], [START - 1, 1])


## What she has found since the checkpoint stays hers, as everything that she takes does.
func test_a_failure_takes_nothing_from_her() -> void:
	await _begin()
	QuestState.checkpoint_reached.emit(2)
	weapons.set_harpoons(START + 3)
	add_block(Vector3(0.0, 3.0, -4.2), Vector3(8.0, 3.0, 0.4))
	await _shoot_at(Vector3(0.0, 1.4, -4.0))
	QuestState.checkpoint_restored.emit(2, player.global_transform)
	assert_eq(weapons.get_harpoons(), START + 2)
	assert_eq(_out().size(), 1, "and the last one can still be fetched")


## The game is saved at the checkpoints and once between them, at the gates.
func test_a_saved_game_holds_no_fewer_than_the_checkpoint() -> void:
	await _begin()
	add_block(Vector3(0.0, 3.0, -4.2), Vector3(8.0, 3.0, 0.4))
	QuestState.checkpoint_reached.emit(4)
	await _shoot_at(Vector3(-1.0, 1.4, -4.0))
	await _shoot_at(Vector3(0.0, 1.4, -4.0))
	var save: SaveGame = SaveGame.new()
	QuestState.saving.emit(save)
	assert_eq(save.harpoons, START)
	assert_eq(weapons.get_harpoons(), START - 2, "saving gives her nothing in the running game")
	player.free()
	await start_at(Vector3.ZERO)
	weapons = player.get_node("Camera/Weapons")
	QuestState.loaded.emit(save)
	assert_eq(weapons.get_harpoons(), START)
	# And a failure in the loaded game leaves her as many.
	await tap(KEY_Q)
	await ticks(40)
	await _shoot_at(Vector3(1.0, 1.4, -4.0))
	QuestState.checkpoint_restored.emit(4, player.global_transform)
	assert_eq(weapons.get_harpoons(), START)


# The noise


func test_the_noise_of_the_strike_comes_after_the_one_of_the_shot() -> void:
	assert_gt(BALANCE.harpoon_iron_noise_radius_m, BALANCE.harpoon_strike_noise_radius_m)
	await _begin()
	var wall: Block = add_block(Vector3(0.0, 3.0, -9.2), Vector3(4.0, 3.0, 0.4))
	for is_iron: bool in [false, true]:
		wall.kind = Block.Kind.METAL if is_iron else Block.Kind.BRICK
		await ticks(2)
		_noises.clear()
		await _shoot_at(Vector3(0.0, 1.4, -9.0))
		assert_eq(_noises.size(), 2, "the shot, and one strike")
		assert_eq(_noises[0]["source"], &"player_shot")
		assert_eq(_noises[1]["source"], &"harpoon_strike")
		assert_almost_eq(_noises[1]["place"], Vector3(0.0, 1.4, -9.0), Vector3.ONE * 0.05)
		assert_eq(_noises[1]["radius"], BALANCE.harpoon_iron_noise_radius_m if is_iron else BALANCE.harpoon_strike_noise_radius_m)
		assert_true((&"harpoon_iron" if is_iron else &"harpoon_wall") in _sounds)


## The ground below the water makes no second noise.
func test_the_noise_is_at_the_surface_where_it_goes_into_the_water() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	add_block(Vector3(0.0, 1.0, 4.0), Vector3(8.0, 0.5, 10.0))
	add_block(Vector3(0.0, -2.0, -10.0), Vector3(30.0, 0.5, 30.0))
	await _stand_at(Vector3(0.0, 1.0, 0.0))
	await _shoot_at(Vector3(0.0, WaterSystem.get_height(), -6.0))
	assert_eq(_strikes().size(), 1)
	assert_almost_eq(_strikes()[0]["place"], Vector3(0.0, WaterSystem.get_height(), -6.0), Vector3.ONE * 0.1)
	assert_eq(_strikes()[0]["radius"], BALANCE.harpoon_strike_noise_radius_m)
	assert_true(&"harpoon_water" in _sounds)
	assert_true(await until(func() -> bool: return _out()[0].is_stuck(), 10.0))
	assert_almost_eq(_out()[0].global_position.y, -2.0, 0.05, "it lies on the bed")
	assert_eq(_strikes().size(), 1, "and that is not heard")


## A blow into a body is no noise: whoever is struck makes enough of it himself.
func test_no_noise_where_it_meets_somebody() -> void:
	await _begin()
	var target: Target = Target.new()
	target.position = Vector3(0.0, 0.0, -3.0)
	add_child_autofree(target)
	await _shoot_at(target.get_middle())
	assert_eq(_strikes().size(), 0)


## The bell hides the strike as it hides everything else.
func test_the_bell_hides_the_strike() -> void:
	await _begin()
	add_block(Vector3(0.0, 3.0, -4.2), Vector3(8.0, 3.0, 0.4))
	QuestState.ring_bell()
	await ticks(2)
	await _shoot_at(Vector3(0.0, 1.4, -4.0))
	assert_eq(_noises, [] as Array[Dictionary])
	await until(func() -> bool: return not NoiseBus.is_masked(), 10.0)
