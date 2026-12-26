class_name CrowdDirector
extends Node3D
## Leads the thirty residents through their cycle of work, meals, trade and sleep, and makes
## them react. What a person does now follows one order: rising water goes before a drawn
## weapon, the weapon before the bell, the bell before water that runs away, and that before the
## routine.
##
## When the canal runs empty everybody falls silent, one after the other, and those near a rail go
## there and look down. That happens each time. What they whisper is said only once in a game, see
## Whispers, and until then they stay at the rails.
##
## Once she has told the truth the lowest tier breaks away. From the choice on they live as in a
## surge, on the two upper tiers, whatever the water does, and nobody goes below the middle one.
##
## CrowdSchedule knows who is where and when, ResidentWalker knows the way, Figure shows the
## body. The director keeps the time and decides. It works in physics steps, like the water and
## the lowest tier, and reports what it costs in a frame as the monitor MONITOR.

const BALANCE: Balance = preload("res://data/balance.tres")
const GROUP: StringName = &"crowd"
const FIGURE_GROUP: StringName = &"figures"
## The named characters, who are led by others.
const CHARACTERS: StringName = &"characters"
const MONITOR: StringName = &"poltva/crowd_usec"
const RESIDENTS: int = CrowdSchedule.RESIDENTS
const RAG: StringName = &"rag"

## Where a bystander is for the others while they are not in the hall, which reaches this far.
const NOWHERE: Vector3 = Vector3(0.0, -100.0, 0.0)
const HALL_M: float = 24.0

# How the people move. None of this changes what the player can do.

## A silhouette changes its pose once in this many steps.
const SILHOUETTE_EVERY: int = 3
## Every resident looks for a drawn weapon once in this many steps.
const LOOK_EVERY: int = 6
## Between somebody's plan and the first step lies a time of up to this.
const LEAVES_WITHIN_S: float = 3.0
const TRY_AGAIN_S: float = 1.0
## People want to be on the way for no more than this share of the time until they must leave
## again. That time is looked up in steps, and only as far as this.
const WALKS_FOR: float = 0.35
const VISIT_STEP_S: float = 10.0
const LONG_VISIT_S: float = 150.0
const GOES_ON_WITHIN_S: float = 1.0
## When a surge begins, those below hurry first, then the lowest tier, then those higher up.
const FLEES_WITHIN_S: PackedFloat32Array = [0.3, 0.6, 1.0]
## After the alarm the life of the surge begins little by little.
const LIVES_ON_WITHIN_S: float = 8.0
## The feet are within this distance of the place.
const AT_PLACE_M: float = 0.2
## Turned to where they want to look, in radians, and nearly so: then they begin what they do
## there, and make the rest of the turn meanwhile.
const TURNED: float = 0.05
const NEARLY_TURNED: float = 0.35
## Turning on the spot takes small steps, as if walking at this speed.
const TURNING_PACE: float = 0.3
## How far behind its curtain a home hides somebody.
const CURTAIN_M: float = 0.9
## Whoever comes out of a home waits until nobody is this near to the door.
const DOOR_ROOM_M: float = 0.6
## Backing away: in steps of this length, in one of these directions from the straight one, and
## this far from others.
const STEP_BACK_M: float = 0.25
const STEPS_BACK: PackedFloat32Array = [0.0, 0.6, -0.6, 1.2, -1.2]
const APART_M: float = 0.6
## How many of the nearest shelters somebody considers.
const SHELTERS_TRIED: int = 3
## A metre up counts like this many along the floor, when the nearest shelter is looked for.
const UP_COUNTS: float = 2.5
## So many people look for a shelter and the way there in one step, because that takes long.
const STARTS_PER_STEP: int = 2
## Helping: from the first to the second moment of the alarm it is seen who falls behind. Some of
## those who still have at least this way before them get help from somebody this near.
const HELP_FROM_S: float = 1.0
const HELP_UNTIL_S: float = 12.0
const HELP_WAY_M: float = 6.0
const HELP_WITHIN_M: float = 5.0
## A metre between the two counts like this many of the way that is left, when pairs are chosen.
const NEAR_COUNTS: float = 10.0
## The helper lets the other one go ahead, by so much, and waits for that no longer than this in
## all, and only where it stays dry for so long.
const HELP_BEHIND_M: float = 0.8
const HELP_PATIENCE_S: float = 8.0
const HELP_DRY_S: float = 6.0
## The arm stays stretched out to somebody who is nearer than the first, up to the second.
const ARM_FOR_M: Vector2 = Vector2(1.8, 2.4)
## Nobody takes a shelter this near to a bystander.
const SHELTER_ROOM_M: float = 0.8
## A helper does not wait nearer than this to the end of a ladder: others come up there.
const LADDER_ROOM_M: float = 1.2
## Water that runs away is noticed first by whoever stands at the edge over it: after the first time,
## and up to so much later by chance, and by the others so much later for each metre from the edge.
const SEES_FALL_AFTER_S: float = 0.2
const SEES_FALL_WITHIN_S: float = 0.7
const SEES_FALL_LATER_S_PER_M: float = 0.45
## Whoever comes out of a home in the first seconds of the fall looks too.
const FALL_IS_NEW_S: float = 10.0
## They listen for so long, at least and at most, before they go to the rail, and give up the way
## there after the last time.
const LISTENS_S: Vector2 = Vector2(0.5, 1.4)
const LONGEST_WAY_S: float = 14.0
## So long they look down. If there have been whispers, they go one after the other within the second
## time after them.
const LOOKS_S: Vector2 = Vector2(16.0, 38.0)
const LINGERS_S: Vector2 = Vector2(2.0, 18.0)
## At the rail they look at the water for so long, then lean over to a neighbour for so long. A
## neighbour is no farther away than this.
const LOOKS_AT_WATER_S: Vector2 = Vector2(2.5, 8.0)
const LEANS_OVER_S: Vector2 = Vector2(2.5, 6.0)
const NEIGHBOUR_M: float = 1.3
## How far they turn from the water to the neighbour: 0 not at all, 1 fully.
const TURNS_TO_NEIGHBOUR: float = 0.7
## In a drought somebody who is no farther from the rail than this stops there now and then, and
## looks down for so long. Of those near the player it is one who is no farther away than the last.
const GLANCES_EVERY_S: Vector2 = Vector2(14.0, 32.0)
const GLANCES_FROM_M: float = 3.0
const GLANCES_S: Vector2 = Vector2(5.0, 9.0)
const GLANCE_IS_SEEN_M: float = 18.0


## Somebody who is not led from here, or a thing that stands in the way. The walker only stands
## where they are, so that people walk around them.
class Bystander:
	var node: Node3D
	var walker: ResidentWalker
	var place: Vector3 = Vector3.INF
	## The position for which the ground was looked up, or INF.
	var seen_at: Vector3 = Vector3.INF

	func _init(who: Node3D, its_walker: ResidentWalker) -> void:
		node = who
		walker = its_walker
		stand_at(NOWHERE)

	func stand_at(point: Vector3) -> void:
		if point != place:
			place = point
			walker.place_at(point)

	func go_away() -> void:
		seen_at = Vector3.INF
		stand_at(NOWHERE)


