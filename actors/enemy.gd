class_name Enemy
extends Node3D
## What both kinds of enemies share: four states and their times, senses that work ten times
## a second, the way over the navigation mesh, the blow, and being hit. The functions under
## "What a kind decides" are for the scripts of the kinds.
##
## IDLE goes along the route. The first contact with the player leads to SEARCH: the enemy
## goes to where it noticed something. A contact after enemy_notice_s leads to ATTACK, so the
## player has that long to stop or to hide. Without a contact ATTACK turns back into SEARCH
## after enemy_lose_s, and SEARCH into IDLE after enemy_search_s. RETREAT leads to the refuge.
##
## An enemy knows the player only as a Target. The origin is between its feet, or at the
## middle of a body in the water.

## For the model and the sounds of the enemy itself.
signal state_changed(state: State)
## It raises its arm or its whiskers. The blow falls enemy_windup_s later.
signal strike_began
## The blow has fallen. "has_struck" says whether it met the player.
signal strike_fell(has_struck: bool)

enum State { IDLE, SEARCH, ATTACK, RETREAT }
## LEAP and HOLD are only for a kind that throws itself at her when the wind-up is over, and that
## clings to her after the blow.
enum Strike { NONE, WINDUP, LEAP, HOLD, RECOVER }

const GROUP: StringName = &"enemies"
const BALANCE: Balance = preload("res://data/balance.tres")
const NOWHERE: Vector3 = Vector3.INF
## A point of the way is reached at this distance, in plan. It is small, because whoever cuts
## the corners of the mesh gets into the walls.
const ARRIVED_M: float = 0.02
## A new way is looked for when the goal has moved this far, and otherwise after this time.
const GOAL_MOVED_M: float = 0.4
const NEW_WAY_S: float = 1.0
const TURN_RATE: float = 6.0
## How directly it must go toward another one to be stopped by it: the cosine of the angle.
const IN_THE_WAY: float = 0.7
## What it cannot go or look through: ground and moving ground.
const SOLID: int = 1 | 2

## The places it goes to while idle, in this order and then from the beginning. With one place
## it stands there and looks along the -z of the marker, and with none it does so where it began.
@export var route: Array[Marker3D] = []
## How long it stays at each of them.
@export var pause_s: float = 2.0
## Where it retreats to. Without one that is where it began.
@export var refuge: Marker3D

static var _used_usec: int = 0

var _state: State = State.IDLE
var _state_s: float = 0.0
var _since_contact_s: float = INF
var _last_known: Vector3 = NOWHERE
var _hits: int = 0
var _is_dead: bool = false

var _strike: Strike = Strike.NONE
var _strike_left_s: float = 0.0

var _until_sense_s: float = 0.0
var _start: Transform3D
var _route_index: int = 0
var _pause_left_s: float = 0.0
var _search_goal: Vector3 = NOWHERE
var _look_left_s: float = 0.0

var _path: PackedVector3Array = []
var _path_index: int = 0
var _path_goal: Vector3 = NOWHERE
var _path_age_s: float = 0.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _target: Target = $Target


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	# Equal runs give equal ways, and not all enemies look around in the same tick.
	_random.seed = hash(String(name))
	_until_sense_s = _random.randf() / BALANCE.enemy_sense_hz
	_start = global_transform
	_target.was_hit.connect(_on_was_hit)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	QuestState.level_ended.connect(_on_level_ended)


func _physics_process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	_live(delta)
	add_used_usec(started)


## For the monitor of Enemies: adds the time since `started`, from Time.get_ticks_usec().
static func add_used_usec(started: int) -> void:
	_used_usec += Time.get_ticks_usec() - started


## The time that all enemies have used since the start of the app.
static func get_used_usec() -> int:
	return _used_usec


## One tick of its life.
func _live(delta: float) -> void:
	if _is_dead:
		return
	var before: Vector3 = global_position
	_state_s += delta
	_since_contact_s += delta
	_path_age_s += delta
	_until_sense_s -= delta
	if _until_sense_s <= 0.0:
		_until_sense_s += 1.0 / BALANCE.enemy_sense_hz
		_sense()
	_change_state_by_time()
	var urgent: Vector3 = _urgent_goal()
	if urgent != NOWHERE:
		_strike = Strike.NONE
		_go_to(urgent, _speed_in(State.ATTACK), delta)
	else:
		_act(delta)
	_target.velocity = (global_position - before) / delta


func get_state() -> State:
	return _state


func is_dead() -> bool:
	return _is_dead


## What its arm or its whiskers are doing.
func get_strike() -> Strike:
	return _strike


## Where it last noticed the player, or NOWHERE.
func get_last_known() -> Vector3:
	return _last_known


## Something of the player was noticed at this place. The senses of a kind call this.
func notice(place: Vector3) -> void:
	if _state == State.RETREAT or _is_dead or not _is_hostile():
		return
	_last_known = place
	_since_contact_s = 0.0
	_search_goal = NOWHERE
	if _state == State.IDLE:
		_enter(State.SEARCH)
	elif _state == State.SEARCH and _state_s >= BALANCE.enemy_notice_s and _may_attack():
		_enter(State.ATTACK)


