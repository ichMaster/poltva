class_name Gangway
extends Node3D
## The narrow way behind the gates of the sluice hall, from Ostap's loft over the far bank and the
## channel to the platform, with the cable of the bell along its rail. The origin is the middle of
## the channel, on top of the planks.
##
## Soon after the gates are closed (QuestState.SILENCE) the water that they turn away tears off the
## part over the channel, and the cable with it. The part over the far bank stays. In a loaded game
## or after a failure it is broken at once. Whoever falls gets out by the rungs below the end at
## the platform, which the planks cover before.
##
## Its bodies are in the group "not_in_navigation", so enemies do not walk here.

## The cable has torn, while the part over the channel falls.
signal cable_torn

const NOT_IN_NAVIGATION: StringName = &"not_in_navigation"
const GROUND_LAYER: int = 1
const BREAK_SOUND: StringName = &"gangway_break"

## Along x: the edge of the loft, and the channel from the wall at the far bank to the platform.
const LOFT_X: float = -7.3
const CHANNEL_HALF_M: float = 3.0
## The part over the channel falls in so many pieces.
const PIECES: int = 6
const WIDTH_M: float = 0.9
const BOARD_M: float = 0.24
const BOARD_GAP_M: float = 0.015
## Planks and beams together.
const DECK_M: float = 0.2
const RAIL_M: float = 0.06
## The middles of the bars of the rails above the planks, and the most between two posts.
const RAIL_HEIGHTS: Array[float] = [0.54, 1.04]
const POST_SPACING_M: float = 1.1
## The cable runs outside the rail on the side of the dam and ends with a handle at the loft.
const CABLE_M: float = 0.04
const CABLE_Y: float = 0.86
const CABLE_Z: float = -0.54
const CABLE_END_X: float = -7.6
## Braces hold the way from the back of the two piers of the gates.
const PIERS_X: Array[float] = [-1.1, 1.1]
const PIER_BACK_Z: float = 1.35
const BRACE_FOOT_Y: float = -0.95

## The moments of the sound gangway_break: the cable snaps, and between the other two the pieces
## hit the water one after another, from the middle of the channel to its sides. Each piece begins
## to fall so much earlier as the height of the water asks for.
const CABLE_SNAPS_S: float = 1.16
const FIRST_HIT_S: float = 1.42
const LAST_HIT_S: float = 2.22
const GRAVITY_M_S2: float = 9.8
## In the water a piece slows down to this speed, and at this depth it is gone.
const SINKS_M_S: float = 1.3
const WATER_SLOWS_M_S2: float = 12.0
const GONE_BELOW_M: float = 1.6
## How far a piece turns over while it falls.
const MOST_TILT_RAD: float = 1.5

## The rungs behind the gates that lead up to the end at the platform.
@export var rungs: Rungs
## The sound of the break begins so long after the choice, when the leaves of the gates are down.
## The first piece falls about half a second later.
@export var breaks_after_s: float = 2.4

## From the middle of the channel to its sides.
var _pieces: Array[Piece] = []
var _is_broken: bool = false
var _since_choice_s: float = 0.0
var _since_break_s: float = 0.0
## The cable over the channel holds a little longer than the planks.
var _cable: MeshInstance3D
## The end of the cable that hangs from the part that stays.
var _torn_end: MeshInstance3D

@onready var _sound: AudioStreamPlayer3D = $Sound


## A piece of the part over the channel.
class Piece:
	var body: StaticBody3D
	## When it hits the water, counted from the beginning of the sound, and when it falls for that.
	var hits_at_s: float
	var falls_at_s: float
	## Around the way across and the way along, radians per second.
	var tilts: Vector2
	var speed_m_s: float = 0.0


