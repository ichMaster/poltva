class_name MasonGuard
extends Enemy
## A guard of the Masons. He sees light and movement and leaves once he is wounded. He does not
## hear.
##
## He goes on foot. When the water is about to rise over his places he goes up to the high
## ground, stays there while it is up, and comes back when it has fallen. The way there is the
## one over the dry ground from before the rise: in a surge the mesh of the new state does not
## show the passage at all.
##
## When the dam cracks he drops everything and runs for the way out. He attacks nobody any more.
## Once he is there, or she has not seen him for a while, he is gone. A failure before the choice
## brings him back, and he runs again. After the choice he is not there at all.

const EYES_M: float = 1.62
## How fast his head turns at most.
const LOOK_RATE: float = 7.0
## So near to the high ground he is out of the water, even if she stands right there.
const SHELTER_M: float = 1.0
## A place is lost when the water will stand higher above it than this.
const FLOODED_M: float = GuardWay.WADE_M
## How often he makes sure of the way to the high ground, in checks of his senses.
const ESCAPE_CHECKS: int = 5
## He looks again after this time if there was no way, as in the first tick of a level.
const NO_WAY_S: float = 0.2
const FALL_M_S: float = 6.0
## How far above and below his feet he looks for the ground.
const GROUND_ABOVE_M: float = 0.6
const GROUND_BELOW_M: float = 8.0
## He steps aside only to ground that is no more than this below his feet.
const SMALL_STEP_M: float = 0.4
const HEIGHT_M: float = 1.8
const KNEES_M: float = 0.4
## Where there is no room he passes her at this share of guard_apart_m, as she passes him.
const SQUEEZED_SHARE: float = 0.75
## How long he stays bent after a blow.
const STRUCK_S: float = 0.6
## On his flight he is gone when she has not seen him for so long: on the stairs, where he only
## gets farther away from her, and in the zones in which he hunts, where he may still have to
## pass her.
const GONE_FROM_STAIRS_S: float = 1.0
const GONE_FROM_ZONES_S: float = 6.0
## So near to the way out he is gone even if she looks at him.
const GONE_M: float = 1.5

## Where he goes when the water rises over his places. Without it he stays where he is.
@export var high_ground: Marker3D
## The zones in which he follows her, as Zone.number. Without any he follows her everywhere.
@export var hunts_in: Array[int] = []
## Where he runs when the dam has cracked. Without it he only stops hunting, and is gone once she
## does not see him.
@export var way_out: Marker3D

var _began: Transform3D
## The places from the scene. "route" and "refuge" are the high ground while he is up there.
var _own_route: Array[Marker3D] = []
var _own_refuge: Marker3D
## The water has taken his places, or is about to.
var _is_up: bool = false
## He is on the way out of the water, and nothing else counts.
var _leaves: bool = false
var _water_falls: bool = false
## The water has come to rest in this tick, and the map does not show its mesh yet.
var _mesh_is_new: bool = false
var _escape: PackedVector3Array = []
## The way from there to the way out, remembered in the stage that ends with the crack.
var _flight: PackedVector3Array = []
var _checks_until_escape: int = 0

## The dam has cracked.
var _flees: bool = false
var _unseen_s: float = 0.0
var _has_got_away: bool = false
var _is_gone: bool = false

var _way: GuardWay
var _way_goal: Vector3 = NOWHERE
var _way_age_s: float = 0.0
var _sees_her: bool = false
var _look: float = 0.0
var _look_time_s: float = 0.0
var _is_striking: bool = false
var _struck_left_s: float = 0.0
var _was: State = State.IDLE
var _settled_at: Vector3 = NOWHERE
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()

@onready var _body: GuardBody = $Body
@onready var _voice: AudioStreamPlayer3D = $Voice
@onready var _blow: AudioStreamPlayer3D = $Blow
@onready var _steps: AudioStreamPlayer3D = $Steps
@onready var _light: OmniLight3D = $Body/Trunk/LanternArm/Lantern/Light


