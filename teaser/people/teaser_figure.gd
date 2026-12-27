class_name TeaserFigure
extends Node3D
## One person of the teaser. It faces -Z and stands with the feet on its origin. play() moves it on the spot,
## walk_along() takes it along a way without sliding feet. See teaser/people/README.md.

const MODEL: String = "res://teaser/models/person_%s.glb"
const MATERIAL: String = "res://teaser/people/figure_%s.tres"
const LANTERN: PackedScene = preload("res://teaser/people/lantern.tscn")
const LAMP: PackedScene = preload("res://teaser/people/lamp.tscn")
const BUNDLE: PackedScene = preload("res://teaser/people/bundle.tscn")
const GUN: PackedScene = preload("res://teaser/people/gun.tscn")
const HEROINE: StringName = &"myroslava"
const BLEND_S: float = 0.25
## How far head and neck turn against the chest, to a side, up and down. The rest is up to the chest.
const HEAD_TURNS: float = 1.30
const HEAD_NODS: float = 0.75
const CHEST_TURNS: float = 0.55
const EYES_TURN: float = 0.45
## The colour of everybody's coat, or dress, and a random number for complexion and dirt.
const LOOKS: Dictionary[StringName, Color] = {
	&"resident_1": Color(0.125, 0.135, 0.165, 0.32), &"resident_2": Color(0.215, 0.185, 0.115, 0.61), &"resident_3": Color(0.115, 0.125, 0.110, 0.14),
	&"resident_4": Color(0.205, 0.150, 0.085, 0.76), &"resident_5": Color(0.075, 0.090, 0.085, 0.47), &"resident_6": Color(0.120, 0.100, 0.085, 0.22),
	&"resident_7": Color(0.150, 0.110, 0.055, 0.53), &"resident_8": Color(0.105, 0.085, 0.075, 0.87), &"resident_9": Color(0.095, 0.080, 0.080, 0.35),
	&"resident_10": Color(0.120, 0.070, 0.060, 0.68), &"resident_11": Color(0.225, 0.195, 0.140, 0.27), &"resident_12": Color(0.150, 0.125, 0.105, 0.58),
	&"child_1": Color(0.150, 0.125, 0.090, 0.72), &"child_2": Color(0.165, 0.140, 0.100, 0.44), &"child_3": Color(0.100, 0.085, 0.110, 0.63),
	&"old_woman": Color(0.110, 0.085, 0.080, 0.38),
}
## Colours for further people with the same looks, when a number is given.
const COATS: Array[Color] = [
	Color(0.22, 0.20, 0.13), Color(0.20, 0.13, 0.10), Color(0.13, 0.15, 0.19), Color(0.25, 0.21, 0.15), Color(0.15, 0.17, 0.12), Color(0.24, 0.15, 0.09),
	Color(0.17, 0.15, 0.15), Color(0.27, 0.24, 0.19), Color(0.12, 0.13, 0.13), Color(0.21, 0.17, 0.18),
]
## The lamp before the body in each clip, for the usual figure: metres from the joint of the chest, and degrees around x, y.
const LAMP_AT: Dictionary[StringName, Array] = {
	&"crank_lamp": [Vector3(-0.045, -0.015, -0.325), Vector2(-10.0, 0.0)],
	&"lift_lamp": [Vector3(-0.045, -0.015, -0.325), Vector2(-10.0, 0.0)],
	&"lifted": [Vector3(-0.20, 0.155, -0.420), Vector2(2.0, 0.0)],
	&"run": [Vector3(-0.27, -0.06, -0.36), Vector2(-4.0, 0.0)],
	&"other": [Vector3(-0.27, -0.13, -0.34), Vector2(-7.0, 0.0)],
}
const NOD_S: float = 1.2
const AFRAID: Array[StringName] = [&"run_scared", &"run_led", &"start_up"]
const CRANK_TURNS: float = 8.0
## The most that a lantern swings, as an angle.
const LANTERN_SWINGS: float = 0.62
## Her hands are a little smaller than those for which the grips were worked out, and so is what she holds.
const THINGS: float = 0.95
## The gun on her back, seen from the joint of the chest: the middle of the gun, and how far its muzzle leans to the right, in degrees.
const GUN_AT: Vector3 = Vector3(0.012, -0.010, 0.158)
const GUN_LEANS: float = 24.0
const GUN_MIDDLE: Vector3 = Vector3(0.0, 0.010, -0.30)
## What hangs loose from the head swings about twice in a second and comes to rest soon. It never goes farther than this.
const SWAY_STIFF: float = 170.0
const SWAY_DAMPING: float = 9.0
const SWAY_MOST_M: float = 0.075
const SWAY_LONG_M: float = 0.10

