class_name KeeperHut
extends Node3D
## The wooden hut of Ostap, built onto the wall of the old waterworks above the bank by the dam. The
## origin is the middle of its floor, 3 metres above the zero of the water.
##
## When the hole in the dam tears further open after the choice, the water takes the hut away: the scene
## of the zone joins Dam.tore_open to give_way(). After the silence it breaks at once, and after the truth it stands
## for some seconds yet, so that Ostap gets out. Within about two seconds it leans over, comes apart into
## the pieces of tools/blender/sluice_hall/hut.py, and they drift away and sink. Some boards float for a while
## longer. Afterwards there are stumps on the wall and on the foot, and the doorway to the porch is open. In a
## loaded game or after a failure after the choice it is gone at once.
##
## What stands in the hut belongs to the scene of the zone: the solid blocks of the furniture, the door to the
## gangway, the lantern and its light. They go with it, and come back if a stage before the choice begins anew.

## The water takes it now: the first timber breaks.
signal washed_away
## It is gone from now on, or it is there. Also sent for a loaded game and after a failure.
signal gone_changed(is_gone: bool)

const BALANCE: Balance = preload("res://data/balance.tres")
const GROUP: StringName = &"keeper_hut"
const BREAK_SOUND: StringName = &"hut_break"
const PARTS: PackedScene = preload("res://models/keeper_hut.glb")
## They stay on the masonry: always, and only what is left afterwards.
const STAYS: String = "Stays"
const STUMPS: String = "Stumps"
## The light of the lantern in the panes and in the joints.
const GLOW: String = "Glow"

const GRAVITY_M_S2: float = 9.8
## The moments of the sound hut_break: the water strikes the hut and it leans over, the roof comes down, and
## the lantern goes out in the water. The stumps are bare when the roof is down.
const LEANS_FOR_S: float = 0.95
const ROOF_FALLS_S: float = 1.0
const DARK_AFTER_S: float = 1.3
## How far it leans: around x, away from the dam, and around z, away from the wall. And how far it is pushed.
const LEANS_RAD: Vector2 = Vector2(0.17, -0.07)
const PUSHED_M: Vector3 = Vector3(0.16, 0.0, 0.3)
## It leans over this edge of its floor.
const LEANS_OVER: Vector3 = Vector3(0.0, -0.2, 1.75)
const SHAKES_RAD: float = 0.012
## In the water a piece takes on the speed of the current within about this time, and turns more slowly.
const WATER_TAKES_S: float = 0.45
const RISES_M_S: float = 0.9
const SINKS_M_S: float = 0.85
## At this depth nobody sees a piece any more.
const GONE_BELOW_M: float = 2.2
## The first boards come up when the pieces lie in the water.
const BOARDS_FROM_S: float = 1.3

## They go with the hut. The furniture is only solid here: its look belongs to the pieces.
@export var door: Node3D
@export var furniture: Node3D
@export var lantern: Node3D
@export var light: ZoneLamp

## So far one hears it break after the silence. She has opened the old sluice then and is behind the walls of
## the settling chamber, which begin beyond this distance: what has become of the hut Ostap calls to her.
@export var heard_after_silence_m: float = 12.0

@export_group("Look")
## The current beside the wall of the bank, and farther on, where it turns toward the channel. Metres per second.
@export var current_m_s: Vector3 = Vector3(0.3, 0.0, 1.5)
@export var current_beyond_m_s: Vector3 = Vector3(1.5, 0.0, 0.25)
## From where to where along z it turns.
@export var turns_m: Vector2 = Vector2(1.4, 3.8)
## The boards float for so long, the first one and the last one. Between the wall and the dam, where the
## lantern at the dam lights the water, it turns back slowly and carries them so fast, metres per second. After
## each such time a third of that is left.
@export var boards_float_s: Vector2 = Vector2(9.0, 24.0)
@export var boards_drift_m_s: Vector3 = Vector3(0.3, 0.0, -0.12)
@export var boards_slow_down_s: float = 6.0
## So far their middle lies above the level of the water, whose waves go over them otherwise.
@export var boards_above_m: float = 0.08