# What a kind decides


## Whether it is after the player at all. If not, it notices nothing of her.
func _is_hostile() -> bool:
	return true


## Looks, listens or feels, and calls notice() if there is something.
func _sense() -> void:
	pass


func _speed_in(_of_state: State) -> float:
	return 0.0


## The navigation layers of LevelNavigation that it moves on.
func _layers() -> int:
	return LevelNavigation.WALK


## Whether a blow would reach the target from here if its feet were at this place.
func _can_strike(_at: Target, _place: Vector3) -> bool:
	return false


## Whether it may go over from searching to attacking.
func _may_attack() -> bool:
	return true


## Whether it may begin a blow now.
func _may_strike() -> bool:
	return true


## How long it takes from the beginning of a blow until it falls.
func _strike_takes_s() -> float:
	return BALANCE.enemy_windup_s


## Whether the blow that falls now meets the player.
func _has_met(player: Target) -> bool:
	return _can_strike(player, player.global_position)


## A hit was counted. The kind says what follows: retreat() or die().
func _suffer(_from: Vector3, _hits_so_far: int) -> void:
	pass


## Whether the retreat is over.
func _has_recovered() -> bool:
	return false


## A place to go to at once, whatever the state is, for example out of rising water.
func _urgent_goal() -> Vector3:
	return NOWHERE


## The height of the origin at a place on the way.
func _height_at(place: Vector3) -> float:
	return place.y


## Whether it may take the next small step, to this place. If not, it stays where it is, as if
## the way ended there.
func _may_go(_place: Vector3) -> bool:
	return true


# States


func retreat() -> void:
	if not _is_dead:
		_enter(State.RETREAT)


func die() -> void:
	_is_dead = true
	_strike = Strike.NONE
	_target.is_active = false
	_target.velocity = Vector3.ZERO


func _enter(state: State) -> void:
	_state = state
	_state_s = 0.0
	_search_goal = NOWHERE
	_look_left_s = 0.0
	_pause_left_s = 0.0
	_strike = Strike.NONE
	_forget_way()
	state_changed.emit(state)


func _change_state_by_time() -> void:
	match _state:
		State.SEARCH:
			if _state_s >= BALANCE.enemy_search_s:
				_enter(State.IDLE)
		State.ATTACK:
			if _since_contact_s >= BALANCE.enemy_lose_s:
				_enter(State.SEARCH)
		State.RETREAT:
			if _has_recovered():
				_enter(State.IDLE)


func _act(delta: float) -> void:
	match _state:
		State.IDLE:
			_go_along_route(delta)
		State.SEARCH:
			_search(delta)
		State.ATTACK:
			_attack(delta)
		State.RETREAT:
			_go_to(_get_refuge(), _speed_in(_state), delta)


func _go_along_route(delta: float) -> void:
	if _pause_left_s > 0.0:
		_pause_left_s -= delta
		return
	if route.is_empty():
		if _go_to(_start.origin, _speed_in(_state), delta):
			_turn_to(-_start.basis.z, delta)
		return
	var place: Marker3D = route[_route_index % route.size()]
	if not _go_to(place.global_position, _speed_in(_state), delta):
		return
	if route.size() == 1:
		_turn_to(-place.global_basis.z, delta)
		return
	_route_index = (_route_index + 1) % route.size()
	_pause_left_s = pause_s


## Goes to the last known place, stops for a moment, goes to a place near it, and so on.
func _search(delta: float) -> void:
	if _search_goal == NOWHERE:
		_search_goal = _last_known
		_look_left_s = 0.0
	if _look_left_s > 0.0:
		_look_left_s -= delta
		_turn_to(_last_known - global_position, delta)
	elif _go_to(_search_goal, _speed_in(_state), delta):
		var aside: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _random.randf() * TAU)
		_search_goal = _last_known + aside * BALANCE.enemy_search_around_m * _random.randf()
		_look_left_s = _random.randf_range(BALANCE.enemy_look_min_s, BALANCE.enemy_look_max_s)


## A blow takes time, so it also begins if the player will be within reach when it falls: whoever
## runs past is struck, and whoever changes the way in time is not.
func _attack(delta: float) -> void:
	var player: Target = Target.find_player(get_tree())
	if _strike != Strike.NONE:
		_strike_left_s -= delta
		if _strike_left_s <= 0.0:
			_go_on_with_strike(player)
		elif _strike == Strike.WINDUP and player != null:
			_aim(player, delta)
		return
	if not _begin_strike(player):
		_go_to(_last_known, _speed_in(_state), delta)


## Winds up for a blow if one would reach her now or on her way. False if not.
func _begin_strike(player: Target) -> bool:
	if player == null or not _may_strike():
		return false
	if not _can_strike(player, player.global_position) and not _can_strike(player, _foresee(player)):
		return false
	_strike = Strike.WINDUP
	_strike_left_s = BALANCE.enemy_windup_s
	strike_began.emit()
	return true


## Turns to her while it winds up.
func _aim(player: Target, delta: float) -> void:
	_turn_to(player.global_position - global_position, delta)


