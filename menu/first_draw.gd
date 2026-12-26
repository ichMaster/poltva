class_name FirstDraw
extends Node3D
## Draws every material of the level once while the loading screen covers the picture, so that no
## shader has to be made ready in the middle of the game.
##
## The engine prepares the shaders of whatever enters the level. That leaves out what a script
## puts on only later, what is in scenes that a script keeps for later, particles that nothing has
## sent out yet, and what the interface shows only at times. The first picture with such a thing
## would take many times as long as the others.
##
## It finds the materials by itself: on all nodes of the level, seen or not, and in what their
## scripts keep in constants and variables. Each combination of a shader and a kind of mesh is
## drawn once, on the smallest mesh that has it, as a speck before the eyes. It has to be a child
## of the camera.
##
## A Mac that starts this build for the first time has to finish every shader, which takes seconds.
## The engine does that on other threads, but a picture that needs one of the shaders waits for it.
## So nothing is shown until those threads are done with almost all of it: a few shaders are worked on
## at once, and the last of them may still be unfinished. Then the specks come a few at a time, and
## the level after all of them. The loading screen can go on moving meanwhile.

## Every speck is this large and this far from the eyes, in metres.
const SPECK_M: float = 0.004
const AHEAD_M: float = 0.5
const IN_A_ROW: int = 16
const IN_ONE_PICTURE: int = 6
## All that the camera sees until every speck has been in the picture. Nothing else is on this layer.
const LAYER: int = 1 << 19
## Enough particles to be sure that some are in the picture.
const PARTICLES: int = 8
const PARTICLES_LIVE_S: float = 0.5
const COUNTERS: Array[Performance.Monitor] = [
	Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
	Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW,
	Performance.PIPELINE_COMPILATIONS_SPECIALIZATION,
]


## A mesh and a material to draw it with.
class Speck:
	var mesh: Mesh
	var material: Material
	var vertices: int


## By shader and kind of mesh.
var _specks: Dictionary[Array, Speck] = {}
## By the material that moves the particles, and the mesh of one of them.
var _clouds: Dictionary[Array, GPUParticles3D] = {}
## By shader.
var _on_screen: Dictionary[Object, Material] = {}
## Scripts and scenes that have been looked through.
var _seen: Dictionary[Object, bool] = {}
## The variables of each script that can hold a material.
var _variables: Dictionary[Script, PackedStringArray] = {}
var _quad: QuadMesh = QuadMesh.new()
## Those that have not been in the picture yet, and how many there were.
var _waiting: Array[VisualInstance3D] = []
var _count: int = 0
## What the camera sees in the game.
var _mask: int = 0
## Whether the camera sees only the specks for now.
var _covers_level: bool = false
## Stands in the queue of the other threads behind everything that makes shaders ready.
var _last_task: int = -1
var _is_queue_done: bool = false


func _exit_tree() -> void:
	if _last_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_last_task)
		_last_task = -1
		get_viewport().disable_3d = false
	_show_level()


## How often the engine has made a shader ready for the graphics so far.
static func count_compiled() -> int:
	var count: int = 0
	for counter: Performance.Monitor in COUNTERS:
		count += int(Performance.get_monitor(counter))
	return count


## Finds everything below this node, and in what the scripts there keep.
func collect(root: Node) -> void:
	_take_node(root)
	for node: Node in root.find_children("*", "", true, false):
		_take_node(node)