var _pieces: Array[Piece] = []
var _boards: Array[Piece] = []
var _is_broken: bool = false
## After the truth, once the dam has torn further open: so long it still stands.
var _stands_for_s: float = INF
var _since_break_s: float = 0.0
var _is_dark: bool = false
var _glow: MeshInstance3D
var _stumps: MeshInstance3D

@onready var _solids: Node3D = $Solids
## What comes out of the sash in the roof and through the joints, for the boards around them.
@onready var _over_roof: OmniLight3D = $OverRoof
@onready var _over_roof_at: Vector3 = _over_roof.position
@onready var _smoke: CPUParticles3D = $Smoke
@onready var _remains: KeeperHutRemains = $Remains
@onready var _splashes: Array[Node] = $Splashes.get_children()
@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _heard_m: float = _sound.max_distance


## Something that the water carries away.
class Piece:
	var node: Node3D
	## Where it stands in the whole hut, and where it is now, both seen from the hut.
	var home: Transform3D
	var place: Transform3D
	## When it comes loose, how fast it is then, and how it turns, in radians per second.
	var loose_at_s: float
	var speed_m_s: Vector3
	var turns: Vector3
	## So long it floats before it sinks.
	var sinks_at_s: float
	## So far it floats above the level of the water.
	var above_m: float = 0.0

	var now_m_s: Vector3
	var now_turns: Vector3

	func _init(its_node: Node3D, its_home: Transform3D, comes_loose_at_s: float, its_speed: Vector3, its_turns: Vector3, begins_to_sink_at_s: float) -> void:
		node = its_node
		home = its_home
		place = its_home
		loose_at_s = comes_loose_at_s
		speed_m_s = its_speed
		turns = its_turns
		sinks_at_s = begins_to_sink_at_s


func _ready() -> void:
	add_to_group(GROUP)
	Sounds.load_early([BREAK_SOUND])
	_build()
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _settle())
	_settle()


## Whether the hut breaks or is gone.
func is_broken() -> bool:
	return _is_broken


## The dam has torn further open.
func give_way() -> void:
	if QuestState.get_choice() != QuestState.TRUTH:
		break_away()
	elif not _is_broken:
		_stands_for_s = BALANCE.hut_goes_after_truth_s - BALANCE.dam_tears_after_truth_s
		set_physics_process(true)


func break_away() -> void:
	if _is_broken:
		return
	_is_broken = true
	_since_break_s = 0.0
	_take_solids(true)
	for piece: Piece in _pieces:
		piece.now_m_s = piece.speed_m_s
		piece.now_turns = piece.turns
		_cast_shadow(piece.node, false)
	for splash: Node in _splashes:
		(splash as Node3D).global_position.y = _water_y((splash as Node3D).global_position)
	_sound.max_distance = heard_after_silence_m if QuestState.get_choice() == QuestState.SILENCE else _heard_m
	Sounds.play_at(_sound, BREAK_SOUND)
	set_physics_process(true)
	washed_away.emit()
	gone_changed.emit(true)


## Runs only from the tear in the dam until the last board is gone.
func _physics_process(delta: float) -> void:
	if not _is_broken:
		_stands_for_s -= delta
		if _stands_for_s <= 0.0:
			break_away()
		return
	var before_s: float = _since_break_s
	_since_break_s += delta
	for index: int in _splashes.size():
		# One after another, from the dam to the gallery.
		var begins_s: float = ROOF_FALLS_S * index / maxf(_splashes.size() - 1, 1.0)
		if before_s <= begins_s and _since_break_s > begins_s:
			(_splashes[index] as CPUParticles3D).restart()
	if not _is_dark and _since_break_s >= DARK_AFTER_S:
		_make_dark(true)
	_stumps.visible = _since_break_s >= ROOF_FALLS_S
	var leaning: Transform3D = _lean(_since_break_s)
	_glow.transform = leaning
	_over_roof.position = leaning * _over_roof_at
	var is_left: bool = false
	for piece: Piece in _pieces:
		if not piece.node.visible:
			continue
		if _since_break_s < piece.loose_at_s:
			_put(piece, leaning * piece.home)
		elif _carry(piece, delta, _current_at(piece.place.origin)):
			piece.node.hide()
		is_left = is_left or piece.node.visible
	for board: Piece in _boards:
		if _since_break_s < board.loose_at_s or board.sinks_at_s < 0.0:
			continue
		if before_s < board.loose_at_s:
			_launch(board)
		if _carry(board, delta, boards_drift_m_s * exp(-_since_break_s / boards_slow_down_s)):
			board.node.hide()
			board.sinks_at_s = -1.0
	if not is_left and _boards.all(func(board: Piece) -> bool: return board.sinks_at_s < 0.0):
		set_physics_process(false)