func _ready() -> void:
	Sounds.load_early([BREAK_SOUND])
	_add_part(LOFT_X, -CHANNEL_HALF_M, false)
	var length: float = 2.0 * CHANNEL_HALF_M / PIECES
	for index: int in PIECES:
		var from_x: float = -CHANNEL_HALF_M + index * length
		var middle_x: float = from_x + length * 0.5
		var piece: Piece = Piece.new()
		piece.body = _add_part(from_x, from_x + length, true)
		# Those at the loft go a little later, so that no two of them fall at the same time.
		var place: float = 2.0 * absf(middle_x) / length - 1.0 + (1.0 if middle_x < 0.0 else 0.0)
		piece.hits_at_s = lerpf(FIRST_HIT_S, LAST_HIT_S, place / (PIECES - 1))
		# The end toward the middle of the channel dips first.
		piece.tilts = Vector2(0.5 if index % 2 == 0 else -0.4, signf(middle_x) * 1.3)
		_pieces.append(piece)
	_cable = _add_mesh(self, {
		Block.Kind.SOFT: [_box(Vector3(2.0 * CHANNEL_HALF_M, CABLE_M, CABLE_M), Vector3(0.0, CABLE_Y, CABLE_Z))],
	})
	_torn_end = _add_mesh(self, {
		Block.Kind.SOFT: [_box(Vector3(CABLE_M, 1.3, CABLE_M), Vector3(-CHANNEL_HALF_M + 0.02, CABLE_Y - 0.6, CABLE_Z - 0.03))],
	})
	QuestState.choice_made.connect(_on_choice_made)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	_settle()


## Whether the part over the channel falls or has fallen.
func is_broken() -> bool:
	return _is_broken


## Runs only from the choice until the last piece is gone.
func _physics_process(delta: float) -> void:
	if not _is_broken:
		_since_choice_s += delta
		if _since_choice_s >= breaks_after_s:
			_begin_to_break()
		return
	_since_break_s += delta
	if _cable.visible and _since_break_s >= CABLE_SNAPS_S:
		_show_cable(true)
		cable_torn.emit()
	for piece: Piece in _pieces.duplicate():
		if _since_break_s >= piece.falls_at_s and _let_fall(piece, delta):
			piece.body.queue_free()
			_pieces.erase(piece)
	set_physics_process(not _pieces.is_empty() or _cable.visible)


func _begin_to_break() -> void:
	_is_broken = true
	_since_break_s = 0.0
	var drop_m: float = maxf(global_position.y - WaterSystem.get_height(), 0.0)
	for piece: Piece in _pieces:
		piece.falls_at_s = piece.hits_at_s - sqrt(2.0 * drop_m / GRAVITY_M_S2)
	_open_rungs(true)
	Sounds.play_at(_sound, BREAK_SOUND)


## True once the piece is gone.
func _let_fall(piece: Piece, delta: float) -> bool:
	# It is solid no more, so nobody is held up in the air by it or pushed under the water.
	piece.body.collision_layer = 0
	var depth: float = WaterSystem.get_height() - piece.body.global_position.y
	if depth < 0.0:
		piece.speed_m_s += GRAVITY_M_S2 * delta
	else:
		piece.speed_m_s = move_toward(piece.speed_m_s, SINKS_M_S, WATER_SLOWS_M_S2 * delta)
	piece.body.position.y -= piece.speed_m_s * delta
	if absf(piece.body.rotation.z) < MOST_TILT_RAD:
		piece.body.rotation += Vector3(piece.tilts.x, 0.0, piece.tilts.y) * delta
	return depth > GONE_BELOW_M


## As the choice has left it, without a movement or a sound.
func _settle() -> void:
	_is_broken = QuestState.get_choice() == QuestState.SILENCE
	_show_cable(_is_broken)
	_open_rungs(_is_broken)
	set_physics_process(false)
	if not _is_broken:
		return
	_sound.stop()
	for piece: Piece in _pieces:
		piece.body.collision_layer = 0
		piece.body.hide()
		piece.body.queue_free()
	_pieces.clear()


func _show_cable(is_torn: bool) -> void:
	_cable.visible = not is_torn
	_torn_end.visible = is_torn


## The planks lie over the rungs until they fall. For the baked navigation the rungs are open only
## in a surge, the one state in which it knows a way into the water below; from the break on she
## can use them at any height of the water.
func _open_rungs(is_open: bool) -> void:
	rungs.set_shut(not is_open)
	if is_open:
		rungs.closed_in = 0


func _on_choice_made(choice: StringName) -> void:
	if choice == QuestState.SILENCE and not _is_broken:
		_since_choice_s = 0.0
		set_physics_process(true)


func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_settle()


# The parts


