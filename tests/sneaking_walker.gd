class_name SneakingWalker
extends ScriptedWalker
## Walks a route as a careful player does: as soon as one more step would give her away she
## stops, and she goes on when it is safe again. The routes add the places where she waits.
##
## She knows only what a player can know. A guard counts while nothing stands between her eyes
## and him, and then she also sees which way he looks. A feeler counts as far as it can be
## heard, but not the one in the drain while it is in there: nothing tells of it. While they lurk
## below the surface, rings on the water are all she sees, and she only keeps away from those. In
## water her steps are loud, however slowly she goes. The bell is heard everywhere, and she knows
## for how long it drowns out her steps.

const BALANCE: Balance = preload("res://data/balance.tres")
## Nobody can tell a distance, an angle or a time exactly, so she allows for this much.
const SPARE_M: float = 0.6
const SPARE_DEG: float = 15.0
const SPARE_S: float = 0.5
const SOLID_LAYERS: int = 3
const LOOK_EVERY_S: float = 0.1

## For the opposite test: she walks on, whoever is near.
var never_stops: bool = false
## All attacks that have begun, as "who, when, where she was".
var attacks: PackedStringArray = []
## How often somebody became suspicious, without an attack.
var alarms: PackedStringArray = []
## How long she kept still because of somebody near.
var stopped_s: float = 0.0
## Simulated seconds since the walker was made.
var clock_s: float = 0.0

var _ringing_left_s: float = 0.0
## When she last saw each enemy, by her clock, and where.
var _seen_at_s: Dictionary[Enemy, float] = {}
var _seen_place: Dictionary[Enemy, Vector3] = {}
## When she last saw this enemy look in her direction.
var _faced_at_s: Dictionary[Enemy, float] = {}
var _until_look_s: float = 0.0


func _ready() -> void:
	QuestState.bell_rang.connect(func(duration: float) -> void: _ringing_left_s = duration)
	for enemy: Enemy in find_enemies():
		enemy.state_changed.connect(_on_state_changed.bind(enemy))


func _physics_process(delta: float) -> void:
	clock_s += delta
	_ringing_left_s = maxf(_ringing_left_s - delta, 0.0)
	_until_look_s -= delta
	if _until_look_s <= 0.0:
		_until_look_s += LOOK_EVERY_S
		for enemy: Enemy in find_enemies():
			if sees(enemy):
				_seen_at_s[enemy] = clock_s
				_seen_place[enemy] = enemy.global_position
				if not is_turned_away(enemy):
					_faced_at_s[enemy] = clock_s
	super(delta)


func find_enemies() -> Array[Enemy]:
	var enemies: Array[Enemy] = []
	for node: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemies.append(node as Enemy)
	return enemies


# What she knows


## Whether the bell drowns out her steps for at least so long.
func bell_rings_for(seconds: float) -> bool:
	return _ringing_left_s > seconds


func sees(enemy: Enemy) -> bool:
	var body: Target = enemy.get_node("Target")
	return _is_free(body.eyes) or _is_free(body.get_middle())


## How far off the middle of his view she is, in degrees: 0 if he looks straight at her.
func degrees_off(guard: Enemy) -> float:
	var way: Vector3 = (_player.global_position - guard.global_position) * Vector3(1.0, 0.0, 1.0)
	return rad_to_deg((-guard.global_basis.z).angle_to(way))


func is_turned_away(guard: Enemy) -> bool:
	return degrees_off(guard) > BALANCE.guard_view_deg * 0.5 + SPARE_DEG


## She sees him, and he looks somewhere else.
func sees_him_turned_away(guard: Enemy) -> bool:
	return sees(guard) and is_turned_away(guard)


## She sees that he turned away from her a moment ago, so that it takes a while until he comes
## back.
func has_just_turned_away(guard: Enemy, within_s: float) -> bool:
	return sees_him_turned_away(guard) and _faced_at_s.has(guard) and clock_s - _faced_at_s[guard] < within_s


## How long ago she saw this enemy last. Never seen: INF.
func seconds_unseen(enemy: Enemy) -> float:
	return clock_s - _seen_at_s[enemy] if _seen_at_s.has(enemy) else INF


## Where this enemy was when she saw it last. Never seen: INF.
func last_seen_at(enemy: Enemy) -> Vector3:
	return _seen_place.get(enemy, Vector3.INF)


func distance_to(enemy: Enemy) -> float:
	return enemy.global_position.distance_to(_player.global_position)


## Whether somebody she knows of would notice her if she now moved in a way that is heard at
## the one distance and seen at the other.
func would_be_noticed(heard_m: float, seen_m: float) -> bool:
	return find_enemies().any(_would_notice.bind(heard_m, seen_m))


func would_be_noticed_climbing() -> bool:
	return would_be_noticed(BALANCE.step_noise_radius_m, BALANCE.guard_sees_walking_m)


func _would_notice(enemy: Enemy, heard_m: float, seen_m: float) -> bool:
	if enemy.is_dead():
		return false
	if enemy is Feeler:
		if heard_m > BALANCE.crouch_noise_radius_m:
			heard_m *= BALANCE.feeler_hears_share
		if (enemy as Feeler).is_lurking():
			heard_m = minf(heard_m, BALANCE.feeler_ambush_m)
		return not (enemy as Feeler).is_hidden() and not bell_rings_for(SPARE_S) \
				and distance_to(enemy) < heard_m + SPARE_M
	return distance_to(enemy) < seen_m + SPARE_M and sees(enemy) and not sees_him_turned_away(enemy)


func _is_free(place: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		_player.get_eyes(), place, SOLID_LAYERS
	)
	return _player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# How she moves


func _head_for(point: Vector3, running: bool = false) -> void:
	if never_stops or not _gives_away(running):
		super(point, running)
		return
	_hold([])
	stopped_s += WalkClock.STEP_S
	# Waiting is no lack of progress.
	_progress_at_s = _step_s


func _gives_away(running: bool) -> bool:
	if _player.get_depth() > BALANCE.wade_from_m:
		return would_be_noticed(BALANCE.wade_noise_radius_m, BALANCE.guard_sees_walking_m)
	if _wants_crouch:
		# While she still bends down she does not move yet.
		return _player.is_crouching() \
				and would_be_noticed(BALANCE.crouch_noise_radius_m, BALANCE.guard_sees_crouching_m)
	var heard_m: float = BALANCE.run_noise_radius_m if running else BALANCE.step_noise_radius_m
	return would_be_noticed(heard_m, BALANCE.guard_sees_walking_m)


func _on_state_changed(state: Enemy.State, enemy: Enemy) -> void:
	var what: String = "%s at %.1f s at %.1v, she at %.1v, %s, %.1f m/s" % [
		enemy.name, clock_s, enemy.global_position, _player.global_position,
		"crouched" if _player.is_crouching() else "upright", _player.velocity.length()]
	if state == Enemy.State.ATTACK:
		attacks.append(what)
	elif state == Enemy.State.SEARCH:
		alarms.append(what)
