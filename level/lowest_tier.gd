class_name LowestTier
extends Node
## Winches the lowest tier up as soon as a surge starts, and lets it down once the water has
## fallen far enough below its beams. Moves the meshes of the tier, the body that carries the
## player and the ropes of the winches, and shuts the lids over the stairs to the middle tier
## and the ladders from the quay, which do not reach the lifted tier. While the tier stands
## still nothing is touched, because a mesh that moves near a lamp makes the engine draw the
## shadow map of that lamp again.

const BALANCE: Balance = preload("res://data/balance.tres")
## The nodes in the models of the hall that hold the rising meshes.
const PARTS: String = "LowestTier"
## The ropes hang from sheaves under the middle tier; their origin is at the sheave.
const ROPES: String = "WinchRope_*"
## Both belong to the solid ground of the hall, level/zones/zone_3_hall.tscn. A hall without
## that ground, as in the tests, has neither.
const BODY_GROUP: StringName = &"lowest_tier_body"
const LIDS_GROUP: StringName = &"surge_lids"

## How far the beams reach below the top of the deck.
@export var beams_below_deck_m: float = 0.26

var _parts: Array[Node3D] = []
var _ropes: Array[MeshInstance3D] = []
var _goes_up: bool = false
## The time of the movement as a share: 0 at rest, 1 lifted.
var _progress: float = 0.0
var _lids_shut: bool = false


func _ready() -> void:
	set_physics_process(false)


## Takes the rising parts out of the models of the hall. The hall calls this once the models
## have their materials.
func begin(hall: Node3D) -> void:
	_parts.assign(hall.find_children(PARTS, "Node3D", true, false))
	assert(not _parts.is_empty(), "LowestTier: the hall models have no node \"%s\"" % PARTS)
	for part: Node3D in _parts:
		for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			MaterialLibrary.let_move(mesh)
	_ropes.assign(hall.find_children(ROPES, "MeshInstance3D", true, false))
	assert(not _ropes.is_empty(), "LowestTier: hall_tiers.glb has no mesh \"%s\"" % ROPES)
	for rope: MeshInstance3D in _ropes:
		MaterialLibrary.let_move(rope)
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	var stands_high: bool = WaterSystem.get_height() > _release_y()
	if WaterSystem.get_state() == WaterSystem.State.SURGE or stands_high:
		# Also in a hall that is loaded while the water is on its way.
		_move_to(true, stands_high or not WaterSystem.is_moving())


## How far the tier is above its resting place.
func get_lift() -> float:
	return smoothstep(0.0, 1.0, _progress) * BALANCE.lowest_tier_lift_m


## How many seconds after the winches start the tier has come so far. The inverse of get_lift().
static func time_for_lift(lift_m: float) -> float:
	var share: float = clampf(lift_m / BALANCE.lowest_tier_lift_m, 0.0, 1.0)
	return (0.5 - sin(asin(1.0 - 2.0 * share) / 3.0)) * BALANCE.lowest_tier_lift_s


func _physics_process(delta: float) -> void:
	_progress = move_toward(_progress, 1.0 if _goes_up else 0.0, delta / BALANCE.lowest_tier_lift_s)
	_take_place()


func _on_water_state_changed(state: WaterSystem.State) -> void:
	if not is_inside_tree():
		return
	if state == WaterSystem.State.SURGE:
		_move_to(true, not WaterSystem.is_moving())
	else:
		_follow_falling_water()


func _on_water_level_changed(_height: float) -> void:
	if not is_inside_tree():
		return
	if _goes_up and WaterSystem.get_state() != WaterSystem.State.SURGE:
		_follow_falling_water()


func _follow_falling_water() -> void:
	if WaterSystem.get_height() <= _release_y():
		_move_to(false, not WaterSystem.is_moving())


## The height of the falling water at which the tier comes down.
func _release_y() -> float:
	var deck_y: float = HallLayout.section("tiers")["deck_y"][0]
	return deck_y - beams_below_deck_m - BALANCE.lowest_tier_clearance_m


func _move_to(up: bool, at_once: bool) -> void:
	_goes_up = up
	if up:
		_shut_lids(true)
	var target: float = 1.0 if up else 0.0
	if _progress == target:
		return
	if at_once:
		_progress = target
		_take_place()
	else:
		set_physics_process(true)


func _take_place() -> void:
	var lift: float = get_lift()
	for part: Node3D in _parts:
		part.position.y = lift
	for rope: MeshInstance3D in _ropes:
		var length: float = -rope.get_aabb().position.y
		rope.scale.y = (length - lift) / length
	var body: Node3D = get_tree().get_first_node_in_group(BODY_GROUP) as Node3D
	if body != null:
		body.position.y = lift
	if _progress == (1.0 if _goes_up else 0.0):
		set_physics_process(false)
		_shut_lids(_goes_up)


func _shut_lids(shut: bool) -> void:
	if _lids_shut == shut:
		return
	_lids_shut = shut
	get_tree().call_group(LIDS_GROUP, &"set_shut", shut)
