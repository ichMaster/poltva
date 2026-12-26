extends GutTest
## What the loading screen does ahead of time, on the real level: LevelPreparation and FirstDraw.
## That the level does not run meanwhile is in test_menus.gd.

const GAME: PackedScene = preload("res://level/game.tscn")
## Folders whose shaders can come into the picture of the game.
const FOLDERS: PackedStringArray = ["actors", "level", "materials", "player", "shaders"]
## A script that keeps a material for later in each of the ways that FirstDraw knows.
const KEEPER: String = """extends Node3D
const SCENE: PackedScene = preload("res://player/harpoon.tscn")
var in_variable: Material
var in_list: Array[Material] = []
"""

var _game: Node


func after_each() -> void:
	if is_instance_valid(_game):
		_game.free()
	QuestState.start_level(Transform3D.IDENTITY)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## If something is left, the level does it in the longest picture of the loading. If something
## else is marked, the game looks different with and without the loading screen.
func test_the_preparation_marks_the_meshes_that_the_level_would_mark() -> void:
	_game = GAME.instantiate()
	var preparation: LevelPreparation = LevelPreparation.new(_game)
	var pictures: int = 0
	while not preparation.go_on() and pictures < 5000:
		pictures += 1
		await get_tree().process_frame
	assert_lt(pictures, 5000, "it comes to an end")
	assert_gt(_marked_meshes().size(), 20)
	add_child(_game)
	preparation.finish()
	var left: Array[String] = []
	var ladders: int = 0
	for mesh: Mesh in _marked_meshes():
		if preparation.meshes.has(mesh) or LevelPreparation.MeshPieces.new(mesh as ArrayMesh).surfaces.is_empty():
			continue
		if mesh.resource_path.is_empty():
			# A ladder is put together at its place, so nobody can do that before.
			ladders += 1
		else:
			left.append("%s %s" % [mesh.resource_path, mesh.resource_name])
	assert_eq(left, [] as Array[String], "nothing is left for the level")
	assert_lt(ladders, 10, "few and small")


## A preparation that is broken off waits for its threads.
func test_the_preparation_can_be_broken_off() -> void:
	_game = GAME.instantiate()
	var preparation: LevelPreparation = LevelPreparation.new(_game)
	preparation.go_on()
	preparation.finish()
	assert_true(preparation.go_on(), "nothing is left to do")


## Every shader that is loaded with the level is drawn before the game is seen, wherever it is
## kept. Whoever adds one that this test misses has to put it into a constant or a variable of a
## node, or it is made ready in the middle of the game.
func test_every_shader_of_the_level_is_drawn() -> void:
	_game = GAME.instantiate()
	add_child(_game)
	await wait_physics_frames(2)
	var first_draw: FirstDraw = autofree(FirstDraw.new())
	first_draw.collect(_game)
	var drawn: Array[Shader] = first_draw.get_shaders()
	var missing: Array[String] = []
	var loaded: int = 0
	for folder: String in FOLDERS:
		for path: String in _shaders_in("res://" + folder):
			# The sky belongs to the surroundings of the level, which are there from the first picture.
			if ResourceLoader.has_cached(path) and (load(path) as Shader).get_mode() != Shader.MODE_SKY:
				loaded += 1
				if not load(path) in drawn:
					missing.append(path)
	assert_gt(loaded, 12)
	assert_eq(missing, [] as Array[String])


func test_it_finds_what_a_script_keeps_for_later() -> void:
	var script: GDScript = GDScript.new()
	script.source_code = KEEPER
	assert_eq(script.reload(), OK)
	var keeper: Node3D = Node3D.new()
	keeper.set_script(script)
	add_child_autofree(keeper)
	var shaders: Array[Shader] = []
	for index: int in 3:
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = Shader.new()
		material.shader.code = "shader_type spatial;\nuniform float number_%d;" % index
		shaders.append(material.shader)
		match index:
			0:
				keeper.set("in_variable", material)
			1:
				(keeper.get("in_list") as Array[Material]).append(material)
			2:
				var view: MeshInstance3D = MeshInstance3D.new()
				view.mesh = BoxMesh.new()
				view.material_override = material
				view.visible = false
				keeper.add_child(view)
	var first_draw: FirstDraw = autofree(FirstDraw.new())
	first_draw.collect(keeper)
	for shader: Shader in shaders:
		assert_has(first_draw.get_shaders(), shader, shader.code)
	assert_gt(first_draw._specks.size(), shaders.size(), "also what is in the scene of the harpoon")


