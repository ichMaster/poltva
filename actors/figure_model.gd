class_name FigureModel
extends RefCounted
## The model shared by all figures. It bakes the clips of models/figure.glb into one
## texture, and the shaders pose the figures from it, so no skeleton runs on the CPU. A clip
## added to the model is baked and playable without a change here. Take it from shared(): the
## baking takes a moment and is done once for everybody.

const SCENE: PackedScene = preload("res://models/figure.glb")
const MATERIALS: String = "res://actors/materials/figure_%s.tres"
const SILHOUETTE_MATERIAL: ShaderMaterial = preload("res://actors/materials/figure_silhouette.tres")
const FRAMES_PER_SECOND: float = 30.0
## Enough for a clip on the spot, which moves slowly. The shader blends between two frames.
const FRAMES_PER_SECOND_ON_THE_SPOT: float = 15.0
const TEXELS_PER_BONE: int = 3
## A foot that lands at phase 0 stands flat on the deck between these two phases.
const FLAT_FROM: float = 0.15
const FLAT_TO: float = 0.33
## A foot that moves less than this while it stands belongs to a clip on the spot.
const SHORTEST_STRIDE_M: float = 0.1
## Height of the resting model.
const HEIGHT_M: float = 1.71
## The voice that fits each build, as Lines.Line.speaker.
const VOICES: Dictionary[String, StringName] = {
	"Apron": &"resident_1", "Porter": &"resident_2", "Greatcoat": &"resident_3", "Cloak": &"resident_4",
}
## How tall the named characters are, and the colour of their clothes. Its alpha is 1 and a number that
## chooses the colour of the eyes and the skin: from 1 on nothing else is left to chance.
const HEIGHTS_M: Dictionary[String, float] = {
	"Teofila": 1.54, "Hnat": 1.76, "Yurchyk": 1.40, "Ostap": 1.83, "Guard": 1.80, "Sych": 1.66,
}
const CLOTHES: Dictionary[String, Color] = {
	"Teofila": Color(0.20, 0.13, 0.13, 1.14), "Hnat": Color(0.20, 0.215, 0.26, 1.95),
	"Yurchyk": Color(0.30, 0.25, 0.17, 1.72), "Ostap": Color(0.27, 0.25, 0.15, 1.71),
	"Guard": Color(0.17, 0.185, 0.22, 1.85), "Sych": Color(0.215, 0.20, 0.15, 1.30),
}

## The builds of the named characters. They are not among the builds of the residents.
static var named: PackedStringArray = ["Teofila", "Hnat", "Yurchyk", "Ostap", "Guard", "Sych"]
static var _shared: WeakRef

## One baked animation. The stride is the distance walked in one cycle.
class Clip:
	var first_row: int = 0
	var frames: int = 0
	var length_s: float = 0.0
	var stride_m: float = 0.0

	func has_steps() -> bool:
		return stride_m > 0.0

	## The row of the pose texture for a phase from 0 to 1.
	func row(phase: float) -> float:
		return float(first_row) + phase * float(frames)

	## The speed at which the feet stand still on the ground.
	func speed() -> float:
		return stride_m / length_s


## The builds of the residents.
var builds: PackedStringArray = []
## All clips by their names: clips.has(&"sit") tells whether there is one.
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
		var build: String = node.name.trim_suffix("_near")
		if node.name.ends_with("_near") and not build in named:
			builds.append(build)
	builds.sort()
	_read_skeleton(scene)
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	for clip_name: StringName in player.get_animation_list():
		_bake(clip_name, player.get_animation(clip_name))
	scene.free()
	_store_poses()


## The one model that all figures use. It lives as long as one of them does.
static func shared() -> FigureModel:
	var model: FigureModel = _shared.get_ref() if _shared != null else null
	if model == null:
		model = FigureModel.new()
		_shared = weakref(model)
	return model


## The voice for a resident of this build: resident_1 is a woman of 40, resident_2 a man of 30,
## resident_3 an old man and resident_4 a young woman.
static func voice_of(build: String) -> StringName:
	return VOICES[build]


## What Figure.dress() wants to know of a named character: the height as a share of the model.
static func height_of(character: String) -> float:
	return HEIGHTS_M[character] / HEIGHT_M


static func clothes_of(character: String) -> Color:
	return CLOTHES[character]


## Whether a person wears a part of the build, by UV2 of its corners and the alpha of the colour of
## the person. The shaders do the same.
static func wears(person: Color, option: Vector2) -> bool:
	var look: float = fposmod(person.a * 5.0, 1.0)
	return look >= option.x and look < option.y


