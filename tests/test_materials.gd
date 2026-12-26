extends GutTest
## The surface materials and the way they are given to imported models.

const FOLDER: String = "res://materials/"
const NAMES: PackedStringArray = [
	"brick", "stone", "silt", "wood", "wood_dark", "iron", "chain", "sailcloth", "raincoat",
	"laundry", "rope", "paint", "cress", "lamp_glass", "lamp_metal", "coat", "skin", "darkness",
	"brick_wall", "brick_arch", "brick_fresh", "iron_painted", "rust", "brass", "cable", "paper",
	"clay", "moss", "plaster",
]
const MASONRY: PackedStringArray = ["brick", "brick_wall", "brick_arch", "brick_fresh", "stone"]
## In the blue channel of a masonry relief joints lie below this and blocks above.
const JOINT_TOP: float = 0.45
## The hole of a missing brick lies below this.
const HOLE_TOP: float = 0.04
## A pattern with more courses is one of bricks. The same number as in surface_masonry.gdshaderinc.
const BRICK_COURSES: float = 20.0
const CLOTHS: PackedStringArray = ["sailcloth", "raincoat", "laundry"]


func _material(name: String) -> Material:
	return load(FOLDER + name + ".tres") as Material


## The relief of a masonry material, to read from.
func _pattern(material: ShaderMaterial) -> Image:
	var pattern: Image = (material.get_shader_parameter("relief_map") as Texture2D).get_image()
	pattern.decompress()
	return pattern


## A mesh of boxes given as [centre, size], all in one surface with a named slot.
func _model(slot: String, boxes: Array[AABB]) -> MeshInstance3D:
	var tool: SurfaceTool = SurfaceTool.new()
	for box: AABB in boxes:
		var shape: BoxMesh = BoxMesh.new()
		shape.size = box.size
		tool.append_from(shape, 0, Transform3D(Basis.IDENTITY, box.get_center()))
	var arrays: Array = tool.commit_to_arrays()
	var colors: PackedColorArray = PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(Color(0.8, 0.6, 0.4))
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var named: StandardMaterial3D = StandardMaterial3D.new()
	named.resource_name = slot
	mesh.surface_set_material(0, named)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	return autofree(instance)


func _find_pieces(model: MeshInstance3D, is_timber: bool) -> PackedByteArray:
	var pieces: MaterialLibrary.SurfacePieces = MaterialLibrary.SurfacePieces.new(model.mesh as ArrayMesh, 0, is_timber)
	pieces.find()
	return pieces.codes


func test_every_name_has_a_material_that_loads() -> void:
	for name: String in NAMES:
		var material: Material = _material(name)
		assert_not_null(material, name)
		if material is ShaderMaterial:
			var shader: Shader = (material as ShaderMaterial).shader
			assert_not_null(shader, name + " has a shader")
			assert_gt(shader.get_shader_uniform_list().size(), 0, name + ": the shader compiles")
			for uniform: Dictionary in shader.get_shader_uniform_list():
				if uniform["type"] == TYPE_OBJECT:
					var texture: Variant = (material as ShaderMaterial).get_shader_parameter(uniform["name"])
					assert_true(texture is Texture2D, "%s: texture %s" % [name, uniform["name"]])


func test_materials_set_only_uniforms_that_exist() -> void:
	for name: String in NAMES:
		var material: ShaderMaterial = _material(name) as ShaderMaterial
		if material == null:
			continue
		var known: PackedStringArray = []
		for uniform: Dictionary in material.shader.get_shader_uniform_list():
			known.append(uniform["name"])
		for line: String in FileAccess.get_file_as_string(FOLDER + name + ".tres").split("\n"):
			if line.begins_with("shader_parameter/"):
				var parameter: String = line.trim_prefix("shader_parameter/").get_slice(" = ", 0)
				assert_has(known, parameter, name)


func test_apply_gives_slots_the_material_of_their_name() -> void:
	var root: Node3D = autofree(Node3D.new())
	var wall: MeshInstance3D = _model("brick", [AABB(Vector3.ZERO, Vector3(4, 3, 1))])
	var curtain: MeshInstance3D = _model("sailcloth", [AABB(Vector3.ZERO, Vector3(1, 2, 0.1))])
	root.add_child(wall)
	wall.add_child(curtain)
	MaterialLibrary.apply(root)
	assert_same(wall.get_active_material(0), _material("brick"))
	assert_same(curtain.get_active_material(0), _material("sailcloth"))