## Who this is: myroslava, resident_1 to resident_12, child_1 to child_3, old_woman.
@export var who: StringName = &"resident_1":
	set(value):
		who = value
		if is_node_ready():
			_build()
## The colour of the coat. With an alpha of 0 everybody has a colour of their own.
@export var clothes: Color = Color(0.0, 0.0, 0.0, 0.0):
	set(value):
		clothes = value
		_dress()
## People with the same looks differ by this number in colours, skin and hair. -1 is the usual look of a person.
@export var number: int = -1:
	set(value):
		number = value
		_dress()
## The clip with which the figure begins.
@export var begins_with: StringName = &"idle"
## Metres to the right of the way, for several people on the same way.
@export var aside_m: float = 0.0
## Myroslava carries her harpoon gun on her back.
@export var has_gun: bool = true:
	set(value):
		has_gun = value
		if _gun != null:
			_gun.visible = value

var body: TeaserBody
## Seconds of the clip that have passed.
var time_s: float = 0.0

var _moves: TeaserMoves
var _model: Node3D
var _meshes: Array[MeshInstance3D] = []
var _clip: StringName = &"idle"
var _speed: float = 1.0
var _before: StringName = &""
var _before_s: float = 0.0
var _before_speed: float = 1.0
var _blended_s: float = BLEND_S
var _pose: TeaserMoves.Pose
var _other: TeaserMoves.Pose
var _way: Path3D
var _along_m: float = 0.0
var _metres_per_s: float = 0.0
var _look_place: Vector3 = Vector3.ZERO
var _look_weight: float = 0.0
var _carries: StringName = &"none"
var _light: float = 1.0
var _lamp: Node3D
var _lantern: Node3D
var _bundle: Node3D
var _gun: Node3D
var _held: TeaserFigure
## Somebody holds the right hand of this person.
var _is_led_by_hand: bool = false
var _touched: Vector3 = Vector3.ZERO
var _touch_normal: Vector3 = Vector3.ZERO
var _touch_weight: float = 0.0
var _hang: Vector3 = Vector3.ZERO
var _hang_before: Vector3 = Vector3.ZERO
var _look_seed: float = 0.5


func _ready() -> void:
	_moves = TeaserMoves.shared()
	_pose = _moves.new_pose()
	_other = _moves.new_pose()
	_clip = begins_with
	_build()


func _process(delta: float) -> void:
	advance(delta)


## Lets this time pass and shows the pose. The film calls it by itself in every picture.
func advance(delta: float) -> void:
	time_s += delta * _speed
	if _blended_s < BLEND_S:
		_blended_s += delta
		_before_s += delta * _before_speed
	if _way != null:
		_go_along(delta)
	show_pose(delta)


## Shows what the figure does now. delta is only for what swings.
func show_pose(delta: float = 0.0) -> void:
	_moves.sample(_clip, time_s, _pose)
	if _blended_s < BLEND_S and _before != &"":
		_moves.sample(_before, _before_s, _other)
		_moves.blend(_other, _pose, smoothstep(0.0, 1.0, _blended_s / BLEND_S), _pose)
	body.take(_pose)
	if _way != null:
		_step_on_ground()
	_look()
	_nod(delta)
	_use_hands(delta)
	_swing_hair(delta)
	_show_motion(delta)
	_show_face(delta)
	body.apply()


## Begins a clip on the spot. from: seconds after its start. The movement before it fades out in a quarter of a second.
func play(clip: StringName, speed: float = 1.0, from: float = 0.0) -> void:
	_way = null
	_start(clip, from)
	_speed = speed


