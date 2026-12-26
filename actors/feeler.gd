class_name Feeler
extends Enemy
## The blind creature with long whiskers. It lives in the water and hunts by sound: it hears a
## noise if it is within the radius of the noise, and nothing while the bell rings.
##
## The origin is the middle of its body, a little below the surface. It rises and falls with the
## water, and it never swims to where the water is shallower than feeler_depth_m. When the water
## falls, it goes to its refuge at once, a pool that stays deep.
##
## In a drought it also comes out. When it hunts her and she is beyond the end of its water, it
## throws itself out and crawls after her over the wet bed, for feeler_crawl_s and no farther than
## feeler_crawl_m from the place where it left the water. Then it goes back and rests. As long as
## it is out, no other one near it comes out. Ground that is higher than feeler_crawl_up_m above the
## water stops it, and so do the boxes of FeelerBounds.
##
## It strikes only in the attack. Whoever keeps still after the first noise is not found. The blow
## is a leap: it rears up, holds its line from feeler_aim_ends_s before the leap on, and throws
## itself along this line. A hit breaks off both. If the blow meets her in the water, the feeler
## clings to her for feeler_hold_s and then bites once more, unless she hits it, gets out of its
## reach, or the bell rings. Meanwhile the others keep away.
##
## Two feelers never strike at the same time. No more of them than its zone allows hunt her at once,
## those nearest to the noise, and in a surge only one of them attacks at all.
##
## The first hit throws it back and makes it flee for a while, and feeler_hits_to_die kill it.
## Those who hear it keep away from her for some seconds. The dead body drifts belly up, then
## sinks and stays on the ground.
##
## What is seen of it is in feeler_body.gd. The one that lives in a drain is in feeler_in_drain.gd.

## It has thrown itself out of the water, or reared up for the first time.
signal came_out
## It is back in the water.
signal got_in
## The wind-up is over, and the body flies at her.
signal leapt

## Where it is and where it wants to go: in its water, after her on the bed, or back.
enum Way { SWIMS, HUNTS_ASHORE, GOES_HOME }

## The middle of the body hangs this far below the surface, and stays this far from the ground
## and from the ceiling of a flooded passage.
const HANGS_M: float = 0.2
const CLEARANCE_M: float = 0.3
## So much deeper hangs one that nobody has seen yet, see waits_for. Where the water is shallow, it
## lies in the silt, with its middle this far below the ground.
const LURKS_M: float = 0.4
const BURIED_M: float = 0.1
## From so far above the middle of the body on nothing of the silt is in the way of a ray.
const SILT_M: float = 0.15
## On the bed the middle of the body is this high above the ground.
const LIES_M: float = 0.1
## How fast it dives, and how far ahead it feels for something that it has to dive under.
const DIVE_M_S: float = 1.5
const FEELS_AHEAD_M: float = 2.0
const DIVES_M: Array[float] = [0.0, 0.6, 1.2, 1.8]
## How fast it falls when it is above the place where it lies or hangs.
const FALLS_M_S: float = 4.0
## The blow comes from here above the water, so the edge of a ledge does not stop it.
const BLOW_FROM_M: float = 0.5
## A leap ends this far before her, so that the head meets her and not the middle of the body. In
## the middle of the leap the body is this much higher, and its ground is felt in steps of this length.
const LEAP_ENDS_BEFORE_M: float = 0.6
const LEAP_UP_M: float = 0.35
const LEAP_STEP_M: float = 0.15
## How fast a hit throws it back.
const THROWN_M_S: float = 5.0
## Ground is looked for this far down, and on the bed from this far above the body.
const DEEPEST_M: float = 12.0
const STEP_UP_M: float = 0.4
const EXACT_M: float = 0.01
## From the edge of its pool it slips straight back into it over this distance.
const SLIPS_M: float = 1.6
## If it has not got home so long after it turned back, something is in the way, and it is put there.
const LOST_S: float = 12.0
## A guard on the bed is no farther than this from the middle of its body.
const GUARD_APART_M: float = 0.9
## The sound of crawling goes on for so long after it has stopped.
const CRAWLS_ON_S: float = 0.15
## The dead body drifts this long and then sinks at this speed.
const DRIFTS_S: float = 15.0
const SINKS_M_S: float = 0.12

## The zone in which it lives, 5 or 6. It decides how many of them hunt her at the same time.
@export_range(5, 6) var zone: int = 5
## Until this one has shown itself nobody has seen a feeler, and this one stays below the surface
## while it is idle, where it hears only what is nearer than feeler_ambush_m. Only rings on the
## water tell of it.
@export var waits_for: Feeler

