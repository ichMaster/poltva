extends GutTest
## The things that the player looks at from half a metre: their models and materials, and that what
## is seen of rungs, lids and stoves lies where their solid and usable parts are.

const RUNGS: GDScript = preload("res://level/blocks/rungs.gd")
const SHADER_OF_BLOCKS: String = "block.gdshader"
## All the objects together. Only a few of them are ever seen at the same time.
const TRIANGLE_LIMIT: int = 25_000
## Names that scripts and scenes ask for.
const THINGS: PackedStringArray = [
	"MatchTube", "Harpoon", "MapStand", "Lid", "LadderPole", "LadderRung_1", "LadderRung_2",
	"Rung_1", "Rung_2", "Rung_3", "Rung_4", "RustStreaks_1", "RustStreaks_2", "StoveFront",
	"EmbersHall", "FlamesHall", "SpillHall", "EmbersHideout", "FlamesHideout", "SpillHideout",
]
const SCENES: PackedStringArray = [
	"res://level/matches.tscn", "res://level/harpoon_pickup.tscn", "res://level/trade/map_offer.tscn",
	"res://level/stoves.tscn",
]


func after_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func _view_of(owner_of_view: Node) -> MeshInstance3D:
	return owner_of_view.find_children("*", "MeshInstance3D", true, false)[0]


func _rungs(height: float, lean: float = 0.0, is_wood: bool = false) -> Rungs:
	var rungs: Rungs = RUNGS.new()
	rungs.height = height
	rungs.lean = lean
	if is_wood:
		rungs.add_to_group(&"surface_wood")
	add_child_autofree(rungs)
	return rungs


func _slots(mesh: Mesh) -> PackedStringArray:
	var slots: PackedStringArray = []
	for surface: int in mesh.get_surface_count():
		slots.append(mesh.surface_get_material(surface).resource_name)
	return slots


func test_every_thing_is_in_the_model_and_has_materials() -> void:
	var triangles: int = 0
	for thing: String in THINGS:
		var mesh: Mesh = SmallThing.mesh_of(thing)
		assert_not_null(mesh, thing)
		if mesh == null:
			continue
		@warning_ignore("integer_division")
		triangles += mesh.get_faces().size() / 3
		for slot: String in _slots(mesh):
			assert_true(ResourceLoader.exists("res://materials/%s.tres" % slot), "%s: material %s" % [thing, slot])
	assert_lte(triangles, TRIANGLE_LIMIT)


## The streaks get weaker toward their edges, and the flames read their place from the colour.
func test_colours_that_carry_a_meaning_have_come_through() -> void:
	for thing: StringName in [&"RustStreaks_1", &"RustStreaks_2"]:
		var colors: PackedColorArray = SmallThing.mesh_of(thing).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var weakest: float = 1.0
		var strongest: float = 0.0
		for color: Color in colors:
			weakest = minf(weakest, color.a)
			strongest = maxf(strongest, color.a)
		assert_lt(weakest, 0.05, "%s fades out" % thing)
		assert_gt(strongest, 0.3, "%s is seen" % thing)
	for thing: StringName in [&"FlamesHall", &"FlamesHideout"]:
		var arrays: Array = SmallThing.mesh_of(thing).surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var foot: float = 0.0
		var tip: float = 0.0
		for index: int in points.size():
			if colors[index].g < 0.01:
				foot = points[index].y
			if colors[index].g > 0.99:
				tip = maxf(tip, points[index].y)
		assert_between(tip - foot, 0.1, 0.4, "%s: green runs from the foot to the tip" % thing)


func test_nothing_looks_like_a_plain_block() -> void:
	for path: String in SCENES:
		var scene: Node = add_child_autofree((load(path) as PackedScene).instantiate())
		for view: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_assert_finished(view, "%s %s" % [path.get_file(), view.name])
	_assert_finished(_view_of(_rungs(3.0)), "rungs")
	_assert_finished(_view_of(_rungs(3.0, 1.0)), "ladder")
	_assert_finished(_view_of(_lid(Vector3(4.875, 5.6, 19.9))), "lid")


func _assert_finished(view: MeshInstance3D, label: String) -> void:
	assert_not_null(view.mesh, label)
	assert_true(view.mesh is ArrayMesh, "%s is a model" % label)
	for surface: int in view.mesh.get_surface_count():
		var material: Material = view.get_active_material(surface)
		var made_from: String = view.mesh.surface_get_material(surface).resource_name
		# Copies for things that move and for each fire have no path, but the same shader.
		var library: Material = load("res://materials/%s.tres" % made_from)
		assert_eq(material.get_class(), library.get_class(), "%s: %s" % [label, made_from])
		if material is ShaderMaterial:
			assert_eq((material as ShaderMaterial).shader, (library as ShaderMaterial).shader, "%s: %s" % [label, made_from])
			assert_ne((material as ShaderMaterial).shader.resource_path.get_file(), SHADER_OF_BLOCKS)