func _ready() -> void:
	_began = global_transform
	super()
	_ray.collision_mask = SOLID
	_way = GuardWay.new(get_world_3d())
	_own_route = route
	_own_refuge = refuge if refuge != null else high_ground
	refuge = _own_refuge
	state_changed.connect(_on_state_changed)
	strike_began.connect(_on_strike_began)
	strike_fell.connect(_on_strike_fell)
	_body.stepped.connect(_on_stepped)
	QuestState.stage_changed.connect(_on_stage_changed)
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	_take_place_at_once()
	_show_to_others()


## Everything of a tick, so that it counts as time of the enemies.
func _live(delta: float) -> void:
	if _mesh_is_new:
		# The map takes over a change only after the tick. Until then it would lead him over the
		# surface of the water that has gone, past the rungs and into the air.
		_mesh_is_new = false
		NavigationServer3D.map_force_update(get_world_3d().navigation_map)
	var before: Vector3 = global_position
	_struck_left_s = maxf(_struck_left_s - delta, 0.0)
	super(delta)
	if _has_got_away:
		_vanish()
		return
	_settle(delta)
	_look_around(delta)
	_show_to_others()
	var way: Vector3 = global_position - before
	var is_climbing: bool = _way.is_on_rungs()
	var moved_m: float = way.length() if is_climbing else Vector2(way.x, way.z).length()
	if moved_m > BALANCE.guard_run_m_s * delta * 2.0:
		# He was put somewhere else.
		moved_m = 0.0
	_body.show_as(_choose_pose(is_climbing), _look, moved_m, delta)


## Where he sees from, global.
func get_eyes() -> Vector3:
	return global_position + Vector3.UP * EYES_M


## Whether he has fled and is not in the level any more.
func is_gone() -> bool:
	return _is_gone


## The direction he looks in, global and level.
func get_gaze() -> Vector3:
	return (-global_basis.z).rotated(Vector3.UP, _look)


# What a kind decides


func _is_hostile() -> bool:
	return not _flees and not _is_gone


func _sense() -> void:
	var player: Target = Target.find_player(get_tree())
	if _flees:
		_unseen_s = 0.0 if player != null and _is_seen_by(player) else _unseen_s + 1.0 / BALANCE.enemy_sense_hz
		_has_got_away = _is_out_of_her_way()
		return
	_sees_her = player != null and get_state() != State.RETREAT and _can_see(player)
	if _sees_her:
		notice(player.global_position)
	_checks_until_escape -= 1
	if _checks_until_escape <= 0 and _needs_escape():
		_checks_until_escape = ESCAPE_CHECKS
		_look_for_escape()


func _speed_in(of_state: State) -> float:
	match of_state:
		State.IDLE:
			return BALANCE.guard_walk_m_s
		State.SEARCH:
			return BALANCE.guard_search_m_s
		_:
			return BALANCE.guard_run_m_s


## He follows the player only where one can walk. For his own ways he also climbs, and swims
## if nothing else leads there.
func _layers() -> int:
	return LevelNavigation.WALK if _hunts() else LevelNavigation.EVERYTHING


func _can_strike(at: Target, place: Vector3) -> bool:
	if _way.is_on_rungs() or not (_is_striking or _sees_her):
		return false
	var reach: float = BALANCE.guard_reach_m - (0.0 if _is_striking else BALANCE.guard_spare_reach_m)
	return _is_near(place, reach) and _is_in_line(at, place - at.global_position)


func _suffer(from: Vector3, hits_so_far: int) -> void:
	Sounds.play_at(_voice, &"guard_hurt")
	if hits_so_far < BALANCE.guard_hits_to_retreat:
		notice(from)
	elif get_state() != State.RETREAT:
		_body.drop_hammer()
		retreat()


## His wound does not heal.
func _has_recovered() -> bool:
	return false


func _urgent_goal() -> Vector3:
	if _leaves:
		var shelter: Vector3 = _get_shelter().global_position
		if not _is_at(shelter, SHELTER_M) and not (_flees and _is_above_the_water()):
			return shelter
		_leaves = false
		_forget_place()
	return way_out.global_position if _flees and way_out != null else NOWHERE


func _is_at(place: Vector3, distance: float) -> bool:
	var off: Vector3 = place - global_position
	return Vector2(off.x, off.z).length() < distance and absf(off.y) < LevelNavigation.TARGET_REACH_M


