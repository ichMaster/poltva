extends GutTest
## Criterion 5.1: no grey-box material is left in any zone.
##
## The whole game is played once, faster than the clock, through everything that changes the level:
## a surge, a drought, the crack of the dam and each of the two choices with its ending. At every
## Moment, and every LOOK_EVERY_S in between, everything that the game holds is looked at, also what
## is hidden until later, and each node that a script adds is looked at in the next step. The tests
## then ask for what was found.
##
## A surface is finished if its material is a file of FINISHED_FOLDERS, or a copy of one that
## differs only in what a script changes (CHANGED_IN_COPIES), or if it is named in OWN_SHADERS or
## OWN_MATERIALS with the reason. Whoever adds one there has looked at it in the game.

enum Moment { START, SURGE, DROUGHT, CRACK, SILENCE, SILENCE_END, TRUTH, TRUTH_END }

const GAME: PackedScene = preload("res://level/game.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
## Folders whose scenes and scripts belong to the game.
const FOLDERS: PackedStringArray = ["actors", "autoload", "level", "menu", "player"]
const LOOK_EVERY_S: float = 1.0
## The dam and the gates are broken or shut, and the gangway has fallen, so long after it began.
const CRACKED_S: float = 3.5
const SETTLED_S: float = 8.0
## The pieces of the lowest tier are gone, and its chains hang still, so long after the surge stands.
const TIER_AT_REST_S: float = 24.0
const LONGEST_ENDING_S: float = 120.0

## What is seen of each zone, and about half of the triangles that it has now. The hall has no node
## Model: hall.gd gives four models their materials.
const MODELS: Dictionary[int, Array] = {
	1: ["Model"], 2: ["Model"], 3: ["Hall/Structure", "Hall/Tiers", "Hall/Props", "Hall/Boards"], 4: ["Model"], 5: ["Model"],
	6: ["Model"], 7: ["Model"],
}
const LEAST_TRIANGLES: Dictionary[int, int] = {
	1: 70000, 2: 38000, 3: 300000, 4: 40000, 5: 80000, 6: 49000, 7: 62000,
}
## Parts of these models that are hidden for a reason, by their path in the zone. The lowest tier is
## the other one: it is gone after the truth, see _is_of_the_lost_tier().
const HIDDEN_PARTS: Dictionary[String, String] = {
	"Hall/Props/MooringRopes_2": "the ferry lies at the first berth, and only the ropes there are tied",
}

## Where finished materials are kept: those of the surfaces, and those of the figures.
const FINISHED_FOLDERS: PackedStringArray = ["res://materials/", "res://actors/materials/"]
## What a script may change in its own copy of a finished material. "moves" is allowed in every copy:
## MaterialLibrary.let_move() sets it, so that the pattern goes along with a thing that moves.
const MOVES: String = "shader_parameter/moves"
const CHANGED_IN_COPIES: Dictionary[String, PackedStringArray] = {
	# StationLamp: every lamp glows as bright as its light.
	"res://materials/lamp_glass.tres": ["emission", "emission_energy_multiplier"],
	# Stove: the fire flickers, goes out and grows again.
	"res://materials/small_things_flames.tres": ["shader_parameter/strength"],
	"res://materials/small_things_glow.tres": ["albedo_color"],
	"res://materials/small_things_spill.tres": ["albedo_color"],
	# WaterMarks and NewWaterLine: the mark of today and the line of this night are fresh paint.
	"res://materials/paint.tres": [
		"shader_parameter/color", "shader_parameter/wear", "shader_parameter/mottle",
		"shader_parameter/roughness_low", "shader_parameter/roughness_high",
	],
	# FeelerBody: how each animal swims, and the rings that it makes on the water.
	"res://materials/feeler_skin.tres": [
		"shader_parameter/spine", "shader_parameter/whiskers", "shader_parameter/condition",
		"shader_parameter/motion", "shader_parameter/whiskers_lie_at",
	],
	# FeelerSwarm: the lines on which the mass of young animals lies, and the time of each swarm.
	"res://materials/feeler_swarm.tres": [
		"shader_parameter/loops", "shader_parameter/turns", "shader_parameter/half", "shader_parameter/heard",
		"shader_parameter/clock", "shader_parameter/water",
	],
	"res://materials/feeler_ring.tres": [
		"shader_parameter/rings", "shader_parameter/now", "shader_parameter/water_height",
	],
	# StirredWater: the rings on the black water in the introduction.
	"res://materials/stirred_water.tres": [
		"shader_parameter/rings", "shader_parameter/now", "shader_parameter/water_height",
	],
}
## Shaders written for one thing alone. Their materials stand in the scene of that thing.
const OWN_SHADERS: Dictionary[String, String] = {
	"res://shaders/water.gdshader": "the water",
	"res://shaders/water_below.gdshader": "the water seen from below",
	"res://shaders/atmosphere_mist.gdshader": "mist over the water",
	"res://shaders/atmosphere_halo.gdshader": "lit air around the lamps",
	"res://shaders/atmosphere_motes.gdshader": "dust in the light",
	"res://shaders/atmosphere_steam.gdshader": "steam of the cauldron, and spray at the gates",
	"res://shaders/atmosphere_drop.gdshader": "drops from the vault",
	"res://shaders/atmosphere_ring.gdshader": "the rings of these drops on the water",
	"res://level/dam_jet.gdshader": "the jet through the broken dam, the water through the gates, and their foam",
	"res://level/dam_spray.gdshader": "drops over the foam",
	"res://level/dam_mist.gdshader": "mist over the foam",
	"res://level/overflow.gdshader": "water that runs over the lip of an overflow",
	"res://level/old_sluice_rust.gdshader": "rust that trickles from the leaf of the old sluice",
	"res://level/lowest_tier_chains.gdshader": "chain.tres that can also swing, once the tier has broken away",
}
## Materials without a shader that stand somewhere else.
const OWN_MATERIALS: Dictionary[String, String] = {
	"res://actors/characters/belt_lantern.tscn::iron": "Hnat's lantern, dark metal, 13 cm high",
	"res://actors/characters/belt_lantern.tscn::glass": "its glass, lit from inside",
	"res://actors/characters/belt_lantern.tscn::flame": "its flame",
	"res://actors/characters/yurchyk.tscn::paper": "the sheet before Yurchyk, with the picture of his map",
	"res://level/trade/map_crate.tscn::paper": "the sheet on the crate of Sych, with the same picture",
	"res://level/ending/left_behind.tscn::film": "bubbles on the still water, at most 5 cm wide",
	"res://level/intro/intro.tscn::rain_material": "drops of rain on the street, 3 mm wide",
	"res://player/weapons/water_drop.tres": "drops from the wet gun",
}
## Scripts that may make a Block. The other marks of the grey box belong only to block.gd itself.
const BLOCK_SCRIPT: String = "res://level/blocks/block.gd"
const MARKS_OF_THE_GREY_BOX: PackedStringArray = [
	"material_of(", "Block.SHADER", "Block.new(", "BLOCK.new(", "blocks/block.gd", "CSG",
]
const MAY_USE: Dictionary[String, PackedStringArray] = {
	# The solid ground of the hall. It makes its blocks HIDDEN, which the looks at the game confirm.
	"res://level/hall_ground.gd": ["Block.new("],
	# The ways of the crowd. It only reads where the blocks stand in the scene of the hall.
	"res://actors/crowd/crowd_ways.gd": ["blocks/block.gd"],
}

var _game: Node
var _clock: WalkClock = WalkClock.new()
var _finished: Array[Material] = []
var _moment: Moment = Moment.START
## The same in words, also between two of them.
var _when: String = ""
## Added to the tree since the last step.
var _new: Array[Node] = []
## What is wrong with a material, or an empty text. Forgotten at every Moment.
var _judged: Dictionary[Material, String] = {}
## Names of the entries of the lists above that were needed.
var _needed: Dictionary[String, bool] = {}
var _ended: bool = false

## What was found, each once, and when it was seen first.
var _wrong_blocks: Dictionary[String, String] = {}
var _wrong_surfaces: Dictionary[String, String] = {}
## The blocks and surfaces that were looked at, and for each zone what was seen of its model.
var _block_count: Dictionary[Moment, int] = {}
var _surface_count: Dictionary[Moment, int] = {}
var _triangles: Dictionary[Moment, Dictionary] = {}
var _unseen: Dictionary[Moment, PackedStringArray] = {}


func before_all() -> void:
	for folder: String in FINISHED_FOLDERS:
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() == "tres":
				_finished.append(load(folder + file) as Material)
	get_tree().node_added.connect(_on_node_added)
	await _play_with_silence()
	await _play_with_truth()
	get_tree().node_added.disconnect(_on_node_added)


# The tests


func test_no_block_of_any_zone_is_seen() -> void:
	assert_eq(_block_count.size(), Moment.size(), "looked at every moment")
	for moment: Moment in _block_count:
		assert_gt(_block_count[moment], 200, "%s: the solid ground is still there" % _name_of(moment))
	_assert_none(_wrong_blocks)


func test_nothing_is_drawn_without_a_finished_material() -> void:
	assert_eq(_surface_count.size(), Moment.size(), "looked at every moment")
	for moment: Moment in _surface_count:
		assert_gt(_surface_count[moment], 2000, "%s: surfaces" % _name_of(moment))
	_assert_none(_wrong_surfaces)


func test_the_model_of_every_zone_is_seen() -> void:
	assert_eq(_triangles.size(), Moment.size(), "looked at every moment")
	for moment: Moment in _triangles:
		for zone: int in MODELS:
			assert_gt(int(_triangles[moment].get(zone, 0)), LEAST_TRIANGLES[zone],
				"%s: triangles of the model of zone %d" % [_name_of(moment), zone])
		assert_eq(_unseen[moment], PackedStringArray(), "%s: hidden parts of the models" % _name_of(moment))


func test_the_lists_hold_nothing_that_the_game_does_not_need() -> void:
	for entry: String in CHANGED_IN_COPIES.keys() + OWN_SHADERS.keys() + OWN_MATERIALS.keys():
		assert_true(_needed.has(entry), "%s is drawn somewhere" % entry)


## Scenes that the level makes only later, or that nobody has put into it.
func test_no_file_of_the_game_makes_a_grey_box() -> void:
	var scenes: int = 0
	var scripts: int = 0
	for path: String in _files_of_the_game():
		var text: String = FileAccess.get_file_as_string(path)
		match path.get_extension():
			"tscn":
				scenes += 1
				assert_false("blocks/block.gdshader" in text, path)
				assert_false("type=\"CSG" in text, "%s: a CSG node" % path)
				_assert_blocks_are_hidden(path)
			"tres":
				assert_false("blocks/block.gdshader" in text, path)
			"gd":
				scripts += 1
				if path == BLOCK_SCRIPT:
					continue
				for mark: String in MARKS_OF_THE_GREY_BOX:
					if mark in text and not mark in MAY_USE.get(path, PackedStringArray()):
						fail_test("%s: \"%s\"" % [path, mark])
	assert_gt(scenes, 50)
	assert_gt(scripts, 100)


func _assert_none(problems: Dictionary[String, String]) -> void:
	for problem: String in problems:
		fail_test("%s: %s" % [problems[problem], problem])
	assert_eq(problems.size(), 0, "things that are not finished")


## A block of a scene file that does not say its kind has that of a new one.
func _assert_blocks_are_hidden(path: String) -> void:
	if not BLOCK_SCRIPT in FileAccess.get_file_as_string(path):
		return
	var fresh: Block = Block.new()
	var usual: Block.Kind = fresh.kind
	fresh.free()
	var state: SceneState = (load(path) as PackedScene).get_state()
	for node: int in state.get_node_count():
		var kind: Block.Kind = usual
		var is_block: bool = false
		for property: int in state.get_node_property_count(node):
			match state.get_node_property_name(node, property):
				&"script":
					var script: Script = state.get_node_property_value(node, property) as Script
					is_block = script != null and script.resource_path == BLOCK_SCRIPT
				&"kind":
					kind = state.get_node_property_value(node, property)
		if is_block and kind != Block.Kind.HIDDEN:
			fail_test("%s: the block %s is seen" % [path, state.get_node_path(node)])


func _files_of_the_game() -> PackedStringArray:
	var result: PackedStringArray = _files(FINISHED_FOLDERS[0])
	for folder: String in FOLDERS:
		result.append_array(_files("res://" + folder))
	return result


func _files(folder: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		result.append(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		result.append_array(_files(folder.path_join(inner)))
	return result


# The game


func _play_with_silence() -> void:
	await _enter("at the start")
	_look_well(Moment.START)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	await _until_the_water_stands()
	await _let_pass(BALANCE.surge_bright_s + BALANCE.surge_failing_s + 1.0)
	_look_well(Moment.SURGE)
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	await _until_the_water_stands()
	_look_well(Moment.DROUGHT)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	await _let_pass(CRACKED_S)
	_look_well(Moment.CRACK)
	assert_true(QuestState.choose(QuestState.SILENCE))
	await _let_pass(SETTLED_S)
	assert_true((_game.find_children("*", "Gangway", true, false)[0] as Gangway).is_broken())
	await _until_the_water_stands()
	_look_well(Moment.SILENCE)
	await _end(Moment.SILENCE_END)
	_leave()


## The other choice needs the level from its beginning, with the gangway and the dam whole.
func _play_with_truth() -> void:
	await _enter("on the way to the truth")
	QuestState.begin_stage(QuestState.LAST_STAGE)
	await _let_pass(CRACKED_S)
	assert_true(QuestState.choose(QuestState.TRUTH))
	await _until_the_water_stands()
	await _let_pass(BALANCE.tier_breaks_after_s + TIER_AT_REST_S)
	assert_true((_game.find_children("*", "LowestTier", true, false)[0] as LowestTier).is_lost())
	_look_well(Moment.TRUTH)
	await _end(Moment.TRUTH_END)
	_leave()


func _enter(when: String) -> void:
	_when = when
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_game = GAME.instantiate()
	add_child(_game)
	_ended = false
	var ending: Ending = _game.find_children("*", "Ending", true, false)[0]
	ending.open_credits = func(_tree: SceneTree) -> void: _ended = true
	_clock.speed_up()
	await _let_pass(0.1)


func _leave() -> void:
	_clock.restore()
	VoicePlayer.break_off()
	_new.clear()
	_game.free()
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


## The final shots, in which the new water line is painted.
func _end(moment: Moment) -> void:
	QuestState.end_level()
	var waited_s: float = 0.0
	while not _ended and waited_s < LONGEST_ENDING_S:
		await _let_pass(1.0)
		waited_s += 1.0
	assert_true(_ended, "the ending has come to its end")
	_look_well(moment)


func _until_the_water_stands() -> void:
	while WaterSystem.is_moving():
		await _let_pass(0.5)


func _let_pass(seconds: float) -> void:
	for step: int in roundi(seconds / WalkClock.STEP_S):
		await get_tree().physics_frame
		# Without a typed variable, because some may be gone again.
		for index: int in _new.size():
			if is_instance_valid(_new[index]):
				_look_at(_new[index])
		_new.clear()
		if step % roundi(LOOK_EVERY_S / WalkClock.STEP_S) == 0:
			for node: Node in _all(_game):
				_look_at(node)


func _on_node_added(node: Node) -> void:
	if _game != null and is_instance_valid(_game) and (node == _game or _game.is_ancestor_of(node)):
		_new.append(node)


# The look


## Looks at everything anew and keeps the numbers.
func _look_well(moment: Moment) -> void:
	_moment = moment
	_when = _name_of(moment)
	_judged.clear()
	_block_count[moment] = 0
	_surface_count[moment] = 0
	for node: Node in _all(_game):
		_block_count[moment] += int(node is Block)
		_surface_count[moment] += _look_at(node)
	_triangles[moment] = {}
	_unseen[moment] = PackedStringArray()
	for zone: Zone in get_tree().get_nodes_in_group(Zone.GROUP):
		_triangles[moment][zone.number] = 0
		# A zone that walls hide from the camera is not drawn, see ZoneAir. It is looked at as it is
		# for someone who can see it.
		var is_drawn: bool = zone.visible
		zone.visible = is_drawn or not zone.hidden_from.is_empty()
		for path: String in MODELS[zone.number]:
			_look_at_model(zone, path)
		zone.visible = is_drawn
	_when = "after " + _name_of(moment)


## Looks at one node and returns the number of its surfaces.
func _look_at(node: Node) -> int:
	if node is Block and (node as Block).kind != Block.Kind.HIDDEN:
		_note(_wrong_blocks, node, "is a block of the grey box that is seen")
	var drawn: GeometryInstance3D = node as GeometryInstance3D
	if drawn == null:
		return 0
	var meshes: Array[Mesh] = []
	if node is MeshInstance3D:
		meshes = [(node as MeshInstance3D).mesh]
	elif node is MultiMeshInstance3D:
		var many: MultiMesh = (node as MultiMeshInstance3D).multimesh
		meshes = [many.mesh if many != null else null]
	elif node is CPUParticles3D:
		meshes = [(node as CPUParticles3D).mesh]
	elif node is GPUParticles3D:
		for index: int in (node as GPUParticles3D).draw_passes:
			meshes.append((node as GPUParticles3D).get_draw_pass_mesh(index))
	else:
		_note(_wrong_surfaces, node, "is a %s, and only meshes are finished models" % node.get_class())
	var count: int = 0
	for mesh: Mesh in meshes:
		if mesh == null:
			continue
		for surface: int in mesh.get_surface_count():
			count += 1
			var problem: String = _judge(_material_of(drawn, mesh, surface))
			if not problem.is_empty():
				_note(_wrong_surfaces, node, "surface %d %s" % [surface, problem])
	if drawn.material_overlay != null and not _judge(drawn.material_overlay).is_empty():
		_note(_wrong_surfaces, node, "its overlay %s" % _judge(drawn.material_overlay))
	return count


## The material that is really used: the override of the node, of the surface, or that of the mesh.
func _material_of(drawn: GeometryInstance3D, mesh: Mesh, surface: int) -> Material:
	if drawn.material_override != null:
		return drawn.material_override
	var view: MeshInstance3D = drawn as MeshInstance3D
	if view != null and view.get_surface_override_material(surface) != null:
		return view.get_surface_override_material(surface)
	return mesh.surface_get_material(surface)


func _note(problems: Dictionary[String, String], node: Node, problem: String) -> void:
	problems.get_or_add("%s %s" % [_game.get_path_to(node), problem], _when)


## Every mesh of a model is seen. A mesh that only casts a shadow counts no triangles.
func _look_at_model(zone: Zone, path: String) -> void:
	var model: Node = zone.get_node_or_null(path)
	if model == null:
		_unseen[_moment].append("zone %d has no %s" % [zone.number, path])
		return
	for view: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not view.is_visible_in_tree():
			var part: String = zone.get_path_to(view)
			if not HIDDEN_PARTS.has(part) and not _is_of_the_lost_tier(view, part):
				_unseen[_moment].append("zone %d: %s" % [zone.number, part])
			continue
		if view.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or not view.mesh is ArrayMesh:
			continue
		for surface: int in view.mesh.get_surface_count():
			var mesh: ArrayMesh = view.mesh
			var corners: int = mesh.surface_get_array_index_len(surface)
			@warning_ignore("integer_division")
			_triangles[_moment][zone.number] += (corners if corners > 0 else mesh.surface_get_array_len(surface)) / 3


## After the truth the lowest tier is gone, and with it the ladders from the quay to its deck.
func _is_of_the_lost_tier(view: MeshInstance3D, part: String) -> bool:
	if not _moment in [Moment.TRUTH, Moment.TRUTH_END]:
		return false
	var next_deck_y: float = HallLayout.section("tiers")["deck_y"][1]
	var top_y: float = (view.transform * view.get_aabb()).end.y
	return "/LowestTier/" in part or (view.name.begins_with("Ladders_") and top_y < next_deck_y)


# The materials


## What is wrong with a material, or an empty text.
func _judge(material: Material) -> String:
	if material == null:
		return "has no material"
	if not _judged.has(material):
		_judged[material] = _find_fault(material)
	return _judged[material]


func _find_fault(material: Material) -> String:
	var path: String = material.resource_path
	if path.get_base_dir() + "/" in FINISHED_FOLDERS and path.get_extension() == "tres":
		return ""
	if OWN_MATERIALS.has(path):
		_needed[path] = true
		return ""
	var shaded: ShaderMaterial = material as ShaderMaterial
	if shaded != null:
		if shaded.shader == null:
			return "has a material without a shader"
		if shaded.shader == Block.SHADER:
			return "is drawn with the grey box"
		if OWN_SHADERS.has(shaded.shader.resource_path):
			_needed[shaded.shader.resource_path] = true
			return ""
	if path.is_empty() and _is_copy(material):
		return ""
	return "has the material \"%s\" (%s), which is not one of the finished ones" % [
		path if not path.is_empty() else material.resource_name,
		shaded.shader.resource_path if shaded != null else material.get_class()]


## Whether a script has made it from a finished one and changed only what it may.
func _is_copy(material: Material) -> bool:
	for original: Material in _finished:
		if original.get_class() != material.get_class():
			continue
		if material is ShaderMaterial and (material as ShaderMaterial).shader != (original as ShaderMaterial).shader:
			continue
		var may_change: PackedStringArray = CHANGED_IN_COPIES.get(original.resource_path, PackedStringArray())
		if _differs_only_in(material, original, may_change):
			if not may_change.is_empty():
				_needed[original.resource_path] = true
			return true
	return false


func _differs_only_in(material: Material, original: Material, may_change: PackedStringArray) -> bool:
	for property: Dictionary in material.get_property_list():
		var title: String = property["name"]
		if not int(property["usage"]) & PROPERTY_USAGE_STORAGE or title.begins_with("resource_"):
			continue
		if title == MOVES or title in may_change:
			continue
		if material.get(title) != original.get(title):
			return false
	return true


func _name_of(moment: Moment) -> String:
	return (Moment.keys()[moment] as String).to_lower().replace("_", " ")


## With the children that a script has marked as internal, such as the view of a block.
func _all(root: Node) -> Array[Node]:
	var result: Array[Node] = [root]
	var next: int = 0
	while next < result.size():
		result.append_array(result[next].get_children(true))
		next += 1
	return result