## Where the player will be when a blow that begins now falls, on the way of this moment.
func _foresee(player: Target) -> Vector3:
	return player.global_position + player.velocity * Vector3(1.0, 0.0, 1.0) * _strike_takes_s()


func _go_on_with_strike(player: Target) -> void:
	if _strike == Strike.RECOVER:
		_strike = Strike.NONE
		return
	var has_struck: bool = player != null and _has_met(player)
	_strike = Strike.RECOVER
	_strike_left_s = BALANCE.enemy_recover_s
	strike_fell.emit(has_struck)
	if has_struck:
		# Whoever is struck has been found.
		notice(player.global_position)
		# The last thing, because after a third hit everybody goes back to the beginning.
		player.hit(global_position)


# Moving


## Goes on toward a place, or as near to it as the mesh leads, but not over rungs: a guard has
## his own way of going. True once it is there.
func _go_to(goal: Vector3, speed: float, delta: float) -> bool:
	if _path_goal == NOWHERE or _path_goal.distance_to(goal) > GOAL_MOVED_M or _path_age_s > NEW_WAY_S:
		_find_way(goal)
	var left_m: float = speed * delta
	var way: Vector3 = Vector3.ZERO
	var is_blocked: bool = false
	# Every time it either comes to the next corner or uses up some of the way of this tick.
	while _path_index < _path.size() and left_m > 0.0:
		var next: Vector3 = _path[_path_index]
		var ahead: Vector3 = (next - global_position) * Vector3(1.0, 0.0, 1.0)
		var distance: float = ahead.length()
		if distance <= ARRIVED_M:
			_path_index += 1
			continue
		way = ahead
		# Not the length of the rounded step: what is left would never come to zero.
		var step_m: float = minf(left_m, distance)
		left_m -= step_m
		var place: Vector3 = global_position + way * (step_m / distance)
		place.y = lerpf(global_position.y, next.y, step_m / distance)
		place.y = _height_at(place)
		if not _may_go(place):
			is_blocked = true
			break
		global_position = place
	_turn_to(way, delta)
	return is_blocked or _is_at_end_of_way()


## Whether it looks for the player or attacks her.
func _hunts() -> bool:
	return not _is_dead and (_state == State.SEARCH or _state == State.ATTACK)


## Whether it has to mind the others of its kind that go to the same place.
func _keeps_apart() -> bool:
	return _hunts()


## Whether a step to this place on the way to the goal brings it too near to another one of its
## kind that hunts too. The same contact calls several, and they must not stand in each other.
## Nobody goes at another one. Side by side the one that is nearer to the goal goes on, so that
## two with one goal never wait for each other.
func _crowds_another(place: Vector3, goal: Vector3, apart_m: float) -> bool:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: Enemy = node as Enemy
		if other == null or other == self or not other._keeps_apart() or not _is_of_my_kind(other):
			continue
		var distance: float = other.global_position.distance_to(place)
		if distance >= apart_m or distance >= other.global_position.distance_to(global_position):
			continue
		var is_in_the_way: bool = (place - global_position).normalized().dot(
			(other.global_position - global_position).normalized()
		) > IN_THE_WAY
		if is_in_the_way or other.global_position.distance_to(goal) < global_position.distance_to(goal):
			return true
	return false


## Whether it minds this one when both hunt.
func _is_of_my_kind(other: Enemy) -> bool:
	return other.get_script() == get_script()


## Whether it has gone the way that it looked for last to its end.
func _is_at_end_of_way() -> bool:
	return not _path.is_empty() and _path_index >= _path.size()


func _find_way(goal: Vector3) -> void:
	_forget_way()
	var map: RID = get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		# In the first frame of a level the map is not ready yet, and asking it is an error.
		return
	_path_goal = goal
	_path_age_s = 0.0
	_path = NavigationServer3D.map_get_path(map, global_position, goal, true, _layers())


func _get_refuge() -> Vector3:
	return refuge.global_position if refuge != null else _start.origin


func _forget_way() -> void:
	_path_goal = NOWHERE
	_path = PackedVector3Array()
	_path_index = 0


func _turn_to(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length_squared() < 0.0001:
		return
	rotation.y = rotate_toward(rotation.y, atan2(-direction.x, -direction.z), TURN_RATE * delta)


func _on_was_hit(from: Vector3) -> void:
	if _is_dead:
		return
	_hits += 1
	_suffer(from, _hits)


## What the player has achieved stays: the dead stay dead and the wounded stay away.
func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	if _is_dead or (_state == State.RETREAT and not _has_recovered()):
		return
	global_transform = _start
	_route_index = 0
	_last_known = NOWHERE
	_since_contact_s = INF
	_enter(State.IDLE)


## The final shot begins: nobody attacks, can be hit or makes a sound any more. Nothing leads
## back from here.
func _on_level_ended(_choice: StringName) -> void:
	set_physics_process(false)
	_target.is_active = false
	for node: Node in find_children("*", "AudioStreamPlayer3D"):
		(node as AudioStreamPlayer3D).stop()