func add_near(figure: Node3D, build: String) -> MeshInstance3D:
	return _add_body(figure, build + "_near")


## The body of whoever stands before the camera, with eyes, fingers and folds.
func add_close(figure: Node3D, build: String) -> MeshInstance3D:
	return _add_body(figure, build + "_close")


func _add_body(figure: Node3D, mesh: String) -> MeshInstance3D:
	var instance: MeshInstance3D = _add_instance(figure, _meshes[mesh])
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


## The movement of a bone from its place at rest, in a row of the pose texture, see Clip.row().
func pose_in_row(bone: int, row: float) -> Transform3D:
	var first: int = int(row) * _bone_names.size() + bone
	var second: int = mini(first + _bone_names.size(), _poses.size() - _bone_names.size() + bone)
	return mixed(_poses[first], _poses[second], row - floorf(row))


## The shaders blend matrices number by number.
static func mixed(from: Transform3D, to: Transform3D, share: float) -> Transform3D:
	return Transform3D(from.basis.x.lerp(to.basis.x, share), from.basis.y.lerp(to.basis.y, share),
			from.basis.z.lerp(to.basis.z, share), from.origin.lerp(to.origin, share))


func find_bone(bone: String) -> int:
	return _bone_names.find(bone)


func _add_instance(figure: Node3D, mesh: Mesh) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	# The shader moves the limbs outside the bounds of the resting model.
	instance.custom_aabb = AABB(Vector3(-0.75, 0.0, -0.95), Vector3(1.5, 1.95, 1.9))
	figure.add_child(instance)
	return instance


func _material(slot: String) -> ShaderMaterial:
	if not _materials.has(slot):
		_materials[slot] = load(MATERIALS % slot)
		_materials[slot].set_shader_parameter(&"pose_texture", _pose_texture)
		_materials[slot].set_shader_parameter(&"fade_end_m", Figure.SILHOUETTE_DISTANCE_M)
		_materials[slot].set_shader_parameter(&"head_bone", _bone_names.find("head"))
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
	clip.first_row = _poses.size() / bones
	clips[clip_name] = clip
	var turns: PackedInt32Array = []
	var places: PackedInt32Array = []
	var sizes: PackedInt32Array = []
	for bone: int in bones:
		var path: NodePath = NodePath("Skeleton/Skeleton3D:" + _bone_names[bone])
		turns.append(animation.find_track(path, Animation.TYPE_ROTATION_3D))
		places.append(animation.find_track(path, Animation.TYPE_POSITION_3D))
		sizes.append(animation.find_track(path, Animation.TYPE_SCALE_3D))
	clip.stride_m = _stride(animation, turns, places)
	clip.frames = roundi(animation.length * (FRAMES_PER_SECOND if clip.has_steps() else FRAMES_PER_SECOND_ON_THE_SPOT))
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
			# What a hand holds is as small as a point in the clips that do not need it.
			if sizes[bone] >= 0:
				local.basis = local.basis.scaled_local(animation.scale_track_interpolate(sizes[bone], time))
			globals.append(globals[_parents[bone]] * local if _parents[bone] >= 0 else local)
			_poses.append(globals[bone] * _to_mesh[bone])


## How far the body moves in one cycle: the left foot stands from FLAT_FROM to FLAT_TO, so it
## goes back, or down a ladder, as fast as the body goes on. Zero for a clip on the spot.
func _stride(animation: Animation, turns: PackedInt32Array, places: PackedInt32Array) -> float:
	var ankles: Array[Vector3] = []
	for phase: float in [FLAT_FROM, FLAT_TO]:
		var time: float = animation.length * phase
		var place: Transform3D = Transform3D.IDENTITY
		var bone: int = _bone_names.find("foot_l")
		while bone >= 0:
			var local: Transform3D = _rests[bone]
			if turns[bone] >= 0:
				local.basis = Basis(animation.rotation_track_interpolate(turns[bone], time))
			if places[bone] >= 0:
				local.origin = animation.position_track_interpolate(places[bone], time)
			place = local * place
			bone = _parents[bone]
		ankles.append(place.origin)
	var stride: float = ankles[0].distance_to(ankles[1]) / (FLAT_TO - FLAT_FROM)
	return stride if stride > SHORTEST_STRIDE_M else 0.0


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
	SILHOUETTE_MATERIAL.set_shader_parameter(&"head_bone", _bone_names.find("head"))
