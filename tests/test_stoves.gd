extends LevelWalkTest
## Criterion 2.7 of phase 2, the stoves: there are two, the player gets to each of them and dries
## the gun with E while it burns. Water puts the fire out, and later it burns again. The one of Ostap
## stands so high that only the flood after the choice reaches it.

const PROMPT: String = "E – Висушити рушницю"
const PROMPT_WHEN_DRY: String = "Тут можна висушити рушницю"
const HALL: String = "Stoves/Hall"
const HIDEOUT: String = "Stoves/Hideout"
## Beside the hall's stove, between it and the wall, and before the one of Ostap, who sits beside it.
const AT_HALL_STOVE: Vector3 = Vector3(8.2, QUAY_Y, 4.1)
const AT_HIDEOUT_STOVE: Vector3 = Vector3(-9.0, PLATFORM_Y, -94.4)
const HEARD_FROM_M: float = 8.0
const SOUND: StringName = &"stove"

## What the player got, in order.
var _got: Array[StringName] = []
var _made_up_sound: AudioStreamWAV = AudioStreamWAV.new()


func before_all() -> void:
	# The sounds are another package, and a stream that is known tells which one was asked for.
	_made_up_sound.data = PackedByteArray([0, 0, 0, 0])
	_made_up_sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_made_up_sound.loop_end = 4
	Sounds._streams[SOUND] = _made_up_sound


func after_all() -> void:
	Sounds._streams.erase(SOUND)


func before_each() -> void:
	super()
	_got.clear()
	player.used.connect(func(thing: Interactable) -> void: _got.append(thing.gives))


## Some tests let the water stand still, and some choose.
func after_each() -> void:
	WaterSystem.set_physics_process(true)
	QuestState.start_level(Transform3D.IDENTITY)
	super()


func _weapons() -> PlayerWeapons:
	return player.get_node("Camera/Weapons") as PlayerWeapons


func _stove(path: String) -> Stove:
	return level.get_node(path) as Stove


func _thing_of(stove: Stove) -> Interactable:
	return stove.get_node("Interactable") as Interactable


func _fire_y(stove: Stove) -> float:
	return (stove.get_node("Fire") as Node3D).global_position.y


## All that shows whether a stove burns: what is seen, what is heard and whether E does anything.
func _assert_burns(stove: Stove, burns: bool, when: String) -> void:
	var label: String = "%s, %s" % [stove.name, when]
	assert_eq(stove.is_burning(), burns, label)
	assert_eq((stove.get_node("Fire/Embers") as Node3D).is_visible_in_tree(), burns, "%s: the glow" % label)
	assert_eq((stove.get_node("Sound") as AudioStreamPlayer3D).playing, burns, "%s: the sound" % label)
	assert_eq(_thing_of(stove).enabled, burns, "%s: the use" % label)


func _prompt() -> String:
	var label: Label = player.get_node("Screen/Reach")
	return label.text if label.visible else ""


func test_there_are_two_stoves_where_the_level_shows_them() -> void:
	var things: Array[Node] = get_tree().get_nodes_in_group(Interactable.GROUP).filter(
		func(thing: Node) -> bool: return (thing as Interactable).gives == &"dry_gun")
	assert_eq(things.size(), 2)
	var blocks: Dictionary[String, String] = {
		HALL: "MainHall/Props/Stove", HIDEOUT: "SluiceHall/Props/Hideout/Stove"}
	for path: String in blocks:
		var block: AABB = (level.get_node(blocks[path]) as Block).bounds()
		var stove: Stove = _stove(path)
		var thing: Interactable = _thing_of(stove)
		var space: AABB = thing.global_transform * AABB(-thing.size * 0.5, thing.size)
		assert_true(space.encloses(block), "%s can be used from every side" % stove.name)
		assert_lt(space.size.y, block.size.y + 0.2, "and is not larger than it is")
		# The glow is on the outside of the stove, on the side where one stands.
		var embers: Vector3 = (stove.get_node("Fire/Embers") as Node3D).global_position
		assert_between(embers.y, block.position.y, block.end.y)
		assert_between(embers.x, block.end.x - 0.05, block.end.x + 0.05)
		assert_eq(stove.find_children("*", "PhysicsBody3D", true, false).size(), 0, "%s adds nothing solid" % stove.name)
		_assert_burns(stove, true, "at the working level")


