class_name MaterialLibrary
extends RefCounted
## Gives imported models their Godot materials. A Blender script names each material
## slot, and the material with the same name is taken from res://materials/.
##
## Most models have no UVs, so the shaders cannot tell which way a board runs or that a brick
## of an arch is a separate stone. This is worked out here once per mesh, from its loose
## pieces, and stored in the alpha of the vertex colour. White, 1, means "not known".

const FOLDER: String = "res://materials/"
const TIMBER: PackedStringArray = ["wood", "wood_dark"]
const BRICKWORK: PackedStringArray = ["brick", "brick_wall", "brick_fresh"]
## A piece of brickwork no longer than this is a single brick and gets no joints.
const LONGEST_BRICK_M: float = 0.45
## Single bricks with another variant have another tone.
const BRICK_VARIANTS: int = 128

## Directions of the grain that surface_wood.gdshader knows: 0 to 7 turn from Z to Y in
## steps of a sixteenth of a circle, 8 to 14 turn from X to Y.
const GRAIN_DIRECTIONS: int = 15
## Boards with another variant show another part of the grain.
const GRAIN_VARIANTS: int = 17
const UNKNOWN: int = 255
const MARKED: StringName = &"pieces_marked"


## Sets the materials on the root and everything under it. Slots whose name has no
## material keep what they were imported with.
static func apply(root: Node) -> void:
	var instances: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		instances.append(root)
	var pieces: Array[SurfacePieces] = []
	for node: Node in instances:
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh == null:
			continue
		var is_new: bool = instance.mesh is ArrayMesh and not instance.mesh.has_meta(MARKED)
		for surface: int in instance.mesh.get_surface_count():
			var source: Material = instance.mesh.surface_get_material(surface)
			if source == null:
				continue
			var path: String = FOLDER + source.resource_name + ".tres"
			if ResourceLoader.exists(path):
				instance.set_surface_override_material(surface, load(path) as Material)
			if is_new and (source.resource_name in TIMBER or source.resource_name in BRICKWORK):
				pieces.append(SurfacePieces.new(instance.mesh, surface, source.resource_name in TIMBER))
		if is_new:
			instance.mesh.set_meta(MARKED, true)
	if pieces.is_empty():
		return
	var find: Callable = func(index: int) -> void: pieces[index].find()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(find, pieces.size(), -1, true))
	for surface_pieces: SurfacePieces in pieces:
		surface_pieces.store()


## Gives a mesh that moves materials of its own whose pattern moves with it. The other
## materials take the pattern from the place in the hall, so it would slide over the mesh.
static func let_move(instance: MeshInstance3D) -> void:
	for surface: int in instance.mesh.get_surface_count():
		var material: ShaderMaterial = instance.get_surface_override_material(surface) as ShaderMaterial
		if material != null:
			material = material.duplicate() as ShaderMaterial
			material.set_shader_parameter(&"moves", true)
			instance.set_surface_override_material(surface, material)


## The direction behind a number from 0 to GRAIN_DIRECTIONS - 1, as in the wood shader.
static func grain_direction(index: int) -> Vector3:
	if index < 8:
		return Vector3(0.0, sin(index * PI / 8.0), cos(index * PI / 8.0))
	var turn: int = index - 8 if index < 12 else index - 7
	return Vector3(cos(turn * PI / 8.0), sin(turn * PI / 8.0), 0.0)


static func nearest_grain(direction: Vector3) -> int:
	var best: int = 0
	var best_match: float = -1.0
	for index: int in GRAIN_DIRECTIONS:
		var alike: float = absf(direction.dot(grain_direction(index)))
		if alike > best_match + 0.0001:
			best = index
			best_match = alike
	return best


