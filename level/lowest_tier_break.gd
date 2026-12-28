class_name TierBreak
extends Node
## What is seen and heard when the lowest tier breaks away. Its chains give way one after
## another and one end sags. Then it falls in four pieces, which tilt, sink and are gone. The
## ladders from the quay are tied to the deck and go with it. The chains and the ropes of the
## winches stay, hang empty and swing for a while.
##
## LowestTier decides when and takes care of everything solid. The moments follow the sound
## tier_break, in which the chains give way from 0.58 to 1.70 s and the floor hits the water at
## 2.05 and 2.32 s.

## The pieces begin to fall: from now on the deck holds nobody.
signal let_go

const BALANCE: Balance = preload("res://data/balance.tres")
const SWINGING_CHAINS: Shader = preload("res://level/lowest_tier_chains.gdshader")
const SOUND: StringName = &"tier_break"
## Meshes in the models of the hall. The long ladders to the middle tier have the same name.
const CHAINS: String = "Chains_*"
const LADDERS: String = "Ladders_*"
## Along the hall the meshes of the tier are divided here, see CHUNK_EDGES in hall_tiers.py.
const PIECE_ENDS_Z: Array[float] = [-10.0, 0.0, 10.0]
## From below, a chain ends in a staple so far under the deck of the next tier.
const HOOK_BELOW_DECK_M: float = 0.29

const CHAINS_GO_S: Array[float] = [0.58, 1.02, 1.38, 1.55, 1.70]
## By how much the end at the footbridge has sagged when the last chain has gone, and how fast
## each jerk is over.
const SAG_M: float = 0.28
const JERKS_PER_S: float = 14.0
## With these two the first piece hits the water at 2.05 s and the last one at 2.32 s.
const FALLS_AT_S: float = 1.90
## Each piece goes so long after its neighbour, beginning at the footbridge.
const NEXT_PIECE_S: float = 0.06
const GRAVITY_M_S2: float = 9.8
## The speed at which the pieces sink, and how fast the water brings them down to it.
const SINKS_M_S: float = 1.0
const WATER_SLOWS_PER_S: float = 3.0
## How a piece lies in the end, in degrees around x and z, and how deep it has sunk by then.
const TILTS: Array[Vector2] = [Vector2(8.0, 5.0), Vector2(-6.0, -5.5), Vector2(5.0, 6.0), Vector2(-7.5, -4.5)]
const TILTED_AT_M: float = 2.5
## The murky water has covered everything by then.
const GONE_AT_S: float = 6.5

const SWINGS_S: float = 18.0
const SWING_ANGLE: float = 0.075
## A chain of 2.8 m needs about 3 s to and fro.
const SWING_RADIANS_PER_S: float = 2.1


## A stretch of the tier, on both sides of the canal.
class Piece:
	var meshes: Array[MeshInstance3D] = []
	var places: Array[Transform3D] = []
	## The point around which it tilts.
	var middle: Vector3
	var fallen_m: float = 0.0
	var speed: float = 0.0


## How far the beams reach below the top of the deck.
var beams_below_deck_m: float = 0.0

var _parts: Array[Node3D] = []
var _ropes: Array[MeshInstance3D] = []
var _ladders: Array[MeshInstance3D] = []
var _chain_material: ShaderMaterial
var _pieces: Array[Piece] = []
var _deck_y: float = HallLayout.section("tiers")["deck_y"][0]
var _end_z: float = HallLayout.section("tiers")["end_z"]
var _time_s: float = 0.0
var _has_let_go: bool = false
var _is_gone: bool = false

@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	set_physics_process(false)


## Finds what breaks away and what stays. The parts are the nodes that LowestTier lifts.
func begin(hall: Node3D, parts: Array[Node3D], ropes: Array[MeshInstance3D]) -> void:
	Sounds.load_early([SOUND])
	_parts = parts
	_ropes = ropes
	var next_deck_y: float = HallLayout.section("tiers")["deck_y"][1]
	for ladder: MeshInstance3D in hall.find_children(LADDERS, "MeshInstance3D", true, false):
		if (ladder.transform * ladder.get_aabb()).end.y < next_deck_y:
			MaterialLibrary.let_move(ladder)
			_ladders.append(ladder)
	for chain: MeshInstance3D in hall.find_children(CHAINS, "MeshInstance3D", true, false):
		if _chain_material == null:
			_chain_material = chain.get_active_material(0).duplicate() as ShaderMaterial
			_chain_material.shader = SWINGING_CHAINS
			_chain_material.set_shader_parameter(&"hook_y", next_deck_y - HOOK_BELOW_DECK_M)
		chain.set_surface_override_material(0, _chain_material)


## The lifted tier begins to break away.
func start() -> void:
	_cut_into_pieces()
	Sounds.play_at(_sound, SOUND)
	set_physics_process(true)


