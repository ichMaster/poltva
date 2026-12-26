class_name FrameStop
extends RefCounted
## A part of a run whose frames are counted together: a viewpoint at which the camera stands, or a
## leg of the way along which it runs through the level.

const HALL: int = 3

var name: String = ""
## The zone in which it lies, or 0 in the tour of the hall, which is not judged by zones.
var zone: int = 0
## A key of FrameOptions.WATER_STATES. Empty: the water stays as the run has it.
var water: String = ""
## The lamp of the player is lit.
var lamp: bool = false
## How long it is measured. 0 in the tour of the hall, whose time is shared out by the plan.
var seconds: float = 0.0
## Null if the camera stands still.
var way: FrameWay = null
var _position: Vector3 = Vector3.ZERO
var _target: Vector3 = Vector3.ZERO


## The five viewpoints of the hall.
static func in_hall() -> Array[FrameStop]:
	var stops: Array[FrameStop] = []
	for viewpoint: Dictionary in HallLayout.viewpoints():
		stops.append(_standing(viewpoint))
	return stops


## The viewpoints to measure in some of the zones, each in its state of the water. A viewpoint of
## the hall occurs in two states, so the state belongs to the name.
static func in_zones(zones: PackedInt32Array, seconds_each: float) -> Array[FrameStop]:
	var places: Dictionary[String, Dictionary] = {}
	for viewpoint: Dictionary in HallLayout.viewpoints() + HallLayout.zone_viewpoints():
		places[viewpoint["name"]] = viewpoint
	var stops: Array[FrameStop] = []
	for part: Dictionary in HallLayout.measured_viewpoints():
		var names: Array = part["viewpoints"]
		for viewpoint_name: String in names:
			var stop: FrameStop = _standing(places[viewpoint_name])
			stop._belong_to(int(places[viewpoint_name].get("zone", HALL)), part["water"])
			stop.name = "%s, %s" % [viewpoint_name, stop.water]
			stop.seconds = seconds_each
			if stop.zone in zones:
				stops.append(stop)
	return stops


## The legs of the way through all zones that lie in some of them. A leg begins where the one
## before it ends, whether that one is measured or not.
static func on_the_walk(zones: PackedInt32Array) -> Array[FrameStop]:
	var stops: Array[FrameStop] = []
	var points: PackedVector3Array = []
	var turn: float = NAN
	for leg: Dictionary in HallLayout.walk():
		points = points.slice(-1)
		var places: Array = leg["points"]
		for place: Array in places:
			points.append(HallLayout.vector(place))
		var stop: FrameStop = FrameStop.new()
		stop._belong_to(int(leg["zone"]), leg["water"])
		stop.name = zone_name(stop.zone, stop.water)
		stop.way = FrameWay.along(points, turn)
		stop.seconds = stop.way.seconds()
		turn = stop.way.last_turn()
		if stop.zone in zones:
			stops.append(stop)
	return stops


static func zone_name(zone_number: int, water_state: String) -> String:
	return "zone %d, %s" % [zone_number, water_state]


## Where the camera is and looks after some time. `lowest_y` keeps it out of the water where the
## water covers the place.
func view_at(elapsed_s: float, lowest_y: float) -> Transform3D:
	if way != null:
		var view: Transform3D = way.view_at(elapsed_s)
		view.origin.y = maxf(view.origin.y, lowest_y)
		return view
	var from: Vector3 = Vector3(_position.x, maxf(_position.y, lowest_y), _position.z)
	return Transform3D(Basis.looking_at(_target - from), from)


## Whether the camera can go on here from the end of another stop without a jump.
func goes_on_from(before: FrameStop) -> bool:
	return (
		way != null and before.way != null
		and way.place_at(0.0).is_equal_approx(before.way.place_at(before.seconds))
	)


func _belong_to(zone_number: int, water_state: String) -> void:
	zone = zone_number
	water = water_state
	lamp = zone in HallLayout.lamp_zones()


static func _standing(viewpoint: Dictionary) -> FrameStop:
	var stop: FrameStop = FrameStop.new()
	stop.name = viewpoint["name"]
	stop._position = HallLayout.vector(viewpoint["position"])
	stop._target = HallLayout.vector(viewpoint["target"])
	return stop