## The last noise that it has heard since the last sense tick, or NOWHERE, and its radius.
var _heard: Vector3 = NOWHERE
var _heard_radius_m: float = 0.0
## How long it still keeps away, from the bell or because it is hurt.
var _away_left_s: float = 0.0
## How long it still keeps out of her reach, because another one was hurt.
var _careful_left_s: float = 0.0
## The water falls, and it has not come to its refuge yet.
var _is_called_home: bool = false
## How far it dives now, to get under something ahead.
var _dive_m: float = 0.0
var _drifted_s: float = 0.0
## Whether it has been put at the right height after the level was made.
var _is_in_its_water: bool = false
var _ray: PhysicsRayQueryParameters3D

var _way: Way = Way.SWIMS
## Where it left the water, how long it has been out, and how long it has been on the way back.
var _home: Vector3 = NOWHERE
var _out_s: float = 0.0
var _back_s: float = 0.0
## It may go no farther from its water, or no higher.
var _is_at_limit: bool = false
var _rest_left_s: float = 0.0

## Since it last began a blow. The leap: how far it goes, from where and to where.
var _since_strike_s: float = INF
var _leap_m: float = 0.0
var _leap_up_m: float = 0.0
var _lift_m: float = 0.0
var _leap_from: Vector3
var _leap_to: Vector3
## A hit throws it in this direction, so far.
var _thrown: Vector3
var _thrown_left_m: float = 0.0

var _since_crawl_s: float = INF
## From FeelerBounds.
var _keeps_out: Array[AABB] = []
var _spares_her: Array[AABB] = []

@onready var _idle_sound: AudioStreamPlayer3D = $IdleSound
@onready var _voice: AudioStreamPlayer3D = $Voice
@onready var _crawl_sound: AudioStreamPlayer3D = $CrawlSound


func _ready() -> void:
	super()
	_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, SOLID)
	# Whoever begins inside of a wall meets it at once.
	_ray.hit_from_inside = true
	NoiseBus.noise_emitted.connect(_on_noise_emitted)
	QuestState.bell_rang.connect(_on_bell_rang)
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	state_changed.connect(_on_state_changed)
	strike_began.connect(_on_strike_began)
	leapt.connect(_say.bind(&"feeler_strike"))
	came_out.connect(_say.bind(&"feeler_burst"))
	_keeps_out = FeelerBounds.find(get_tree(), FeelerBounds.Kind.KEEPS_OUT)
	_spares_her = FeelerBounds.find(get_tree(), FeelerBounds.Kind.SPARES_HER)
	_crawl_sound.stream = Sounds.of(&"feeler_crawl")
	_idle_sound.stream = Sounds.of(&"feeler_idle")
	if _idle_sound.stream != null:
		# Two of them near each other do not sound alike.
		_idle_sound.play(_random.randf() * _idle_sound.stream.get_length())


func _live(delta: float) -> void:
	if _is_dead:
		_drift(delta)
		return
	if not _is_in_its_water:
		_find_its_water()
	_pass_time(delta)
	var before: Vector3 = global_position
	if _thrown_left_m > 0.0:
		_fly_back(delta)
	else:
		super(delta)
	if _is_dead:
		return
	if _strike != Strike.LEAP:
		_settle(delta)
	_sound_of_crawling(before, delta)


## The first ticks of a level: only when rays find the ground, they also find the ceiling, under which
## it stays in a surge.
func _find_its_water() -> void:
	if _find_ground(global_position) < INF:
		_is_in_its_water = true
		_put_at(global_position)


func _pass_time(delta: float) -> void:
	_away_left_s = maxf(_away_left_s - delta, 0.0)
	_careful_left_s = maxf(_careful_left_s - delta, 0.0)
	_rest_left_s = maxf(_rest_left_s - delta, 0.0)
	_since_strike_s += delta


func die() -> void:
	super()
	_idle_sound.stop()
	_crawl_sound.stop()
	_say(&"feeler_die")


## Where it is and where it wants to go.
func get_way() -> Way:
	return _way


## Whether it has left the water.
func is_ashore() -> bool:
	return _way != Way.SWIMS


## Whether nobody can see it, because it is still in its drain.
func is_hidden() -> bool:
	return false


## Whether it has let her see it. Those who live in a pool do so all the time.
func has_shown_itself() -> bool:
	return true


## Whether it stays below the surface because nobody has seen a feeler yet.
func is_lurking() -> bool:
	return (
		is_instance_valid(waits_for) and _state == State.IDLE and not waits_for.has_shown_itself()
		and WaterSystem.get_state() == WaterSystem.State.DROUGHT
	)