## A mesh takes at most 8 lamps, and in the hall all the places are used.
func test_only_the_hideout_gets_a_light() -> void:
	assert_eq(_stove(HALL).find_children("*", "Light3D", true, false).size(), 0)
	var lights: Array[Node] = _stove(HIDEOUT).find_children("*", "Light3D", true, false)
	assert_eq(lights.size(), 1)
	var light: OmniLight3D = lights[0]
	assert_false(light.shadow_enabled)
	var colors: Dictionary[Color, bool] = {}
	var energies: Dictionary[float, bool] = {}
	for frame: int in 20:
		await wait_process_frames(1)
		colors[light.light_color] = true
		energies[light.light_energy] = true
		assert_gt(light.light_color.r, 2.0 * light.light_color.b, "it stays warm")
	assert_gt(colors.size(), 10, "it flickers")
	assert_eq(energies.size(), 1, "by its colour, so that no lamp loses its place")
	_flood_the_sluice()
	assert_false(light.is_visible_in_tree())


func test_the_fire_is_heard_near_the_stove() -> void:
	for path: String in [HALL, HIDEOUT]:
		var sound: AudioStreamPlayer3D = _stove(path).get_node("Sound")
		assert_eq(sound.stream, _made_up_sound)
		assert_eq(sound.bus, &"World")
		assert_almost_eq(sound.max_distance, HEARD_FROM_M, 0.5)


func test_the_player_dries_the_gun_in_the_hall() -> void:
	var stove: Stove = _stove(HALL)
	var prompts: PackedStringArray = []
	_thing_of(stove).used.connect(func(_user: Node3D) -> void: prompts.append(_prompt()))
	_weapons().set_damp(true)
	var result: WalkResult = await walk(WORKING, END_BRIDGE, [
		WalkStep.to(Vector3(4.2, QUAY_Y, 21.6)), WalkStep.to(Vector3(8.2, QUAY_Y, 17.5)),
		WalkStep.to(AT_HALL_STOVE), WalkStep.use(_thing_of(stove)), WalkStep.use(_thing_of(stove))])
	gut.p(result.describe())
	assert_true(result.is_ok(), result.describe())
	assert_eq(_got, [&"dry_gun", &"dry_gun"] as Array[StringName], "as often as she likes")
	assert_eq(prompts, PackedStringArray([PROMPT, PROMPT_WHEN_DRY]), "the key is shown only while there is something to dry")
	assert_false(_weapons().is_damp(), "with the gun put away")


## She comes in by the door from the porch, with Ostap on his stool. The gun dries in a surge too.
func test_the_player_dries_the_gun_in_the_hideout(
	state: WaterSystem.State = use_parameters([DROUGHT, SURGE] as Array[WaterSystem.State])
) -> void:
	var stove: Stove = _stove(HIDEOUT)
	_weapons().set_damp(true)
	var result: WalkResult = await walk(state, Vector3(-11.0, PLATFORM_Y, -94.85), [
		WalkStep.to(BEFORE_OSTAP), WalkStep.to(AT_HIDEOUT_STOVE), WalkStep.use(_thing_of(stove))])
	gut.p(result.describe())
	assert_true(result.is_ok(), result.describe())
	assert_eq(_got, [&"dry_gun"] as Array[StringName])
	assert_false(_weapons().is_damp())