## Whether he stands on ground that the water will not reach.
func _is_above_the_water() -> bool:
	return not _way.is_on_rungs() and not _will_flood(global_position)


# Seeing


func _can_see(player: Target) -> bool:
	var way: Vector3 = player.global_position - global_position
	if way.length() > _sight_of(player):
		return false
	var level: Vector3 = Vector3(way.x, 0.0, way.z)
	if absf(get_gaze().signed_angle_to(level, Vector3.UP)) > deg_to_rad(BALANCE.guard_view_deg * 0.5):
		return false
	var rise: float = player.get_middle().y - get_eyes().y
	if absf(atan2(rise, level.length())) > deg_to_rad(BALANCE.guard_view_up_down_deg):
		return false
	return _is_in_line(player)


## How far he sees her as she is now.
func _sight_of(player: Target) -> float:
	if player.lamp_is_on:
		return BALANCE.guard_sees_lamp_m
	var sight_m: float = BALANCE.guard_sees_crouching_m if player.is_crouching else BALANCE.guard_sees_walking_m
	if player.velocity.length() < BALANCE.guard_still_m_s:
		sight_m = BALANCE.guard_sees_still_m
	return minf(sight_m, BALANCE.guard_sees_in_dark_m) if player.is_in_dark else sight_m


## Whether nothing solid is between his eyes and her, or her if she were this far from there.
func _is_in_line(at: Target, aside: Vector3 = Vector3.ZERO) -> bool:
	return _is_free(at.eyes + aside) or _is_free(at.get_middle() + aside)


func _is_free(place: Vector3) -> bool:
	return _is_free_between(get_eyes(), place)


func _is_free_between(from: Vector3, to: Vector3) -> bool:
	_ray.from = from
	_ray.to = to
	return get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


## Whether a place is no farther than this in plan, and on the same floor.
func _is_near(place: Vector3, distance: float) -> bool:
	var off: Vector3 = place - global_position
	return Vector2(off.x, off.z).length() <= distance and absf(off.y) <= BALANCE.guard_reach_up_m


