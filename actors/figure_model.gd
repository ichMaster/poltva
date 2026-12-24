class_name FigureModel
extends RefCounted
## The model shared by all figures. It bakes the clips of models/figure.glb into one
## texture, and the shaders pose the figures from it, so no skeleton runs on the CPU. A clip
## added to the model is baked and playable without a change here.

const SCENE: PackedScene = preload("res://models/figure.glb")
const MATERIALS: String = "res://actors/materials/figure_%s.tres"
const SILHOUETTE_MATERIAL: ShaderMaterial = preload("res://actors/materials/figure_silhouette.tres")
const FRAMES_PER_SECOND: float = 30.0
const TEXELS_PER_BONE: int = 3
## A foot that lands at phase 0 stands flat on the deck between these two phases.
const FLAT_FROM: float = 0.15
const FLAT_TO: float = 0.33


## One baked animation. The stride is the distance walked in one cycle.
class Clip:
	var first_row: int = 0
	var frames: int = 0
	var length_s: float = 0.0
	var stride_m: float = 0.0

	## The row of the pose texture for a phase from 0 to 1.
	func row(phase: float) -> float:
		return float(first_row) + phase * float(frames)

	func speed() -> float:
		return stride_m / length_s


var builds: PackedStringArray = []
var clips: Dictionary[StringName, Clip] = {}
var _meshes: Dictionary[String, Mesh] = {}
var _materials: Dictionary[String, ShaderMaterial] = {}
var _pose_texture: ImageTexture
var _parents: PackedInt32Array = []
var _rests: Array[Transform3D] = []
var _to_mesh: Array[Transform3D] = []
var _bone_names: PackedStringArray = []
var _poses: Array[Transform3D] = []


func _init() -> void:
	var scene: Node = SCENE.instantiate()
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(node.name)] = (node as MeshInstance3D).mesh
		if node.name.ends_with("_near"):
			builds.append(node.name.trim_suffix("_near"))
	builds.sort()
	_read_skeleton(scene)
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	for clip_name: StringName in player.get_animation_list():
		_bake(clip_name, player.get_animation(clip_name))
	scene.free()
	_store_poses()


func add_near(figure: Node3D, build: String) -> MeshInstance3D:
	var instance: MeshInstance3D = _add_instance(figure, _meshes[build + "_near"])
	for surface: int in instance.mesh.get_surface_count():
		instance.set_surface_override_material(surface, _material(instance.mesh.surface_get_material(surface).resource_name))
	# The silhouette casts the shadow of the near body too, with a fifth of the triangles.
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func add_silhouette(figure: Node3D, build: String) -> MeshInstance3D:
	var instance: MeshInstance3D = _add_instance(figure, _meshes[build + "_far"])
	instance.material_override = SILHOUETTE_MATERIAL
	return instance


## Where a bone has moved a point of the model, for tests and for things held in a hand.
func posed_point(bone: String, clip_name: StringName, frame: int, rest_point: Vector3) -> Vector3:
	var row: int = clips[clip_name].first_row + frame
	return _poses[row * _bone_names.size() + _bone_names.find(bone)] * rest_point


func _add_instance(figure: Node3D, mesh: Mesh) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	# The shader moves the limbs outside the bounds of the resting model.
	instance.custom_aabb = AABB(Vector3(-0.7, 0.0, -0.8), Vector3(1.4, 1.9, 1.6))
	figure.add_child(instance)
	return instance


func _material(slot: String) -> ShaderMaterial:
	if not _materials.has(slot):
		_materials[slot] = load(MATERIALS % slot)
		_materials[slot].set_shader_parameter(&"pose_texture", _pose_texture)
		_materials[slot].set_shader_parameter(&"fade_end_m", Figure.SILHOUETTE_DISTANCE_M)
	return _materials[slot]


func _read_skeleton(scene: Node) -> void:
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var instance: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	for bone: int in skeleton.get_bone_count():
		_bone_names.append(skeleton.get_bone_name(bone))
		_parents.append(skeleton.get_bone_parent(bone))
		_rests.append(skeleton.get_bone_rest(bone))
	# The vertices refer to the binds of the skin, which can be in another order.
	var skin: Skin = instance.skin
	_to_mesh.resize(skeleton.get_bone_count())
	for bind: int in skin.get_bind_count():
		var bone: int = _bone_names.find(skin.get_bind_name(bind)) if skin.get_bind_bone(bind) < 0 else skin.get_bind_bone(bind)
		assert(bone == bind, "the skin of figure.glb does not follow the order of the bones")
		_to_mesh[bone] = skin.get_bind_pose(bind)


func _bake(clip_name: StringName, animation: Animation) -> void:
	var bones: int = _bone_names.size()
	var clip: Clip = Clip.new()
	clip.length_s = animation.length
	clip.frames = roundi(animation.length * FRAMES_PER_SECOND)
	clip.first_row = _poses.size() / bones
	clips[clip_name] = clip
	var turns: PackedInt32Array = []
	var places: PackedInt32Array = []
	for bone: int in bones:
		var path: NodePath = NodePath("Skeleton/Skeleton3D:" + _bone_names[bone])
		turns.append(animation.find_track(path, Animation.TYPE_ROTATION_3D))
		places.append(animation.find_track(path, Animation.TYPE_POSITION_3D))
	# The last row repeats the first one, so the shader never blends across the seam.
	for frame: int in clip.frames + 1:
		var time: float = animation.length * float(frame % clip.frames) / float(clip.frames)
		var globals: Array[Transform3D] = []
		for bone: int in bones:
			var local: Transform3D = _rests[bone]
			if turns[bone] >= 0:
				local.basis = Basis(animation.rotation_track_interpolate(turns[bone], time))
			if places[bone] >= 0:
				local.origin = animation.position_track_interpolate(places[bone], time)
			globals.append(globals[_parents[bone]] * local if _parents[bone] >= 0 else local)
			_poses.append(globals[bone] * _to_mesh[bone])
	var from: float = roundf(FLAT_FROM * clip.frames)
	var to: float = roundf(FLAT_TO * clip.frames)
	var moved: float = posed_point("foot_l", clip_name, int(to), Vector3.ZERO).z - posed_point("foot_l", clip_name, int(from), Vector3.ZERO).z
	clip.stride_m = moved * clip.frames / (to - from)


func _store_poses() -> void:
	var bones: int = _bone_names.size()
	var values: PackedFloat32Array = []
	values.resize(_poses.size() * TEXELS_PER_BONE * 4)
	var at: int = 0
	for pose: Transform3D in _poses:
		for line: int in 3:
			values[at] = pose.basis.x[line]
			values[at + 1] = pose.basis.y[line]
			values[at + 2] = pose.basis.z[line]
			values[at + 3] = pose.origin[line]
			at += 4
	var image: Image = Image.create_from_data(bones * TEXELS_PER_BONE, _poses.size() / bones, false, Image.FORMAT_RGBAF, values.to_byte_array())
	# Every GPU can filter half floats, which is how the shader blends between two frames.
	image.convert(Image.FORMAT_RGBAH)
	_pose_texture = ImageTexture.create_from_image(image)
	SILHOUETTE_MATERIAL.set_shader_parameter(&"pose_texture", _pose_texture)