## Goes along a way from a place on it, in metres. The clip runs as fast as the feet need to stand still on the ground.
func walk_along(way: Path3D, clip: StringName, from_m: float, metres_per_s: float) -> void:
	_way = way
	_along_m = from_m
	_metres_per_s = metres_per_s
	var steps: TeaserMoves.Clip = _moves.clips[clip]
	_start(clip, 0.0 if steps.stride_m <= 0.0 else fposmod(from_m / (steps.stride_m * body.legs), 1.0) * steps.length_s)
	_speed = metres_per_s / speed_of(clip) if steps.stride_m > 0.0 else 1.0
	_go_along(0.0)


## The speed in metres per second at which this person moves with a clip that is played as it was made.
func speed_of(clip: StringName) -> float:
	var steps: TeaserMoves.Clip = _moves.clips[clip]
	return steps.stride_m * body.legs / steps.length_s


func length_of(clip: StringName) -> float:
	return _moves.clips[clip].length_s


func get_along_m() -> float:
	return _along_m


## Turns the head to a place in the world, and the chest a little if it is far to the side. weight: how much, 0 to 1.
func look_at_point(place: Vector3, weight: float) -> void:
	_look_place = place
	_look_weight = clampf(weight, 0.0, 1.0)


## lamp (only Myroslava: in her left hand; otherwise it hangs on her belt), lantern, bundle or none.
func carry(thing: StringName) -> void:
	assert(thing in [&"lamp", &"lantern", &"bundle", &"none"], String(thing))
	_carries = thing
	if _lamp != null:
		_lamp.call(&"set_in_hand", thing == &"lamp")
	if thing == &"lantern" and _lantern == null:
		_lantern = LANTERN.instantiate()
		add_child(_lantern)
	if thing == &"bundle" and _bundle == null:
		_bundle = BUNDLE.instantiate()
		(_bundle.get_node("Shape") as TeaserThing).part = StringName("Bundle%d" % (1 + _chosen() % 3))
		add_child(_bundle)
	for pair: Array in [[_lantern, &"lantern"], [_bundle, &"bundle"]]:
		if pair[0] != null:
			(pair[0] as Node3D).visible = thing == pair[1]
	_hang_before = Vector3.ZERO
	set_light(_light)


## How strongly her lamp or the lantern shines, 0 to 1.
func set_light(share: float) -> void:
	_light = clampf(share, 0.0, 1.0)
	for thing: Node3D in [_lamp, _lantern]:
		if thing != null:
			thing.call(&"set_light", _light)


## A child that is led keeps its left hand in the right hand of this person. Nothing lets go.
func hold_hand_of(other: TeaserFigure) -> void:
	if _held != null:
		_held._is_led_by_hand = false
	_held = other
	if other != null:
		other._is_led_by_hand = true
		process_priority = other.process_priority + 1


## Puts the right hand on a surface: a place in the world, the direction away from the surface, and how much.
func touch(place: Vector3, normal: Vector3, weight: float) -> void:
	_touched = place
	_touch_normal = normal.normalized()
	_touch_weight = clampf(weight, 0.0, 1.0)


## Where a bone is in the world: head, hand_l, hand_r, foot_l …
func place_of(bone: String) -> Transform3D:
	return _model.global_transform * body.place_of(bone)


## The lamp in the world: its light goes to -Z.
func get_lamp() -> Node3D:
	return _lamp


## A short nod to somebody, over whatever the clip does.
func nod() -> void:
	_nods_s = 0.0


## The head goes down once deep and once a little, in 1.2 s.
func _nod(delta: float) -> void:
	if _nods_s >= NOD_S:
		return
	_nods_s += delta
	var share: float = _nods_s / NOD_S
	var down: float = 0.30 * pow(sin(PI * clampf(share / 0.6, 0.0, 1.0)), 2.0) + 0.11 * pow(sin(PI * clampf((share - 0.6) / 0.4, 0.0, 1.0)), 2.0)
	body.turn_by("neck", Quaternion(Vector3.RIGHT, -down * 0.4))
	body.turn_by("head", Quaternion(Vector3.RIGHT, -down * 0.6))
	body.solve()


