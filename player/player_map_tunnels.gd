class_name MapTunnels
extends RefCounted
## What stands where in the abandoned tunnels, as a true map shows them. As in MapPlaces every place is
## written in the metres of the level, as (x, z). tests/test_player_map_tunnels.gd compares it with the level.
##
## Yurchyk has never been there. He has an old sheet of the waterworks and what people say. So the walls, the
## doors and the stairs are right, and what somebody has changed since then is missing. These are the player's
## own discoveries: that the old passage under the canal can be entered, where the tunnel ends, who lives there,
## the gates, the dam, the old sluice with its wheel, and the bell cable. A shut door is drawn as a wall.
##
## The upper plan holds what lies as high as the middle tier or a little above and below it, and hangs on the
## boarded door. The rooms under it have a plan of their own, larger and further down on the sheet.

## The upper plan is three plans in a row. Between the two long ways and the rooms, 34 metres are drawn so short
## that the lines are broken off there. "at" finds the right one.
const CUT_Z: Vector2 = Vector2(-30.0, -64.0)
const ACROSS: float = 5.9
const MIDDLE_Y: float = 268.99

static var NEAR_DOOR: MapPlaces.Plan = MapPlaces.Plan.new(Vector2(1299.0, MIDDLE_Y), -MapPlaces.HALL_END_Z, Vector2(4.6, ACROSS))
static var CUT: MapPlaces.Plan = MapPlaces.Plan.new(Vector2(1333.5, MIDDLE_Y), CUT_Z.x, Vector2(0.5588, ACROSS))
static var UPPER: MapPlaces.Plan = MapPlaces.Plan.new(Vector2(1352.5, MIDDLE_Y), CUT_Z.y, Vector2(5.72, ACROSS))
static var LOWER: MapPlaces.Plan = MapPlaces.Plan.new(Vector2(1342.0, 618.5), -77.0, Vector2(9.3, 9.3))

## A way through a wall, or a short passage between two rooms.
class Door:
	## The opening with the thickness of the wall.
	var space: Rect2
	## Whether one goes through it along x. Otherwise along z.
	var is_along_x: bool

	func _init(new_space: Rect2, goes_along_x: bool) -> void:
		space = new_space
		is_along_x = goes_along_x


# The walkway behind the boarded door and the long tunnel

## The ledge with its rail, the landing at its end and the stairs down into the old hall.
const LEDGE: Rect2 = Rect2(1.7, -64.5, 2.0, 40.0)
const LANDING: Rect2 = Rect2(1.7, -72.2, 3.2, 7.7)
const HALL_STAIRS: Rect2 = Rect2(3.3, -76.9, 1.6, 4.7)
## The tunnel runs along z and turns to the hall along x. It is drawn no further than here: what is at its
## end nobody has told him.
const TUNNEL: Rect2 = Rect2(-25.0, -88.7, 2.2, 61.8)
const TUNNEL_TURN: Rect2 = Rect2(-25.0, -29.1, 18.2, 2.2)
const TUNNEL_TO_HALL_X: Vector2 = Vector2(-8.0, -6.8)
const TUNNEL_TOLD_TO_Z: float = -25.4
const TUNNEL_PIPE_X: float = -24.86
## The stairs in it, near the hall and at the tank room.
const TURN_STAIRS: Rect2 = Rect2(-20.0, -29.1, 1.6, 2.2)
const TANK_STAIRS: Rect2 = Rect2(-21.4, -79.6, 1.8, 1.2)
## The passage under the canal. He knows only its end at the old hall, and only as far as here.
const OLD_PASSAGE: Rect2 = Rect2(-1.5, -76.5, 3.0, 7.0)
const OLD_PASSAGE_KNOWN_TO_Z: float = -73.0

# The old hall

const HALL: Rect2 = Rect2(-10.0, -101.5, 20.0, 24.98)
## The channel in its middle, and the basin in the bed of the channel.
const CHANNEL_HALF: float = 3.0
const HALL_BASIN: Rect2 = Rect2(-2.1, -87.6, 5.1, 5.6)
## Out of the channel only one ladder leads up near the way in, to the platform. The planks over the channel lead
## from the platform to the other ladder, down to the bank with the way into the lower rooms. They are drawn no
## farther than to its head: what is behind it nobody has told him.
const PLATFORM_LADDER: Vector2 = Vector2(3.0, -80.6)
const BANK_LADDER: Vector2 = Vector2(-6.2, -94.4)
const PLANKS: Rect2 = Rect2(-6.6, -95.3, 9.6, 0.9)
## The broken gallery along the wall, high over the bank: three pieces, the middle one is narrow.
const GALLERY: Array[Rect2] = [
	Rect2(-10.0, -89.2, 1.7, 3.3), Rect2(-10.0, -90.5, 0.9, 1.3), Rect2(-10.0, -92.8, 1.7, 2.3),
]
## The pillars of the wall that stands on arches across the hall, and those on the platform.
const PILLARS: Array[Rect2] = [
	Rect2(-8.3, -89.5, 1.5, 0.6), Rect2(-5.2, -89.5, 2.2, 0.6), Rect2(2.4, -89.5, 0.6, 0.6),
	Rect2(3.5, -96.5, 0.6, 0.5), Rect2(5.9, -96.5, 1.0, 0.5),
]
## The wall along the platform: where it stands, and its pieces from z to z.
const PLATFORM_WALL_X: float = 7.1
const PLATFORM_WALL: Array[Vector2] = [Vector2(-81.5, -92.0), Vector2(-93.6, -99.7)]
const AIR_VESSEL: Rect2 = Rect2(8.8, -91.4, 1.2, 1.8)
## Bricks have fallen from the wall over the bank.
const FALLEN: Array[Vector2] = [Vector2(-8.9, -82.4), Vector2(-8.7, -99.3)]

