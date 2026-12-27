extends LevelWalkTest
## Between the moment when Ostap opens his door to the gangway and the crack of the dam the guards are still
## at their rounds, and the gangway leads to the platform where one of them walks. With her lamp on she can be
## seen from far away. Nobody gets to her before the dam cracks, and then they run away.

const IN_THE_HUT: Vector3 = Vector3(-8.3, PLATFORM_Y, -94.85)

var _clock: WalkClock = WalkClock.new()
var _strikes: PackedStringArray = []


func has_enemies() -> bool:
	return true


func before_each() -> void:
	super()
	_clock.speed_up()
	_strikes.clear()


func after_each() -> void:
	_clock.restore()
	QuestState.start_level(Transform3D.IDENTITY)
	super()


## Every time the guards are at other places of their rounds: so long after they have begun he opens the door.
## At last she stays in the light of the open door for a while before she goes out.
func test_with_her_lamp_on_nobody_strikes_her_before_the_dam_cracks(moment: Array = use_parameters([
		[0.0, 0.0], [6.0, 0.0], [12.0, 0.0], [18.0, 0.0], [24.0, 0.0], [30.0, 0.0], [36.0, 0.0], [42.0, 0.0],
		[0.0, 30.0], [10.0, 30.0], [20.0, 30.0], [30.0, 30.0]])) -> void:
	var opens_after_s: float = moment[0]
	var stays_s: float = moment[1]
	await _begin_beside_ostap()
	await wait_physics_frames(1 + roundi(opens_after_s / WalkClock.STEP_S))
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	lamp.set_charge_s(BALANCE.lamp_charge_s)
	lamp.set_switched_on(true)
	QuestState.learn(&"dam_will_break")
	var door: KeeperDoor = level.find_child("KeeperDoor", true, false) as KeeperDoor
	var route: Array[WalkStep] = [
		WalkStep.wait_until(door.is_open, BALANCE.keeper_door_waits_s + BALANCE.door_open_s + 1.0).named("wait for the door"),
		WalkStep.to(IN_THE_HUT), WalkStep.wait(stays_s)]
	route.append_array(LastWays.to_gangway())
	route.append(WalkStep.wait_until(func() -> bool: return QuestState.get_stage() == QuestState.LAST_STAGE,
		BALANCE.dam_cracks_out_there_s + 1.0).named("wait for the crack"))
	# Whoever was after her turns round.
	route.append(WalkStep.wait(5.0))
	var result: WalkResult = await walker.walk(route)
	assert_true(result.is_ok(), result.describe())
	assert_true(lamp.is_lit(), "her lamp is on")
	assert_eq(_strikes, PackedStringArray(), "the door opens after %.0f s, and she stays for %.0f s" % moment)
	assert_eq((player.get_node("Condition") as PlayerCondition).get_hits(), 0)


## Stage 4 in the drought, and all guards where their rounds begin.
func _begin_beside_ostap() -> void:
	var place: Transform3D = Transform3D(Basis.IDENTITY, LastWays.BESIDE_OSTAP)
	QuestState.start_level(place)
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.set_checkpoint(4, place)
	QuestState.report_failure(&"restart")
	await wait_physics_frames(5)
	for node: Node in level.get_node("Enemies").get_children():
		var guard: MasonGuard = node as MasonGuard
		if guard != null:
			guard.strike_began.connect(func() -> void:
				_strikes.append("%s at %.1v" % [guard.name, guard.global_position]))
