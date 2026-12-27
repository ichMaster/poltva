class_name TeaserMoves
extends RefCounted
## The movements of everybody in the teaser, from teaser/models/people_moves.bin, which
## tools/blender/teaser/people/moves.py writes. A pose is the turn of every bone from its place at rest, so
## that one clip fits every body. Take it from shared().

const FILE: String = "res://teaser/models/people_moves.bin"

class Clip:
	var first: int = 0
	var frames: int = 0
	var length_s: float = 0.0
	## Metres in one round for the usual figure. Zero on the spot.
	var stride_m: float = 0.0
	var repeats: bool = true


## What clips look like at one moment. The arrays follow the order of TeaserMoves.bones and .moved.
class Pose:
	var turns: Array[Quaternion] = []
	var places: PackedVector3Array = []


## How a hand holds something: where the wrist is and how the hand is turned in the space of the thing, and the turns of the
## bones of the fingers against the bone before them, in the order of TeaserMoves.fingers.
class Grip:
	var at: Vector3 = Vector3.ZERO
	var turn: Quaternion = Quaternion.IDENTITY
	var fingers: Array[Quaternion] = []


var bones: PackedStringArray = []
## The bones that also leave their place: the pelvis and long clothes.
var moved: PackedStringArray = []
var clips: Dictionary[StringName, Clip] = {}
## The bones of her fingers without the side, thumb1 to little3.
var fingers: PackedStringArray = []
## By the side and the name of the grip, such as l_lamp, r_crank or r_free.
var grips: Dictionary[StringName, Grip] = {}
var _values: PackedFloat32Array = []
var _row: int = 0

static var _shared: TeaserMoves


static func shared() -> TeaserMoves:
	if _shared == null:
		_shared = TeaserMoves.new()
	return _shared


func _init() -> void:
	var file: FileAccess = FileAccess.open(FILE, FileAccess.READ)
	assert(file != null, "tools/blender/teaser/people/build.py writes %s" % FILE)
	var header: Dictionary = JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
	bones = PackedStringArray(header["bones"] as Array)
	moved = PackedStringArray(header["moved"] as Array)
	_row = bones.size() * 4 + moved.size() * 3
	_values = file.get_buffer(file.get_length() - file.get_position()).to_float32_array()
	var all: Dictionary = header["clips"]
	for clip_name: String in all:
		var from: Dictionary = all[clip_name]
		var clip: Clip = Clip.new()
		clip.first = int(from["first"])
		clip.frames = int(from["frames"])
		clip.length_s = float(from["seconds"])
		clip.stride_m = float(from["stride"])
		clip.repeats = bool(from["repeats"])
		clips[StringName(clip_name)] = clip
	_take_grips(header["hands"] as Dictionary)


func _take_grips(from: Dictionary) -> void:
	fingers = PackedStringArray(from["names"] as Array)
	for key: String in TeaserBody.SIDES:
		var all: Dictionary = from[key]
		for grip_name: String in all:
			var read: Dictionary = all[grip_name]
			var grip: Grip = Grip.new()
			var at: Array = read["at"]
			grip.at = Vector3(float(at[0]), float(at[1]), float(at[2]))
			grip.turn = _quaternion(read["turn"] as Array)
			for turn: Array in read["fingers"]:
				grip.fingers.append(_quaternion(turn))
			grips[StringName(key + "_" + grip_name)] = grip


static func _quaternion(from: Array) -> Quaternion:
	return Quaternion(float(from[0]), float(from[1]), float(from[2]), float(from[3])).normalized()


func new_pose() -> Pose:
	var pose: Pose = Pose.new()
	pose.turns.resize(bones.size())
	pose.turns.fill(Quaternion.IDENTITY)
	pose.places.resize(moved.size())
	return pose


## Writes the pose of a clip at a time into a pose. A clip that does not repeat stays at its end.
func sample(clip_name: StringName, time_s: float, into: Pose) -> void:
	var clip: Clip = clips[clip_name]
	var phase: float = time_s / clip.length_s
	phase = fposmod(phase, 1.0) if clip.repeats else clampf(phase, 0.0, 1.0)
	var at: float = phase * float(clip.frames)
	var frame: int = mini(int(at), clip.frames - 1)
	var share: float = at - float(frame)
	var first: int = (clip.first + frame) * _row
	var second: int = first + _row
	for bone: int in bones.size():
		var i: int = first + bone * 4
		var k: int = second + bone * 4
		var from: Quaternion = Quaternion(_values[i], _values[i + 1], _values[i + 2], _values[i + 3])
		var to: Quaternion = Quaternion(_values[k], _values[k + 1], _values[k + 2], _values[k + 3])
		into.turns[bone] = from.slerp(to, share)
	first += bones.size() * 4
	second += bones.size() * 4
	for index: int in moved.size():
		var i: int = first + index * 3
		var k: int = second + index * 3
		into.places[index] = Vector3(_values[i], _values[i + 1], _values[i + 2]).lerp(Vector3(_values[k], _values[k + 1], _values[k + 2]), share)


func blend(from: Pose, to: Pose, share: float, into: Pose) -> void:
	for bone: int in bones.size():
		into.turns[bone] = from.turns[bone].slerp(to.turns[bone], share)
	for index: int in moved.size():
		into.places[index] = from.places[index].lerp(to.places[index], share)