# The old rooms beside it

const ROOMS: Dictionary[StringName, Rect2] = {
	&"tank": Rect2(-19.6, -83.6, 9.1, 6.6),
	&"outlet": Rect2(-11.7, -87.2, 1.2, 3.0),
	&"valves": Rect2(-19.6, -88.6, 5.0, 4.4),
	&"pipes": Rect2(-17.4, -95.0, 1.4, 6.0),
	&"lamps": Rect2(-15.5, -91.7, 4.5, 2.7),
	&"keepers": Rect2(-20.9, -101.0, 5.7, 5.6),
	&"stair": Rect2(-13.9, -97.7, 3.4, 5.5),
	&"balcony": Rect2(-26.4, -93.0, 5.0, 4.0),
}
static var DOORS: Dictionary[StringName, Door] = {
	&"hall_to_walkway": Door.new(Rect2(3.3, -76.52, 1.6, 0.52), false),
	&"hall_to_old_passage": Door.new(Rect2(-1.5, -76.52, 3.0, 0.52), false),
	&"hall_to_lower_rooms": Door.new(Rect2(-10.5, -78.5, 0.5, 1.2), true),
	&"gallery_to_outlet": Door.new(Rect2(-10.5, -87.2, 0.5, 1.2), true),
	&"gallery_to_stair": Door.new(Rect2(-10.5, -93.4, 0.5, 1.2), true),
	&"tank_to_outlet": Door.new(Rect2(-11.7, -84.2, 1.2, 0.6), false),
	&"tank_to_valves": Door.new(Rect2(-19.6, -84.2, 1.2, 0.6), false),
	&"tank_to_tunnel": Door.new(Rect2(-22.8, -79.6, 3.2, 1.2), true),
	&"valves_to_pipes": Door.new(Rect2(-17.4, -89.0, 1.4, 0.4), false),
	&"pipes_to_lamps": Door.new(Rect2(-16.0, -90.9, 0.5, 1.0), true),
	&"pipes_to_keepers": Door.new(Rect2(-17.4, -95.4, 1.4, 0.4), false),
	&"keepers_to_basin": Door.new(Rect2(-21.4, -100.6, 0.5, 1.6), true),
	&"balcony_to_tunnel": Door.new(Rect2(-25.0, -89.0, 2.2, 0.3), false),
}
const VALVE_STAIRS: Rect2 = Rect2(-19.6, -88.2, 1.2, 3.8)
const STAIR_DOWN: Rect2 = Rect2(-13.9, -96.8, 1.2, 3.4)
const TANK: Rect2 = Rect2(-17.4, -83.0, 2.8, 2.8)
const VALVE_PIPE: Rect2 = Rect2(-15.4, -86.9, 0.8, 2.7)
const BUNK: Rect2 = Rect2(-20.9, -97.6, 0.9, 2.0)
const TABLE: Rect2 = Rect2(-16.4, -98.8, 1.2, 1.0)
const LAMP_SHELF: Rect2 = Rect2(-14.6, -91.7, 2.2, 0.4)
const BARRICADE: Rect2 = Rect2(-12.4, -96.2, 1.0, 0.3)

# The rooms under them