## His eyes follow her while he sees her. Otherwise he looks left and right, so that keeping
## behind him in the open does not help.
func _look_around(delta: float) -> void:
	var wanted: float = 0.0
	if (get_state() == State.SEARCH or get_state() == State.ATTACK) and not _way.is_on_rungs():
		var player: Target = Target.find_player(get_tree())
		if _sees_her and player != null:
			var way: Vector3 = (player.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
			wanted = clampf((-global_basis.z).signed_angle_to(way, Vector3.UP), -deg_to_rad(BALANCE.guard_look_deg), deg_to_rad(BALANCE.guard_look_deg))
			_look_time_s = 0.0
		else:
			_look_time_s += delta
			wanted = deg_to_rad(BALANCE.guard_look_deg) * sin(_look_time_s * TAU / BALANCE.guard_look_s)
	_look = move_toward(_look, wanted, LOOK_RATE * delta)


# Moving


## In place of the way of Enemy: round deep water, upright on rungs, and slower in the water.
## He stops where his blow reaches her, and goes round her if she is in his way.
func _go_to(goal: Vector3, speed: float, delta: float) -> bool:
	_way_age_s += delta
	if not _way.is_on_rungs():
		var player: Target = Target.find_player(get_tree())
		if _stops_before(player):
			_turn_to(player.global_position - global_position, delta)
			return false
		if _needs_new_way(goal):
			_look_for_way(goal)
	var place: Vector3 = _way.go(
		global_position, _speed_in_water(speed) * delta, BALANCE.climb_speed_m_s * delta
	)
	if place != global_position:
		if not _way.is_on_rungs():
			if _keeps_apart() and _crowds_another(place, goal, BALANCE.guard_apart_m):
				# Another guard is there already, so he looks around from where he is, or lets him
				# go first.
				return true
			place = _keep_apart(place)
		global_position = place
		_turn_to(_way.ahead, delta)
	elif not _sees_her and _hunts():
		rotation.y += deg_to_rad(BALANCE.guard_turn_deg_s) * delta
	return _way.is_done() and not _way.is_empty()


func _hunts() -> bool:
	return super() and not _leaves


## Those who flee run one behind the other. In the water everybody goes his own way out, and
## nobody waits.
func _keeps_apart() -> bool:
	return super() or (_flees and not _leaves)


func _stops_before(player: Target) -> bool:
	return player != null and _sees_her and not _leaves \
			and _is_near(player.global_position, BALANCE.guard_reach_m - BALANCE.guard_spare_reach_m)


## The level does not change while the water stands still, so a way stays good until the goal
## moves.
func _needs_new_way(goal: Vector3) -> bool:
	if _leaves and not _way.is_done():
		return false
	if _way_goal == NOWHERE or _way_goal.distance_to(goal) > GOAL_MOVED_M:
		return true
	if _way_age_s < NO_WAY_S:
		return false
	# There was no mesh yet, it led only a part of the way out of the water, or he was pushed.
	return _way.is_empty() or _way.is_done() \
			and (_leaves or _way.get_end().distance_to(global_position) > GOAL_MOVED_M)


func _forget_place() -> void:
	_way.forget()
	_way_goal = NOWHERE


func _look_for_way(goal: Vector3) -> void:
	_way_goal = goal
	_way_age_s = 0.0
	if _hunts() and not _follows_to(goal):
		_way.forget()
		return
	var path: PackedVector3Array = []
	for layers: int in [LevelNavigation.WALK, LevelNavigation.WALK | LevelNavigation.CLIMB, LevelNavigation.EVERYTHING]:
		if layers & ~_layers():
			break
		var found: PackedVector3Array = _way.search(global_position, goal, layers)
		if not found.is_empty():
			path = found
		if GuardWay.reaches(path, goal):
			break
	# He looks for somebody only at the edge of deep water, and does not go in at all while
	# the water is up.
	var follows: bool = _layers() == LevelNavigation.WALK
	var wades: bool = not follows or (get_state() == State.ATTACK and not _is_up)
	_way.take(path, global_position, _get_coming_water(), wades)


## Passages between two zones belong to none, and there he goes on.
func _follows_to(place: Vector3) -> bool:
	return hunts_in.is_empty() or Zone.number_at(get_tree(), place) in hunts_in + ([0] as Array[int])


func _speed_in_water(speed: float) -> float:
	var depth: float = WaterSystem.get_height_at(global_position) - global_position.y
	var share: float = clampf(inverse_lerp(BALANCE.wade_from_m, BALANCE.swim_from_m, depth), 0.0, 1.0)
	return lerpf(speed, minf(speed, BALANCE.wade_speed_m_s), share)


## If the player stands in his way he goes round her, on the side on which he already is if there
## is ground, and otherwise on the other one. In a doorway he squeezes past.
func _keep_apart(place: Vector3) -> Vector3:
	var player: Target = Target.find_player(get_tree())
	if player == null or absf(player.global_position.y - place.y) > BALANCE.guard_reach_up_m:
		return place
	var hers: Vector3 = Vector3(player.global_position.x, place.y, player.global_position.z)
	var off: Vector3 = place - hers
	var step: Vector3 = place - global_position
	if off.length() >= BALANCE.guard_apart_m or off.length() < 0.01 or step.dot(off) >= 0.0:
		return place
	_way.skip(hers, BALANCE.guard_apart_m)
	var end: Vector3 = _way.get_end() - hers
	if Vector2(end.x, end.z).length() < BALANCE.guard_apart_m:
		# She stands where he wants to go.
		return global_position
	var onward: Vector3 = (_way.get_next() - hers) * Vector3(1.0, 0.0, 1.0)
	if onward.length() < BALANCE.guard_apart_m:
		# She stands at the foot of the rungs that he needs.
		return place
	# The two places beside her do not depend on where he is, so he never turns back halfway.
	var side: Vector3 = onward.normalized().cross(Vector3.UP)
	var round_her: Vector3 = Vector3.UP.cross(off.normalized())
	if side.dot(off) < 0.0:
		side = -side
		round_her = -round_her
	for apart: float in [BALANCE.guard_apart_m, BALANCE.guard_apart_m * SQUEEZED_SHARE] as Array[float]:
		for way: float in [1.0, -1.0] as Array[float]:
			if _can_be(hers + side * way * apart):
				var nearer: float = maxf(off.length() - step.length(), apart)
				return hers + (off + round_her * way * step.length()).normalized() * nearer
	return place


## Whether he can be there: near the mesh, and with ground at the height of his feet. The mesh
## alone does not tell, because the surface of deep water has one too. Whoever swims needs no
## ground.
func _can_be(place: Vector3) -> bool:
	var nearest: Vector3 = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, place)
	if Vector2(nearest.x - place.x, nearest.z - place.z).length() >= 0.1:
		return false
	if WaterSystem.get_height_at(global_position) - global_position.y >= BALANCE.swim_from_m - SMALL_STEP_M:
		return true
	_ray.from = place + Vector3.UP * GROUND_ABOVE_M
	_ray.to = place + Vector3.DOWN * SMALL_STEP_M
	return not get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()