func test_apply_covers_the_root_itself() -> void:
	var wall: MeshInstance3D = _model("stone", [AABB(Vector3.ZERO, Vector3.ONE)])
	MaterialLibrary.apply(wall)
	assert_same(wall.get_active_material(0), _material("stone"))


func test_apply_leaves_unknown_names_and_empty_meshes_alone() -> void:
	var root: Node3D = autofree(Node3D.new())
	var other: MeshInstance3D = _model("marble", [AABB(Vector3.ZERO, Vector3.ONE)])
	var empty: MeshInstance3D = autofree(MeshInstance3D.new())
	root.add_child(other)
	root.add_child(empty)
	MaterialLibrary.apply(root)
	assert_null(other.get_surface_override_material(0))
	assert_eq(other.get_active_material(0).resource_name, "marble")


func test_cloth_is_drawn_from_both_sides_and_lets_light_through() -> void:
	for name: String in CLOTHS:
		var material: ShaderMaterial = _material(name) as ShaderMaterial
		assert_string_contains(material.shader.code, "cull_disabled", name)
		assert_gt(float(material.get_shader_parameter("passing")), 0.0, name + " passes light")
		assert_false(material.shader.code.contains("ALPHA"), name + " needs no sorting")


func test_darkness_takes_no_light_and_no_fog() -> void:
	var material: BaseMaterial3D = _material("darkness") as BaseMaterial3D
	assert_eq(material.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED)
	assert_eq(material.albedo_color, Color.BLACK)
	assert_true(material.disable_fog)


func test_lamp_glass_glows_warm() -> void:
	var material: BaseMaterial3D = _material("lamp_glass") as BaseMaterial3D
	assert_true(material.emission_enabled)
	assert_gt(material.emission_energy_multiplier, 0.0)
	assert_gt(material.emission.r, material.emission.g)
	assert_gt(material.emission.g, material.emission.b)


func test_brick_courses_follow_the_arches_of_the_hall() -> void:
	var hall: Dictionary = HallLayout.section("hall")
	var vault: Vector3 = (_material("brick") as ShaderMaterial).get_shader_parameter("vault")
	assert_almost_eq(vault.x, float(hall["width"]) / 2.0, 0.01, "half width")
	assert_almost_eq(vault.y, float(hall["vault_spring_y"]), 0.01, "spring line")
	assert_almost_eq(vault.y + vault.z, float(hall["vault_apex_y"]), 0.01, "crown")
	var tunnel: Vector4 = (_material("brick") as ShaderMaterial).get_shader_parameter("tunnel")
	assert_almost_eq(tunnel.x, float(hall["tunnel_radius"]), 0.01, "tunnel radius")
	assert_almost_eq(tunnel.y, float(hall["quay_y"]), 0.01, "centre of the tunnel arch")
	assert_almost_eq(tunnel.z, float(hall["length"]) / 2.0, 0.01, "end walls")


func test_grain_runs_along_every_board() -> void:
	var boards: Dictionary[Vector3, AABB] = {
		Vector3.RIGHT: AABB(Vector3(0, 0, 0), Vector3(2.4, 0.04, 0.2)),
		Vector3.UP: AABB(Vector3(5, 0, 0), Vector3(0.1, 2.0, 0.1)),
		Vector3.BACK: AABB(Vector3(9, 0, 0), Vector3(0.2, 0.1, 3.0)),
	}
	var codes: PackedByteArray = _find_pieces(_model("wood", boards.values()), true)
	assert_eq(codes.size(), 72, "a box has 24 vertices")
	for index: int in boards.size():
		var own: PackedByteArray = codes.slice(index * 24, index * 24 + 24)
		assert_eq(own.count(own[0]), 24, "one value for the whole board")
		var grain: Vector3 = MaterialLibrary.grain_direction(own[0] / MaterialLibrary.GRAIN_VARIANTS)
		assert_almost_eq(absf(grain.dot(boards.keys()[index])), 1.0, 0.001)


func test_every_grain_direction_is_found_again() -> void:
	for index: int in MaterialLibrary.GRAIN_DIRECTIONS:
		assert_eq(MaterialLibrary.nearest_grain(MaterialLibrary.grain_direction(index)), index)
		assert_eq(MaterialLibrary.nearest_grain(-MaterialLibrary.grain_direction(index)), index)