## What lies outside the picture is not drawn.
func test_everything_is_before_the_eyes() -> void:
	_game = GAME.instantiate()
	add_child(_game)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var first_draw: FirstDraw = FirstDraw.new()
	first_draw.collect(_game)
	camera.add_child(first_draw)
	first_draw.begin()
	var count: int = 0
	for view: Node in first_draw.get_children():
		if view is VisualInstance3D:
			count += 1
			assert_true(camera.is_position_in_frustum((view as Node3D).to_global((view as VisualInstance3D).get_aabb().get_center())))
	assert_gt(count, 20)
	first_draw.free()


## A picture that shows much at once would stand still until all its shaders are ready. That takes
## seconds at the first start of a build.
func test_little_is_drawn_at_once_and_the_level_last() -> void:
	_game = GAME.instantiate()
	add_child(_game)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var mask: int = camera.cull_mask
	var first_draw: FirstDraw = FirstDraw.new()
	first_draw.collect(_game)
	camera.add_child(first_draw)
	first_draw.begin()
	var specks: Array[Node] = first_draw.get_children().filter(func(node: Node) -> bool: return node is VisualInstance3D)
	var shown: int = 0
	var pictures: int = 0
	var is_done: bool = false
	while not is_done and pictures < 5000:
		is_done = first_draw.go_on()
		pictures += 1
		var now: int = specks.filter(func(node: Node) -> bool: return (node as Node3D).visible).size()
		assert_eq(camera.cull_mask == FirstDraw.LAYER, not is_done, "the level is not in the picture")
		if is_done:
			assert_eq(now, shown, "nothing else is new in the picture in which the level comes")
		assert_lte(now - shown, FirstDraw.IN_ONE_PICTURE)
		if now > 0:
			assert_false(get_viewport().disable_3d, "they are drawn")
		shown = now
		await get_tree().process_frame
	assert_true(is_done)
	assert_eq(shown, specks.size(), "all have been in the picture")
	assert_eq(camera.cull_mask, mask, "now the level is")
	assert_eq(first_draw.get_progress(), 1.0)
	first_draw.free()


## While it waits for the shaders, and between two of its pictures.
func test_a_loading_that_is_broken_off_leaves_nothing_behind(waits: bool = use_parameters([true, false])) -> void:
	_game = GAME.instantiate()
	add_child(_game)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var mask: int = camera.cull_mask
	var first_draw: FirstDraw = FirstDraw.new()
	first_draw.collect(_game)
	camera.add_child(first_draw)
	first_draw.begin()
	assert_false(first_draw.go_on())
	assert_true(get_viewport().disable_3d, "it waits")
	if not waits:
		var shown: Callable = func() -> bool:
			first_draw.go_on()
			return first_draw.get_progress() > 0.0
		assert_true(await wait_until(shown, 60.0))
	assert_eq(camera.cull_mask, FirstDraw.LAYER)
	first_draw.free()
	assert_false(get_viewport().disable_3d)
	assert_eq(camera.cull_mask, mask)


func _marked_meshes() -> Array[Mesh]:
	var result: Array[Mesh] = []
	for node: Node in _game.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh != null and mesh.has_meta(MaterialLibrary.MARKED) and not mesh in result:
			result.append(mesh)
	return result


func _shaders_in(folder: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gdshader"):
			result.append(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		result.append_array(_shaders_in(folder.path_join(child)))
	return result