var _nods_s: float = NOD_S


## How wet the clothes are up to a height above the feet.
func soak(share: float, up_to_m: float) -> void:
	_state.y = share
	_state.z = up_to_m
	_show_state()


## The mouth, from closed to wide open.
func open_mouth(share: float) -> void:
	_mouth = clampf(share, 0.0, 1.0)


## What a face shows: fear, smile or none, and how much. Without this call people who flee or start up are afraid.
func feel(what: StringName, share: float = 1.0) -> void:
	assert(what in [&"fear", &"smile", &"none"], String(what))
	_feels = what
	_feels_share = share
	_feels_itself = false


func _show_face(delta: float) -> void:
	var fear: float = _feels_share if _feels == &"fear" else 0.0
	var smile: float = _feels_share if _feels == &"smile" else 0.0
	var mouth: float = _mouth
	if _feels_itself and _clip in AFRAID:
		fear = 0.85
		# They pant, everybody at another moment.
		mouth = maxf(mouth, 0.34 + 0.20 * sin(time_s * 7.0 + _look_seed * 40.0))
	var way: float = 1.0 if delta <= 0.0 else 1.0 - exp(-6.0 * delta)
	_face = _face.lerp(Vector3(mouth, fear, smile), way)
	for mesh: MeshInstance3D in _meshes:
		var count: int = mesh.get_blend_shape_count()
		for index: int in count:
			mesh.set_blend_shape_value(index, _face[index])


var _mouth: float = 0.0
var _feels: StringName = &"none"
var _feels_share: float = 0.0
var _feels_itself: bool = true
## How far the shapes mouth, fear and smile are shown, in the order of the model.
var _face: Vector3 = Vector3.ZERO


var _state: Vector4 = Vector4.ZERO


## Cloth flutters while somebody runs.
func _show_motion(delta: float) -> void:
	var moves: float = 1.0 if _is_running() else 0.0
	var now: float = move_toward(_state.x, moves, delta * 3.0) if delta > 0.0 else moves
	if not is_equal_approx(now, _state.x):
		_state.x = now
		_show_state()


func _is_running() -> bool:
	return String(_clip).begins_with("run") or _clip == &"leap"


func _show_state() -> void:
	for mesh: MeshInstance3D in _meshes:
		mesh.set_instance_shader_parameter(&"state", _state)


func _build() -> void:
	for old: Node in [_model, _lamp, _lantern, _bundle, _gun]:
		if old != null:
			old.free()
	_meshes.clear()
	_model = (load(MODEL % who) as PackedScene).instantiate()
	add_child(_model)
	var skeleton: Skeleton3D = _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	assert(skeleton.global_transform.is_equal_approx(_model.global_transform), "the skeleton stands on the origin of the model")
	body = TeaserBody.new(skeleton, _moves)
	_mirror_parts()
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		_meshes.append(mesh)
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		mesh.extra_cull_margin = 0.6
		for surface: int in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(surface, load(MATERIAL % mesh.mesh.surface_get_material(surface).resource_name) as Material)
	if who == HEROINE:
		_lamp = LAMP.instantiate()
		add_child(_lamp)
		_gun = GUN.instantiate()
		_gun.visible = has_gun
		add_child(_gun)
	_dress()
	carry(_carries)


## Her gloves, hands and boots are stored for the right side only.
func _mirror_parts() -> void:
	for node: Node in _model.find_children("*_r", "MeshInstance3D", true, false):
		var right: MeshInstance3D = node as MeshInstance3D
		var left: MeshInstance3D = MeshInstance3D.new()
		left.name = String(right.name).trim_suffix("_r") + "_l"
		if not _mirrored.has(right.mesh):
			_mirrored[right.mesh] = _mirror(right.mesh, right.skin)
		left.mesh = _mirrored[right.mesh]
		left.skin = right.skin
		right.get_parent().add_child(left)
		left.skeleton = right.skeleton


static var _mirrored: Dictionary[Mesh, Mesh] = {}