## Everything is as it is long after the break, without a movement. A sound that has begun can go on to its end, for
## whoever hears it from afar.
func skip(is_silent: bool) -> void:
	if is_silent:
		_sound.stop()
	_let_go()
	_vanish()
	_time_s = FALLS_AT_S + SWINGS_S
	_swing()
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_time_s += delta
	if not _is_gone:
		_fall(delta)
	if _time_s >= FALLS_AT_S:
		_let_go()
		_swing()
	if _time_s >= GONE_AT_S:
		_vanish()
	if _time_s >= FALLS_AT_S + SWINGS_S:
		set_physics_process(false)


func _cut_into_pieces() -> void:
	var edges: Array[float] = [-_end_z, _end_z]
	edges.append_array(PIECE_ENDS_Z)
	edges.sort()
	for index: int in edges.size() - 1:
		var piece: Piece = Piece.new()
		piece.middle = Vector3(0.0, _deck_y, (edges[index] + edges[index + 1]) * 0.5)
		_pieces.append(piece)
	var meshes: Array[MeshInstance3D] = _ladders.duplicate()
	for part: Node3D in _parts:
		for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			meshes.append(mesh)
	for mesh: MeshInstance3D in meshes:
		var z: float = (mesh.transform * mesh.get_aabb()).get_center().z
		var piece: Piece = _pieces[PIECE_ENDS_Z.filter(func(end: float) -> bool: return z > end).size()]
		piece.meshes.append(mesh)
		piece.places.append(mesh.transform)


func _fall(delta: float) -> void:
	var sag: float = 0.0
	for at_s: float in CHAINS_GO_S:
		sag += SAG_M / CHAINS_GO_S.size() * (1.0 - exp(-JERKS_PER_S * maxf(_time_s - at_s, 0.0)))
	# The other end of the tier still hangs in its chains.
	var held: Vector3 = Vector3(0.0, _deck_y, -_end_z)
	var sagging: Transform3D = _turned_around(held, Vector3(sag / (2.0 * _end_z), 0.0, 0.0), 0.0)
	for index: int in _pieces.size():
		var piece: Piece = _pieces[index]
		if _time_s >= FALLS_AT_S + NEXT_PIECE_S * (_pieces.size() - 1 - index):
			_drop(piece, (sagging * piece.middle).y, delta)
		var tilted: float = smoothstep(0.0, TILTED_AT_M, piece.fallen_m)
		var angles: Vector3 = Vector3(deg_to_rad(TILTS[index].x), 0.0, deg_to_rad(TILTS[index].y)) * tilted
		var place: Transform3D = _turned_around(piece.middle, angles, piece.fallen_m) * sagging
		for number: int in piece.meshes.size():
			piece.meshes[number].transform = place * piece.places[number]


func _drop(piece: Piece, deck_y: float, delta: float) -> void:
	var beams_y: float = deck_y + BALANCE.lowest_tier_lift_m - beams_below_deck_m - piece.fallen_m
	if beams_y > WaterSystem.get_height():
		piece.speed += GRAVITY_M_S2 * delta
	else:
		piece.speed = lerpf(SINKS_M_S, piece.speed, exp(-WATER_SLOWS_PER_S * delta))
	piece.fallen_m += piece.speed * delta


func _turned_around(point: Vector3, angles: Vector3, down_m: float) -> Transform3D:
	var turn: Basis = Basis.from_euler(angles)
	return Transform3D(turn, point - turn * point + Vector3.DOWN * down_m)


func _let_go() -> void:
	if _has_let_go:
		return
	_has_let_go = true
	# A shadow that moves makes the engine draw the shadow map of every lamp around it again.
	for piece: Piece in _pieces:
		for mesh: MeshInstance3D in piece.meshes:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for rope: MeshInstance3D in _ropes:
		rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	let_go.emit()


func _vanish() -> void:
	_is_gone = true
	for part: Node3D in _parts:
		part.hide()
	for ladder: MeshInstance3D in _ladders:
		ladder.hide()


## The chains swing in their shader, each at its own moment, and the ropes around their sheaves.
func _swing() -> void:
	var swinging_s: float = _time_s - FALLS_AT_S
	var left: float = clampf(1.0 - swinging_s / SWINGS_S, 0.0, 1.0)
	# They were tight a moment ago, so they do not begin in the middle of a swing.
	var angle: float = SWING_ANGLE * left * left * (1.0 - exp(-5.0 * swinging_s))
	var phase: float = SWING_RADIANS_PER_S * swinging_s
	if _chain_material != null:
		_chain_material.set_shader_parameter(&"swing_angle", angle)
		_chain_material.set_shader_parameter(&"swing_phase", phase)
	for index: int in _ropes.size():
		var own_phase: float = phase * 1.2 + index * 1.9
		_ropes[index].rotation = Vector3(sin(own_phase), 0.0, 0.7 * sin(own_phase * 1.13 + 1.0)) * angle
