class_name Feeler
extends Enemy
## The blind creature with long whiskers. It lives in the water and hunts by sound: it hears a
## noise if it is within the radius of the noise, and nothing while the bell rings.
##
## The origin is the middle of its body, a little below the surface. It rises and falls with the
## water, and it never swims to where the water is shallower than feeler_depth_m. When the water
## falls, it goes to its refuge at once, a pool that stays deep.
##
## It strikes only in the attack. Whoever keeps still after the first noise is not found.
## The first hit makes it flee for a while, and feeler_hits_to_die kill it. The body drifts belly
## up, then sinks and stays on the ground.
##
## What is seen of it is in feeler_body.gd.

## The middle of the body hangs this far below the surface, and stays this far from the ground
## and from the ceiling of a flooded passage.
const HANGS_M: float = 0.2
const CLEARANCE_M: float = 0.3
## How fast it dives, and how far ahead it feels for something that it has to dive under.
const DIVE_M_S: float = 1.5
const FEELS_AHEAD_M: float = 2.0
const DIVES_M: Array[float] = [0.0, 0.6, 1.2, 1.8]
## The blow comes from here above the water, so the edge of a ledge does not stop it.
const BLOW_FROM_M: float = 0.5
## Ground is looked for this far down.
const DEEPEST_M: float = 12.0
## The dead body drifts this long and then sinks at this speed.
const DRIFTS_S: float = 15.0
const SINKS_M_S: float = 0.12

## The last noise that it has heard since the last sense tick, or NOWHERE.
var _heard: Vector3 = NOWHERE
## How long it still keeps away, from the bell or because it is hurt.
var _away_left_s: float = 0.0
## The water falls, and it has not come to its refuge yet.
var _is_called_home: bool = false
## How far it dives now, to get under something ahead.
var _dive_m: float = 0.0
var _drifted_s: float = 0.0
var _ray: PhysicsRayQueryParameters3D

@onready var _idle_sound: AudioStreamPlayer3D = $IdleSound
@onready var _voice: AudioStreamPlayer3D = $Voice


func _ready() -> void:
	super()
	_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, SOLID)
	# Whoever begins inside of a wall meets it at once.
	_ray.hit_from_inside = true
	NoiseBus.noise_emitted.connect(_on_noise_emitted)
	QuestState.bell_rang.connect(_on_bell_rang)
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	state_changed.connect(_on_state_changed)
	strike_began.connect(_say.bind(&"feeler_strike"))
	_idle_sound.stream = Sounds.of(&"feeler_idle")
	if _idle_sound.stream != null:
		# Two of them near each other do not sound alike.
		_idle_sound.play(_random.randf() * _idle_sound.stream.get_length())
	global_position.y = _get_free_height(global_position)


func _live(delta: float) -> void:
	if _is_dead:
		_drift(delta)
		return
	_away_left_s = maxf(_away_left_s - delta, 0.0)
	super(delta)
	if not _is_dead:
		global_position.y = move_toward(
			global_position.y, _get_free_height(global_position), DIVE_M_S * delta
		)


func die() -> void:
	super()
	_idle_sound.stop()
	_say(&"feeler_die")


# What a feeler decides


func _sense() -> void:
	if _heard != NOWHERE:
		notice(_heard)
		_heard = NOWHERE
	_dive_m = _feel_ahead()
	_leave_dry_ground()


func _speed_in(of_state: State) -> float:
	match of_state:
		State.IDLE:
			return BALANCE.feeler_swim_m_s
		State.SEARCH:
			return BALANCE.feeler_search_m_s
		_:
			return BALANCE.feeler_chase_m_s


func _layers() -> int:
	return LevelNavigation.DEEP


func _can_strike(at: Target, place: Vector3) -> bool:
	var way: Vector3 = place - global_position
	var water: float = WaterSystem.get_height_at(global_position)
	if Vector2(way.x, way.z).length() > BALANCE.feeler_reach_m:
		return false
	if place.y > water + BALANCE.feeler_reach_up_m:
		return false
	var from: Vector3 = global_position
	from.y = maxf(from.y, water + BLOW_FROM_M)
	var ceiling: Dictionary = _cast(global_position, from)
	if not ceiling.is_empty():
		from.y = (ceiling["position"] as Vector3).y - 0.05
	return _cast(from, at.get_middle() + place - at.global_position).is_empty()


func _suffer(_from: Vector3, hits_so_far: int) -> void:
	if hits_so_far >= BALANCE.feeler_hits_to_die:
		die()
		return
	_say(&"feeler_hurt")
	_keep_away(BALANCE.feeler_flee_s)


func _has_recovered() -> bool:
	return _away_left_s <= 0.0


func _urgent_goal() -> Vector3:
	if _is_called_home and _is_at_end_of_way() and _path_goal.distance_to(_get_refuge()) < GOAL_MOVED_M:
		_is_called_home = false
	return _get_refuge() if _is_called_home else NOWHERE


## The mesh says nothing about the height, see _get_free_height().
func _height_at(_place: Vector3) -> float:
	return global_position.y


func _may_go(place: Vector3) -> bool:
	# In its refuge it already keeps to what will be deep enough once the water has fallen.
	var level: float = WaterSystem.get_height_at(global_position)
	if not _is_called_home:
		level = minf(level, WaterSystem.level_of(WaterSystem.get_state()))
	var depth: float = _get_depth(place, level)
	if depth < BALANCE.feeler_depth_m and depth <= _get_depth(global_position, level):
		return false
	return not _hunts() or not _crowds_another(place, _path_goal, BALANCE.feeler_apart_m)


## Those on their way home let each other pass.
func _hunts() -> bool:
	return super() and not _is_called_home


# Water


## The height at which it hangs here: just below the surface, or below the ceiling.
func _get_free_height(place: Vector3) -> float:
	var height: float = WaterSystem.get_height_at(place) - HANGS_M - _dive_m
	if height <= place.y:
		return height
	var ceiling: Dictionary = _cast(place, Vector3(place.x, height + CLEARANCE_M, place.z))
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
		_is_called_home = WaterSystem.level_of(state) < WaterSystem.get_height()
		return
	_is_called_home = false
	_leave_dry_ground()
	_put_at(global_position)


# Noise, bell, hits


func _on_noise_emitted(place: Vector3, radius: float, _source: StringName) -> void:
	if global_position.distance_to(place) <= radius:
		_heard = place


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


## The bell or a wound keeps it away for a while only, so it begins anew like the others.
func _on_checkpoint_restored(stage: int, place: Transform3D) -> void:
	_away_left_s = 0.0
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