## Stands him on the ground, or lets him float if the water is too deep, but with his head
## below the ceiling.
func _settle(delta: float) -> void:
	if _way.is_on_rungs() or global_position == _settled_at:
		return
	var from_y: float = global_position.y + GROUND_ABOVE_M
	var y: float = _find_height(from_y, global_position.y - GROUND_BELOW_M, -INF)
	if y == -INF:
		# Before the first tick of a level rays find no ground.
		return
	var floating_y: float = WaterSystem.get_height_at(global_position) - BALANCE.swim_from_m
	if floating_y > y:
		var up_to: float = minf(floating_y, _find_height(from_y, floating_y + HEIGHT_M, INF) - HEIGHT_M)
		# Behind a low ceiling he comes up, and is not put there.
		y = maxf(y, minf(up_to, global_position.y + FALL_M_S * delta))
	global_position.y = maxf(y, global_position.y - FALL_M_S * delta)
	if global_position.y - y < 0.001:
		_settled_at = global_position


## The height at which something solid is met on the way from one height to another, where he
## is, or "otherwise".
func _find_height(from_y: float, to_y: float, otherwise: float) -> float:
	_ray.from = Vector3(global_position.x, from_y, global_position.z)
	_ray.to = Vector3(global_position.x, to_y, global_position.z)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
	return otherwise if hit.is_empty() else (hit["position"] as Vector3).y


# Water


## The height above which he is safe for as long as the water state stays.
func _get_coming_water() -> float:
	return maxf(WaterSystem.get_height(), WaterSystem.get_goal())


func _will_flood(place: Vector3) -> bool:
	return _get_coming_water() - place.y > FLOODED_M


func _get_shelter() -> Marker3D:
	return refuge if get_state() == State.RETREAT else high_ground


## The water goes on for some ticks after the level has left the tree, before it is freed.
func _on_water_state_changed(state: WaterSystem.State) -> void:
	if not is_inside_tree() or _is_gone:
		return
	_water_falls = WaterSystem.level_of(state) < WaterSystem.get_height()
	if not WaterSystem.is_moving():
		_mesh_is_new = true
		if _flees:
			# The flood has rushed up behind the door while he runs before her: he runs on.
			_find_way_again()
		else:
			_take_place_at_once()
	elif not _water_falls:
		_leave_if_it_floods()
		_find_way_again()


## The mesh of the lower water is there only when it has come to rest.
func _on_water_level_changed(_height: float) -> void:
	if not is_inside_tree() or _is_gone:
		return
	_settled_at = NOWHERE
	if _water_falls and not WaterSystem.is_moving():
		_water_falls = false
		_mesh_is_new = true
		if _is_up:
			_choose_places()
		_find_way_again()


## The mesh is another one now.
func _find_way_again() -> void:
	if not _leaves:
		_way_goal = NOWHERE


func _choose_places() -> void:
	var is_lost: bool = _will_flood(_began.origin) if _own_route.is_empty() else _own_route.any(
		func(place: Marker3D) -> bool: return _will_flood(place.global_position)
	)
	_is_up = high_ground != null and is_lost
	_use_places()


func _use_places() -> void:
	var up_there: Array[Marker3D] = [high_ground]
	route = up_there if _is_up else _own_route
	refuge = high_ground if _is_up and _will_flood(_own_refuge.global_position) else _own_refuge