## A whole surge and back in simulated time. The player stands in the hall on the quay when it
## begins, floats up and comes down again, always with the stove within reach of her look.
func test_the_water_puts_the_fire_out_and_later_it_burns_again() -> void:
	var stove: Stove = _stove(HALL)
	var of_ostap: Stove = _stove(HIDEOUT)
	var wrong: PackedStringArray = []
	# On every tick of the water: no fire under it, and a fire until it comes.
	var watch: Callable = func(height: float) -> void:
		var is_wet: bool = height >= _fire_y(stove)
		if is_wet and stove.is_burning():
			wrong.append("burns under water at %.2f" % height)
		if not is_wet and WaterSystem.get_state() == SURGE and not stove.is_burning():
			wrong.append("is out before the water comes, at %.2f" % height)
		if not of_ostap.is_burning():
			wrong.append("the one of Ostap is out at %.2f" % height)
	player.place_at(AT_HALL_STOVE)
	WaterSystem.water_level_changed.connect(watch)
	WaterSystem.request_state(SURGE)
	var result: WalkResult = await walker.walk([WalkStep.wait(BALANCE.water_transition_s + 1.0)])
	assert_true(result.is_ok(), result.describe())
	assert_eq(WaterSystem.get_height(), BALANCE.water_level_surge_m)
	assert_gt(BALANCE.water_level_surge_m, _fire_y(stove) + 0.5)
	assert_lt(BALANCE.water_level_surge_m, _fire_y(of_ostap) - 0.5)
	_assert_burns(stove, false, "in the surge")
	assert_eq(player.get_motion(), Player.Motion.SWIM)
	assert_lt(player.get_eyes().distance_to(_thing_of(stove).global_position), BALANCE.reach_m + 0.4)
	result = await walker.walk([WalkStep.use(_thing_of(stove))])
	assert_false(result.is_ok(), "E does nothing at a cold stove")
	assert_eq(_prompt(), "")
	assert_eq(_got.size(), 0)

	WaterSystem.request_state(WORKING)
	var is_dry: Callable = func() -> bool: return WaterSystem.get_height() < _fire_y(stove)
	result = await walker.walk([WalkStep.wait_until(is_dry)])
	assert_true(result.is_ok(), result.describe())
	_assert_burns(stove, false, "when the water has just gone")
	result = await walker.walk([WalkStep.wait_until(stove.is_burning)])
	assert_true(result.is_ok(), result.describe())
	assert_between(result.seconds, BALANCE.stove_relight_s - 2.0, BALANCE.stove_relight_s + 2.0)
	WaterSystem.water_level_changed.disconnect(watch)
	assert_eq(wrong.size(), 0, ", ".join(wrong.slice(0, 5)))
	_assert_burns(stove, true, "some time later")
	result = await walker.walk([WalkStep.to(AT_HALL_STOVE), WalkStep.use(_thing_of(stove))])
	assert_true(result.is_ok(), result.describe())
	assert_eq(_got, [&"dry_gun"] as Array[StringName])


## After the choice the water of the sluice hall rises on, and nothing burns there under it.
func test_the_flood_after_the_choice_puts_out_the_fire_of_ostap() -> void:
	var stove: Stove = _stove(HIDEOUT)
	WaterSystem.set_state_immediately(SURGE)
	_assert_burns(stove, true, "in the surge")
	_flood_the_sluice()
	assert_gt(WaterSystem.get_height_at(stove.global_position), _fire_y(stove))
	_assert_burns(stove, false, "in the flood")


func _flood_the_sluice() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(SURGE)
	QuestState.begin_stage(5)
	assert_true(QuestState.choose(QuestState.SILENCE))
	for second: int in roundi(BALANCE.sluice_flood_full_s):
		WaterSystem.advance(1.0)


## The water comes back before the stove is lit again: the wait begins anew.
func test_a_second_surge_during_the_wait() -> void:
	var stove: Stove = _stove(HALL)
	# Time stands still for everything but the calls below.
	WaterSystem.set_physics_process(false)
	WaterSystem.request_state(SURGE)
	WaterSystem.advance(BALANCE.water_transition_s)
	assert_false(stove.is_burning())
	WaterSystem.request_state(WORKING)
	WaterSystem.advance(BALANCE.water_transition_s)
	stove._physics_process(BALANCE.stove_relight_s - 1.0)
	assert_false(stove.is_burning())
	WaterSystem.request_state(SURGE)
	WaterSystem.advance(BALANCE.water_transition_s)
	assert_false(stove.is_physics_processing(), "nobody lights it under water")
	WaterSystem.request_state(WORKING)
	WaterSystem.advance(BALANCE.water_transition_s)
	stove._physics_process(BALANCE.stove_relight_s - 1.0)
	assert_false(stove.is_burning())
	stove._physics_process(1.1)
	assert_true(stove.is_burning())


## After a failure QuestState puts the water back without a transition.
func test_the_fires_follow_water_that_is_put_there_at_once() -> void:
	for path: String in [HALL, HIDEOUT]:
		var stove: Stove = _stove(path)
		WaterSystem.set_state_immediately(SURGE)
		_assert_burns(stove, path == HIDEOUT, "water put to the surge")
		WaterSystem.set_state_immediately(WORKING)
		_assert_burns(stove, true, "water put back")
		WaterSystem.set_state_immediately(DROUGHT)
		_assert_burns(stove, true, "in a drought")
	WaterSystem.set_state_immediately(SURGE)
	var late: Stove = add_child_autofree((load("res://level/stove.tscn") as PackedScene).instantiate())
	_assert_burns(late, false, "loaded during a surge")
