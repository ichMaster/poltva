class_name TeaserFlood
extends Node3D
## The moving water of a shot. A liquid simulated in Blender (tools/blender/teaser/flood.py) gives a mesh,
## foam, velocities and drops for every thirtieth of a second. show_at() shows any moment: between two
## frames everything goes on along its velocity, so the same moment always gives the same picture.
##
## The frames are too large for the repository. tools/make_teaser.sh has them made in build/teaser/flood/.

const FOLDER: String = "res://build/teaser/flood"
const FRAMES_PER_SECOND: float = 30.0
const HEAD_BYTES: int = 48
const WATER: Shader = preload("res://teaser/film/flood_water.gdshader")
const DROPS: Shader = preload("res://teaser/film/flood_drops.gdshader")
const MIST: Shader = preload("res://teaser/film/flood_mist.gdshader")
const BOARD: Material = preload("res://materials/wood_dark.tres")

## The folder of the frames, one of the places in tools/blender/teaser/flood_places.py.
@export var place: String = ""
## The time of the simulation at the time 0 of the shot.
@export var starts_at_s: float = 0.0
## How much faster than the simulation the water runs.
@export var pace: float = 1.0

var water: ShaderMaterial = ShaderMaterial.new()
var drops: ShaderMaterial = ShaderMaterial.new()
var mist: ShaderMaterial = ShaderMaterial.new()
var _surface: MeshInstance3D = MeshInstance3D.new()
var _spray: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _mist: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _carried: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _quad: QuadMesh = QuadMesh.new()
var _board: BoxMesh = BoxMesh.new()
var _shown: int = -1
var _frames: int = 0


func _init() -> void:
	water.shader = WATER
	drops.shader = DROPS
	_quad.size = Vector2.ONE
	mist.shader = MIST
	_mist.name = "Mist"
	_mist.material_override = mist
	_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_carried.name = "Boards"
	_carried.material_override = BOARD
	add_child(_mist)
	add_child(_carried)
	_surface.name = "Surface"
	_surface.material_override = water
	# Torn water lets the light of the lanterns through.
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spray.name = "Drops"
	_spray.material_override = drops
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_surface)
	add_child(_spray)


func _ready() -> void:
	var files: DirAccess = DirAccess.open(FOLDER.path_join(place))
	if files == null:
		push_error("there are no frames of the flood %s, see tools/make_teaser.sh --flood" % place)
		return
	for file: String in files.get_files():
		_frames += 1 if file.ends_with(".flood") else 0


func show_at(time_s: float) -> void:
	if _frames == 0 or TeaserFilm.is_skipping:
		return
	# After the last frame the water stands still.
	var at: float = clampf((starts_at_s + time_s * pace) * FRAMES_PER_SECOND, 0.0, float(_frames) - 0.01)
	var frame: int = mini(int(at), _frames - 1)
	if frame != _shown:
		_shown = frame
		_read(frame)
	var beyond_s: float = (at - float(frame)) / FRAMES_PER_SECOND
	for material: ShaderMaterial in [water, drops, mist] as Array[ShaderMaterial]:
		material.set_shader_parameter(&"beyond_s", beyond_s)
		material.set_shader_parameter(&"time_s", at / FRAMES_PER_SECOND)


## The parts lie in the file as the GPU wants them, see write() in tools/blender/teaser/flood_solver.py.
func _read(frame: int) -> void:
	var file: FileAccess = FileAccess.open(FOLDER.path_join(place).path_join("%04d.flood" % frame), FileAccess.READ)
	var corners: int = file.get_32()
	var triangles: int = file.get_32()
	var in_air: int = file.get_32()
	var clouds: int = file.get_32()
	var boards: int = file.get_32()
	var bytes: int = file.get_32()
	var low: Vector3 = Vector3(file.get_float(), file.get_float(), file.get_float())
	var bounds: AABB = AABB(low, Vector3(file.get_float(), file.get_float(), file.get_float()))
	var body: PackedByteArray = file.get_buffer(file.get_length() - HEAD_BYTES).decompress(bytes, FileAccess.COMPRESSION_DEFLATE)
	_surface.visible = corners > 0 and triangles > 0
	if _surface.visible:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = body.slice(0, corners * 12).to_vector3_array()
		arrays[Mesh.ARRAY_CUSTOM0] = body.slice(corners * 12, corners * 16)
		arrays[Mesh.ARRAY_CUSTOM1] = body.slice(corners * 16, corners * 20)
		arrays[Mesh.ARRAY_INDEX] = body.slice(corners * 20, corners * 20 + triangles * 12).to_int32_array()
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
				Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
				| Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		mesh.custom_aabb = bounds
		_surface.mesh = mesh
	var at: int = corners * 20 + triangles * 12
	_fill(_spray, _quad, in_air, true, body.slice(at, at + in_air * 64), bounds)
	at += in_air * 64
	_fill(_mist, _quad, clouds, true, body.slice(at, at + clouds * 64), bounds)
	at += clouds * 64
	_fill(_carried, _board, boards, false, body.slice(at, at + boards * 48), bounds)


func _fill(crowd: MultiMeshInstance3D, mesh: Mesh, count: int, has_data: bool, rows: PackedByteArray, bounds: AABB) -> void:
	crowd.visible = count > 0
	if count == 0:
		return
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = has_data
	many.mesh = mesh
	many.instance_count = count
	many.custom_aabb = bounds
	many.buffer = rows.to_float32_array()
	crowd.multimesh = many