const LOWER_ROOMS: Dictionary[StringName, Rect2] = {
	&"service": Rect2(-14.1, -78.5, 3.6, 1.2),
	&"machines": Rect2(-19.6, -83.6, 5.0, 6.6),
	&"store": Rect2(-19.6, -88.6, 5.0, 4.4),
	&"basin": Rect2(-26.4, -101.0, 5.0, 23.4),
}
static var LOWER_DOORS: Dictionary[StringName, Door] = {
	&"hall_to_service": Door.new(Rect2(-10.5, -78.5, 0.5, 1.2), true),
	&"service_to_machines": Door.new(Rect2(-14.6, -78.5, 0.5, 1.2), true),
	&"machines_to_store": Door.new(Rect2(-16.2, -84.2, 1.1, 0.6), false),
	&"machines_to_basin": Door.new(Rect2(-21.4, -80.9, 1.8, 1.0), true),
}
const PUMP: Rect2 = Rect2(-18.3, -81.9, 2.0, 2.8)
const MACHINE_LEDGE: Rect2 = Rect2(-19.6, -78.2, 3.6, 1.2)
const STORE_SHELF: Rect2 = Rect2(-19.6, -88.6, 0.6, 2.2)
const STORE_CRATES: Rect2 = Rect2(-15.6, -88.6, 1.0, 1.2)
const BASIN_LEDGE: Rect2 = Rect2(-26.4, -79.8, 1.5, 2.2)
## The bank of the great basin ends at the first z and its slope at the second. Both islands and the mouths of
## the drains, with the side to which each leads away.
const BASIN_SLOPE_Z: Vector2 = Vector2(-81.4, -84.8)
const ISLANDS: Array[Rect2] = [Rect2(-26.4, -91.4, 2.9, 4.0), Rect2(-24.3, -97.0, 2.9, 4.0)]
const DRAINS: Array[Vector3] = [Vector3(-26.4, -86.2, -1.0), Vector3(-21.4, -91.4, 1.0), Vector3(-26.4, -96.0, -1.0)]
## The only ladder between the two plans, in the middle of the basin. Those in the old hall are further up. It
## leads to iron planks that lie across the basin and along its wall to the door of the old rooms. What stands
## behind them nobody has told him.
const LADDER: Vector2 = Vector2(-23.9, -97.2)
const BASIN_PLANKS: Rect2 = Rect2(-26.4, -98.3, 5.0, 1.1)
const BASIN_PLANKS_TO_DOOR: Rect2 = Rect2(-22.6, -100.65, 1.2, 2.35)
## Heights over the working level, to know what the water covers: the floor of the rooms below and of the bank
## in the old hall, and the bottom of the slope in the basin.
const LOWER_FLOOR_Y: float = 0.3
const BASIN_BOTTOM_Y: float = -2.0

# The names as keys of texts/, with their middle on the sheet and their height, see MapPlaces.place_and_height()

const SMALL: float = 15.0
const LARGE: float = 21.0
const NAMES: Array[Array] = [
	["MAP_ABANDONED", Vector2(1379.0, 350.0), LARGE, {"en": [Vector2(1375.0, 350.0), 18.5]}],
	["MAP_TUNNELS", Vector2(1515.0, 350.0), LARGE, {"en": [Vector2(1512.5, 350.0), 18.5]}],
	["MAP_KEEP_OUT", Vector2(1356.0, 311.5), SMALL, {"en": [Vector2(1358.0, 313.0), SMALL]}],
	["MAP_LONG", Vector2(1376.0, 151.0), SMALL],
	["MAP_LONG_TUNNEL", Vector2(1376.0, 173.5), SMALL],
	["MAP_OLD", Vector2(1367.0, 219.0), SMALL],
	["MAP_ROOMS", Vector2(1370.0, 240.5), SMALL],
	["MAP_OLD_HALL", Vector2(1461.5, 236.0), SMALL],
	["MAP_DOWN", Vector2(1543.0, 102.0), SMALL],
	["MAP_BASIN", Vector2(1440.5, 396.0), SMALL],
	["MAP_UP", Vector2(1530.0, 433.0), SMALL],
	["MAP_LOWER", Vector2(1518.0, 474.0), SMALL],
	["MAP_ROOMS", Vector2(1518.0, 494.0), SMALL],
	["MAP_FROM_HALL", Vector2(1417.0, 509.0), SMALL, {"en": [Vector2(1423.0, 509.0), SMALL]}],
]
const ARROW_TO_ROOMS: Array[Vector2] = [Vector2(1404.0, 212.0), Vector2(1420.0, 201.0)]
## What he does not know: how the old passage goes on, and where one of the drains leads.
const QUESTIONS: Array[Vector2] = [Vector2(1373.0, 266.0), Vector2(1476.5, 452.0)]
const QUESTION_HEIGHT: float = 16.0


## On the upper plan.
static func at(place: Vector2) -> Vector2:
	if place.y > CUT_Z.x:
		return NEAR_DOOR.at(place)
	return CUT.at(place) if place.y > CUT_Z.y else UPPER.at(place)


## The names and the question marks: the text, its middle on the sheet and its height.
static func get_names() -> Array[Array]:
	var names: Array[Array] = NAMES.duplicate()
	for question: Vector2 in QUESTIONS:
		names.append(["?", question, QUESTION_HEIGHT])
	return names


## A space of the upper plan on the sheet.
static func space(area: Rect2) -> Rect2:
	return Rect2(at(area.position), Vector2.ZERO).expand(at(area.end))


## Where the slope of the great basin comes out of water that stands at this height.
static func get_shore_z(height: float) -> float:
	return lerpf(BASIN_SLOPE_Z.x, BASIN_SLOPE_Z.y, clampf(inverse_lerp(LOWER_FLOOR_Y, BASIN_BOTTOM_Y, height), 0.0, 1.0))