## Whether it is just throwing itself out of the water.
func is_bursting() -> bool:
	return _way == Way.HUNTS_ASHORE and _out_s < BALANCE.feeler_burst_s


## Whether it has reared up before her without attacking.
func is_rearing_up() -> bool:
	return false


## How much higher than on the ground or in the water it is, while it leaps.
func get_lift() -> float:
	return _lift_m


## How high the middle of its body would lie or float at this place.
func get_height_at(place: Vector3) -> float:
	return _get_lying_height(place)


## Whether it would hear a noise from this place.
func would_hear(place: Vector3, radius: float) -> bool:
	# So the first one that she meets is the one that warns her.
	if is_lurking():
		return false
	# Crouched steps are as quiet for a feeler as for everybody.
	var hears_m: float = radius * (BALANCE.feeler_hears_share if radius > BALANCE.crouch_noise_radius_m else 1.0)
	return global_position.distance_to(place) <= hears_m and not FeelerBounds.holds(_spares_her, place)


## Another one was hurt: it breaks off and keeps out of her reach for a while.
func be_careful() -> void:
	_careful_left_s = BALANCE.feeler_careful_s
	if _strike == Strike.WINDUP:
		_strike = Strike.NONE


# What a feeler decides


func _sense() -> void:
	if _heard != NOWHERE:
		if _hunts() or not _leaves_it_to_others():
			notice(_heard)
		_heard = NOWHERE
	if _way == Way.SWIMS:
		_dive_m = _feel_ahead()
		_leave_dry_ground()


## If a leap is broken off in the air over the bed, by the bell or a hit, it crawls back from there.
func _enter(state: State) -> void:
	var was_leaping: bool = _strike == Strike.LEAP
	super(state)
	if not was_leaping:
		return
	_lift_m = 0.0
	if _way == Way.SWIMS and not _is_deep(global_position):
		_leave_water(Way.GOES_HOME, _leap_from)


func _speed_in(of_state: State) -> float:
	if is_bursting():
		return BALANCE.feeler_burst_m_s
	if _way != Way.SWIMS:
		return BALANCE.feeler_crawl_m_s
	match of_state:
		State.IDLE:
			return BALANCE.feeler_swim_m_s
		State.SEARCH:
			return BALANCE.feeler_search_m_s
		_:
			return BALANCE.feeler_chase_m_s


func _layers() -> int:
	return LevelNavigation.DEEP if _way == Way.SWIMS else LevelNavigation.WALK


## In high water only one of them attacks, and the others look for her.
func _may_attack() -> bool:
	return not _is_high_water_at(global_position) or not _find_others().any(
		func(other: Feeler) -> bool: return other.get_state() == State.ATTACK)


func _suffer(from: Vector3, hits_so_far: int) -> void:
	for other: Feeler in _find_others():
		if other.global_position.distance_to(global_position) <= BALANCE.feeler_careful_m:
			other.be_careful()
	if hits_so_far >= BALANCE.feeler_hits_to_die:
		die()
		return
	_say(&"feeler_hurt")
	_keep_away(BALANCE.feeler_flee_s)
	_thrown = (global_position - from).slide(Vector3.UP).normalized()
	_thrown_left_m = BALANCE.feeler_thrown_back_m


func _has_recovered() -> bool:
	return _away_left_s <= 0.0


func _urgent_goal() -> Vector3:
	if _way != Way.SWIMS:
		return NOWHERE
	if _is_called_home and _is_at_end_of_way() and _path_goal.distance_to(_get_refuge()) < GOAL_MOVED_M:
		_is_called_home = false
	return _get_refuge() if _is_called_home else NOWHERE


## The mesh says nothing about the height, see _get_free_height().
func _height_at(_place: Vector3) -> float:
	return global_position.y


func _may_go(place: Vector3) -> bool:
	if _way != Way.SWIMS:
		return _may_crawl(place)
	if FeelerBounds.holds(_keeps_out, place):
		return false
	# In its refuge it already keeps to what will be deep enough once the water has fallen.
	var level: float = WaterSystem.get_height_at(place) if _is_called_home else _get_lasting_level(place)
	var depth: float = _get_depth(place, level)
	if depth < BALANCE.feeler_depth_m and depth <= _get_depth(global_position, level):
		return false
	return not _hunts() or not _crowds_another(place, _path_goal, BALANCE.feeler_apart_m)


## Those on their way home let each other pass.
func _hunts() -> bool:
	return super() and not _is_called_home