static func _mirror(mesh: Mesh, skin: Skin) -> Mesh:
	var numbers: Dictionary[StringName, int] = {}
	for bind: int in skin.get_bind_count():
		numbers[skin.get_bind_name(bind)] = bind
	var out: ArrayMesh = ArrayMesh.new()
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for index: int in points.size():
			points[index].x = -points[index].x
			normals[index].x = -normals[index].x
			tangents[index * 4] = -tangents[index * 4]
			tangents[index * 4 + 3] = -tangents[index * 4 + 3]
		for index: int in bones.size():
			var bone: String = skin.get_bind_name(bones[index])
			if bone.ends_with("_r"):
				bones[index] = numbers[StringName(bone.trim_suffix("_r") + "_l")]
		for index: int in range(0, corners.size(), 3):
			var second: int = corners[index + 1]
			corners[index + 1] = corners[index + 2]
			corners[index + 2] = second
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_INDEX] = corners
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(surface, mesh.surface_get_material(surface))
	return out


func _dress() -> void:
	if _meshes.is_empty():
		return
	var chosen: int = _chosen()
	_look_seed = fposmod(0.137 + float(chosen % 1009) * 0.6180339, 0.98) + 0.01
	var color: Color = COATS[chosen % COATS.size()]
	if number < 0 and LOOKS.has(who):
		color = LOOKS[who]
		_look_seed = color.a
	if clothes.a > 0.0:
		color = clothes
	if who == HEROINE:
		color = Color(0.20, 0.20, 0.125)
		_look_seed = 0.41
	for mesh: MeshInstance3D in _meshes:
		mesh.set_instance_shader_parameter(&"person", Color(color.r, color.g, color.b, _look_seed))
		mesh.set_instance_shader_parameter(&"state", _state)


## The number that decides how this person differs from others with the same looks.
func _chosen() -> int:
	return number if number >= 0 else absi(hash(String(name) + String(who)))


func _start(clip: StringName, from: float) -> void:
	assert(_moves.clips.has(clip), "there is no clip %s" % clip)
	if clip != _clip:
		_before = _clip
		_before_s = time_s
		_before_speed = _speed
		_blended_s = 0.0
	if _never_shown:
		_blended_s = BLEND_S
	_clip = clip
	time_s = from
	_never_shown = false


var _never_shown: bool = true


# --- The way ---------------------------------------------------------------------------------

func _on_way(at_m: float) -> Vector3:
	return _way.global_transform * _way.curve.sample_baked(clampf(at_m, 0.0, _way.curve.get_baked_length()), true)


func _ahead_on_way(at_m: float) -> Vector3:
	var ahead: Vector3 = _on_way(at_m + 0.22) - _on_way(at_m - 0.22)
	ahead.y = 0.0
	return ahead.normalized()


func _go_along(delta: float) -> void:
	_along_m = clampf(_along_m + _metres_per_s * delta, 0.0, _way.curve.get_baked_length())
	var ahead: Vector3 = _ahead_on_way(_along_m)
	if ahead.is_zero_approx():
		return
	var place: Vector3 = _on_way(_along_m)
	# The body rises evenly over single steps.
	var height: float = 0.0
	for share: float in [-0.30, -0.15, 0.0, 0.15, 0.30]:
		height += _on_way(_along_m + share).y * 0.2
	place.y = height
	place += ahead.cross(Vector3.UP) * aside_m
	global_transform = Transform3D(Basis.looking_at(ahead, Vector3.UP), place)


## Feet stand on the ground below them, also on stairs and slopes.
func _step_on_ground() -> void:
	var under: PackedFloat32Array = []
	var ankles: PackedVector3Array = []
	for key: String in TeaserBody.SIDES:
		var ankle: Vector3 = body.place_of("foot_" + key).origin
		ankles.append(ankle)
		under.append(_on_way(_along_m - ankle.z - 0.04).y - global_position.y)
	var lowest: float = minf(under[0], under[1])
	if absf(under[0]) < 0.003 and absf(under[1]) < 0.003:
		return
	if lowest < 0.0:
		body.lift(Vector3(0.0, lowest * 0.55, 0.0))
	var index: int = 0
	for key: String in TeaserBody.SIDES:
		body.step(key, ankles[index] + Vector3(0.0, under[index], 0.0))
		index += 1