func _leave_if_it_floods() -> void:
	if high_ground == null:
		return
	var was_up: bool = _is_up
	_choose_places()
	var floods_here: bool = _will_flood(global_position)
	_is_up = _is_up or was_up or floods_here
	_use_places()
	if not _is_up or _leaves:
		return
	if get_state() == State.RETREAT and refuge == _own_refuge and (not floods_here or _is_on_the_way_to(refuge)):
		_leaves = floods_here
	else:
		if get_state() == State.RETREAT:
			# He was wounded just now, and the mesh does not show him the way any more.
			refuge = high_ground
		_leaves = true
		if _way.is_on_rungs():
			_way.climb_back_up()
		elif _way.take(_escape, global_position, WaterSystem.get_height(), true):
			_way_goal = high_ground.global_position
		else:
			_way_goal = NOWHERE
	_is_striking = _is_striking and not _leaves


func _is_on_the_way_to(place: Marker3D) -> bool:
	return _way_goal == place.global_position and not _way.is_empty() \
			and _way.get_end().distance_to(_way_goal) <= LevelNavigation.TARGET_REACH_M


## Whether the water could still come to him. Once wounded he stays in his refuge for good.
func _needs_escape() -> bool:
	var is_above_all: bool = BALANCE.water_level_surge_m - global_position.y <= FLOODED_M
	return not _is_up and not _way.is_on_rungs() and not (get_state() == State.RETREAT and is_above_all)


## Keeps the ways out of the water in mind while the mesh still shows them.
func _look_for_escape() -> void:
	if high_ground != null:
		_escape = _find_escape_to(high_ground.global_position, _escape)
	if way_out != null and QuestState.get_stage() >= QuestState.LAST_STAGE - 1:
		_flight = _find_escape_to(way_out.global_position, _flight)


## The way that he knew before if there is none now.
func _find_escape_to(place: Vector3, known: PackedVector3Array) -> PackedVector3Array:
	for layers: int in [LevelNavigation.WALK | LevelNavigation.CLIMB, LevelNavigation.EVERYTHING]:
		var path: PackedVector3Array = _way.search(global_position, place, layers)
		if GuardWay.reaches(path, place):
			return path
	return known


## The water was put to its level without a transition, and so is he.
func _take_place_at_once() -> void:
	if high_ground == null:
		return
	var was_up: bool = _is_up
	_choose_places()
	_leaves = false
	var place: Transform3D = _began
	if get_state() == State.RETREAT:
		if not _will_flood(global_position):
			return
		place = refuge.global_transform
	elif _is_up:
		place = high_ground.global_transform
	elif not was_up and not _will_flood(global_position):
		return
	_stand_at(place)


func _stand_at(place: Transform3D) -> void:
	global_position = place.origin
	rotation = Vector3(0.0, place.basis.get_euler().y, 0.0)
	_forget_place()
	_escape = PackedVector3Array()
	_flight = PackedVector3Array()
	_checks_until_escape = 0
	reset_physics_interpolation()


func _on_checkpoint_restored(stage: int, place: Transform3D) -> void:
	var has_fled: bool = _flees or _is_gone
	if has_fled:
		_come_back()
	super(stage, place)
	if get_state() != State.RETREAT:
		_sees_her = false
		_leaves = false
		_forget_place()
	_take_place_at_once()
	if is_dead():
		return
	if has_fled and get_state() == State.RETREAT:
		# The wounded one begins where he was before the dam cracked.
		_stand_at(refuge.global_transform)
	if not QuestState.get_choice().is_empty():
		_vanish()
	elif stage == QuestState.LAST_STAGE:
		_get_ready_to_flee_at_once()


# The flight


func _on_stage_changed(stage: int) -> void:
	if stage != QuestState.LAST_STAGE or _flees or _is_gone or is_dead():
		return
	_flees = true
	_sees_her = false
	# A mesh shows only 8 lamps, and three lanterns beside those of the stairs would be too many.
	# The flame can still be seen, and no light goes out where he is gone.
	_light.visible = false
	if get_state() != State.RETREAT:
		_enter(State.IDLE)
	# The water has begun to rise a moment ago, and he is on the way to his high ground. That may
	# be the wrong direction.
	if _leaves and not _way.is_on_rungs() \
			and not _way.take(_flight, global_position, WaterSystem.get_height(), true):
		_way.take(_escape, global_position, WaterSystem.get_height(), true)