## The way between two places along x, with everything that belongs to it. It has a rail on both
## sides: nobody gets out of the water behind the gates while the planks cover the rungs, and
## whoever runs from the loft to the platform must not fall to the far bank, which the surge covers.
func _add_part(from_x: float, to_x: float, over_channel: bool) -> StaticBody3D:
	var length: float = to_x - from_x
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Channel%d" % (_pieces.size() + 1) if over_channel else "FarBank"
	body.position.x = (from_x + to_x) * 0.5
	body.collision_layer = GROUND_LAYER
	body.collision_mask = 0
	body.add_to_group(NOT_IN_NAVIGATION)
	body.add_to_group(Block.SURFACES[Block.Kind.WOOD])
	add_child(body)

	var wood: Array[Transform3D] = []
	var metal: Array[Transform3D] = []
	_add_solid(body, _box(Vector3(length, DECK_M, WIDTH_M), Vector3.DOWN * DECK_M * 0.5))
	var boards: int = roundi(length / (BOARD_M + BOARD_GAP_M))
	for index: int in boards:
		var x: float = (index + 0.5) * length / boards - length * 0.5
		wood.append(_box(Vector3(length / boards - BOARD_GAP_M, 0.06, WIDTH_M), Vector3(x, -0.03, 0.0)))
	for side: float in [-1.0, 1.0]:
		wood.append(_box(Vector3(length, DECK_M - 0.06, 0.1), Vector3(0.0, -(DECK_M + 0.06) * 0.5, side * 0.36)))
		metal.append_array(_add_rail(body, length, side * (WIDTH_M + RAIL_M) * 0.5))
	for pier_x: float in PIERS_X:
		if over_channel and pier_x > from_x and pier_x < to_x:
			wood.append_array(_brace(pier_x - body.position.x))
	var kinds: Dictionary[Block.Kind, Array] = {Block.Kind.WOOD: wood, Block.Kind.METAL: metal}
	if not over_channel:
		var end_x: float = CABLE_END_X - body.position.x
		var cable_m: float = to_x - CABLE_END_X
		kinds[Block.Kind.SOFT] = [
			_box(Vector3(cable_m, CABLE_M, CABLE_M), Vector3(end_x + cable_m * 0.5, CABLE_Y, CABLE_Z))]
		wood.append(_box(Vector3(0.1, 0.1, 0.4), Vector3(end_x, CABLE_Y, CABLE_Z)))
	_add_mesh(body, kinds)
	return body


## The bars are solid, the posts between them need not be.
func _add_rail(body: StaticBody3D, length: float, z: float) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for height: float in RAIL_HEIGHTS:
		var bar: Transform3D = _box(Vector3(length, RAIL_M, RAIL_M), Vector3(0.0, height, z))
		_add_solid(body, bar)
		result.append(bar)
	var top: float = RAIL_HEIGHTS[-1]
	var posts: int = ceili(length / POST_SPACING_M)
	for index: int in posts:
		var x: float = (index + 0.5) * length / posts - length * 0.5
		result.append(_box(Vector3(RAIL_M, top + DECK_M, RAIL_M), Vector3(x, (top - DECK_M) * 0.5, z)))
	return result


## An arm from the back of a pier below the planks, and a strut from farther down that carries it.
func _brace(x: float) -> Array[Transform3D]:
	var end_z: float = -WIDTH_M * 0.5
	var arm: Transform3D = _box(
		Vector3(0.12, 0.1, PIER_BACK_Z - end_z), Vector3(x, -DECK_M - 0.05, (PIER_BACK_Z + end_z) * 0.5)
	)
	var foot: Vector3 = Vector3(x, BRACE_FOOT_Y, PIER_BACK_Z)
	var head: Vector3 = Vector3(x, -DECK_M - 0.1, end_z + 0.25)
	var strut: Transform3D = Transform3D(Basis.looking_at(head - foot), (foot + head) * 0.5)
	return [arm, strut.scaled_local(Vector3(0.1, 0.1, foot.distance_to(head)))]


## A box as the transform that makes it out of a box of one metre.
static func _box(size: Vector3, middle: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(size), middle)


static func _add_solid(body: StaticBody3D, box: Transform3D) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var solid: BoxShape3D = BoxShape3D.new()
	solid.size = box.basis.get_scale()
	shape.shape = solid
	shape.position = box.origin
	body.add_child(shape)


## All boxes as one mesh, with one surface for each kind.
static func _add_mesh(parent: Node3D, boxes: Dictionary[Block.Kind, Array]) -> MeshInstance3D:
	var mesh: ArrayMesh = ArrayMesh.new()
	for kind: Block.Kind in boxes:
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for box: Transform3D in boxes[kind]:
			tool.append_from(BoxMesh.new(), 0, box)
		tool.set_material(Block.material_of(kind))
		tool.commit(mesh)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	parent.add_child(view)
	return view