## The one from the drain is a feeler too.
func _is_of_my_kind(other: Enemy) -> bool:
	return other is Feeler


## Whether as many as may hunt her at once do so already, or are nearer to the noise.
func _leaves_it_to_others() -> bool:
	var most: int = BALANCE.feelers_hunt_in_passage if zone == 5 else BALANCE.feelers_hunt_in_sluice
	var distance: float = global_position.distance_to(_heard)
	return _find_others().filter(func(other: Feeler) -> bool:
		return other._hunts() or (
			other.get_state() == State.IDLE and other.would_hear(_heard, _heard_radius_m)
			and other.global_position.distance_to(_heard) < distance
		)).size() >= most


func _find_others() -> Array[Feeler]:
	var others: Array[Feeler] = []
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: Feeler = node as Feeler
		if other != null and other != self and not other.is_dead():
			others.append(other)
	return others


# The blow


func _may_strike() -> bool:
	return _careful_left_s <= 0.0 and not _find_others().any(func(other: Feeler) -> bool:
		return other._since_strike_s < BALANCE.feeler_strikes_apart_s or other.get_strike() == Strike.HOLD)


## Then the others make room, so that they do not lie across each other.
func _another_holds_her() -> bool:
	return _find_others().any(func(other: Feeler) -> bool: return other.get_strike() == Strike.HOLD)


func _strike_takes_s() -> float:
	return BALANCE.enemy_windup_s + BALANCE.feeler_leap_s


## Whether a leap that begins here would reach her at this place.
func _can_strike(at: Target, place: Vector3) -> bool:
	var way: Vector3 = (place - global_position).slide(Vector3.UP)
	var distance: float = way.length()
	if distance > BALANCE.feeler_leap_m + BALANCE.feeler_reach_m - BALANCE.feeler_spare_reach_m:
		return false
	if not _is_in_reach(at, place):
		return false
	var landing: Vector3 = _find_landing(way.normalized(), distance - LEAP_ENDS_BEFORE_M)
	return (place - landing).slide(Vector3.UP).length() <= BALANCE.feeler_reach_m


## Whether she is low enough at this place, not where feelers spare her, and with nothing solid
## between them.
func _is_in_reach(at: Target, place: Vector3) -> bool:
	var reach_up_m: float = BALANCE.feeler_surge_reach_up_m if _is_high_water_at(global_position) else BALANCE.feeler_reach_up_m
	if place.y > WaterSystem.get_height_at(global_position) + reach_up_m:
		return false
	if FeelerBounds.holds(_spares_her, at.global_position) or FeelerBounds.holds(_spares_her, place):
		return false
	return _cast(_get_blow_from(), at.get_middle() + place - at.global_position).is_empty()


## Above the edge of a ledge, but below the ceiling.
func _get_blow_from() -> Vector3:
	var from: Vector3 = global_position
	from.y = maxf(from.y, WaterSystem.get_height_at(from) + BLOW_FROM_M)
	var ceiling: Dictionary = _cast(global_position + Vector3.UP * SILT_M, from)
	if not ceiling.is_empty():
		from.y = (ceiling["position"] as Vector3).y - 0.05
	return from


## Turns to where she will be when the blow falls. The last moments before the leap it holds its
## line, so whoever steps aside then is missed.
func _aim(player: Target, delta: float) -> void:
	if _strike_left_s < BALANCE.feeler_aim_ends_s:
		return
	var she_goes: Vector3 = player.velocity.slide(Vector3.UP) * (_strike_left_s + BALANCE.feeler_leap_s)
	var way: Vector3 = (player.global_position + she_goes - global_position).slide(Vector3.UP)
	_leap_m = way.length() - LEAP_ENDS_BEFORE_M
	_turn_to(way, delta)


func _go_on_with_strike(player: Target) -> void:
	if _strike == Strike.WINDUP:
		_strike = Strike.LEAP
		_strike_left_s = BALANCE.feeler_leap_s
		_leap_from = global_position
		_leap_to = _find_landing(-global_basis.z, _leap_m)
		_leap_up_m = LEAP_UP_M if _cast(global_position, global_position + Vector3.UP * LEAP_UP_M * 2.0).is_empty() else 0.0
		_lift_m = 0.0
		leapt.emit()
		return
	if _strike == Strike.LEAP:
		global_position = _leap_to
		_lift_m = 0.0
		if _way == Way.SWIMS and not _is_deep(_leap_to):
			# From the bed it goes on after her, if it may.
			_leave_water(Way.HUNTS_ASHORE if _may_come_out() else Way.GOES_HOME, _leap_from)
	elif _strike == Strike.HOLD:
		_bite(player)
		return
	var holds_her: bool = _strike == Strike.LEAP and player != null and _has_met(player) and _can_hold(player)
	super(player)
	# The blow may have been the last one that she could take.
	if holds_her and _strike == Strike.RECOVER and player.is_active:
		_strike = Strike.HOLD
		_strike_left_s = BALANCE.feeler_hold_s
		_say(&"feeler_hiss")