## The whole hut on its way over, so long after the beginning.
func _lean(passed_s: float) -> Transform3D:
	var share: float = minf(passed_s / LEANS_FOR_S, 1.3)
	var most: float = share * share
	var shakes: float = SHAKES_RAD * sin(passed_s * 47.0) * minf(share * 4.0, 1.0)
	var turned: Basis = Basis.from_euler(Vector3(LEANS_RAD.x * most, 0.0, LEANS_RAD.y * most + shakes))
	return Transform3D(turned, LEANS_OVER - turned * LEANS_OVER + PUSHED_M * most)


## Through the air and with the water, which runs so fast there. True once the piece is gone.
func _carry(piece: Piece, delta: float, current: Vector3) -> bool:
	var depth_m: float = _water_y(piece.node.global_position) + piece.above_m - piece.node.global_position.y
	if depth_m <= 0.0 and _since_break_s < piece.sinks_at_s:
		piece.now_m_s.y -= GRAVITY_M_S2 * delta
	else:
		var takes: float = 1.0 - exp(-delta / WATER_TAKES_S)
		var wanted: Vector3 = current
		# It comes up to the surface, and later it goes down.
		wanted.y = clampf(depth_m * 2.0, -RISES_M_S, RISES_M_S) if _since_break_s < piece.sinks_at_s else -SINKS_M_S
		piece.now_m_s = piece.now_m_s.lerp(wanted, takes)
		piece.now_turns = piece.now_turns.lerp(piece.turns * 0.12, takes)
	var turned: Basis = piece.place.basis
	if not piece.now_turns.is_zero_approx():
		turned = Basis(piece.now_turns.normalized(), piece.now_turns.length() * delta) * turned
	_put(piece, Transform3D(turned, piece.place.origin + piece.now_m_s * delta))
	return depth_m > GONE_BELOW_M


func _put(piece: Piece, place: Transform3D) -> void:
	piece.place = place
	piece.node.global_transform = global_transform * place


func _current_at(place: Vector3) -> Vector3:
	return current_m_s.lerp(current_beyond_m_s, smoothstep(turns_m.x, turns_m.y, place.z))


func _water_y(place: Vector3) -> float:
	return WaterSystem.get_height_at(place)


## A board comes up where it lies among the others.
func _launch(board: Piece) -> void:
	var place: Transform3D = board.home
	place.origin.y = _water_y(global_transform * place.origin) - global_position.y - 0.1
	_put(board, place)
	board.now_m_s = Vector3.ZERO
	board.now_turns = board.turns
	board.node.reset_physics_interpolation()
	board.node.show()


## As the choice has left it, without a movement or a sound.
func _settle() -> void:
	_is_broken = not QuestState.get_choice().is_empty()
	_stands_for_s = INF
	_sound.stop()
	set_physics_process(false)
	_take_solids(_is_broken)
	_make_dark(_is_broken)
	_stumps.visible = _is_broken
	_glow.transform = Transform3D.IDENTITY
	_over_roof.position = _over_roof_at
	for piece: Piece in _pieces:
		_put(piece, piece.home)
		piece.node.visible = not _is_broken
		piece.node.reset_physics_interpolation()
		_cast_shadow(piece.node, true)
	for index: int in _boards.size():
		_boards[index].node.hide()
		_boards[index].sinks_at_s = lerpf(boards_float_s.x, boards_float_s.y, float(index) / maxf(_boards.size() - 1, 1.0))
	gone_changed.emit(_is_broken)


## Whatever is solid in the hut and at its door, and what one uses there with E.
func _take_solids(is_gone: bool) -> void:
	for node: Node3D in [_solids, furniture, door] as Array[Node3D]:
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED if is_gone else Node.PROCESS_MODE_INHERIT


func _make_dark(is_dark: bool) -> void:
	_is_dark = is_dark
	_glow.visible = not is_dark
	_over_roof.visible = not is_dark
	_smoke.emitting = not is_dark
	if light != null:
		light.put_out(is_dark)


