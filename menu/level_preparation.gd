class_name LevelPreparation
extends RefCounted
## Does ahead of time what the parts of the level would otherwise do at its beginning, all of it
## within one picture. Nothing depends on this: a part that finds its share not done does it
## itself, as in the tests and tools that open the level without the loading screen.
##
## The level has been made but is not in the tree yet. What only the main thread can do goes in
## small portions, one per picture. Everything else runs on other threads.

## The main thread works so long in one picture. The loading screen goes on moving meanwhile.
const PORTION_USEC: int = 12000


## The boards and bricks of one mesh, see MaterialLibrary.SurfacePieces.
class MeshPieces:
	var mesh: ArrayMesh
	## The surfaces that have boards or bricks, and whether each has boards.
	var surfaces: Dictionary[int, bool] = {}
	var pieces: Array[MaterialLibrary.SurfacePieces] = []
	var tasks: Array[int] = []

	func _init(its_mesh: ArrayMesh) -> void:
		mesh = its_mesh
		for surface: int in mesh.get_surface_count():
			var material: Material = mesh.surface_get_material(surface)
			if material != null:
				var is_timber: bool = material.resource_name in MaterialLibrary.TIMBER
				if is_timber or material.resource_name in MaterialLibrary.BRICKWORK:
					surfaces[surface] = is_timber


## All that it looks after. Those without boards and bricks have nothing to be done.
var meshes: Dictionary[Mesh, bool] = {}

var _to_read: Array[MeshPieces] = []
var _to_store: Array[MeshPieces] = []
## Works out the ways of the crowd.
var _ways_task: int = -1
## The model lives only as long as somebody uses it, so it is kept until the figures are there.
var _figure_model: FigureModel


## Begins with the level that has just been made.
func _init(level: Node) -> void:
	# Small things find their mesh only when they enter the tree, and some scripts take their parts
	# out of a model then.
	var found: Array[Mesh] = SmallThing.all_meshes()
	found.append_array(_meshes_below(level))
	for model: PackedScene in _models_of_scripts(level):
		var root: Node = model.instantiate()
		found.append_array(_meshes_below(root))
		root.free()
	for any_mesh: Mesh in found:
		var mesh: ArrayMesh = any_mesh as ArrayMesh
		if mesh == null or meshes.has(mesh) or mesh.has_meta(MaterialLibrary.MARKED):
			continue
		meshes[mesh] = true
		var parts: MeshPieces = MeshPieces.new(mesh)
		if not parts.surfaces.is_empty():
			_to_read.append(parts)
	_ways_task = WorkerThreadPool.add_task(func() -> void: CrowdWays.shared())


static func _meshes_below(root: Node) -> Array[Mesh]:
	var result: Array[Mesh] = []
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		result.append((node as MeshInstance3D).mesh)
	return result


## The models of Blender that the scripts of the level keep in constants.
static func _models_of_scripts(level: Node) -> Array[PackedScene]:
	var result: Array[PackedScene] = []
	var seen: Dictionary[Script, bool] = {}
	for node: Node in level.find_children("*", "", true, false):
		var script: Script = node.get_script()
		while script != null and not seen.has(script):
			seen[script] = true
			for value: Variant in script.get_script_constant_map().values():
				if value is PackedScene and (value as PackedScene).resource_path.get_extension() == "glb" and not value in result:
					result.append(value)
			script = script.get_base_script()
	return result


## Does the next portion. Returns true when everything is done.
func go_on() -> bool:
	if _figure_model == null:
		# Not on another thread, because it makes meshes and lets some of them go. The engine without
		# a window, as in the tests, mixes meshes up if two threads are at it.
		_figure_model = FigureModel.shared()
		return false
	var until: int = Time.get_ticks_usec() + PORTION_USEC
	while Time.get_ticks_usec() < until:
		if not _to_read.is_empty():
			_read_surface(_to_read[-1])
		elif not _to_store.is_empty() and _is_found(_to_store[0]):
			_store(_to_store.pop_front() as MeshPieces)
		else:
			break
	return _to_read.is_empty() and _to_store.is_empty() and _are_ways_ready()


## Waits for the other threads. Call it before letting go of this, whether it is done or not.
func finish() -> void:
	for parts: MeshPieces in _to_read + _to_store:
		for task: int in parts.tasks:
			WorkerThreadPool.wait_for_task_completion(task)
	_to_read.clear()
	_to_store.clear()
	if _ways_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_ways_task)
		_ways_task = -1


func _are_ways_ready() -> bool:
	if _ways_task >= 0 and WorkerThreadPool.is_task_completed(_ways_task):
		WorkerThreadPool.wait_for_task_completion(_ways_task)
		_ways_task = -1
	return _ways_task < 0


## Reading one surface back from the graphics takes a millisecond or two, however small it is.
func _read_surface(parts: MeshPieces) -> void:
	var surface: int = parts.surfaces.keys()[parts.pieces.size()]
	var pieces: MaterialLibrary.SurfacePieces = MaterialLibrary.SurfacePieces.new(parts.mesh, surface, parts.surfaces[surface])
	parts.pieces.append(pieces)
	parts.tasks.append(WorkerThreadPool.add_task(pieces.find))
	if parts.pieces.size() == parts.surfaces.size():
		_to_read.erase(parts)
		_to_store.append(parts)


func _is_found(parts: MeshPieces) -> bool:
	while not parts.tasks.is_empty():
		if not WorkerThreadPool.is_task_completed(parts.tasks[-1]):
			return false
		WorkerThreadPool.wait_for_task_completion(parts.tasks.pop_back() as int)
	return true


func _store(parts: MeshPieces) -> void:
	for pieces: MaterialLibrary.SurfacePieces in parts.pieces:
		pieces.store()
	parts.mesh.set_meta(MaterialLibrary.MARKED, true)