## The dam cracks right after this, before the map has taken over the mesh of the drought, and
## with the surge that follows the way out of the passage is not on the mesh any more. She has
## seen nobody run yet, so whoever is out of her sight is gone when he looks for the first time.
func _get_ready_to_flee_at_once() -> void:
	NavigationServer3D.map_force_update(get_world_3d().navigation_map)
	_look_for_escape()
	_unseen_s = GONE_FROM_ZONES_S
	# Her own place is up to date only after her next tick.
	_until_sense_s = 1.0 / BALANCE.enemy_sense_hz


func _is_seen_by(player: Target) -> bool:
	for height: float in [EYES_M, HEIGHT_M * 0.5, KNEES_M] as Array[float]:
		if _is_free_between(player.eyes, global_position + Vector3.UP * height):
			return true
	return false


func _is_out_of_her_way() -> bool:
	if way_out != null and _is_at(way_out.global_position, GONE_M):
		return true
	var is_in_zones: bool = Zone.number_at(get_tree(), global_position) in hunts_in
	return _unseen_s >= (GONE_FROM_ZONES_S if is_in_zones else GONE_FROM_STAIRS_S)


## Nobody sees, meets, hits or hears him any more, and nobody finds him among the enemies.
func _vanish() -> void:
	_flees = false
	_has_got_away = false
	_leaves = false
	_is_gone = true
	_forget_place()
	visible = false
	_target.is_active = false
	_target.velocity = Vector3.ZERO
	for sound: AudioStreamPlayer3D in [_voice, _blow, _steps] as Array[AudioStreamPlayer3D]:
		sound.stop()
	remove_from_group(GROUP)
	set_physics_process(false)


func _come_back() -> void:
	_flees = false
	_has_got_away = false
	_unseen_s = 0.0
	_is_gone = false
	_water_falls = false
	_settled_at = NOWHERE
	visible = true
	_light.visible = true
	_target.is_active = true
	add_to_group(GROUP)
	set_physics_process(true)


# What is seen and heard


func _choose_pose(is_climbing: bool) -> GuardBody.Pose:
	if is_climbing:
		return GuardBody.Pose.CLIMBING
	if WaterSystem.get_height_at(global_position) - global_position.y > BALANCE.swim_from_m - 0.01:
		return GuardBody.Pose.SWIMMING
	if get_state() == State.RETREAT:
		return GuardBody.Pose.WOUNDED
	if _leaves or _flees:
		return GuardBody.Pose.HURRYING
	if _is_striking:
		return GuardBody.Pose.WINDUP
	if _struck_left_s > 0.0:
		return GuardBody.Pose.STRUCK
	match get_state():
		State.SEARCH:
			return GuardBody.Pose.SEARCHING
		State.ATTACK:
			return GuardBody.Pose.ATTACKING
		_:
			return GuardBody.Pose.CALM


func _show_to_others() -> void:
	_target.eyes = get_eyes()
	_target.depth_m = maxf(WaterSystem.get_height_at(global_position) - global_position.y, 0.0)


## After an attack he only searches again: that is no new alarm.
func _on_state_changed(state: State) -> void:
	_is_striking = false
	_find_way_again()
	if state == State.ATTACK or (state == State.SEARCH and _was == State.IDLE):
		Sounds.play_at(_voice, &"guard_alert")
	_was = state


func _on_strike_began() -> void:
	_is_striking = true


func _on_strike_fell(_has_struck: bool) -> void:
	_is_striking = false
	_struck_left_s = STRUCK_S
	Sounds.play_at(_blow, &"guard_strike")


func _on_stepped() -> void:
	var is_wading: bool = WaterSystem.get_height_at(global_position) - global_position.y > BALANCE.wade_from_m
	Sounds.play_at(_steps, &"step_water" if is_wading else &"step_stone")