## The door and the lantern have meshes that never cast one.
func _cast_shadow(node: Node3D, is_casting: bool) -> void:
	if node.get_parent() == self:
		(node as MeshInstance3D).cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if is_casting
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


# The parts


## Which piece comes loose when, how fast and how it turns. The water comes from the side of the dam, -z, so
## that side of the crib goes first and the wall under the gallery last.
func _build() -> void:
	var names: Array[String] = [STAYS, STUMPS, GLOW, "CribFar", "WallFar", "CribFront", "Inside", "CribNear", "RoofFar", "WallFront",
		"RoofNear", "WallNear"]
	var parts: Dictionary[String, MeshInstance3D] = SluiceParts.take(PARTS, names, false)
	var moving: Dictionary[Material, Material] = {}
	for title: String in names:
		add_child(parts[title])
		if title not in [STAYS, STUMPS, GLOW]:
			_let_move(parts[title], moving)
	_stumps = parts[STUMPS]
	_glow = parts[GLOW]
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pieces = [
		_piece(parts["CribFar"], 0.1, Vector3(0.3, 0.9, 1.7), Vector3(1.3, 0.2, 0.1), 2.6),
		_piece(parts["WallFar"], 0.42, Vector3(0.3, 0.5, 2.0), Vector3(1.7, 0.15, 0.2), 4.2),
		_piece(parts["CribFront"], 0.3, Vector3(1.5, 0.4, 0.9), Vector3(0.2, 0.5, -1.3), 3.0),
		_piece(parts["Inside"], 0.7, Vector3(0.5, 0.1, 1.3), Vector3(0.5, 0.3, -0.3), 2.4),
		_piece(parts["CribNear"], 0.6, Vector3(0.5, 0.3, 1.5), Vector3(1.0, -0.2, 0.2), 2.8),
		_piece(parts["RoofFar"], 0.8, Vector3(0.6, 0.2, 1.1), Vector3(0.6, 0.35, -0.5), 5.5),
		_piece(parts["WallFront"], 0.9, Vector3(1.5, 0.0, 0.8), Vector3(0.2, -0.4, -1.4), 4.6),
		_piece(parts["RoofNear"], 1.0, Vector3(1.0, -0.2, 1.0), Vector3(0.35, -0.3, -0.9), 6.2),
		_piece(parts["WallNear"], 1.15, Vector3(0.6, 0.0, 1.3), Vector3(1.4, 0.2, 0.1), 5.0),
	]
	# The leaf with its irons and the stone that lifts it go down at once.
	if door != null:
		_pieces.append(_piece(door, 0.85, Vector3(1.2, 0.0, 0.7), Vector3(0.1, 0.2, -1.1), 1.2))
	if lantern != null:
		_pieces.append(_piece(lantern, 0.35, Vector3(0.7, 0.3, 1.2), Vector3(0.5, 0.0, -2.0), 0.9))
	for board: MeshInstance3D in _remains.get_boards():
		var index: int = _boards.size()
		var turns: Vector3 = Vector3(0.0, 0.9 if index % 2 == 0 else -0.7, 0.0)
		_boards.append(_piece(board, BOARDS_FROM_S + 0.25 * index, Vector3.ZERO, turns, 0.0))
		_boards[index].above_m = boards_above_m


func _piece(node: Node3D, comes_loose_at_s: float, speed: Vector3, turns: Vector3, begins_to_sink_at_s: float) -> Piece:
	return Piece.new(node, global_transform.affine_inverse() * node.global_transform, comes_loose_at_s, speed, turns, begins_to_sink_at_s)


## Like MaterialLibrary.let_move(), but the pieces share what they are made of.
static func _let_move(part: MeshInstance3D, moving: Dictionary[Material, Material]) -> void:
	for surface: int in part.mesh.get_surface_count():
		var own: ShaderMaterial = part.get_surface_override_material(surface) as ShaderMaterial
		if own == null:
			continue
		if not moving.has(own):
			var copy: ShaderMaterial = own.duplicate() as ShaderMaterial
			copy.set_shader_parameter(&"moves", true)
			moving[own] = copy
		part.set_surface_override_material(surface, moving[own])