## The loose pieces of one surface and the value each of them gets.
class SurfacePieces:
	var codes: PackedByteArray = PackedByteArray()

	var _mesh: ArrayMesh
	var _surface: int
	var _is_timber: bool
	var _points: PackedVector3Array
	var _indices: PackedInt32Array
	var _colors: PackedColorArray

	func _init(mesh: ArrayMesh, surface: int, is_timber: bool) -> void:
		_mesh = mesh
		_surface = surface
		_is_timber = is_timber
		var arrays: Array = mesh.surface_get_arrays(surface)
		_points = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_INDEX] != null:
			_indices = arrays[Mesh.ARRAY_INDEX]
		if arrays[Mesh.ARRAY_COLOR] != null:
			_colors = arrays[Mesh.ARRAY_COLOR]

	## Works out the value of every vertex. Runs on a worker thread.
	func find() -> void:
		codes.resize(_points.size())
		codes.fill(UNKNOWN)
		if _indices.is_empty():
			return
		var piece: PackedInt32Array = _join()
		var low: PackedVector3Array = _points.duplicate()
		var high: PackedVector3Array = _points.duplicate()
		for vertex: int in _points.size():
			var root: int = piece[vertex]
			low[root] = low[root].min(_points[vertex])
			high[root] = high[root].max(_points[vertex])
		# The way from one end of the piece to the other.
		var along: PackedVector3Array = PackedVector3Array()
		along.resize(_points.size() if _is_timber else 0)
		var counts: PackedInt32Array = PackedInt32Array()
		counts.resize(along.size() * 2)
		var ends: PackedVector3Array = PackedVector3Array()
		ends.resize(counts.size())
		for vertex: int in along.size():
			var root: int = piece[vertex]
			var size: Vector3 = high[root] - low[root]
			var axis: int = size.max_axis_index()
			var place: float = (_points[vertex][axis] - low[root][axis]) / maxf(size[axis], 0.0001)
			if place < 0.25 or place > 0.75:
				var end: int = root * 2 + int(place > 0.5)
				ends[end] += _points[vertex] - low[root]
				counts[end] += 1
		var code_of: Dictionary[int, int] = {}
		for vertex: int in _points.size():
			var root: int = piece[vertex]
			if not code_of.has(root):
				if _is_timber:
					var from: Vector3 = ends[root * 2] / maxi(counts[root * 2], 1)
					var to: Vector3 = ends[root * 2 + 1] / maxi(counts[root * 2 + 1], 1)
					code_of[root] = MaterialLibrary.nearest_grain((to - from).normalized()) * GRAIN_VARIANTS \
							+ root % GRAIN_VARIANTS
				else:
					var size: Vector3 = high[root] - low[root]
					code_of[root] = root % BRICK_VARIANTS if size[size.max_axis_index()] <= LONGEST_BRICK_M else UNKNOWN
			codes[vertex] = code_of[root]

	## Writes the values into the alpha of the vertex colours. Colours are the first thing
	## in the attribute buffer, because the models have no UVs.
	func store() -> void:
		var format: int = _mesh.surface_get_format(_surface)
		if _colors.size() != _points.size():
			return
		var stride: int = RenderingServer.mesh_surface_get_format_attribute_stride(format, _points.size())
		var offset: int = RenderingServer.mesh_surface_get_format_offset(format, _points.size(), Mesh.ARRAY_COLOR)
		if stride != 4 or offset != 0:
			return
		var bytes: PackedByteArray = PackedByteArray()
		bytes.resize(_points.size() * stride)
		for vertex: int in _points.size():
			var color: Color = _colors[vertex]
			color.a8 = codes[vertex]
			bytes.encode_u32(vertex * stride, color.to_abgr32())
		_mesh.surface_update_attribute_region(_surface, 0, bytes)

	## For every vertex, the first vertex of the piece it belongs to.
	func _join() -> PackedInt32Array:
		var parent: PackedInt32Array = PackedInt32Array()
		parent.resize(_points.size())
		var first_at: Dictionary[Vector3, int] = {}
		for vertex: int in _points.size():
			parent[vertex] = first_at.get_or_add(_points[vertex], vertex)
		for corner: int in _indices.size():
			if corner % 3 == 0:
				continue
			var a: int = _indices[corner - 1]
			var b: int = _indices[corner]
			while parent[a] != a:
				parent[a] = parent[parent[a]]
				a = parent[a]
			while parent[b] != b:
				parent[b] = parent[parent[b]]
				b = parent[b]
			if a < b:
				parent[b] = a
			else:
				parent[a] = b
		for vertex: int in _points.size():
			parent[vertex] = parent[parent[vertex]]
		return parent
