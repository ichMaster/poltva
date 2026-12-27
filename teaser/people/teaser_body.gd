class_name TeaserBody
extends RefCounted
## The skeleton of one person and what can be asked of it in one picture: a pose from TeaserMoves, hands and feet
## at given places, a head that looks somewhere. Everything is in the space of the figure, which faces -Z. The
## bones stand upright at rest, so the turn of a bone in this space is its whole movement.

const SIDES: Dictionary[String, float] = {"l": -1.0, "r": 1.0}

var skeleton: Skeleton3D
## How long the legs are, as a share of the usual figure. Steps are longer and shorter by it.
var legs: float = 1.0
## The places of all bones, after solve().
var places: Array[Transform3D] = []

var _moves: TeaserMoves
var _parents: PackedInt32Array = []
var _offsets: PackedVector3Array = []
var _turns: Array[Quaternion] = []
var _extra: PackedVector3Array = []
## From the order of the clips to that of the skeleton.
var _of_clip: PackedInt32Array = []
var _of_moved: PackedInt32Array = []
var _found: Dictionary[String, int] = {}
## Her single fingers by the side. Others have none.
var _fingers: Dictionary[String, PackedInt32Array] = {}
var _rests: Array[Transform3D] = []

const USUAL_HIP_M: float = 0.90


func _init(from: Skeleton3D, moves: TeaserMoves) -> void:
	skeleton = from
	_moves = moves
	var count: int = skeleton.get_bone_count()
	for bone: int in count:
		_found[skeleton.get_bone_name(bone)] = bone
		_parents.append(skeleton.get_bone_parent(bone))
		assert(_parents[bone] < bone, "a bone comes after its parent")
		_offsets.append(skeleton.get_bone_rest(bone).origin)
		_rests.append(skeleton.get_bone_global_rest(bone))
		assert(skeleton.get_bone_rest(bone).basis.is_equal_approx(Basis.IDENTITY), "bones stand upright at rest")
	places.resize(count)
	_turns.resize(count)
	_turns.fill(Quaternion.IDENTITY)
	_extra.resize(count)
	for bone: String in moves.bones:
		_of_clip.append(_found.get(bone, -1))
	for bone: String in moves.moved:
		_of_moved.append(_found.get(bone, -1))
	for key: String in SIDES:
		_fingers[key] = PackedInt32Array()
		for bone: String in moves.fingers:
			if _found.has(bone + "_" + key):
				_fingers[key].append(_found[bone + "_" + key])
	legs = _rests[bone_of("thigh_r")].origin.y / USUAL_HIP_M


func bone_of(bone: String) -> int:
	return _found.get(bone, -1)


func rest_of(bone: String) -> Vector3:
	return _rests[_found[bone]].origin


func take(pose: TeaserMoves.Pose) -> void:
	for index: int in _of_clip.size():
		if _of_clip[index] >= 0:
			_turns[_of_clip[index]] = pose.turns[index]
	for index: int in _of_moved.size():
		if _of_moved[index] >= 0:
			_extra[_of_moved[index]] = pose.places[index] * legs
	solve()


## Works out where every bone is.
func solve() -> void:
	for bone: int in _parents.size():
		var local: Transform3D = Transform3D(Basis(_turns[bone]), _offsets[bone] + _extra[bone])
		places[bone] = places[_parents[bone]] * local if _parents[bone] >= 0 else local


func apply() -> void:
	for bone: int in _parents.size():
		skeleton.set_bone_pose_rotation(bone, _turns[bone])
		skeleton.set_bone_pose_position(bone, _offsets[bone] + _extra[bone])


## Closes the fingers of a hand as in a grip, or a part of the way from how they are.
func close(key: String, grip_name: StringName, share: float = 1.0) -> void:
	var grip: TeaserMoves.Grip = _moves.grips[StringName(key + "_" + grip_name)]
	for index: int in _fingers[key].size():
		var bone: int = _fingers[key][index]
		_turns[bone] = _turns[bone].slerp(grip.fingers[index], share)


## Puts the hand to a thing as in a grip. thing: the place of the thing in the space of the figure.
func hold(key: String, grip_name: StringName, thing: Transform3D, elbow_to: Vector3, share: float = 1.0) -> void:
	var grip: TeaserMoves.Grip = _moves.grips[StringName(key + "_" + grip_name)]
	reach(key, thing * grip.at, elbow_to, thing.basis.orthonormalized() * Basis(grip.turn), share)
	close(key, grip_name, share)


func place_of(bone: String) -> Transform3D:
	return places[_found[bone]]


func turn_by(bone: String, turn: Quaternion) -> void:
	var index: int = _found[bone]
	_turns[index] = _turns[index] * turn


func set_turn(bone: String, turn: Quaternion) -> void:
	_turns[_found[bone]] = turn


func turn_of(bone: String) -> Quaternion:
	return _turns[_found[bone]]