## What the seller of the rag has at the feet. Not preloaded: see "Loading" in Architecture.md.
@export var rag_offer: PackedScene
@export var random_seed: int = 1893
## The moment of the cycle at which the level begins. In the scene it is the one at which the seller
## of the rag comes to the stall, by data/crowd.json.
@export var begins_at_s: float = 0.0
@export_group("Look")
@export var shortest_m: float = 1.55
@export var tallest_m: float = 1.85
@export var cloth_colors: PackedColorArray = [
	Color(0.27, 0.22, 0.17), Color(0.20, 0.21, 0.22), Color(0.31, 0.26, 0.19), Color(0.19, 0.22, 0.25),
	Color(0.29, 0.18, 0.14), Color(0.23, 0.24, 0.17), Color(0.35, 0.31, 0.25), Color(0.17, 0.15, 0.14),
]

## Tests put others in place of these three before the director comes into the tree.
var schedule: CrowdSchedule
## Gives a new ResidentWalker.
var make_walker: Callable
## Gives the dry places for a water state.
var find_shelters: Callable

var _residents: Array[Resident] = []
## The walkers of all residents, then that of the player, then those of the other bystanders.
var _walkers: Array[ResidentWalker] = []
var _her: Bystander
var _bystanders: Array[Bystander] = []
var _characters: int = 0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _room: CrowdRoom
var _time_s: float = 0.0
var _step: int = 0
## The state whose places people use, see _state_to_live_in().
var _lived: WaterSystem.State = WaterSystem.State.WORKING
var _player: Target
var _bell_left_s: float = 0.0
## So long the fall of the water is still new.
var _fall_is_new_s: float = 0.0
var _until_glance_s: float = GLANCES_EVERY_S.y
## From the beginning of a surge until the water stands, and how long that has been.
var _is_alarm: bool = false
var _alarm_s: float = 0.0
var _helpers: int = 0
## Everybody in the order in which they set out in an alarm, and how many more may in this step.
var _order: Array[Resident] = []
var _starts_left: int = 0
var _shelters: PackedVector3Array = []
## The height of the middle tier, the lowest one that stays when the lowest tier breaks away.
var _middle_y: float = HallLayout.section("tiers")["deck_y"][1]
## Who goes to which shelter, by its number.
var _taken: Dictionary[int, int] = {}
var _rag_offer: RagOffer
var _rag_seller: Resident
var _used_usec: int = 0
var _has_monitor: bool = false

## Null in tests without the scene.
@onready var _whispers: Whispers = get_node_or_null(^"Whispers") as Whispers


func _enter_tree() -> void:
	add_to_group(GROUP)
	if not Performance.has_custom_monitor(MONITOR):
		Performance.add_custom_monitor(MONITOR, get_used_usec)
		_has_monitor = true


func _exit_tree() -> void:
	if _has_monitor:
		Performance.remove_custom_monitor(MONITOR)
		_has_monitor = false


func _ready() -> void:
	_random.seed = random_seed
	if schedule == null:
		schedule = CrowdSchedule.new()
	if not make_walker.is_valid():
		make_walker = func() -> ResidentWalker: return ResidentWalker.new()
	if not find_shelters.is_valid():
		find_shelters = CrowdWays.get_shelters
	_room = CrowdRoom.new(get_world_3d().direct_space_state)
	_populate()
	_add_rag_offer()
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	QuestState.bell_rang.connect(_on_bell_rang)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	QuestState.choice_made.connect(_on_choice_made)
	_listen_for_falls.call_deferred()
	# The lowest tier lifts and is dry as well, but people climb on, away from the water.
	for place: Vector3 in find_shelters.call(WaterSystem.State.SURGE):
		if place.y > _middle_y - 0.5:
			_shelters.append(place)
	CrowdRail.lines()
	set_time_s(begins_at_s)


func _physics_process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	advance(delta)
	count_usec(Time.get_ticks_usec() - started)


