class_name WalkStep
extends RefCounted
## One step of a route for the ScriptedWalker. The static functions make the steps:
##   WalkStep.to(point), run_to(point), crouch_to(point)
##   WalkStep.climb_up(rungs), climb_down(rungs)
##   WalkStep.use(thing), hold(thing, is_done), strike(place, is_done)
##   WalkStep.wait(seconds), wait_until(condition), ride_until(condition)
## The others change a step and return it: WalkStep.to(point).within(20.0).

enum Kind { GO, CLIMB_UP, CLIMB_DOWN, USE, STRIKE, WAIT }
enum Gait { WALK, RUN, CROUCH }

const TOLERANCE_M: float = 0.25
const HEIGHT_TOLERANCE_M: float = 0.6
const WAIT_LIMIT_S: float = 60.0

var kind: Kind
var gait: Gait = Gait.WALK
## Where to go: the place of the feet. For a blow the place that it hits.
var target: Vector3
var tolerance_m: float = TOLERANCE_M
var height_tolerance_m: float = HEIGHT_TOLERANCE_M
var rungs: Rungs
var thing: Interactable
## Ends a step that waits, or that keeps E pressed, when it returns true.
var condition: Callable
var wait_s: float = 0.0
## The step fails after this time. Zero: the walker takes a limit that fits the distance.
var limit_s: float = 0.0
var name: String


func _init(step_kind: Kind, step_name: String) -> void:
	kind = step_kind
	name = step_name


## Goes straight to a point, on foot, wading or swimming. The height of the point does not
## matter for the way, only for the arrival.
static func to(point: Vector3, step_gait: Gait = Gait.WALK) -> WalkStep:
	var step: WalkStep = WalkStep.new(Kind.GO, "%s to %.2v" % [(Gait.keys()[step_gait] as String).to_lower(), point])
	step.target = point
	step.gait = step_gait
	return step


static func run_to(point: Vector3) -> WalkStep:
	return to(point, Gait.RUN)


static func crouch_to(point: Vector3) -> WalkStep:
	return to(point, Gait.CROUCH)


## Goes to the foot of the rungs, or swims to them, and climbs out at the top.
static func climb_up(of_rungs: Rungs) -> WalkStep:
	var step: WalkStep = WalkStep.new(Kind.CLIMB_UP, "climb up the rungs at %.2v" % of_rungs.global_position)
	step.rungs = of_rungs
	step.target = of_rungs.get_landing()
	return step


## Steps over the edge at the top of the rungs and climbs down to the floor or into the water.
static func climb_down(of_rungs: Rungs) -> WalkStep:
	var step: WalkStep = WalkStep.new(Kind.CLIMB_DOWN, "climb down the rungs at %.2v" % of_rungs.global_position)
	step.rungs = of_rungs
	step.target = of_rungs.climber_at(0.0)
	return step


## Looks at a thing and presses E, from the place where the step before ended.
static func use(what: Interactable) -> WalkStep:
	var step: WalkStep = WalkStep.new(Kind.USE, "use %s" % what.name)
	step.thing = what
	step.target = what.global_position
	return step


## Looks at a thing and keeps E pressed until something is done.
static func hold(what: Interactable, is_done: Callable, limit: float) -> WalkStep:
	var step: WalkStep = use(what)
	step.name = "hold E at %s" % what.name
	step.condition = is_done
	step.limit_s = limit
	return step


## Looks at a place and strikes at it with the wrench, blow after blow, until something is done.
static func strike(place: Vector3, is_done: Callable, limit: float = 10.0) -> WalkStep:
	var step: WalkStep = WalkStep.new(Kind.STRIKE, "strike at %.2v" % place)
	step.target = place
	step.condition = is_done
	step.limit_s = limit
	return step


static func wait(seconds: float) -> WalkStep:
	var step: WalkStep = WalkStep.new(Kind.WAIT, "wait %.1f s" % seconds)
	step.wait_s = seconds
	step.limit_s = seconds + 1.0
	return step


static func wait_until(is_met: Callable, limit: float = WAIT_LIMIT_S) -> WalkStep:
	var step: WalkStep = WalkStep.new(Kind.WAIT, "wait until %s" % is_met.get_method())
	step.condition = is_met
	step.limit_s = limit
	return step


## Stands still on something that moves until it has arrived.
static func ride_until(is_met: Callable, limit: float = WAIT_LIMIT_S) -> WalkStep:
	var step: WalkStep = wait_until(is_met, limit)
	step.name = "ride until %s" % is_met.get_method()
	return step


func within(seconds: float) -> WalkStep:
	limit_s = seconds
	return self


## How close to the point is close enough, in plan.
func near(metres: float) -> WalkStep:
	tolerance_m = metres
	return self


## For a swimmer, whose feet hang below the surface wherever the water stands.
func at_any_height() -> WalkStep:
	height_tolerance_m = INF
	return self


## For the report. Conditions of tests are often lambdas, which have no name of their own.
func named(text: String) -> WalkStep:
	name = text
	return self
