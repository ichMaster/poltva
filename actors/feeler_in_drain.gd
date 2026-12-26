class_name FeelerInDrain
extends Feeler
## The feeler that lives in a broken drain at the level of the water, where nobody expects one. It is
## the first that she sees.
##
## In the drain nobody sees or hears it, and it hears nothing. When she comes into wakes_in while a
## drought lasts, it glides out of the mouth below the surface and lies in wait there: rings on the
## quiet water are all that tells of it. Once she is within feeler_ambush_m, but not while the bell
## rings, it rears up out of the water, turns to her and feels about for feeler_ambush_s. In the first moments, feeler_ambush_deaf_s,
## its own splash drowns out her steps, so she can still go back. Whoever is within the reach of its
## whiskers after enemy_notice_s, because she went on or stayed right before it, is attacked at once.
##
## From then on it is a feeler like the others, with its route and its refuge in this water, and it
## never goes back into the drain. Those that have it as their "waits_for" show themselves too.
##
## What another place needs: a Marker3D at the middle of the mouth, whose -z points out into water
## that is at least feeler_depth_m deep for WAITS_AT_M, a FeelerBounds of the kind WAKES around the
## stretch in which she wakes it, some metres long, so that it is out before she is there, a route
## and a refuge in the same water. It may begin anywhere, because it goes into the drain by itself.

enum Stay {
	INSIDE,
	## It glides along the axis of the drain to the place where it waits.
	COMES_OUT,
	LIES_IN_WAIT,
	REARS_UP,
	## As every feeler.
	OUTSIDE,
}

## The middle of the body when it is inside, and where it lies in wait, measured from the mouth.
const INSIDE_M: float = 1.6
const WAITS_AT_M: float = 1.7
## From here on it is as deep as it lies in wait. Up to the mouth it is as high as the mouth.
const BEFORE_MOUTH_M: float = 0.5
## It does not come out into her.
const KEEPS_FROM_HER_M: float = 1.1
const THERE_M: float = 0.05

## The middle of the mouth. The way out is its -z.
@export var mouth: Marker3D
## Whoever is in this box wakes it.
@export var wakes_in: FeelerBounds

var _stay: Stay = Stay.INSIDE
var _has_shown: bool = false
## How long it has been rearing up.
var _shows_s: float = 0.0


func _ready() -> void:
	super()
	_go_inside()


func is_hidden() -> bool:
	return _stay == Stay.INSIDE


func has_shown_itself() -> bool:
	return _has_shown


func is_lurking() -> bool:
	return _stay == Stay.COMES_OUT or _stay == Stay.LIES_IN_WAIT


func is_rearing_up() -> bool:
	return _stay == Stay.REARS_UP


func would_hear(place: Vector3, radius: float) -> bool:
	if _stay != Stay.OUTSIDE and (_stay != Stay.REARS_UP or _shows_s < BALANCE.feeler_ambush_deaf_s):
		return false
	return super(place, radius)


func _live(delta: float) -> void:
	if _is_dead or _stay == Stay.OUTSIDE:
		super(delta)
		return
	_pass_time(delta)
	var before: Vector3 = global_position
	var player: Target = Target.find_player(get_tree())
	match _stay:
		Stay.INSIDE:
			if _is_bed_dry() and player != null and wakes_in.get_box().has_point(player.global_position):
				_leave_drain()
		Stay.COMES_OUT:
			if _follow_axis(player, delta):
				_stay = Stay.LIES_IN_WAIT
		Stay.LIES_IN_WAIT:
			_settle(delta)
			if player != null and not NoiseBus.is_masked() and _plan_distance(player) <= BALANCE.feeler_ambush_m:
				_rear_up()
		Stay.REARS_UP:
			_feel_about(player, delta)
	_target.velocity = (global_position - before) / delta


func _leave_drain() -> void:
	_stay = Stay.COMES_OUT
	visible = true
	_target.is_active = true
	_idle_sound.play()