## A thing lies on the ground and not in it: whoever puts it there gives the place of the ground.
func test_a_tube_lies_on_the_ground() -> void:
	var box: AABB = SmallThing.mesh_of(&"MatchTube").get_aabb()
	assert_almost_eq(box.position.y, 0.0, 0.003)
	assert_between(box.size.x, 0.1, 0.16, "as long as a match and its seal")
	assert_lt(maxf(box.size.y, box.size.z), 0.06)


## The gun throws a harpoon of this length, and its pickup is placed by the two ends.
func test_the_harpoon_reaches_from_end_to_end() -> void:
	var box: AABB = SmallThing.mesh_of(&"Harpoon").get_aabb()
	assert_almost_eq(box.position.z, -0.3, 0.012, "the point")
	assert_almost_eq(box.end.z, 0.3, 0.012, "the end")


## The board stands inside its solid form, so nobody bumps into air or walks through the wood.
func test_the_board_of_maps_is_as_large_as_its_solid_form() -> void:
	var offer: Node3D = (load("res://level/trade/map_offer.tscn") as PackedScene).instantiate()
	add_child_autofree(offer)
	var solid: Vector3 = ((offer.get_node("Stand/Shape") as CollisionShape3D).shape as BoxShape3D).size
	var box: AABB = (offer.get_node("View") as MeshInstance3D).mesh.get_aabb()
	assert_almost_eq(box.position.y, 0.0, 0.005, "it stands on the floor")
	assert_lt(box.size.x - solid.x, 0.15, "its width")
	assert_lt(box.size.z - solid.z, 0.10, "its depth")


## One mesh for a set, however high it is, with a rung wherever the climber's foot finds one.
func test_a_set_of_rungs_is_one_mesh_in_the_wall() -> void:
	for height: float in [1.75, 4.55]:
		var rungs: Rungs = _rungs(height)
		assert_eq(rungs.find_children("*", "MeshInstance3D", true, false).size(), 1)
		var view: MeshInstance3D = _view_of(rungs)
		assert_eq(Array(_slots(view.mesh)), ["iron", "small_things_streaks"])
		assert_almost_eq(view.position, Vector3.ZERO, Vector3.ONE * 0.001)
		var points: PackedVector3Array = view.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for index: int in int(height / Rungs.STEP_M) + 1:
			var up: float = minf(0.15 + index * Rungs.STEP_M, height)
			var near: Array = Array(points).filter(func(point: Vector3) -> bool: return absf(point.y - up) < 0.03 and point.z > 0.07)
			assert_gt(near.size(), 0, "a bar %.2f m above the foot" % up)
		var box: AABB = AABB(points[0], Vector3.ZERO)
		for point: Vector3 in points:
			box = box.expand(point)
		assert_almost_eq(box.size.x, rungs.width, 0.09, "width, with the plates in the wall")
		assert_between(box.end.z, 0.09, 0.14, "it stands out no further than the hand needs")
		assert_lt(box.position.z, 0.005, "and is fixed in the wall")


## A set has no simpler form for the distance, and the level has about a hundred rungs.
func test_a_rung_is_cheap() -> void:
	const HEIGHT: float = 3.0
	const TRIANGLES_PER_RUNG: int = 260
	for is_wood: bool in [false, true]:
		var view: MeshInstance3D = _view_of(_rungs(HEIGHT, 0.0, is_wood))
		@warning_ignore("integer_division")
		var triangles: int = view.mesh.get_faces().size() / 3
		assert_lte(triangles, TRIANGLES_PER_RUNG * (int(HEIGHT / Rungs.STEP_M) + 1))
		assert_between(view.visibility_range_end, 25.0, 40.0, "seen from as far as it can be made out")


func test_what_leans_or_is_of_wood_is_a_ladder() -> void:
	for rungs: Rungs in [_rungs(2.7, 0.0, true), _rungs(3.0, 1.0)]:
		var view: MeshInstance3D = _view_of(rungs)
		assert_has(Array(_slots(view.mesh)), "wood")
		assert_does_not_have(Array(_slots(view.mesh)), "small_things_streaks")
		var top: float = view.mesh.get_aabb().end.y
		assert_between(top - rungs.height, 0.0, 0.2, "its poles end just above the edge")
		assert_almost_eq(view.mesh.get_aabb().position.z, 0.1 - rungs.lean, 0.1, "it leans as far as the climber")