func lift(by: Vector3) -> void:
	_extra[_found["pelvis"]] += by
	solve()


## Gives a bone a turn in the space of the figure. Call solve() afterwards.
func set_whole_turn(bone: String, turn: Basis) -> void:
	var index: int = _found[bone]
	_turns[index] = (places[_parents[index]].basis.inverse() * turn).get_rotation_quaternion()


static func _frame(along: Vector3, hinge: Vector3) -> Basis:
	var y: Vector3 = along.normalized()
	var x: Vector3 = (hinge - y * hinge.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## Bends an arm so that the wrist is at a place. elbow_to: where the elbow points. hand: the turn of the hand in the
## space of the figure, or nothing to keep how it lies on the forearm. share: how much of all this.
func reach(key: String, wrist: Vector3, elbow_to: Vector3, hand: Variant = null, share: float = 1.0) -> void:
	if share <= 0.0:
		return
	var before: Array[Quaternion] = [turn_of("upper_arm_" + key), turn_of("forearm_" + key), turn_of("twist_" + key), turn_of("hand_" + key)]
	var rest: PackedVector3Array = [rest_of("upper_arm_" + key), rest_of("forearm_" + key), rest_of("hand_" + key)]
	var upper: float = rest[0].distance_to(rest[1])
	var fore: float = rest[1].distance_to(rest[2])
	var shoulder: Vector3 = place_of("upper_arm_" + key).origin
	var line: Vector3 = wrist - shoulder
	var length: float = clampf(line.length(), absf(upper - fore) + 0.02, (upper + fore) * 0.998)
	var down: Vector3 = line.normalized()
	var along: float = (upper * upper - fore * fore + length * length) / (2.0 * length)
	var out: float = sqrt(maxf(upper * upper - along * along, 0.0))
	var away: Vector3 = (elbow_to - down * elbow_to.dot(down)).normalized()
	var elbow: Vector3 = shoulder + down * along + away * out
	var end: Vector3 = shoulder + down * length
	var hinge: Vector3 = (elbow - shoulder).cross(end - elbow).normalized()
	set_whole_turn("upper_arm_" + key, _frame(elbow - shoulder, hinge) * _frame(rest[1] - rest[0], Vector3.RIGHT).inverse())
	solve()
	set_whole_turn("forearm_" + key, _frame(end - elbow, hinge) * _frame(rest[2] - rest[1], Vector3.RIGHT).inverse())
	solve()
	if hand != null:
		_turn_hand(key, hand as Basis, (rest[2] - rest[1]).normalized())
	if share < 1.0:
		var bones: PackedStringArray = ["upper_arm_" + key, "forearm_" + key, "twist_" + key, "hand_" + key]
		for index: int in 4:
			set_turn(bones[index], before[index].slerp(turn_of(bones[index]), share))
	solve()


## The forearm takes the part of the turn that goes along it, the wrist the rest.
func _turn_hand(key: String, hand: Basis, axis: Vector3) -> void:
	var local: Quaternion = (place_of("forearm_" + key).basis.inverse() * hand).get_rotation_quaternion()
	var along: float = Vector3(local.x, local.y, local.z).dot(axis)
	var itself: Quaternion = Quaternion(axis, 2.0 * atan2(along, local.w))
	set_turn("twist_" + key, itself)
	solve()
	set_whole_turn("hand_" + key, hand)
	solve()


## Bends a leg so that the ankle is at a place, with the knee ahead as it was. The foot keeps its turn.
func step(key: String, ankle: Vector3) -> void:
	var foot: Basis = place_of("foot_" + key).basis
	var hip: Vector3 = place_of("thigh_" + key).origin
	var knee: Vector3 = place_of("shin_" + key).origin
	var thigh: float = rest_of("thigh_" + key).distance_to(rest_of("shin_" + key))
	var shin: float = rest_of("shin_" + key).distance_to(rest_of("foot_" + key))
	var line: Vector3 = ankle - hip
	var length: float = minf(line.length(), (thigh + shin) * 0.9995)
	var down: Vector3 = line.normalized()
	var along: float = (thigh * thigh - shin * shin + length * length) / (2.0 * length)
	var out: float = sqrt(maxf(thigh * thigh - along * along, 0.0))
	var ahead: Vector3 = knee - hip
	ahead = ahead - down * ahead.dot(down)
	if ahead.length() < 0.004:
		ahead = Vector3.FORWARD - down * Vector3.FORWARD.dot(down)
	ahead = ahead.normalized()
	var new_knee: Vector3 = hip + down * along + ahead * out
	var hinge: Vector3 = down.cross(ahead)
	set_whole_turn("thigh_" + key, _frame(hip - new_knee, hinge))
	solve()
	set_whole_turn("shin_" + key, _frame(new_knee - (hip + down * length), hinge))
	solve()
	set_whole_turn("foot_" + key, foot)
	solve()