## Along the axis of the drain, at once if she is near already. True once it is there.
func _follow_axis(player: Target, delta: float) -> bool:
	var out: Vector3 = -mouth.global_basis.z
	var speed: float = BALANCE.feeler_search_m_s
	var to_m: float = WAITS_AT_M
	if player != null:
		if _plan_distance(player) <= BALANCE.feeler_ambush_m:
			speed = BALANCE.feeler_burst_m_s
		var way: Vector3 = (player.global_position - mouth.global_position).slide(Vector3.UP)
		if (way - out * way.dot(out)).length() < KEEPS_FROM_HER_M:
			to_m = clampf(way.dot(out) - KEEPS_FROM_HER_M, BEFORE_MOUTH_M, WAITS_AT_M)
	var out_m: float = move_toward((global_position - mouth.global_position).dot(out), to_m, speed * delta)
	var place: Vector3 = mouth.global_position + out * out_m
	var waits_at_y: float = _get_free_height(Vector3(place.x, WaterSystem.get_height_at(place), place.z))
	place.y = lerpf(mouth.global_position.y, waits_at_y, clampf(out_m / BEFORE_MOUTH_M, 0.0, 1.0))
	global_position = place
	return absf(out_m - to_m) < THERE_M


func _rear_up() -> void:
	_stay = Stay.REARS_UP
	_has_shown = true
	_shows_s = 0.0
	_heard = NOWHERE
	came_out.emit()


func _feel_about(player: Target, delta: float) -> void:
	_shows_s += delta
	_settle(delta)
	if player != null:
		_turn_to(player.global_position - global_position, delta)
		if _shows_s >= BALANCE.enemy_notice_s and not NoiseBus.is_masked() and _touches(player):
			_go_on_outside()
			notice(player.global_position)
			_enter(State.ATTACK)
			return
	if _heard != NOWHERE or _shows_s >= BALANCE.feeler_ambush_s or WaterSystem.is_moving():
		# What it has heard it follows in its next sense tick.
		_go_on_outside()


## Whether its whiskers reach her.
func _touches(player: Target) -> bool:
	return player.is_active and _plan_distance(player) <= BALANCE.feeler_reach_m and _is_in_reach(player, player.global_position)


func _go_on_outside() -> void:
	_stay = Stay.OUTSIDE
	_has_shown = true
	# Here it begins anew after a checkpoint.
	_start = Transform3D(Basis.looking_at(-mouth.global_basis.z), mouth.global_position - mouth.global_basis.z * WAITS_AT_M)
	got_in.emit()


func _go_inside() -> void:
	_stay = Stay.INSIDE
	var out: Vector3 = -mouth.global_basis.z
	global_transform = Transform3D(Basis.looking_at(out), mouth.global_position - out * INSIDE_M)
	_target.is_active = false
	_idle_sound.stop()
	visible = false


func _plan_distance(player: Target) -> float:
	return (player.global_position - global_position).slide(Vector3.UP).length()


## A hit wakes it for good.
func _suffer(from: Vector3, hits_so_far: int) -> void:
	if _stay != Stay.OUTSIDE:
		_go_on_outside()
	super(from, hits_so_far)


## As long as it has not reared up, the bell changes nothing for it.
func _on_bell_rang(duration: float) -> void:
	if _stay == Stay.REARS_UP:
		_go_on_outside()
	if _stay == Stay.OUTSIDE:
		super(duration)


func _on_water_state_changed(state: WaterSystem.State) -> void:
	if not is_inside_tree() or _stay == Stay.INSIDE:
		return
	if _stay != Stay.OUTSIDE:
		_go_on_outside()
	super(state)


func _on_checkpoint_restored(stage: int, place: Transform3D) -> void:
	if _has_shown:
		if _stay != Stay.OUTSIDE:
			_go_on_outside()
		super(stage, place)
	else:
		_go_inside()