## Whether it can cling to her here: only in the water, and no longer than she is in its reach.
func _can_hold(player: Target) -> bool:
	return (
		player.is_active
		and WaterSystem.get_height_at(player.global_position) - player.global_position.y > BALANCE.wade_from_m
		and (player.global_position - global_position).slide(Vector3.UP).length() <= BALANCE.feeler_reach_m
		and _is_in_reach(player, player.global_position)
	)


func _bite(player: Target) -> void:
	_strike = Strike.RECOVER
	_strike_left_s = BALANCE.enemy_recover_s
	strike_fell.emit(true)
	notice(player.global_position)
	player.hit(global_position)


## Stays before her as well as it can, which is slower than she runs through the water.
func _cling_to(player: Target, delta: float) -> void:
	if player == null or not _can_hold(player):
		_strike = Strike.RECOVER
		_strike_left_s = BALANCE.enemy_recover_s
		return
	var way: Vector3 = (player.global_position - global_position).slide(Vector3.UP)
	var step_m: float = clampf(way.length() - LEAP_ENDS_BEFORE_M, 0.0, BALANCE.feeler_search_m_s * delta)
	var place: Vector3 = global_position + way.normalized() * step_m
	if _may_lie(place) and (_way != Way.SWIMS or _is_deep(place)):
		global_position = place
	_turn_to(way, delta)


func _attack(delta: float) -> void:
	if _strike == Strike.HOLD:
		_cling_to(Target.find_player(get_tree()), delta)
	if _strike == Strike.LEAP:
		var share: float = 1.0 - clampf((_strike_left_s - delta) / BALANCE.feeler_leap_s, 0.0, 1.0)
		_lift_m = _leap_up_m * sin(PI * share)
		global_position = _leap_from.lerp(_leap_to, share) + Vector3.UP * _lift_m
	super(delta)


## The blow meets whoever is before it and near the line of its leap.
func _has_met(player: Target) -> bool:
	var way: Vector3 = (player.global_position - global_position).slide(Vector3.UP)
	var ahead: float = way.dot(-global_basis.z)
	return (
		ahead <= BALANCE.feeler_reach_m and ahead >= -BALANCE.feeler_blow_side_m
		and absf(way.dot(global_basis.x)) <= BALANCE.feeler_blow_side_m
		and _is_in_reach(player, player.global_position)
	)


## Where a leap of this length in this direction ends: before a wall, and where the ground becomes
## too high, as at the edge of the platform.
func _find_landing(direction: Vector3, metres: float) -> Vector3:
	var landing: Vector3 = global_position
	metres = clampf(metres, 0.0, BALANCE.feeler_leap_m)
	if metres > 0.0:
		var from: Vector3 = _get_blow_from()
		var wall: Dictionary = _cast(from, from + direction * (metres + CLEARANCE_M))
		if not wall.is_empty():
			metres = maxf(from.distance_to(wall["position"] as Vector3) - CLEARANCE_M, 0.0)
	# Out of the water it leaps only in a drought.
	var may_land: bool = _way != Way.SWIMS or _is_bed_dry()
	for step: int in ceili(metres / LEAP_STEP_M):
		var next: Vector3 = global_position + direction * minf((step + 1.0) * LEAP_STEP_M, metres)
		if not _may_lie(next) or (not may_land and not _is_deep(next)):
			break
		landing = next
	landing.y = _get_free_height(landing) if _is_deep(landing) else _get_lying_height(landing)
	return landing


func _fly_back(delta: float) -> void:
	var before: Vector3 = global_position
	var step_m: float = minf(THROWN_M_S * delta, _thrown_left_m)
	_thrown_left_m -= step_m
	var place: Vector3 = global_position + _thrown * step_m
	var is_free: bool = _cast(global_position, place + _thrown * CLEARANCE_M).is_empty()
	if is_free and (_may_lie(place) if _way != Way.SWIMS else _may_go(place)):
		global_position = place
	else:
		_thrown_left_m = 0.0
	_target.velocity = (global_position - before) / delta


# On the bed