# --- The head --------------------------------------------------------------------------------

func _look() -> void:
	var gaze: Vector2 = Vector2.ZERO
	if _look_weight > 0.0:
		var from: Vector3 = body.place_of("head").origin + Vector3(0.0, 0.10, 0.0)
		var to: Vector3 = _model.to_local(_look_place) - from
		var yaw: float = atan2(-to.x, -to.z)
		var pitch: float = atan2(to.y, Vector2(to.x, to.z).length())
		var chest: Vector3 = body.place_of("chest").basis * Vector3.FORWARD
		var turned: float = atan2(-chest.x, -chest.z)
		var rest: float = wrapf(yaw - turned, -PI, PI)
		var by_chest: float = clampf(rest - clampf(rest, -HEAD_TURNS, HEAD_TURNS), -CHEST_TURNS, CHEST_TURNS) + 0.12 * clampf(rest, -HEAD_TURNS, HEAD_TURNS)
		by_chest *= _look_weight
		body.turn_by("spine", Quaternion(Vector3.UP, by_chest * 0.4))
		body.turn_by("chest", Quaternion(Vector3.UP, by_chest * 0.6))
		body.solve()
		var head_yaw: float = clampf(rest - by_chest, -HEAD_TURNS, HEAD_TURNS)
		var wanted: Basis = Basis(Vector3.UP, turned + by_chest + head_yaw) * Basis(Vector3.RIGHT, clampf(pitch, -HEAD_NODS, HEAD_NODS))
		var is_now: Quaternion = body.place_of("head").basis.get_rotation_quaternion()
		var whole: Quaternion = is_now.slerp(wanted.get_rotation_quaternion(), _look_weight)
		var under: Quaternion = body.place_of("chest").basis.get_rotation_quaternion()
		body.set_whole_turn("neck", Basis(under.slerp(whole, 0.5)))
		body.solve()
		body.set_whole_turn("head", Basis(whole))
		body.solve()
		gaze = Vector2(clampf(rest - by_chest - head_yaw, -EYES_TURN, EYES_TURN), 0.0) * _look_weight
	# Eyes never rest: they jump to another point every second or so.
	var moment: float = floorf(time_s * 0.9 + _look_seed * 50.0)
	var jump: Vector2 = Vector2(fposmod(sin(moment * 12.99) * 4375.85, 1.0), fposmod(sin(moment * 78.23) * 4375.85, 1.0)) - Vector2(0.5, 0.5)
	gaze += jump * Vector2(0.30, 0.14).lerp(Vector2(0.06, 0.04), _look_weight)
	for mesh: MeshInstance3D in _meshes:
		mesh.set_instance_shader_parameter(&"eyes", gaze)


var _sway: Vector3 = Vector3.ZERO
var _sway_speed: Vector3 = Vector3.ZERO
var _head_before: Vector3 = Vector3.ZERO
var _head_speed: Vector3 = Vector3.ZERO
var _head_known: int = 0


## Loose hair lags behind the head: a weight on a spring, in the world.
func _swing_hair(delta: float) -> void:
	if delta <= 0.0:
		return
	var head: Transform3D = _model.global_transform * body.place_of("head")
	var place: Vector3 = head * Vector3(0.0, 0.05, 0.05)
	var speed: Vector3 = (place - _head_before) / delta
	var pull: Vector3 = (speed - _head_speed) / delta if _head_known >= 2 else Vector3.ZERO
	if _head_known < 2 or pull.length() > 400.0:
		pull = Vector3.ZERO
	_head_before = place
	_head_speed = speed
	_head_known += 1
	var steps: int = maxi(ceili(delta / 0.005), 1)
	var dt: float = delta / float(steps)
	for step: int in steps:
		_sway_speed += (-pull - _sway * SWAY_STIFF - _sway_speed * SWAY_DAMPING) * dt
		_sway += _sway_speed * dt
	_sway = _sway.limit_length(SWAY_MOST_M)
	# It hangs down, however the head is bent.
	var hangs: Vector3 = (Vector3.DOWN - head.basis.orthonormalized() * Vector3.DOWN) * SWAY_LONG_M
	var inside: Basis = _model.global_transform.basis.inverse()
	for mesh: MeshInstance3D in _meshes:
		mesh.set_instance_shader_parameter(&"sway", inside * _sway)
		if who == HEROINE:
			mesh.set_instance_shader_parameter(&"hangs", inside * hangs)