func _process(_delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		var from: Vector3 = camera.global_position
		for resident: Resident in _residents:
			if not resident.is_hidden:
				resident.figure.look_from(from)
	count_usec(Time.get_ticks_usec() - started)


func get_residents() -> Array[Resident]:
	return _residents


## Microseconds that the scripts of the crowd have used so far, in frames and in physics steps.
func get_used_usec() -> int:
	return _used_usec


## Adds to them, also what a child of the crowd has used.
func count_usec(usec: int) -> void:
	_used_usec += usec


## Moves everybody by delta seconds. Called every physics step; tests call it directly.
func advance(delta: float) -> void:
	_step += 1
	_time_s = fposmod(_time_s + delta, BALANCE.crowd_cycle_s)
	_bell_left_s -= delta
	_fall_is_new_s -= delta
	_lived = _state_to_live_in()
	if _is_alarm:
		_alarm_s += delta
		if not WaterSystem.is_moving():
			_is_alarm = false
		elif _helpers < BALANCE.alarm_helpers and _alarm_s >= HELP_FROM_S and _alarm_s <= HELP_UNTIL_S and _step % LOOK_EVERY == 0:
			_choose_helper()
	_player = Target.find_player(get_tree())
	_make_way_for_others()
	_look_for_weapon()
	_let_somebody_glance(delta)
	_starts_left = STARTS_PER_STEP
	var is_rising: bool = WaterSystem.is_moving() and WaterSystem.level_of(WaterSystem.get_state()) > WaterSystem.get_height()
	for resident: Resident in _order if _is_alarm else _residents:
		resident.wait_s = maxf(resident.wait_s - delta, 0.0)
		match resident.mood:
			Resident.Mood.ROUTINE:
				_live(resident, delta)
			Resident.Mood.HUSHED:
				_back_away(resident, delta)
			Resident.Mood.WATCHING:
				_watch_water(resident, delta)
			Resident.Mood.LOOKING:
				_look_down(resident, delta)
			_:
				_flee(resident, delta)
		if resident.figure.is_close:
			_move_face(resident, delta)
		resident.sight = Vector3.INF
		resident.body.is_active = not is_rising and _is_in_her_way(resident)
	_turn_heads_to_fall(delta)
	_open_rag_offer()


## The moment of the cycle, in seconds from its beginning.
func get_time_s() -> float:
	return _time_s


## Jumps to a moment of the cycle: everybody is where the schedule wants them then.
func set_time_s(time_s: float) -> void:
	_time_s = fposmod(time_s, BALANCE.crowd_cycle_s)
	_put_everybody_in_place()


# --- The routine ----------------------------------------------------------------------------


func _live(resident: Resident, delta: float) -> void:
	if _bell_left_s > 0.0 and _is_out(resident):
		_begin(resident, Resident.Mood.WATCHING, _random.randf_range(0.0, BALANCE.crowd_notices_within_s))
		_watch_water(resident, delta)
		return
	if _is_time_to_look() and _is_out(resident):
		_begin_to_look(resident, _notices_fall_after_s(resident), LOOKS_S)
		_look_down(resident, delta)
		return
	if (resident.is_speaking or resident.is_listening or _speaks_to_buyer(resident)) and _is_out(resident):
		_speak(resident, delta)
		return
	if _looks_at_fall(resident) and _is_out(resident):
		_stop_for_fall(resident, delta)
		return
	if resident.is_halted:
		resident.is_halted = false
		_set_out_again(resident, 0.0)
	match resident.step:
		Resident.Step.SETTING_OUT:
			_stand(resident, resident.clip, delta)
			if resident.wait_s == 0.0:
				_set_out(resident)
		Resident.Step.WALKING:
			_walk(resident, delta)
			if resident.walker.has_arrived():
				_arrive(resident)
			elif _has_new_plan(resident):
				_set_out(resident)
		Resident.Step.AT_PLACE:
			_keep_to_place(resident, delta)
		Resident.Step.GOING_IN:
			_pass_curtain(resident, delta, 1.0)
		Resident.Step.ASLEEP:
			if _has_new_plan(resident):
				_set_out_again(resident, _random.randf_range(0.0, LEAVES_WITHIN_S))
		Resident.Step.COMING_OUT:
			if _pass_curtain(resident, delta, 0.0):
				_go_to_place(resident)


## Whether the schedule wants this person elsewhere by now. It is asked in turns.
func _has_new_plan(resident: Resident) -> bool:
	return (_step + resident.index) % RESIDENTS == 0 \
			and schedule.place_at(resident.index, _time_s, _lived).id != resident.place.id


## Goes to the place of this moment after a while, also if it is the one where they stand.
func _set_out_again(resident: Resident, after_s: float) -> void:
	resident.step = Resident.Step.SETTING_OUT
	resident.wait_s = after_s


func _set_out(resident: Resident) -> void:
	var place: CrowdSchedule.Place = schedule.place_at(resident.index, _time_s, _lived)
	if resident.behind_curtain > 0.0:
		if place.id == resident.place.id and _sleeps(resident):
			resident.step = Resident.Step.ASLEEP if resident.is_hidden else Resident.Step.GOING_IN
		elif not resident.is_hidden or _is_free(resident.place.position, resident, DOOR_ROOM_M):
			if resident.is_hidden:
				_show_in_door(resident)
			_take(resident, place)
			resident.step = Resident.Step.COMING_OUT
		return
	_take(resident, place)
	_go_to_place(resident)


func _take(resident: Resident, place: CrowdSchedule.Place) -> void:
	resident.place = place
	resident.activity = place.activity
	resident.is_there = false


func _go_to_place(resident: Resident) -> void:
	var way: Vector3 = resident.place.position - resident.walker.position
	# The lowest tier may be lifted.
	if Vector2(way.x, way.z).length() < AT_PLACE_M and absf(way.y) < 1.0:
		_arrive(resident)
	elif resident.walker.go_to(resident.place.position):
		resident.step = Resident.Step.WALKING
		resident.walker.cruise_speed = _pace_to_place(resident)
	else:
		resident.clip = &"idle"
		_set_out_again(resident, TRY_AGAIN_S)


## Everybody has a pace of their own, but whoever has a long way to a short visit walks faster.
func _pace_to_place(resident: Resident) -> float:
	var visit_s: float = 0.0
	while visit_s < LONG_VISIT_S and schedule.place_at(resident.index, _time_s + visit_s, _lived).id == resident.place.id:
		visit_s += VISIT_STEP_S
	var needed: float = _way_left_m(resident) / (maxf(visit_s, VISIT_STEP_S) * WALKS_FOR)
	return clampf(needed, resident.pace, BALANCE.resident_fastest_m_s)


func _arrive(resident: Resident) -> void:
	resident.step = Resident.Step.AT_PLACE
	resident.is_there = true
	if _sleeps(resident):
		resident.home_side = signf(resident.place.position.x)


func _keep_to_place(resident: Resident, delta: float) -> void:
	if not _turn(resident, _direction_of(resident.place.heading) if not _sleeps(resident) else _way_in(resident), delta):
		return
	if _sleeps(resident):
		resident.step = Resident.Step.GOING_IN
		return
	_stand(resident, resident.place.clip, delta)
	if _has_new_plan(resident):
		_set_out_again(resident, _random.randf_range(0.0, LEAVES_WITHIN_S))


## Walks through the curtain of the home: to 1 to go to sleep, to 0 to come out. True at the end.
func _pass_curtain(resident: Resident, delta: float, to: float, pace: float = 0.0) -> bool:
	var speed: float = maxf(pace, resident.pace)
	resident.behind_curtain = move_toward(resident.behind_curtain, to, speed / CURTAIN_M * delta)
	if resident.behind_curtain == 1.0:
		_hide(resident)
	else:
		resident.walker.face(_way_in(resident) * (1.0 if to > 0.0 else -1.0), delta)
		resident.walker.advance(delta, _walkers)
		_place_figure(resident)
		_pose(resident, &"", speed, delta)
	return resident.behind_curtain == to


func _hide(resident: Resident) -> void:
	resident.step = Resident.Step.ASLEEP
	resident.behind_curtain = 1.0
	resident.is_hidden = true
	resident.is_there = true
	resident.figure.visible = false
	_place_figure(resident)
	# Nobody has to walk around somebody who sleeps behind a curtain.
	resident.walker.place_at(resident.place.position + _way_in(resident) * CURTAIN_M, _heading_of(-_way_in(resident)))


## Somebody behind the curtain is about to come out.
func _show_in_door(resident: Resident) -> void:
	resident.is_hidden = false
	resident.figure.visible = true
	resident.clip = &"idle"
	resident.walker.place_at(resident.place.position, _heading_of(-_way_in(resident)))
	_place_figure(resident)


func _speak(resident: Resident, delta: float) -> void:
	if not _halt(resident, delta):
		return
	if _player != null and not _turn(resident, _player.global_position - resident.walker.position, delta):
		return
	_stand(resident, &"idle" if resident.is_listening else &"talk", delta)


# --- The bell -------------------------------------------------------------------------------


func _watch_water(resident: Resident, delta: float) -> void:
	if _bell_left_s <= 0.0:
		_go_on(resident, _random.randf_range(0.0, GOES_ON_WITHIN_S))
	elif resident.wait_s > 0.0:
		_carry_on(resident, delta)
	elif _halt(resident, delta):
		_look_at_water(resident, delta)


func _look_at_water(resident: Resident, delta: float) -> void:
	if resident.looks_to == Vector3.ZERO:
		var feet: Vector3 = resident.walker.position
		resident.looks_to = CrowdRoom.way_to_water(feet)
		resident.clip = &"look" if CrowdRoom.is_at_edge(feet) else &"idle"
	if _turn(resident, resident.looks_to, delta):
		_stand(resident, resident.clip, delta)


# --- Something falls ------------------------------------------------------------------------

## Nodes with the signal fell(place: Vector3). Whoever goes about their routine near by and sees the
## place stops and looks up there for a while.
const FALLS: StringName = &"falls"

var _fall_at: Vector3 = Vector3.INF
var _fall_s: float = INF
var _fall_watchers: Array[Resident] = []


func _listen_for_falls() -> void:
	for node: Node in get_tree().get_nodes_in_group(FALLS):
		node.connect(&"fell", _on_fell)


func _on_fell(place: Vector3) -> void:
	_fall_at = place
	_fall_s = 0.0
	_fall_watchers = _residents.filter(func(resident: Resident) -> bool:
			var feet: Vector3 = resident.walker.position
			return feet.distance_to(place) < BALANCE.fall_seen_m and _is_out(resident) and _room.sees(feet, place))


## Each of them notices it a little later than the one before.
func _looks_at_fall(resident: Resident) -> bool:
	if _fall_s > BALANCE.fall_watched_s:
		return false
	var number: int = _fall_watchers.find(resident)
	return number >= 0 and _fall_s >= BALANCE.crowd_notices_within_s * number / _fall_watchers.size()


func _stop_for_fall(resident: Resident, delta: float) -> void:
	if _halt(resident, delta) and _turn(resident, _fall_at - resident.walker.position, delta):
		_stand(resident, &"idle", delta)


func _turn_heads_to_fall(delta: float) -> void:
	if _fall_s > BALANCE.fall_watched_s:
		return
	_fall_s += delta
	for resident: Resident in _fall_watchers:
		if _looks_at_fall(resident) and resident.mood == Resident.Mood.ROUTINE:
			resident.sight = _fall_at


# --- Water that runs away -------------------------------------------------------------------


## Whether the residents whisper about the water now, or are about to between two whispers.
func is_whispering() -> bool:
	return _whispers != null and _whispers.is_going_on()


## Whether somebody has a free view of a point.
func sees(resident: Resident, point: Vector3) -> bool:
	return _room.sees(resident.walker.position, point)


## Sends somebody who looks at the water along the rail to a place that is nearer to a point. False
## if there is none.
func send_along_rail(resident: Resident, toward: Vector3) -> bool:
	var feet: Vector3 = resident.walker.position
	var place: Vector3 = CrowdRail.find_place(
			Vector3(feet.x, feet.y, toward.z), BALANCE.water_draws_from_m, _taken_at_rail(resident))
	if not place.is_finite() or place.distance_to(toward) > feet.distance_to(toward) - CrowdRail.BESIDE_M:
		return false
	resident.rail = place
	resident.look = Resident.Look.WALKING
	resident.leans_to = -1
	resident.is_halted = true
	resident.way_left_s = LONGEST_WAY_S
	return true


## The canal has begun to run empty, or the whispers about it have not been heard yet.
func _is_time_to_look() -> bool:
	return WaterSystem.get_state() == WaterSystem.State.DROUGHT and not _is_tier_lost() \
			and (_fall_is_new_s > 0.0 or _is_whisper_due())


func _is_whisper_due() -> bool:
	return _whispers != null and _whispers.is_due()


func _notices_fall_after_s(resident: Resident) -> float:
	return SEES_FALL_AFTER_S + CrowdRoom.way_to_edge_m(resident.walker.position) * SEES_FALL_LATER_S_PER_M \
			+ _random.randf_range(0.0, SEES_FALL_WITHIN_S)


func _begin_to_look(resident: Resident, after_s: float, looks_s: Vector2) -> void:
	_begin(resident, Resident.Mood.LOOKING, after_s)
	resident.look = Resident.Look.LISTENING
	resident.rail = Vector3.INF
	resident.looks_left_s = _random.randf_range(looks_s.x, looks_s.y)
	resident.lingers_s = _random.randf_range(LINGERS_S.x, LINGERS_S.y)
	resident.leans_to = -1
	resident.leans_left_s = _random.randf_range(LISTENS_S.x, LISTENS_S.y)


func _look_down(resident: Resident, delta: float) -> void:
	if resident.wait_s > 0.0:
		_carry_on(resident, delta)
		return
	resident.looks_left_s -= delta
	if _is_whisper_due():
		resident.looks_left_s = maxf(resident.looks_left_s, resident.lingers_s)
	if resident.looks_left_s <= 0.0 and not resident.is_speaking:
		_go_on(resident, 0.0)
	elif resident.look == Resident.Look.LISTENING:
		_listen(resident, delta)
	elif resident.look == Resident.Look.WALKING and _bell_left_s <= 0.0:
		_walk_to_rail(resident, delta)
	elif _halt(resident, delta):
		_stand_and_look(resident, delta)


## Stops, turns to the water, and after a moment sets out for the rail if there is one near by.
func _listen(resident: Resident, delta: float) -> void:
	if not _halt(resident, delta):
		return
	_look_at_water(resident, delta)
	resident.leans_left_s -= delta
	if resident.leans_left_s > 0.0 or resident.is_speaking or _starts_left == 0:
		return
	_starts_left -= 1
	resident.look = Resident.Look.STANDING
	resident.leans_left_s = _random.randf_range(LOOKS_AT_WATER_S.x, LOOKS_AT_WATER_S.y)
	var feet: Vector3 = resident.walker.position
	if CrowdRoom.is_at_edge(feet) and not CrowdRoom.is_on_bridge(feet):
		resident.rail = feet
		return
	resident.rail = CrowdRail.find_place(feet, BALANCE.water_draws_from_m, _taken_at_rail(resident))
	if resident.rail.is_finite():
		resident.look = Resident.Look.WALKING
		resident.way_left_s = LONGEST_WAY_S


## Where others stand at the rail or go to.
func _taken_at_rail(own: Resident) -> PackedVector3Array:
	var taken: PackedVector3Array = []
	for other: Resident in _residents:
		if other != own and _is_out(other):
			taken.append(other.rail if other.mood == Resident.Mood.LOOKING and other.rail.is_finite() else other.walker.position)
	for bystander: Bystander in _bystanders + ([_her] as Array[Bystander]):
		taken.append(bystander.place)
	return taken


func _walk_to_rail(resident: Resident, delta: float) -> void:
	if resident.is_halted:
		resident.is_halted = false
		resident.is_there = false
		if not resident.walker.go_to(resident.rail):
			resident.look = Resident.Look.STANDING
			return
		resident.walker.cruise_speed = BALANCE.resident_fastest_m_s
	_walk(resident, delta)
	resident.way_left_s -= delta
	if resident.walker.has_arrived() or resident.way_left_s <= 0.0:
		resident.look = Resident.Look.STANDING


## At the rail they look down, and now and then two who stand side by side put their heads together.
func _stand_and_look(resident: Resident, delta: float) -> void:
	resident.leans_left_s -= delta
	var neighbour: Resident = _residents[resident.leans_to] if resident.leans_to >= 0 else null
	var is_over: bool = neighbour != null and (resident.leans_left_s <= 0.0 and not resident.is_speaking
			or not _stands_beside(resident, neighbour))
	if is_over or _bell_left_s > 0.0:
		resident.leans_to = -1
		resident.leans_left_s = _random.randf_range(LOOKS_AT_WATER_S.x, LOOKS_AT_WATER_S.y)
		resident.looks_to = Vector3.ZERO
		neighbour = null
	elif neighbour == null and (resident.leans_left_s <= 0.0 or resident.is_speaking):
		neighbour = _find_neighbour(resident)
		_lean_over(resident, neighbour)
	if neighbour == null:
		_look_at_water(resident, delta)
		return
	var to_water: Vector3 = CrowdRoom.way_to_water(resident.walker.position)
	var to_neighbour: Vector3 = (neighbour.walker.position - resident.walker.position) * Vector3(1.0, 0.0, 1.0)
	if _turn(resident, to_water.lerp(to_neighbour.normalized(), TURNS_TO_NEIGHBOUR), delta):
		_stand(resident, &"talk" if resident.is_speaking else &"look", delta)


## Both turn to each other, unless the other one leans to somebody already.
func _lean_over(resident: Resident, neighbour: Resident) -> void:
	resident.leans_left_s = _random.randf_range(LEANS_OVER_S.x, LEANS_OVER_S.y)
	if neighbour == null:
		return
	resident.leans_to = neighbour.index
	if neighbour.leans_to < 0:
		neighbour.leans_to = resident.index
		neighbour.leans_left_s = resident.leans_left_s


func _find_neighbour(resident: Resident) -> Resident:
	var nearest: Resident = null
	var least: float = INF
	for other: Resident in _residents:
		if other != resident and _stands_beside(resident, other):
			var way_m: float = resident.walker.position.distance_to(other.walker.position)
			if way_m < least:
				least = way_m
				nearest = other
	return nearest


func _stands_beside(resident: Resident, other: Resident) -> bool:
	return other.has_seen_water() and other.look == Resident.Look.STANDING \
			and resident.walker.position.distance_to(other.walker.position) < NEIGHBOUR_M


## In a drought the people have not forgotten the water: now and then somebody stops and looks down.
func _let_somebody_glance(delta: float) -> void:
	if WaterSystem.get_state() != WaterSystem.State.DROUGHT or WaterSystem.is_moving() or _is_tier_lost():
		return
	_until_glance_s -= delta
	if _until_glance_s > 0.0:
		return
	_until_glance_s = _random.randf_range(GLANCES_EVERY_S.x, GLANCES_EVERY_S.y)
	var near: Array[Resident] = _residents.filter(_can_glance)
	if _player != null:
		var seen: Array[Resident] = near.filter(func(resident: Resident) -> bool:
				return resident.walker.position.distance_to(_player.global_position) < GLANCE_IS_SEEN_M)
		if not seen.is_empty():
			near = seen
	if not near.is_empty():
		_begin_to_look(near[_random.randi_range(0, near.size() - 1)], 0.0, GLANCES_S)


## Whoever sells something to the player stays where she can find them.
func _can_glance(resident: Resident) -> bool:
	return resident.mood == Resident.Mood.ROUTINE and _is_out(resident) and not resident.is_speaking \
			and resident != _rag_seller and not resident.walker.is_on_stairs() and resident.walker.position.y > 0.0 \
			and CrowdRoom.way_to_edge_m(resident.walker.position) < GLANCES_FROM_M


# --- The weapon -----------------------------------------------------------------------------


## Whoever sees a drawn weapon near by is hushed, and stays so while it is there.
func _look_for_weapon() -> void:
	if _player == null or not _player.holds_weapon:
		return
	for index: int in range(_step % LOOK_EVERY, RESIDENTS, LOOK_EVERY):
		var resident: Resident = _residents[index]
		if resident.mood >= Resident.Mood.FLEEING or not _is_out(resident):
			continue
		var feet: Vector3 = resident.walker.position
		var distance: float = feet.distance_to(_player.global_position)
		if distance > BALANCE.hush_radius_m or not _room.sees(feet, _player.eyes):
			continue
		if resident.mood != Resident.Mood.HUSHED:
			_begin(resident, Resident.Mood.HUSHED, _random.randf_range(0.0, BALANCE.crowd_notices_within_s))
			resident.keeps_m = maxf(BALANCE.hush_keeps_m, distance + BALANCE.hush_steps_back_m)
			resident.next_step_s = 0.0
			_silence(resident)
		resident.hush_left_s = BALANCE.hush_lasts_s


func _back_away(resident: Resident, delta: float) -> void:
	resident.hush_left_s -= delta
	if resident.hush_left_s <= 0.0:
		_go_on(resident, _random.randf_range(0.0, GOES_ON_WITHIN_S))
		return
	if resident.wait_s > 0.0:
		_carry_on(resident, delta)
		return
	if not _halt(resident, delta):
		return
	resident.clip = &"idle"
	# Somebody was seen until just now if the fright has not had the time to fade.
	var sees_her: bool = _player != null and resident.hush_left_s > BALANCE.hush_lasts_s - 0.25
	if not sees_her:
		resident.step_back_to = Vector3.INF
		_stand(resident, resident.clip, delta)
		return
	var toward: Vector3 = _player.global_position - resident.walker.position
	toward.y = 0.0
	resident.walker.face(toward, delta)
	var has_turned: bool = absf(angle_difference(resident.walker.heading, _heading_of(toward))) < 1.0
	var speed: float = 0.0
	if has_turned and toward.length() < resident.keeps_m:
		speed = _step_back(resident, -toward.normalized(), delta)
	resident.walker.advance(delta, _walkers)
	_place_figure(resident)
	if has_turned:
		# At a speed of 0 the hands stay up: there is no way back, or it is far enough.
		_pose(resident, &"back_away", speed, delta)
	else:
		_pose(resident, &"", TURNING_PACE, delta)


## Goes on with the step that was begun, or looks for the next one. Returns the speed.
func _step_back(resident: Resident, away: Vector3, delta: float) -> float:
	var from: Vector3 = resident.walker.position
	if not resident.step_back_to.is_finite():
		resident.next_step_s -= delta
		if resident.next_step_s > 0.0:
			return 0.0
		resident.step_back_to = _find_step_back(resident, from, away)
		if not resident.step_back_to.is_finite():
			resident.next_step_s = BALANCE.crowd_notices_within_s
			return 0.0
	var next: Vector3 = from.move_toward(resident.step_back_to, resident.pace * delta)
	if next == resident.step_back_to:
		resident.step_back_to = Vector3.INF
	resident.is_there = false
	resident.walker.place_at(next, resident.walker.heading)
	return resident.pace


func _find_step_back(resident: Resident, from: Vector3, away: Vector3) -> Vector3:
	for turn: float in STEPS_BACK:
		var to: Vector3 = from + away.rotated(Vector3.UP, turn) * STEP_BACK_M
		if _is_free(to, resident, APART_M) and _room.has_room(from, to):
			return to
	return Vector3.INF


# --- Rising water ---------------------------------------------------------------------------


func _sound_alarm() -> void:
	_is_alarm = true
	_alarm_s = 0.0
	_helpers = 0
	_taken.clear()
	var decks: Array = HallLayout.section("tiers")["deck_y"]
	var below: Array[Resident] = []
	for resident: Resident in _residents:
		var y: float = resident.walker.position.y
		if y < float(decks[0]) - 0.5:
			below.append(resident)
		else:
			var group: int = 1 if y < _middle_y - 0.5 else 2
			_begin_to_flee(resident, _random.randf_range(FLEES_WITHIN_S[group - 1], FLEES_WITHIN_S[group]))
	# Whoever has the longest way to a ladder runs at once, the others one after another.
	below.sort_custom(func(one: Resident, other: Resident) -> bool:
			return CrowdRoom.way_to_ladder_m(one.walker.position) > CrowdRoom.way_to_ladder_m(other.walker.position))
	for number: int in below.size():
		_begin_to_flee(below[number], FLEES_WITHIN_S[0] * number / below.size())
	_order = below
	_order.append_array(_residents.filter(func(resident: Resident) -> bool: return resident not in below))


func _begin_to_flee(resident: Resident, after_s: float) -> void:
	_begin(resident, Resident.Mood.FLEEING, after_s)
	resident.is_there = false
	resident.is_fleeing = false
	resident.shelter = -1
	resident.helps = -1
	resident.is_helped = false
	_silence(resident)


func _flee(resident: Resident, delta: float) -> void:
	if not WaterSystem.is_moving() and not (_is_tier_lost() and _is_below(resident)):
		# Whoever is still on the way walks on. Only those who stand wait for a while.
		_go_on(resident, _random.randf_range(0.0, LIVES_ON_WITHIN_S) if resident.walker.has_arrived() else 0.0)
	elif resident.wait_s > 0.0:
		_carry_on(resident, delta)
	elif resident.behind_curtain > 0.0:
		if resident.is_hidden:
			_show_in_door(resident)
		_pass_curtain(resident, delta, 0.0, BALANCE.resident_hurry_m_s)
	elif not resident.is_fleeing or not _has_way(resident):
		if _starts_left == 0:
			_carry_on(resident, delta)
			return
		_starts_left -= 1
		resident.is_fleeing = _run(resident)
		if not resident.is_fleeing:
			resident.wait_s = TRY_AGAIN_S
	elif resident.mood == Resident.Mood.HELPING and _waits_for_other(resident, delta):
		return
	elif not resident.walker.has_arrived():
		_walk(resident, delta)
	elif _is_alarm:
		_look_at_water(resident, delta)
	else:
		# Out of a canal that fills again, and already at the next place.
		_go_on(resident, 0.0)


## Sets out for a dry place. False if there is no way to any.
func _run(resident: Resident) -> bool:
	if not _is_alarm:
		_take(resident, schedule.place_at(resident.index, _time_s, _lived))
		return resident.walker.go_to(resident.place.position, true)
	var best: int = -1
	var best_m: float = INF
	var nearest: Array[int] = _nearest_shelters(resident.walker.position)
	for number: int in nearest:
		if resident.walker.go_to(_shelters[number], true) and _has_way(resident) and _way_left_m(resident) < best_m:
			best = number
			best_m = _way_left_m(resident)
	if best >= 0:
		return _take_shelter(resident, best)
	# No shelter is free: the place where this person will live during the surge is dry as well.
	return resident.walker.go_to(schedule.place_at(resident.index, _time_s, WaterSystem.State.SURGE).position, true)


## A stair or ladder on the way may have been shut by the rising tier.
func _has_way(resident: Resident) -> bool:
	return resident.walker.has_arrived() or _way_left_m(resident) > 0.0


## The walker may have to find the way for this, and has to know the queues at the stairs then.
func _way_left_m(resident: Resident) -> float:
	return resident.walker.get_way_left_m(_walkers)


func _take_shelter(resident: Resident, number: int) -> bool:
	if not resident.walker.go_to(_shelters[number], true):
		return false
	_taken.erase(resident.shelter)
	_taken[number] = resident.index
	resident.shelter = number
	return true


## The free shelters nearest to a point, by the way through the air.
func _nearest_shelters(point: Vector3) -> Array[int]:
	var costs: Dictionary[int, float] = {}
	for number: int in _shelters.size():
		if not _taken.has(number):
			var way: Vector3 = _shelters[number] - point
			costs[number] = Vector2(way.x, way.z).length() + absf(way.y) * UP_COUNTS
	var numbers: Array[int] = costs.keys()
	numbers.sort_custom(func(one: int, other: int) -> bool: return costs[one] < costs[other])
	var nearest: Array[int] = []
	for number: int in numbers:
		if _has_room_at(_shelters[number]):
			nearest.append(number)
			if nearest.size() == SHELTERS_TRIED:
				break
	return nearest


## Whether nothing solid and no character stands in a shelter.
func _has_room_at(shelter: Vector3) -> bool:
	return _room.has_room(shelter, shelter) and not _bystanders.any(func(bystander: Bystander) -> bool:
			return bystander.place.distance_to(shelter) < SHELTER_ROOM_M)


## Finds the pair of which one has a long way before them and the other is near, and lets them go
## on together. Where the water comes nobody can wait, so there it is somebody right behind.
func _choose_helper() -> void:
	var late: Resident = null
	var helper: Resident = null
	var best: float = -INF
	var left_m: Dictionary[Resident, float] = {}
	for resident: Resident in _residents:
		if _can_go_along(resident):
			left_m[resident] = _way_left_m(resident)
	for one: Resident in left_m:
		if left_m[one] < HELP_WAY_M:
			continue
		var is_dry: bool = _stays_dry(one.walker.position)
		for other: Resident in left_m:
			if other == one:
				continue
			var way: Vector3 = other.walker.position - one.walker.position
			if absf(way.y) > 0.5 or way.length() > HELP_WITHIN_M:
				continue
			var ahead_m: float = left_m[one] - left_m[other]
			if ahead_m < -HELP_BEHIND_M if is_dry else ahead_m > 0.0:
				continue
			var worth: float = left_m[one] - way.length() * NEAR_COUNTS
			if worth > best:
				best = worth
				late = one
				helper = other
	if helper == null:
		return
	# Both go the same way, to places beside each other. Whoever is in the water keeps to their way.
	if _stays_dry(helper.walker.position):
		var beside: Array[int] = _nearest_shelters(_shelters[late.shelter])
		if beside.is_empty() or not _take_shelter(helper, beside[0]):
			return
	_helpers += 1
	helper.mood = Resident.Mood.HELPING
	helper.helps = late.index
	late.is_helped = true
	helper.patience_s = HELP_PATIENCE_S
	helper.climbed_out_at = Vector3.INF


## On the way to a shelter, and neither a helper nor helped yet.
func _can_go_along(resident: Resident) -> bool:
	return resident.mood == Resident.Mood.FLEEING and resident.is_fleeing and not resident.is_helped \
			and resident.shelter >= 0 and not resident.is_climbing() and not resident.walker.has_arrived()


## The helper stops where it is dry and stretches out an arm until the other one has passed.
func _waits_for_other(resident: Resident, delta: float) -> bool:
	var other: Resident = _residents[resident.helps]
	var here: Vector3 = resident.walker.position
	if resident.is_climbing():
		resident.climbed_out_at = here
		return false
	var may_wait: bool = resident.patience_s > 0.0 and _stays_dry(here) and not other.walker.has_arrived()
	if resident.is_halted:
		resident.patience_s -= delta
		if not may_wait or _way_left_m(other) < resident.halted_at_m - HELP_BEHIND_M:
			resident.is_halted = false
			resident.is_fleeing = _take_shelter(resident, resident.shelter)
			return true
	elif not may_wait or resident.walker.has_arrived() \
			or _way_left_m(resident) > _way_left_m(other) \
			or here.distance_to(resident.climbed_out_at) < LADDER_ROOM_M:
		return false
	else:
		resident.halted_at_m = _way_left_m(resident)
	if _halt(resident, delta):
		if _turn(resident, other.walker.position - here, delta):
			_stand(resident, &"help", delta)
	return true


## Whether the helper is right behind the other one, to hold an arm at their back.
func _holds_other(resident: Resident) -> bool:
	if resident.mood != Resident.Mood.HELPING:
		return false
	var way: Vector3 = _residents[resident.helps].walker.position - resident.walker.position
	var within_m: float = ARM_FOR_M.y if resident.figure.get_clip() == &"help" else ARM_FOR_M.x
	return absf(way.y) < 0.5 and way.length() < within_m \
			and absf(angle_difference(resident.walker.heading, _heading_of(way))) < 1.0


func _stays_dry(feet: Vector3) -> bool:
	var left_s: float = WaterSystem.get_time_left()
	var rise: float = WaterSystem.level_of(WaterSystem.get_state()) - WaterSystem.get_height()
	return feet.y > WaterSystem.get_height() + rise * minf(HELP_DRY_S / maxf(left_s, 0.01), 1.0)


## The water state whose places are dry now and stay so. While the water rises that is the state
## to which it goes; while it falls, the last one in which everything is still in use that is
## dry already. Without the lowest tier it is the surge for good.
func _state_to_live_in() -> WaterSystem.State:
	if _is_tier_lost():
		return WaterSystem.State.SURGE
	var state: WaterSystem.State = WaterSystem.get_state()
	while state != WaterSystem.State.SURGE and WaterSystem.level_of(state) < WaterSystem.get_height():
		state = (state + 1) as WaterSystem.State
	return state


## Whether the lowest tier has broken away or is about to. Then nobody may be on it.
func _is_tier_lost() -> bool:
	return QuestState.get_choice() == QuestState.TRUTH


## Not on the middle tier yet, or on the last steps to it.
func _is_below(resident: Resident) -> bool:
	return resident.walker.position.y < _middle_y - 0.1


## With the truth nobody has any business below. The surge has driven people up already; whoever is
## still on the way hurries on, also when the water stands.
func _on_choice_made(_choice: StringName) -> void:
	if _is_alarm or not _is_tier_lost():
		return
	for resident: Resident in _residents:
		if _is_below(resident):
			_begin_to_flee(resident, _random.randf_range(0.0, FLEES_WITHIN_S[0]))


func _on_water_state_changed(state: WaterSystem.State) -> void:
	if not WaterSystem.is_moving():
		_put_everybody_in_place()
	elif WaterSystem.level_of(state) < WaterSystem.get_height():
		# Nobody uses a place yet that falls dry now.
		_fall_is_new_s = FALL_IS_NEW_S if state == WaterSystem.State.DROUGHT else 0.0
	elif _lived == WaterSystem.State.SURGE and not _residents.any(_is_below):
		return
	elif state == WaterSystem.State.SURGE:
		_sound_alarm()
	else:
		for resident: Resident in _residents:
			if resident.walker.position.y < WaterSystem.level_of(state):
				_begin_to_flee(resident, _random.randf_range(0.0, FLEES_WITHIN_S[0]))


# --- Others in the way ----------------------------------------------------------------------


## People walk around the player and the characters as around each other. In an alarm they do not
## mind the player: whoever stands at a ladder must not keep the others in the water.
func _make_way_for_others() -> void:
	_follow(_her, _player if not _is_alarm else null)
	var characters: int = get_tree().get_node_count_in_group(CHARACTERS)
	if characters != _characters:
		_characters = characters
		_meet(get_tree().get_nodes_in_group(CHARACTERS))
	for bystander: Bystander in _bystanders:
		_follow(bystander, bystander.node if is_instance_valid(bystander.node) else null)


## Takes in every character and the solid things that they have put beside them.
func _meet(characters: Array[Node]) -> void:
	for bystander: Bystander in _bystanders:
		_walkers.erase(bystander.walker)
	_bystanders.clear()
	for character: Node3D in characters:
		_bystanders.append(_add_bystander(character))
		for thing: StaticBody3D in character.find_children("*", "StaticBody3D", true, false):
			if thing.global_position.distance_to(character.global_position) > APART_M:
				_bystanders.append(_add_bystander(thing))


func _add_bystander(who: Node3D) -> Bystander:
	var bystander: Bystander = Bystander.new(who, make_walker.call())
	_walkers.append(bystander.walker)
	return bystander


## Puts a bystander on the ground under somebody. Whoever is on a ladder keeps its foot, so nobody
## climbs into them. The ground is looked up again only when they have moved. A thing stands on the
## ground, and looking for the ground below it would find the thing itself.
func _follow(bystander: Bystander, who: Node3D) -> void:
	if who == null or absf(who.global_position.z) >= HALL_M:
		bystander.go_away()
		return
	var point: Vector3 = who.global_position
	if point == bystander.seen_at:
		return
	var ground: Vector3 = point if who is StaticBody3D else _room.ground_below(point)
	bystander.seen_at = point if ground.is_finite() else Vector3.INF
	bystander.stand_at(ground if ground.is_finite() else point)


# --- What the moods share -------------------------------------------------------------------


## A reaction begins. After "after_s" the person stops what they are doing.
func _begin(resident: Resident, mood: Resident.Mood, after_s: float) -> void:
	resident.mood = mood
	resident.wait_s = after_s
	resident.is_halted = false
	resident.step_back_to = Vector3.INF
	resident.looks_to = Vector3.ZERO


## The reaction is over: back to the routine after a moment.
func _go_on(resident: Resident, after_s: float) -> void:
	resident.mood = Resident.Mood.ROUTINE
	resident.is_halted = false
	resident.step_back_to = Vector3.INF
	_set_out_again(resident, after_s)


## Until the reaction begins, everybody goes on with what they did.
func _carry_on(resident: Resident, delta: float) -> void:
	if resident.is_hidden:
		return
	if _way_left_m(resident) > 0.0:
		_walk(resident, delta)
	else:
		_stand(resident, resident.clip, delta)


## Lets somebody stop. Whoever is on a stair or ladder goes on to its end, and makes way there
## for those who come after. True once they stand.
func _halt(resident: Resident, delta: float) -> bool:
	if not resident.is_halted:
		resident.is_halted = true
		resident.walker.stop()
	if _way_left_m(resident) == 0.0:
		return true
	_walk(resident, delta)
	return false


## Turns somebody who stands to a direction. True once they look nearly there.
func _turn(resident: Resident, direction: Vector3, delta: float) -> bool:
	var off: float = absf(angle_difference(resident.walker.heading, _heading_of(direction)))
	if off >= TURNED:
		resident.walker.face(direction, delta)
	if off < NEARLY_TURNED:
		return true
	resident.walker.advance(delta, _walkers)
	_place_figure(resident)
	_pose(resident, &"", TURNING_PACE, delta)
	return false


## Breaks off a rumour. The mood is set before that, so Rumours sees why.
func _silence(resident: Resident) -> void:
	if resident.is_speaking:
		VoicePlayer.break_off_rumour()
		resident.is_speaking = false


## Whether the player walks round somebody and not through them. On a ladder or stair and in an
## alarm she does walk through: nobody keeps her or anybody else in the water.
func _is_in_her_way(resident: Resident) -> bool:
	return _is_out(resident) and resident.mood < Resident.Mood.FLEEING and not resident.walker.is_on_stairs()


## Awake and in front of the curtain.
func _is_out(resident: Resident) -> bool:
	return not resident.is_hidden and resident.behind_curtain == 0.0


func _sleeps(resident: Resident) -> bool:
	return resident.activity == Resident.Activity.SLEEP


## Whether nobody else is nearer to a point than this. Whoever sleeps is not in the way.
func _is_free(point: Vector3, own: Resident, distance_m: float) -> bool:
	for other: Resident in _residents:
		if other == own or other.is_hidden:
			continue
		if point.distance_squared_to(other.walker.position) < distance_m * distance_m:
			return false
		if other.step_back_to.is_finite() and point.distance_squared_to(other.step_back_to) < distance_m * distance_m:
			return false
	return true


## The homes are on the outer side of the galleries. The next place may be on the other side of the
## hall, so this asks for the home and not for the place.
func _way_in(resident: Resident) -> Vector3:
	return Vector3(resident.home_side, 0.0, 0.0)


func _heading_of(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


func _direction_of(heading: float) -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func _put_everybody_in_place() -> void:
	_lived = _state_to_live_in()
	_is_alarm = false
	_bell_left_s = 0.0
	_fall_is_new_s = 0.0
	for resident: Resident in _residents:
		resident.mood = Resident.Mood.ROUTINE
		_silence(resident)
		resident.is_halted = false
		resident.step_back_to = Vector3.INF
		resident.wait_s = 0.0
		_take(resident, schedule.place_at(resident.index, _time_s, _lived))
		resident.is_hidden = false
		resident.behind_curtain = 0.0
		resident.figure.visible = true
		resident.walker.place_at(resident.place.position, resident.place.heading)
		_arrive(resident)
		if _sleeps(resident):
			_hide(resident)
		else:
			_stand(resident, resident.place.clip, 0.0)


func _on_bell_rang(duration: float) -> void:
	_bell_left_s = maxf(_bell_left_s, duration)


func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_put_everybody_in_place()


# --- What is seen ---------------------------------------------------------------------------


func _walk(resident: Resident, delta: float) -> void:
	var walker: ResidentWalker = resident.walker
	var from: Vector3 = walker.position
	resident.looks_to = Vector3.ZERO
	walker.advance(delta, _walkers)
	_place_figure(resident)
	if walker.motion == ResidentWalker.Motion.CLIMBING:
		# The figure sees from its places whether that is up or down.
		_pose(resident, &"climb", walker.position.distance_to(from) / delta, delta)
	elif _holds_other(resident):
		_pose(resident, &"help", walker.speed, delta)
	elif resident.mood >= Resident.Mood.FLEEING:
		_pose(resident, &"hurry", walker.speed, delta)
	else:
		_pose(resident, &"", walker.speed, delta)
	resident.clip = &"idle"


func _stand(resident: Resident, clip: StringName, delta: float) -> void:
	if resident.is_hidden:
		return
	resident.clip = clip
	# Whoever stands on the lowest tier rises with it.
	resident.walker.advance(delta, _walkers)
	_place_figure(resident)
	_pose(resident, clip, 0.0, delta)


## Moves the figure to where its walker is, if that has changed.
func _place_figure(resident: Resident) -> void:
	var point: Vector3 = resident.walker.position
	if resident.behind_curtain > 0.0:
		point += _way_in(resident) * CURTAIN_M * resident.behind_curtain
	if point != resident.shown_at or resident.walker.heading != resident.shown_heading:
		resident.shown_at = point
		resident.shown_heading = resident.walker.heading
		resident.figure.place(point, resident.shown_heading)
		resident.body.position = point


## Shows a clip, or walking for &"". Silhouettes change their pose less often.
func _pose(resident: Resident, clip: StringName, speed: float, delta: float) -> void:
	var figure: Figure = resident.figure
	if figure.detail != Figure.Detail.NEAR and delta > 0.0:
		if (_step + resident.index) % SILHOUETTE_EVERY != 0:
			return
		delta *= SILHOUETTE_EVERY
	if clip == &"":
		figure.animate(speed, delta)
	elif speed == 0.0:
		figure.act(clip, delta)
	else:
		figure.animate_as(clip, speed, delta)


## Those right before the camera turn the head to whom they lean over or to what they have a reason to
## look at, and move the mouth when they speak.
func _move_face(resident: Resident, delta: float) -> void:
	var to: Vector3 = resident.sight
	if resident.mood == Resident.Mood.LOOKING and resident.leans_to >= 0:
		to = _residents[resident.leans_to].walker.position + Vector3.UP * CrowdRoom.EYES_M
	resident.figure.watch(to, delta, to.is_finite())
	resident.figure.speak(resident.is_speaking, delta)


# --- Who they are ---------------------------------------------------------------------------


func _populate() -> void:
	var model: FigureModel = FigureModel.shared()
	var builds: PackedStringArray = _choose_builds(model)
	for index: int in RESIDENTS:
		var resident: Resident = Resident.new()
		resident.index = index
		resident.voice = FigureModel.voice_of(builds[index])
		resident.pace = _random.randf_range(BALANCE.resident_slowest_m_s, BALANCE.resident_fastest_m_s)
		resident.walker = make_walker.call()
		resident.walker.cruise_speed = resident.pace
		_add_figure(resident, model, builds[index])
		_residents.append(resident)
		_walkers.append(resident.walker)
	_her = _add_bystander(null)


## All builds in turn, so that every voice is heard from several people. Whoever needs a certain
## voice, like the seller of the rag, changes places with somebody who has it.
func _choose_builds(model: FigureModel) -> PackedStringArray:
	var builds: PackedStringArray = []
	for index: int in RESIDENTS:
		builds.append(model.builds[(index + index / model.builds.size()) % model.builds.size()])
	for index: int in RESIDENTS:
		var voice: StringName = schedule.voice_of(index)
		var other: int = 0
		while voice != &"" and FigureModel.voice_of(builds[index]) != voice and other < RESIDENTS:
			if FigureModel.voice_of(builds[other]) == voice and schedule.voice_of(other) == &"":
				var build: String = builds[index]
				builds[index] = builds[other]
				builds[other] = build
			other += 1
	return builds


func _add_figure(resident: Resident, model: FigureModel, build: String) -> void:
	var tint: Color = cloth_colors[_random.randi_range(0, cloth_colors.size() - 1)]
	tint.a = _random.randf()
	var height_m: float = _random.randf_range(shortest_m, tallest_m)
	resident.figure = Figure.new()
	resident.figure.name = "Figure%02d" % (resident.index + 1)
	add_child(resident.figure)
	resident.figure.dress(model, build, height_m / FigureModel.HEIGHT_M, tint, _random.randf())
	resident.figure.add_to_group(FIGURE_GROUP)
	# Beside the figure and not under it, because a figure is scaled to its height.
	resident.body = Target.new()
	resident.body.name = "Body%02d" % (resident.index + 1)
	resident.body.height_m = height_m
	resident.body.is_active = false
	add_child(resident.body)


# --- The seller of the rag ------------------------------------------------------------------


func _add_rag_offer() -> void:
	var seller: int = schedule.seller_of(RAG)
	if seller < 0:
		return
	_rag_seller = _residents[seller]
	_rag_offer = rag_offer.instantiate()
	_rag_seller.figure.add_child(_rag_offer)


## The rag is sold wherever its seller is awake and at a place, also at a meal, as long as nothing
## makes them look elsewhere.
func _open_rag_offer() -> void:
	if _rag_offer == null:
		return
	_rag_offer.is_open = not _sleeps(_rag_seller) and _rag_seller.is_there and _rag_seller.mood == Resident.Mood.ROUTINE


## The seller turns to her while one of the lines about the purchase sounds.
func _speaks_to_buyer(resident: Resident) -> bool:
	return resident == _rag_seller and _rag_offer.is_speaking()