func test_only_single_bricks_lose_their_joints() -> void:
	var codes: PackedByteArray = _find_pieces(_model("brick", [
		AABB(Vector3.ZERO, Vector3(6.0, 3.0, 0.5)), AABB(Vector3(10, 0, 0), Vector3(0.25, 0.065, 0.12)),
	]), false)
	assert_eq(codes[0], MaterialLibrary.UNKNOWN, "a wall keeps its pattern")
	assert_lt(codes[24], MaterialLibrary.BRICK_VARIANTS, "a brick of its own")
	assert_eq(codes.slice(24).count(codes[24]), 24, "has one tone all over")
	assert_lt(MaterialLibrary.BRICK_VARIANTS, 0.6 * 255.0, "below the limit in surface_masonry.gdshaderinc")


func test_single_bricks_side_by_side_differ() -> void:
	var bricks: Array[AABB] = []
	for index: int in 12:
		bricks.append(AABB(Vector3(index * 0.3, 0, 0), Vector3(0.25, 0.065, 0.12)))
	var codes: PackedByteArray = _find_pieces(_model("brick", bricks), false)
	var tones: Dictionary[int, bool] = {}
	for index: int in bricks.size():
		tones[codes[index * 24]] = true
	assert_gt(tones.size(), 8)


## The shader puts any block of the pattern beside any other. That only works if each ends in a
## joint on all its sides.
func test_every_block_of_a_masonry_pattern_ends_in_joints() -> void:
	for name: String in ["brick", "stone"]:
		var material: ShaderMaterial = _material(name) as ShaderMaterial
		var pattern: Image = _pattern(material)
		var tile: Vector2 = material.get_shader_parameter("blocks_in_tile")
		var cell: Vector2 = Vector2(pattern.get_size()) / tile
		var on_blocks: int = 0
		var places: int = 0
		for course: int in int(tile.y):
			for step: int in int(tile.x) * 16:
				var height: float = pattern.get_pixel(int((step + 0.5) / 16.0 * cell.x), int(course * cell.y)).b
				on_blocks += int(height > JOINT_TOP)
				places += 1
			for column: int in int(tile.x):
				var edge: float = (column + (0.5 if course % 2 == 1 else 0.0)) * cell.x
				for step: int in 4:
					var height: float = pattern.get_pixel(int(edge), int((course + 0.2 + step * 0.2) * cell.y)).b
					on_blocks += int(height > JOINT_TOP)
					places += 1
		assert_lt(float(on_blocks) / places, 0.02, name)


func test_pattern_has_an_even_number_of_courses() -> void:
	# Every other course is shifted by half a block, so the shader picks them in pairs.
	for name: String in MASONRY:
		var tile: Vector2 = (_material(name) as ShaderMaterial).get_shader_parameter("blocks_in_tile")
		assert_eq(int(tile.y) % 2, 0, name)
		assert_eq(tile.y > BRICK_COURSES, name != "stone", name + ": bricks end in headers and a gap, slabs do not")


## The hole of a missing brick has to be where the shader finds it: in the pair of courses before
## the two pairs of headers, which only walls with gaps show.
func test_only_one_brick_of_the_pattern_is_missing() -> void:
	var material: ShaderMaterial = _material("brick") as ShaderMaterial
	var pattern: Image = _pattern(material)
	var tile: Vector2 = material.get_shader_parameter("blocks_in_tile")
	var cell: Vector2 = Vector2(pattern.get_size()) / tile
	var holes: Array[Vector2i] = []
	for course: int in int(tile.y):
		for column: int in int(tile.x):
			var deep: int = 0
			for place: int in 25:
				# Odd courses are shifted, so their blocks begin in the middle of a cell.
				var inside: Vector2 = Vector2(0.3 + 0.1 * (place % 5) + 0.5 * (course % 2), 0.3 + 0.1 * (place / 5))
				var at: Vector2i = Vector2i((Vector2(column, course) + inside) * cell)
				deep += int(pattern.get_pixel(at.x % pattern.get_width(), at.y).b < HOLE_TOP)
			if deep > 12:
				holes.append(Vector2i(column, course))
	assert_eq(holes, [Vector2i(0, int(tile.y) - 6)] as Array[Vector2i], "one block, away from the headers")
	assert_true((_material("brick_wall") as ShaderMaterial).get_shader_parameter("gaps") as bool, "old walls have gaps")
	assert_null((_material("brick_fresh") as ShaderMaterial).get_shader_parameter("gaps"), "new ones do not")


func test_applying_twice_changes_nothing() -> void:
	var board: MeshInstance3D = _model("wood", [AABB(Vector3.ZERO, Vector3(2, 0.04, 0.2))])
	MaterialLibrary.apply(board)
	var before: Array = board.mesh.surface_get_arrays(0)
	MaterialLibrary.apply(board)
	assert_eq(board.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR], before[Mesh.ARRAY_COLOR])
	assert_same(board.get_active_material(0), _material("wood"))