func _act(delta: float) -> void:
	if _way == Way.SWIMS:
		if _hunts() and _strike == Strike.NONE and (_careful_left_s > 0.0 or _another_holds_her()):
			_go_to(_get_refuge(), BALANCE.feeler_search_m_s, delta)
			return
		super(delta)
		if _state == State.ATTACK and _strike == Strike.NONE and _wants_to_come_out():
			_leave_water(Way.HUNTS_ASHORE, global_position)
			came_out.emit()
		return
	_out_s += delta
	if _strike != Strike.NONE:
		super(delta)
		return
	if _way == Way.HUNTS_ASHORE and _has_to_turn_back():
		_turn_home()
	if _way == Way.HUNTS_ASHORE:
		super(delta)
	else:
		_go_home(delta)


## Only while a drought lasts, not right after the last time, and not while another one is out there:
## in the passage there is no room for two beside each other.
func _may_come_out() -> bool:
	return _rest_left_s <= 0.0 and _careful_left_s <= 0.0 and _is_bed_dry() and not _find_others().any(
		func(other: Feeler) -> bool:
			return other.is_ashore() and other.global_position.distance_to(global_position) < BALANCE.feeler_crawl_m)


func _is_bed_dry() -> bool:
	return (
		WaterSystem.get_state() == WaterSystem.State.DROUGHT and not WaterSystem.is_moving()
		and not _is_in_flood(global_position)
	)


## It has come as near to her as its water leads, and that is not near enough.
func _wants_to_come_out() -> bool:
	if not _may_come_out() or not _is_at_end_of_way():
		return false
	var distance: float = (_last_known - global_position).slide(Vector3.UP).length()
	return (
		distance > BALANCE.feeler_reach_m
		and distance < BALANCE.feeler_crawl_m + BALANCE.feeler_leap_m + BALANCE.feeler_reach_m
	)


func _leave_water(way: Way, home: Vector3) -> void:
	_way = way
	_home = home
	_out_s = 0.0
	_back_s = 0.0
	_dive_m = 0.0
	_is_at_limit = false
	_forget_way()


func _has_to_turn_back() -> bool:
	return (
		_out_s >= BALANCE.feeler_crawl_s or _is_at_limit or _careful_left_s > 0.0
		or not _hunts_ashore_in(_state) or not _is_bed_dry()
	)


func _hunts_ashore_in(state: State) -> bool:
	return state == State.ATTACK


func _turn_home() -> void:
	_way = Way.GOES_HOME
	_back_s = 0.0
	_forget_way()


## Back into the water: straight over the edge if it is near, or else the way round. Whoever stands
## in its way is struck.
func _go_home(delta: float) -> void:
	_back_s += delta
	if _is_home(global_position):
		_get_in()
		return
	if _back_s > LOST_S:
		_put_at(_get_refuge())
		return
	if _state == State.ATTACK and _is_barred() and _begin_strike(Target.find_player(get_tree())):
		return
	var way: Vector3 = (_home - global_position).slide(Vector3.UP)
	var above: Vector3 = Vector3.UP * STEP_UP_M
	if way.length() <= SLIPS_M and _cast(global_position + above, _home + above).is_empty():
		global_position += way.limit_length(_speed_in(_state) * delta)
		_turn_to(way, delta)
		return
	_go_to(_home, _speed_in(_state), delta)


## Whether she stands right before it on its way back.
func _is_barred() -> bool:
	var player: Target = Target.find_player(get_tree())
	if player == null:
		return false
	var way: Vector3 = (player.global_position - global_position).slide(Vector3.UP)
	var home: Vector3 = (_home - global_position).slide(Vector3.UP).normalized()
	return way.length() < BALANCE.feeler_apart_m and way.normalized().dot(home) > IN_THE_WAY


## Whether it can stay at this place.
func _is_home(place: Vector3) -> bool:
	return _is_deep(place)


func _get_in() -> void:
	_way = Way.SWIMS
	_rest_left_s = BALANCE.feeler_rest_s
	_forget_way()
	got_in.emit()


## Whether it may take a step on the bed. If not while it hunts, it is at the end of its way.
func _may_crawl(place: Vector3) -> bool:
	var is_too_far: bool = (
		_way == Way.HUNTS_ASHORE and _home_distance(place) > BALANCE.feeler_crawl_m
		and _home_distance(place) > _home_distance(global_position)
	)
	if is_too_far or not _may_lie(place):
		_is_at_limit = true
		return false
	if _way == Way.GOES_HOME:
		return true
	return not _crowds_another(place, _path_goal, BALANCE.feeler_apart_m) and not _runs_into_guard(place)