# --- Hands -----------------------------------------------------------------------------------

## A place that is given from a shoulder as shares of the length of the arm.
func _from_shoulder(key: String, share: Vector3) -> Vector3:
	var arm: float = body.rest_of("upper_arm_" + key).distance_to(body.rest_of("forearm_" + key)) + body.rest_of("forearm_" + key).distance_to(body.rest_of("hand_" + key))
	var level: Basis = _level_chest()
	return body.place_of("upper_arm_" + key).origin + level * (share * arm)


## How the chest is turned to the side, without its lean.
func _level_chest() -> Basis:
	var ahead: Vector3 = body.place_of("chest").basis * Vector3.FORWARD
	return Basis(Vector3.UP, atan2(-ahead.x, -ahead.z))


func _use_hands(delta: float) -> void:
	var runs: bool = _is_running()
	for key: String in TeaserBody.SIDES:
		body.close(key, &"free")
		if runs:
			body.close(key, &"fist", 0.75)
			_close(StringName(key), 52.0)
	if _is_led_by_hand:
		body.close("r", &"led")
	if _touch_weight > 0.0:
		_lay_hand()
	if _held != null:
		var theirs: Transform3D = _model.global_transform.affine_inverse() * _held.place_of("hand_r")
		var palm: Vector3 = theirs * (Vector3(-0.02, -0.075, -0.01))
		body.reach("l", palm - (palm - body.place_of("upper_arm_l").origin).normalized() * 0.055, Vector3(-0.8, -0.5, 0.1))
	match _carries:
		&"lantern":
			var hand: Vector3 = _from_shoulder("l", Vector3(-0.42, -0.30, -0.74) if runs else Vector3(-0.22, -0.80, -0.34))
			body.reach("l", hand, Vector3(-0.8, -0.6, 0.3), _level_chest() * Basis(Vector3.RIGHT, 0.5 if runs else 0.2))
			_close(&"l", 62.0)
			body.solve()
			_hang_lantern(delta)
		&"bundle":
			_hold_bundle()
	if _lamp != null:
		_hold_lamp()
	if _gun != null:
		var muzzle: Vector3 = Vector3(sin(deg_to_rad(GUN_LEANS)), cos(deg_to_rad(GUN_LEANS)), 0.0)
		var lies: Basis = Basis(Vector3.BACK, (-muzzle).cross(Vector3.BACK), -muzzle)
		_gun.transform = body.place_of("chest") * Transform3D(lies, GUN_AT - lies * GUN_MIDDLE)


func _close(key: StringName, degrees: float) -> void:
	if body.bone_of("fingers_" + key) >= 0:
		body.set_turn("fingers_" + key, Quaternion(Vector3.BACK, deg_to_rad(-degrees * TeaserBody.SIDES[String(key)])))


## The palm lies on the surface, with the fingers behind the hand as it slides on.
func _lay_hand() -> void:
	var inside: Transform3D = _model.global_transform.affine_inverse()
	var place: Vector3 = inside * _touched
	var out: Vector3 = (inside.basis * _touch_normal).normalized()
	# The palm of the right hand looks to -X at rest, and the fingers go down.
	var fingers: Vector3 = Vector3(0.0, 0.62, -0.78)
	fingers = (fingers - out * fingers.dot(out)).normalized()
	var y: Vector3 = -fingers
	var turn: Basis = Basis(out, y, out.cross(y))
	body.reach("r", place + out * 0.024 - fingers * 0.085, Vector3(0.5, -1.0, 0.3), turn, _touch_weight)
	body.close("r", &"flat", _touch_weight)