## Takes its place before the eyes and stays there until this node is freed. The next picture shows
## nothing, but the engine sees in it which shaders the level needs. Then go_on() is to be called.
func begin() -> void:
	var count: int = 0
	for speck: Speck in _specks.values():
		var view: MeshInstance3D = MeshInstance3D.new()
		view.mesh = speck.mesh
		view.material_override = speck.material
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box: AABB = speck.mesh.get_aabb()
		var size: float = SPECK_M / maxf(box.get_longest_axis_size(), 0.001)
		view.transform = Transform3D(Basis.from_scale(Vector3.ONE * size), _place_of(count) - box.get_center() * size)
		add_child(view)
		_waiting.append(view)
		count += 1
	for cloud: GPUParticles3D in _clouds.values():
		cloud.transform = Transform3D(Basis.from_scale(Vector3.ONE * SPECK_M), _place_of(count))
		_waiting.append(cloud)
		count += 1
	for hidden: VisualInstance3D in _waiting:
		hidden.layers |= LAYER
		hidden.hide()
	_count = count
	var camera: Camera3D = get_parent()
	_mask = camera.cull_mask
	camera.cull_mask = LAYER
	_covers_level = true
	var screen: CanvasLayer = CanvasLayer.new()
	add_child(screen)
	for material: Material in _on_screen.values():
		var spot: ColorRect = ColorRect.new()
		spot.material = material
		spot.size = Vector2.ONE * 4.0
		spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen.add_child(spot)


## Takes the next few into the coming picture. To be called before every picture until it returns
## true: then all have been in a picture, and the camera sees the level.
func go_on() -> bool:
	if not _is_queue_done:
		_wait_for_queue()
		return false
	if _waiting.is_empty():
		_show_level()
		return true
	for index: int in mini(IN_ONE_PICTURE, _waiting.size()):
		(_waiting.pop_front() as VisualInstance3D).show()
	return false


func _show_level() -> void:
	if _covers_level:
		_covers_level = false
		(get_parent() as Camera3D).cull_mask = _mask


## The share that has been in the picture, from 0 to 1.
func get_progress() -> float:
	return 1.0 - float(_waiting.size()) / maxi(_count, 1)


## Without 3D the pictures do not need any of these threads.
func _wait_for_queue() -> void:
	if _last_task < 0:
		_last_task = WorkerThreadPool.add_task(func() -> void: pass)
	elif WorkerThreadPool.is_task_completed(_last_task):
		WorkerThreadPool.wait_for_task_completion(_last_task)
		_last_task = -1
		_is_queue_done = true
	get_viewport().disable_3d = not _is_queue_done


## Every shader that will be drawn. For tests.
func get_shaders() -> Array[Shader]:
	var shaders: Array[Shader] = []
	for key: Array in _specks:
		if key[0] is Shader:
			shaders.append(key[0])
	for key: Array in _clouds:
		if key[0] is ShaderMaterial:
			shaders.append((key[0] as ShaderMaterial).shader)
	for key: Object in _on_screen:
		if key is Shader:
			shaders.append(key)
	return shaders


## In rows before the eyes, all of them well within the picture.
func _place_of(index: int) -> Vector3:
	@warning_ignore("integer_division")
	var cell: Vector2 = Vector2(index % IN_A_ROW - (IN_A_ROW - 1) * 0.5, index / IN_A_ROW - 6)
	return Vector3(cell.x * 2.0 * SPECK_M, cell.y * 2.0 * SPECK_M, -AHEAD_M)


func _take_node(node: Node) -> void:
	if node is GeometryInstance3D:
		_take_geometry(node as GeometryInstance3D)
	elif node is CanvasItem:
		_take_material((node as CanvasItem).material)
	_take_script(node)


func _take_geometry(node: GeometryInstance3D) -> void:
	var over_all: Material = node.material_override
	if node is MeshInstance3D:
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh != null:
			for surface: int in instance.mesh.get_surface_count():
				_take_surface(instance.mesh, surface, instance.get_active_material(surface))
	elif node is MultiMeshInstance3D:
		var many: MultiMesh = (node as MultiMeshInstance3D).multimesh
		if many != null:
			_take_mesh(many.mesh, over_all)
	elif node is CPUParticles3D:
		_take_mesh((node as CPUParticles3D).mesh, over_all)
	elif node is GPUParticles3D:
		var cloud: GPUParticles3D = node as GPUParticles3D
		var key: Array = [cloud.process_material, cloud.draw_pass_1]
		if cloud.process_material != null and not _clouds.has(key):
			_clouds[key] = _copy_of(cloud)
			add_child(_clouds[key])
	else:
		_take_material(over_all)
	_take_material(node.material_overlay)