func _lid(place: Vector3, opening: Vector2 = Vector2(0.91, 1.21)) -> StairLid:
	var lid: StairLid = StairLid.new()
	lid.setup(opening)
	lid.position = place
	add_child_autofree(lid)
	return lid


func _seen(lid: StairLid) -> AABB:
	var view: MeshInstance3D = _view_of(lid)
	return view.global_transform * view.mesh.get_aabb()


## The three lids, and on which side of the opening their stairs begin.
func test_an_open_lid_stands_behind_the_foot_of_its_stair() -> void:
	for place: Array in [[Vector3(4.875, 5.6, 19.9), -1.0], [Vector3(-4.875, 5.6, -19.9), 1.0], [Vector3(-4.875, 5.6, 0.75), 1.0]]:
		var lid: StairLid = _lid(place[0])
		var foot: float = place[1]
		var box: AABB = _seen(lid)
		var edge: float = lid.position.z + foot * 1.21 * 0.5
		assert_gt(box.size.y, 1.1, "it stands upright")
		assert_almost_eq(box.position.y, 5.6, 0.12, "on the deck")
		assert_lt(absf(box.get_center().z - edge), 0.12, "at the end of the opening where the stair begins")
		assert_lt(absf(box.get_center().x - lid.position.x), 0.03)
		assert_false(lid.is_shut())


func test_a_shut_lid_fills_the_opening_and_is_level_with_the_deck() -> void:
	for opening: Vector2 in [Vector2(0.91, 1.21), Vector2(0.91, 1.13)]:
		var lid: StairLid = _lid(Vector3(4.875, 5.6, 19.9), opening)
		lid.set_shut(true)
		assert_true(lid.is_shut())
		var box: AABB = _seen(lid)
		assert_almost_eq(box.end.y, 5.6, 0.03, "nobody trips over it")
		assert_almost_eq(box.get_center(), Vector3(4.875, box.get_center().y, 19.9), Vector3.ONE * 0.05)
		assert_almost_eq(Vector2(box.size.x, box.size.z), opening, Vector2.ONE * 0.07)


## While the water moves the lid is seen to fall. It is solid at once, as before.
func test_a_lid_falls_while_the_water_rises() -> void:
	var lid: StairLid = _lid(Vector3(4.875, 5.6, 19.9))
	WaterSystem.request_state(WaterSystem.State.SURGE)
	assert_true(WaterSystem.is_moving())
	lid.set_shut(true)
	assert_true(lid.is_shut(), "solid at once")
	assert_gt(_seen(lid).size.y, 1.1, "still upright")
	await wait_seconds(StairLid.SWING_S + 0.3)
	assert_almost_eq(_seen(lid).end.y, 5.6, 0.03, "and now shut")


func _brightness(stove: Stove) -> float:
	var embers: MeshInstance3D = stove.get_node("Fire/Embers")
	return (embers.get_active_material(0) as StandardMaterial3D).albedo_color.r


func test_each_fire_glows_and_flickers_for_itself() -> void:
	var stoves: Node = add_child_autofree((load("res://level/stoves.tscn") as PackedScene).instantiate())
	var hall: Stove = stoves.get_node("Hall")
	var hideout: Stove = stoves.get_node("Hideout")
	for stove: Stove in [hall, hideout]:
		assert_true((stove.get_node("Fire/Flames") as Node3D).is_visible_in_tree(), "%s: flames" % stove.name)
	var seen: Dictionary[float, bool] = {}
	for frame: int in 10:
		await wait_process_frames(1)
		seen[_brightness(hall)] = true
	assert_gt(seen.size(), 5, "the embers flicker")
	var flames: ShaderMaterial = (hall.get_node("Fire/Flames") as MeshInstance3D).get_active_material(0)
	var strength: float = flames.get_shader_parameter(&"strength")
	assert_almost_eq(strength * hall.glow_energy, _brightness(hall), 0.001, "and the flames with them")
	hideout.set_process(false)
	hideout._show_strength(0.0)
	assert_eq(_brightness(hideout), 0.0)
	assert_gt(_brightness(hall), 0.1, "one fire does not put out the other")
	var library: StandardMaterial3D = load("res://materials/small_things_glow.tres")
	assert_eq(library.albedo_color, Color.WHITE, "the shared material is not changed")