func _home_distance(place: Vector3) -> float:
	return (place - _home).slide(Vector3.UP).length()


func _runs_into_guard(place: Vector3) -> bool:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: Enemy = node as Enemy
		if other is Feeler or other.is_dead():
			continue
		var distance: float = other.global_position.distance_to(place)
		if distance < GUARD_APART_M and distance < other.global_position.distance_to(global_position):
			return true
	return false


## Whether it can be here at all: in water, or on ground that is hardly higher than the water.
func _may_lie(place: Vector3) -> bool:
	return (
		_find_bed(place) <= WaterSystem.get_height_at(place) + BALANCE.feeler_crawl_up_m
		and not FeelerBounds.holds(_keeps_out, place)
	)


## Whether it can swim here, also when the water that falls now has come to rest.
func _is_deep(place: Vector3) -> bool:
	return _get_lasting_level(place) - _find_bed(place) >= BALANCE.feeler_depth_m


## Scraping and slapping, as long as it moves over the bed.
func _sound_of_crawling(before: Vector3, delta: float) -> void:
	var is_moving: bool = is_ashore() and global_position.distance_to(before) > 0.2 * BALANCE.feeler_crawl_m_s * delta
	_since_crawl_s = 0.0 if is_moving else _since_crawl_s + delta
	var is_heard: bool = _since_crawl_s < CRAWLS_ON_S
	if is_heard and not _crawl_sound.playing and _crawl_sound.stream != null:
		_crawl_sound.play(_random.randf() * _crawl_sound.stream.get_length())
	elif not is_heard and _crawl_sound.playing:
		_crawl_sound.stop()


# Water


## Whether this place is in the sluice hall and the water there stands higher than in the rest of the
## level, as after the choice. There it does not fall again.
static func _is_in_flood(place: Vector3) -> bool:
	return WaterSystem.get_height_at(place) > WaterSystem.get_height()


static func _is_high_water_at(place: Vector3) -> bool:
	return WaterSystem.get_state() == WaterSystem.State.SURGE or _is_in_flood(place)


## The height of the water here, or the one that it has at the end if it falls now.
static func _get_lasting_level(place: Vector3) -> float:
	var height: float = WaterSystem.get_height_at(place)
	return height if _is_in_flood(place) else minf(height, WaterSystem.level_of(WaterSystem.get_state()))


## Goes up or down to the height at which it hangs in the water or lies on the bed.
func _settle(delta: float) -> void:
	_lift_m = LEAP_UP_M * sin(PI * _out_s / BALANCE.feeler_burst_s) if is_bursting() else 0.0
	var height: float = _get_free_height(global_position) if _way == Way.SWIMS else _get_lying_height(global_position) + _lift_m
	var is_above: bool = _way != Way.SWIMS or global_position.y > WaterSystem.get_height_at(global_position)
	global_position.y = move_toward(global_position.y, height, (FALLS_M_S if is_above else DIVE_M_S) * delta)


## On the ground, or a little below the surface where the water is deeper than that.
func _get_lying_height(place: Vector3) -> float:
	var ground: float = _find_bed(place)
	var afloat: float = WaterSystem.get_height_at(place) - HANGS_M
	return afloat if ground == INF else maxf(ground + LIES_M, afloat)


## The height at which it hangs here: just below the surface, or below the ceiling.
func _get_free_height(place: Vector3) -> float:
	var height: float = WaterSystem.get_height_at(place) - HANGS_M - _dive_m
	if is_lurking():
		var ground: float = _find_bed(place)
		height = maxf(height - LURKS_M, -INF if ground == INF else ground - BURIED_M)
	if height <= place.y:
		return height
	var ceiling: Dictionary = _cast(place + Vector3.UP * SILT_M, Vector3(place.x, height + CLEARANCE_M, place.z))
	if ceiling.is_empty():
		return height
	return minf(height, (ceiling["position"] as Vector3).y - CLEARANCE_M)


## The water over the ground at this place if it stands at this level, or 0 without any ground.
func _get_depth(place: Vector3, level: float) -> float:
	return maxf(level - _find_ground(place), 0.0)


## The height of the ground here, or INF if there is none.
func _find_ground(place: Vector3) -> float:
	var ground: Dictionary = _cast(place, place + Vector3.DOWN * DEEPEST_M)
	return INF if ground.is_empty() else (ground["position"] as Vector3).y