## A few particles of the same kind, which come out at once. The level stands still meanwhile, but
## these do not.
func _copy_of(source: GPUParticles3D) -> GPUParticles3D:
	var cloud: GPUParticles3D = GPUParticles3D.new()
	cloud.amount = PARTICLES
	cloud.lifetime = PARTICLES_LIVE_S
	cloud.process_material = source.process_material
	cloud.material_override = source.material_override
	cloud.draw_passes = source.draw_passes
	for draw_pass: int in source.draw_passes:
		cloud.set_draw_pass_mesh(draw_pass, source.get_draw_pass_mesh(draw_pass))
	cloud.process_mode = Node.PROCESS_MODE_ALWAYS
	cloud.custom_aabb = AABB(Vector3.ONE * -1.0, Vector3.ONE * 2.0)
	return cloud


func _take_mesh(mesh: Mesh, over_all: Material = null) -> void:
	if mesh != null:
		for surface: int in mesh.get_surface_count():
			_take_surface(mesh, surface, over_all if over_all != null else mesh.surface_get_material(surface))


func _take_surface(mesh: Mesh, surface: int, material: Material) -> void:
	if material == null:
		return
	# All the simple forms of the engine are built alike.
	var kind: int = (mesh as ArrayMesh).surface_get_format(surface) if mesh is ArrayMesh else 0
	var vertices: int = (mesh as ArrayMesh).surface_get_array_len(surface) if mesh is ArrayMesh else 0
	var key: Array = [_shader_of(material), kind]
	if not _specks.has(key) or vertices < _specks[key].vertices:
		var speck: Speck = Speck.new()
		speck.mesh = mesh
		speck.material = material
		speck.vertices = vertices
		_specks[key] = speck
	if material.next_pass != null:
		_take_surface(mesh, surface, material.next_pass)


## A material without a mesh. Particles are found by their nodes only.
func _take_material(material: Material) -> void:
	if material is CanvasItemMaterial or _mode_of(material) == Shader.MODE_CANVAS_ITEM:
		_on_screen.get_or_add(_shader_of(material), material)
	elif material is BaseMaterial3D or _mode_of(material) == Shader.MODE_SPATIAL:
		_take_surface(_quad, 0, material)


## What decides which shader the engine needs: its own materials differ in their switches.
func _shader_of(material: Material) -> Object:
	return (material as ShaderMaterial).shader if material is ShaderMaterial else material


func _mode_of(material: Material) -> int:
	var shader: Shader = (material as ShaderMaterial).shader if material is ShaderMaterial else null
	return shader.get_mode() if shader != null else -1


func _take_script(node: Node) -> void:
	var script: Script = node.get_script()
	if script == null:
		return
	if not _variables.has(script):
		_variables[script] = _variables_of(script)
	for variable: String in _variables[script]:
		_take_value(node.get(variable))
	while script != null and not _seen.has(script):
		_seen[script] = true
		for value: Variant in script.get_script_constant_map().values():
			_take_value(value)
		script = script.get_base_script()


func _variables_of(script: Script) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for property: Dictionary in script.get_script_property_list():
		if property["type"] in [TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY]:
			names.append(property["name"])
	return names


func _take_value(value: Variant) -> void:
	if typeof(value) == TYPE_OBJECT and not is_instance_valid(value):
		return
	if value is Array:
		for part: Variant in value as Array:
			_take_value(part)
	elif value is Dictionary:
		for part: Variant in (value as Dictionary).values():
			_take_value(part)
	elif value is Material:
		_take_material(value as Material)
	elif value is Mesh:
		_take_mesh(value as Mesh)
	elif value is Shader:
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = value as Shader
		_take_material(material)
	elif value is PackedScene and not _seen.has(value):
		_seen[value] = true
		var scene: Node = (value as PackedScene).instantiate()
		collect(scene)
		scene.free()
