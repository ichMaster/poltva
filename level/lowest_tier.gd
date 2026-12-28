class_name LowestTier
extends Node
## Winches the lowest tier up as soon as a surge starts, and lets it down once the water has
## fallen far enough below its beams. Moves the meshes of the tier, the body that carries the
## player and the ropes of the winches, and shuts the lids over the stairs to the middle tier
## and the ladders from the quay, which do not reach the lifted tier. While the tier stands
## still nothing is touched, because a mesh that moves near a lamp makes the engine draw the
## shadow map of that lamp again.
##
## Once the player has rung the bell, the surge takes the tier: tier_breaks_after_s after the
## water has reached the height of a surge it breaks away, together with the homes on it and the
## ladders from the quay, and the water goes on rising over it. It never comes back, and the lids over its
## stairs stay shut. If the water is put somewhere at once after the choice, as after a failure, in a loaded
## game and in the final shots, the tier is gone at once too.

## The tier holds nobody any more. Its pieces are still seen for a few seconds.
signal lost

const BALANCE: Balance = preload("res://data/balance.tres")
## The nodes in the models of the hall that hold the rising meshes.
const PARTS: String = "LowestTier"
## The ropes hang from sheaves under the middle tier; their origin is at the sheave.
const ROPES: String = "WinchRope_*"
## Both belong to the solid ground of the hall, level/zones/zone_3_hall.tscn. A hall without
## that ground, as in the tests, has neither.
const BODY_GROUP: StringName = &"lowest_tier_body"
const LIDS_GROUP: StringName = &"surge_lids"
## The solid ladders from the quay, beside the body of the tier.
const LADDER_BODIES: String = "QuayLadderBody*"

## How far the beams reach below the top of the deck.
@export var beams_below_deck_m: float = 0.26

var _parts: Array[Node3D] = []
var _ropes: Array[MeshInstance3D] = []
var _goes_up: bool = false
## The time of the movement as a share: 0 at rest, 1 lifted.
var _progress: float = 0.0
var _lids_shut: bool = false
## The choice is made and the surge is there: the tier breaks away when the time is over.
var _is_doomed: bool = false
var _until_break_s: float = BALANCE.tier_breaks_after_s
var _is_lost: bool = false

@onready var _break: TierBreak = $Break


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
	_break.beams_below_deck_m = beams_below_deck_m
	_break.begin(hall, _parts, _ropes)
	_break.let_go.connect(_on_let_go)
	QuestState.choice_made.connect(_on_choice_made)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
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


## Whether the tier has broken away. Then its body is still there, lifted, but not solid.
func is_lost() -> bool:
	return _is_lost


func _physics_process(delta: float) -> void:
	if _is_doomed:
		_until_break_s -= delta
		if _until_break_s <= 0.0:
			set_physics_process(false)
			_break.start()
		return
	_progress = move_toward(_progress, 1.0 if _goes_up else 0.0, delta / BALANCE.lowest_tier_lift_s)
	_take_place()


func _on_water_state_changed(state: WaterSystem.State) -> void:
	if not is_inside_tree():
		return
	if QuestState.get_choice() == QuestState.TRUTH and not WaterSystem.is_moving():
		# At the end of a flood that has rushed, see WaterSystem, she may hear from the walkway how it breaks.
		_lose_at_once(false)
	elif _is_doomed:
		return
	elif state == WaterSystem.State.SURGE:
		_move_to(true, not WaterSystem.is_moving())
	else:
		_follow_falling_water()


func _on_water_level_changed(_height: float) -> void:
	if not is_inside_tree():
		return
	_begin_to_count()
	if _is_doomed:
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


# The loss


func _on_choice_made(_choice: StringName) -> void:
	if is_inside_tree():
		_begin_to_count()


## After a failure and in a loaded game. The water stands already.
func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	if is_inside_tree() and QuestState.get_choice() == QuestState.TRUTH:
		_lose_at_once(true)


func _begin_to_count() -> void:
	var surge: WaterSystem.State = WaterSystem.State.SURGE
	var is_surge_there: bool = WaterSystem.get_state() == surge and WaterSystem.get_height() >= WaterSystem.level_of(surge)
	if is_surge_there and QuestState.get_choice() == QuestState.TRUTH and not _is_doomed:
		_is_doomed = true
		set_physics_process(true)


func _lose_at_once(is_silent: bool) -> void:
	_is_doomed = true
	_goes_up = true
	_progress = 1.0
	_take_place()
	_break.skip(is_silent)


func _on_let_go() -> void:
	_is_lost = true
	var body: CollisionObject3D = get_tree().get_first_node_in_group(BODY_GROUP) as CollisionObject3D
	if body != null:
		body.collision_layer = 0
		for ladder: CollisionObject3D in body.get_parent().find_children(LADDER_BODIES, "CollisionObject3D", false, false):
			ladder.collision_layer = 0
	_shut_lids(true)
	lost.emit()
