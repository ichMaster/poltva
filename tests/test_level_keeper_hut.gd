extends LevelWalkTest
## The hut of Ostap in the whole level and with the real player: from the gallery above it she does not get
## onto its roof, his stove goes with it, and from the porch, which stays, she can go up as before or step out
## into the water where it stood. How it looks and breaks is in test_keeper_hut.gd.

const EYES_WET_S: float = 1.0
## The hut comes apart within about so many seconds.
const BREAKS_S: float = 2.0
## Where she stands on the gallery and on the landing of the stair, and where she tries to go from there: over
## the roof, toward the dam, and over the channel.
const OVER_THE_RAIL: Dictionary[Vector3, Vector3] = {
	Vector3(-9.6, GALLERY_Y, -92.9): Vector3(-9.6, GALLERY_Y, -95.5), Vector3(-9.4, GALLERY_Y, -93.0): Vector3(-7.6, GALLERY_Y, -95.0),
	Vector3(-8.7, GALLERY_Y, -92.4): Vector3(-8.7, GALLERY_Y, -95.5), Vector3(-8.8, GALLERY_Y, -92.3): Vector3(-6.0, GALLERY_Y, -94.0),
	Vector3(-8.7, GALLERY_Y, -91.5): Vector3(-5.0, GALLERY_Y, -91.5),
}

var ways: SluiceWays


func before_each() -> void:
	super()
	level.get_node("Story").free()
	level.get_node("CrowdDirector").free()
	ways = SluiceWays.new(self)


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	super()


## Walking and running, straight at the rails and at a slant.
func test_from_the_gallery_she_does_not_get_onto_the_roof() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	for from: Vector3 in OVER_THE_RAIL:
		var goal: Vector3 = OVER_THE_RAIL[from]
		for step: WalkStep in [WalkStep.to(goal), WalkStep.run_to(goal)] as Array[WalkStep]:
			player.place_at(from)
			var result: WalkResult = await walker.walk([step])
			assert_false(result.is_ok(), "from %.1v to %.1v" % [from, goal])
			assert_between(result.lowest.y, GALLERY_Y - 0.05, GALLERY_Y + 0.05, "she stays on the gallery, from %.1v" % from)
			assert_between(result.highest.y, GALLERY_Y - 0.05, GALLERY_Y + 0.1, "she does not step onto the rail, from %.1v" % from)


func test_the_stove_goes_with_the_hut_and_is_there_again_in_a_new_game() -> void:
	var stove: Stove = level.get_node("Stoves/Hideout")
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.begin_stage(5)
	await wait_physics_frames(2)
	assert_true(stove.is_visible_in_tree())
	assert_true(stove.is_burning())
	(level.find_child("KeeperHut", true, false) as KeeperHut).break_away()
	assert_false(stove.is_visible_in_tree(), "seen no more")
	assert_false(stove.is_burning())
	# Before the choice a failure brings both back.
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)
	assert_true(stove.is_visible_in_tree(), "there again")
	assert_true(stove.is_burning())
	QuestState.choose(QuestState.TRUTH)
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)
	assert_false(stove.is_visible_in_tree(), "after the choice it is gone")


## His stool belongs to the characters. It falls with the floor, and nothing of it is left in the air.
func test_the_stool_goes_with_the_hut_as_well() -> void:
	var stool: Node3D = level.get_node("Characters/StoolOfOstap")
	var home: Transform3D = stool.global_transform
	WaterSystem.set_state_immediately(SURGE)
	QuestState.begin_stage(5)
	await wait_physics_frames(2)
	assert_true(stool.is_visible_in_tree())
	(level.find_child("KeeperHut", true, false) as KeeperHut).break_away()
	await wait_physics_frames(2)
	assert_true(stool.is_visible_in_tree(), "it falls and does not vanish")
	await wait_seconds(BREAKS_S)
	assert_false(stool.is_visible_in_tree(), "it lies in the water")
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)
	assert_true(stool.is_visible_in_tree(), "there again before the choice")
	assert_true(stool.global_transform.is_equal_approx(home), "where it stood")
	QuestState.choose(QuestState.TRUTH)
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)
	assert_false(stool.is_visible_in_tree(), "after the choice it is gone at once")


func test_from_the_porch_the_way_up_stays_and_the_way_out_leads_into_the_water() -> void:
	WaterSystem.set_state_immediately(SURGE)
	WaterSystem.set_physics_process(false)
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.SILENCE)
	await walker.walk([WalkStep.wait(BALANCE.dam_tears_after_silence_s + 5.0)])
	var on_porch: Vector3 = Vector3(-11.0, PLATFORM_Y, -94.85)
	player.place_at(on_porch)
	var up: WalkResult = await walker.walk(ways.from(&"porch", WaterSystem.get_sluice_height()))
	assert_true(up.is_ok(), "up to the gallery and on: %s" % up.describe())
	player.place_at(on_porch)
	var out: WalkResult = await walker.walk(([WalkStep.to(Vector3(-9.0, PLATFORM_Y, -94.8)).at_any_height()] as Array[WalkStep])
		+ ways.from(&"ostap", WaterSystem.get_sluice_height()))
	assert_true(out.is_ok(), "out through the open doorway: %s" % out.describe())
	assert_has(out.motions, Player.Motion.SWIM)
	assert_lt(out.under_water_s, EYES_WET_S)
	WaterSystem.set_physics_process(true)
