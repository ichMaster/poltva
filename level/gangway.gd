class_name Gangway
extends Node3D
## The narrow way behind the gates of the sluice hall, from Ostap's door over the far bank and the
## channel to the platform, with the cable of the bell along its rail. The origin is the middle of
## the channel, on top of the planks.
##
## When the hole in the dam tears further open after the choice, the water that comes through takes the
## part over the channel away: the scene of the zone joins Dam.tore_open to break_away(). The cable is made fast at
## Ostap's hut and goes with it: KeeperHut.washed_away is joined to let_cable_go(). After the silence that is the same
## moment. After the truth the hut stands longer, and until then the cable hangs over the channel alone, so that the
## bell can go on ringing. The part over the far bank stays. In a loaded game or after a failure it is broken at
## once. Whoever falls gets out by the rungs below the end at the platform, which the planks cover
## before.
##
## From the part that stays a ladder leads down to the far bank, through a gap in the rail on the side away
## from the dam. It is the only way onto the far bank for somebody who comes out of zone 5 in a drought, so it
## stands on in every state of the water, also after the choice.
##
## Its bodies are in the group "not_in_navigation", so enemies do not walk here.

## The cable has torn.
signal cable_torn

const NOT_IN_NAVIGATION: StringName = &"not_in_navigation"
const GROUND_LAYER: int = 1
const BREAK_SOUND: StringName = &"gangway_break"

## Along x: the threshold of his door, and the channel from the wall at the far bank to the platform.
const DOOR_X: float = -7.3
const CHANNEL_HALF_M: float = 3.0
## The part over the channel falls in so many pieces.
const PIECES: int = 6
const WIDTH_M: float = 0.9
## Planks and beams together.
const DECK_M: float = 0.2
const RAIL_M: float = 0.06
## The middles of the rope and of the pole of the rails, above the planks.
const LOW_RAIL_Y: float = 0.54
const TOP_RAIL_Y: float = 1.04
## The ladder to the far bank: its middle along x, half the gap in the rail between its poles, and how far it
## reaches down. The climbing itself belongs to the rungs RungsGangway of the zone.
const LADDER_X: float = -6.2
const LADDER_GAP_HALF_M: float = 0.38
const LADDER_DOWN_M: float = 2.7
## The solid ladder below the planks: its thickness, and its middle outside the edge of the planks. It leaves
## room for the body of whoever climbs.
const LADDER_M: float = 0.07
const LADDER_Z: float = 0.525
## The cable runs outside the rail on the side of the dam and ends with a handle at the door. This
## and the numbers above are also read by tools/blender/sluice/gangway.py.
const CABLE_Y: float = 0.86
const CABLE_Z: float = -0.54
const CABLE_END_X: float = -7.6
const PARTS: PackedScene = preload("res://models/sluice_works_gangway.glb")

## The moments of the sound gangway_break: a rope snaps, which is the cable if that goes too, and between the other two the pieces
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
## So far one hears it break after the silence: not behind the walls of the settling chamber, where she has
## opened the old sluice.
@export var heard_after_silence_m: float = 20.0

## From the middle of the channel to its sides.
var _pieces: Array[Piece] = []
var _is_broken: bool = false
var _since_break_s: float = 0.0
## Since what the cable is made fast to has gone, or less than zero before that. It holds a little longer.
var _since_let_go_s: float = -1.0
## The cable over the channel.
var _cable: MeshInstance3D
## The end of the cable that hangs from the part that stays.
var _torn_end: MeshInstance3D
## Broken wood and rope at the same end. The piece at the door hides the place until it falls.
var _torn_deck: MeshInstance3D
var _at_door: Piece

@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _heard_m: float = _sound.max_distance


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
	_add_part(DOOR_X, -CHANNEL_HALF_M, false)
	var length: float = 2.0 * CHANNEL_HALF_M / PIECES
	for index: int in PIECES:
		var from_x: float = -CHANNEL_HALF_M + index * length
		var middle_x: float = from_x + length * 0.5
		var piece: Piece = Piece.new()
		piece.body = _add_part(from_x, from_x + length, true)
		# Those at the door go a little later, so that no two of them fall at the same time.
		var place: float = 2.0 * absf(middle_x) / length - 1.0 + (1.0 if middle_x < 0.0 else 0.0)
		piece.hits_at_s = lerpf(FIRST_HIT_S, LAST_HIT_S, place / (PIECES - 1))
		# The end toward the middle of the channel dips first.
		piece.tilts = Vector2(0.5 if index % 2 == 0 else -0.4, signf(middle_x) * 1.3)
		_pieces.append(piece)
	var cables: Dictionary[String, MeshInstance3D] = SluiceParts.take(PARTS, ["Cable", "TornEnd", "TornDeck"], false)
	_cable = cables["Cable"]
	_torn_end = cables["TornEnd"]
	add_child(_cable)
	_torn_deck = cables["TornDeck"]
	add_child(_torn_end)
	add_child(_torn_deck)
	_torn_deck.hide()
	_at_door = _pieces[0]
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	_settle()