func _hang_lantern(delta: float) -> void:
	var hand: Transform3D = _model.global_transform * body.place_of("hand_l")
	var grip: Vector3 = hand * Vector3(0.022, -0.095, -0.02)
	# A weight on a string, in the world.
	var long: float = 0.20
	if _hang_before.is_zero_approx():
		_hang = grip + Vector3.DOWN * long
		_hang_before = _hang
	var steps: int = maxi(ceili(delta / 0.006), 1) if delta > 0.0 else 0
	for step: int in steps:
		var dt: float = delta / float(steps)
		var next: Vector3 = _hang + (_hang - _hang_before) * exp(-7.0 * dt) + Vector3.DOWN * 9.8 * dt * dt
		var pivot: Vector3 = _grip_before.lerp(grip, float(step + 1) / float(steps)) if _grip_before.distance_to(grip) < 1.0 else grip
		var line: Vector3 = (next - pivot).normalized()
		var off: float = Vector3.DOWN.angle_to(line)
		if off > LANTERN_SWINGS:
			line = Vector3.DOWN.slerp(line, LANTERN_SWINGS / off)
		next = pivot + line * long
		_hang_before = _hang
		_hang = next
	_grip_before = grip
	var up: Vector3 = (grip - _hang).normalized()
	var ahead: Vector3 = -global_transform.basis.z
	var side: Vector3 = up.cross(-ahead).normalized()
	_lantern.global_transform = Transform3D(Basis(side, up, side.cross(up)), grip)


var _grip_before: Vector3 = Vector3.ZERO


func _hold_bundle() -> void:
	for key: StringName in [&"r", &"l"] as Array[StringName]:
		_close(key, 22.0)
	var chest: Transform3D = body.place_of("chest")
	var size: float = body.rest_of("chest").y / 1.21
	var middle: Vector3 = chest * (Vector3(-0.02, 0.03, -0.235) * size)
	_bundle.transform = Transform3D(chest.basis.orthonormalized() * Basis(Vector3.BACK, 0.25), middle).scaled_local(Vector3.ONE * size)
	body.reach("r", chest * (Vector3(-0.02, -0.075, -0.300) * size), Vector3(1.0, -0.5, 0.3), chest.basis * Basis(Vector3.BACK, 1.25) * Basis(Vector3.RIGHT, 0.5))
	body.reach("l", chest * (Vector3(-0.055, 0.075, -0.325) * size), Vector3(-1.0, -0.4, 0.3), chest.basis * Basis(Vector3.BACK, -1.35) * Basis(Vector3.RIGHT, 0.5))


func _hold_lamp() -> void:
	if _carries != &"lamp":
		var pelvis: Transform3D = body.place_of("pelvis")
		_lamp.transform = pelvis * Transform3D(Basis.IDENTITY, -body.rest_of("pelvis"))
		return
	var at: Array = LAMP_AT.get(_clip, LAMP_AT[&"run"] if String(_clip).begins_with("run") else LAMP_AT[&"other"])
	var place: Vector3 = at[0]
	var turn: Vector2 = at[1]
	var cranks: float = 1.0 if _clip == &"crank_lamp" else 0.0
	var phase: float = time_s / length_of(_clip)
	if _clip == &"lift_lamp":
		var lifts: float = smoothstep(0.10, 0.62, phase)
		place = place.lerp(LAMP_AT[&"lifted"][0], lifts)
		turn = turn.lerp(LAMP_AT[&"lifted"][1], lifts)
		cranks = 1.0 - smoothstep(0.0, 0.22, phase)
	var angle: float = -phase * CRANK_TURNS * TAU if _clip == &"crank_lamp" else 0.0
	if _clip == &"crank_lamp":
		place += Vector3(0.0, cos(angle), sin(angle)) * 0.0030
	var chest: Transform3D = body.place_of("chest")
	var level: Basis = _level_chest()
	var steady: Basis = Basis(level.get_rotation_quaternion().slerp(chest.basis.get_rotation_quaternion(), 0.25))
	_lamp.transform = Transform3D(steady * Basis.from_euler(Vector3(deg_to_rad(turn.x), deg_to_rad(turn.y), 0.0)), chest.origin + steady * place).scaled_local(Vector3.ONE * THINGS)
	_lamp.call(&"set_crank", angle)
	_lamp.call(&"put_hands", body, cranks)