## The same for a place at the height of the body, where the ground may be a little higher than the
## body. INF also inside of something solid.
func _find_bed(place: Vector3) -> float:
	for above: float in [STEP_UP_M, SILT_M] as Array[float]:
		var ground: float = _find_ground(place + Vector3.UP * above)
		# If the ray begins in something solid, that is a wall or a ceiling just above the body.
		if ground < place.y + above - EXACT_M:
			return ground
	return INF


## How far it has to dive to get on in the direction in which it swims: the first depth at which
## nothing is in the way. If there is none, it is a wall, and it stays at the surface.
func _feel_ahead() -> float:
	var ahead: Vector3 = _target.velocity * Vector3(1.0, 0.0, 1.0)
	if ahead.is_zero_approx():
		return 0.0
	var there: Vector3 = global_position + ahead.normalized() * FEELS_AHEAD_M
	for dive: float in DIVES_M:
		there.y = WaterSystem.get_height_at(global_position) - HANGS_M - dive
		if _cast(global_position, there).is_empty():
			return dive
	return 0.0


## The last safeguard, for water that was taken away at once and for a way home that is cut off.
func _leave_dry_ground() -> void:
	var ground: float = _find_ground(global_position)
	# Before the first tick of a level rays find no ground, and that is no reason to go.
	if ground < INF and WaterSystem.get_height_at(global_position) - ground < BALANCE.feeler_depth_m * 0.5:
		_put_at(_get_refuge())


func _put_at(place: Vector3) -> void:
	_way = Way.SWIMS
	_dive_m = 0.0
	global_position = Vector3(place.x, _get_free_height(place), place.z)
	_forget_way()


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	_ray.from = from
	_ray.to = to
	return get_world_3d().direct_space_state.intersect_ray(_ray)


## The water goes on for some ticks after the level has left the tree, before it is freed.
func _on_water_state_changed(state: WaterSystem.State) -> void:
	if not is_inside_tree():
		return
	if _is_dead:
		return
	if WaterSystem.is_moving():
		_is_called_home = WaterSystem.level_of(state) < WaterSystem.get_height() and not _is_in_flood(global_position)
		if _way == Way.HUNTS_ASHORE:
			_turn_home()
		if _state == State.ATTACK and not _may_attack():
			_enter(State.SEARCH)
		return
	_is_called_home = false
	_break_off()
	_leave_dry_ground()
	_put_at(global_position)


# Noise, bell, hits


func _on_noise_emitted(place: Vector3, radius: float, _source: StringName) -> void:
	if would_hear(place, radius):
		_heard = place
		_heard_radius_m = radius


func _on_bell_rang(duration: float) -> void:
	_keep_away(duration)


## Loses the trail and hides in its refuge for so long.
func _keep_away(duration: float) -> void:
	_away_left_s = maxf(_away_left_s, duration)
	_heard = NOWHERE
	_last_known = NOWHERE
	retreat()


func _on_state_changed(state: State) -> void:
	if state == State.SEARCH and _is_contact_new():
		_say(&"feeler_alert")


## Not when it has just lost the player after an attack.
func _is_contact_new() -> bool:
	return _since_contact_s < BALANCE.enemy_lose_s


func _on_strike_began() -> void:
	_since_strike_s = 0.0
	_say(&"feeler_hiss")


## Whatever it was about to do ends here, because it is put somewhere.
func _break_off() -> void:
	_way = Way.SWIMS
	_strike = Strike.NONE
	_thrown_left_m = 0.0
	_lift_m = 0.0


## The bell or a wound keeps it away for a while only, so it begins anew like the others.
func _on_checkpoint_restored(stage: int, place: Transform3D) -> void:
	if not _is_dead:
		_break_off()
	_away_left_s = 0.0
	_careful_left_s = 0.0
	_rest_left_s = 0.0
	_since_strike_s = INF
	_heard = NOWHERE
	_is_called_home = false
	super(stage, place)
	if not _is_dead:
		_leave_dry_ground()
		_put_at(global_position)


## The dead body: at the surface, later on the ground. It lies down where the water has gone.
func _drift(delta: float) -> void:
	_drifted_s += delta
	var lowest: float = _find_ground(global_position) + HANGS_M
	var height: float = _get_free_height(global_position)
	if _drifted_s > DRIFTS_S:
		height = global_position.y - SINKS_M_S * delta
	if height <= lowest and _drifted_s > DRIFTS_S:
		set_physics_process(false)
	elif lowest < INF:
		global_position.y = move_toward(global_position.y, maxf(height, lowest), DIVE_M_S * delta)


func _say(sound: StringName) -> void:
	Sounds.play_at(_voice, sound)