## Whether the part over the channel falls or has fallen.
func is_broken() -> bool:
	return _is_broken


## The water takes the part over the channel away. The first piece falls about half a second later.
func break_away() -> void:
	if _is_broken:
		return
	_is_broken = true
	_since_break_s = 0.0
	var drop_m: float = maxf(global_position.y - WaterSystem.get_height_at(global_position), 0.0)
	for piece: Piece in _pieces:
		piece.falls_at_s = piece.hits_at_s - sqrt(2.0 * drop_m / GRAVITY_M_S2)
	_open_rungs(true)
	_sound.max_distance = heard_after_silence_m if QuestState.get_choice() == QuestState.SILENCE else _heard_m
	Sounds.play_at(_sound, BREAK_SOUND)
	set_physics_process(true)


## The water takes the hut at whose door the cable ends.
func let_cable_go() -> void:
	if not _cable.visible or _since_let_go_s >= 0.0:
		return
	_since_let_go_s = 0.0
	set_physics_process(true)


## Runs only until the last piece is gone and while the cable gives way.
func _physics_process(delta: float) -> void:
	_since_break_s += delta
	if _since_let_go_s >= 0.0 and _cable.visible:
		_since_let_go_s += delta
		if _since_let_go_s >= CABLE_SNAPS_S:
			_show_cable(true)
			cable_torn.emit()
	if _is_broken:
		for piece: Piece in _pieces.duplicate():
			if _since_break_s >= piece.falls_at_s and _let_fall(piece, delta):
				piece.body.queue_free()
				_pieces.erase(piece)
		_torn_deck.visible = _at_door.speed_m_s > 0.0
	set_physics_process((_is_broken and not _pieces.is_empty()) or (_since_let_go_s >= 0.0 and _cable.visible))


## True once the piece is gone.
func _let_fall(piece: Piece, delta: float) -> bool:
	# It is solid no more, so nobody is held up in the air by it or pushed under the water.
	piece.body.collision_layer = 0
	var depth: float = WaterSystem.get_height_at(piece.body.global_position) - piece.body.global_position.y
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
	_is_broken = not QuestState.get_choice().is_empty()
	_since_let_go_s = -1.0
	_show_cable(_is_broken)
	_open_rungs(_is_broken)
	set_physics_process(false)
	if not _is_broken:
		return
	_sound.stop()
	_torn_deck.show()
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


func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_settle()


# The parts


## The way between two places along x. It has a rail on both sides: nobody gets out of the water
## behind the gates while the planks cover the rungs, and whoever runs from the door to the platform
## must not fall to the far bank, which the surge covers. Only at the ladder the rail is open, and who steps
## off there takes hold of the ladder. Planks, bars and the ladder are solid, and what is seen comes from the
## model.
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
	_add_solid(body, Vector3(length, DECK_M, WIDTH_M), Vector3.DOWN * DECK_M * 0.5)
	_add_rail(body, -1.0, from_x, to_x)
	if over_channel:
		_add_rail(body, 1.0, from_x, to_x)
	else:
		_add_rail(body, 1.0, from_x, LADDER_X - LADDER_GAP_HALF_M)
		_add_rail(body, 1.0, LADDER_X + LADDER_GAP_HALF_M, to_x)
		# Nobody walks through it from below the planks.
		var down_m: float = LADDER_DOWN_M - DECK_M
		_add_solid(body, Vector3(2.0 * LADDER_GAP_HALF_M, down_m, LADDER_M),
			Vector3(LADDER_X - body.position.x, -DECK_M - down_m * 0.5, LADDER_Z))
	var title: String = body.name
	body.add_child(SluiceParts.take(PARTS, [title], over_channel)[title])
	return body


## The two bars on one side, between two places along x.
static func _add_rail(body: StaticBody3D, side: float, from_x: float, to_x: float) -> void:
	for height: float in [LOW_RAIL_Y, TOP_RAIL_Y]:
		_add_solid(body, Vector3(to_x - from_x, RAIL_M, RAIL_M),
			Vector3((from_x + to_x) * 0.5 - body.position.x, height, side * (WIDTH_M + RAIL_M) * 0.5))


static func _add_solid(body: StaticBody3D, size: Vector3, middle: Vector3) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var solid: BoxShape3D = BoxShape3D.new()
	solid.size = size
	shape.shape = solid
	shape.position = middle
	body.add_child(shape)
