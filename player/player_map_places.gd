class_name MapPlaces
extends RefCounted
## What stands where on the map of the station. Every place is written in the metres of the level, as
## (x, z), and each plan has one scale along the hall and one across it, so what is drawn stands where
## it is. tests/test_player_map.gd compares the places with the level.
##
## The station is drawn floor by floor, one plan for each, and the highest is on top. The way in is on
## the left, the end wall of the hall on the right, and the side +x of the level, the right bank, is
## below.
##
## The texts are keys of texts/. Each stands where the Ukrainian one has room. A text of another language that
## has none there is followed by the place for that language.

const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const ALWAYS: Array[WaterSystem.State] = [DROUGHT, WORKING, SURGE]
## The states in which the quays are above the water.
const DRY: Array[WaterSystem.State] = [DROUGHT, WORKING]

const TUNNEL: StringName = &"tunnel"
const FOOTBRIDGE: StringName = &"footbridge"
const QUAYS: StringName = &"quays"
const LOWEST: StringName = &"lowest"
const MIDDLE: StringName = &"middle"
const TOP: StringName = &"top"
const BELL_ROOM: StringName = &"bell_room"

## The end walls of the hall, half of its width and half of that of the canal.
const HALL_END_Z: float = 22.5
const HALL_HALF: float = 9.0
const CANAL_HALF: float = 3.0
## The galleries of the tiers: from the rail to the side of the wall, where the homes begin, and the
## ends. A bridge leads from one gallery to the other at two places.
const RAIL_X: float = 1.5
const HOMES_X: float = 3.9
const OUTER_X: float = 6.5
const TIER_END_Z: float = 21.0
const BRIDGES_Z: Array[float] = [11.0, -11.0]
const BRIDGE_HALF: float = 0.75
## The rows of homes: the side, and where they begin and end along the hall.
const HOMES: Array[Vector3] = [Vector3(1.0, 18.5, -18.5), Vector3(-1.0, 18.5, 2.4), Vector3(-1.0, -2.4, -18.5)]

## The tunnel is drawn four times shorter than the hall and the footbridge not so much.
const TUNNEL_Z: Vector2 = Vector2(97.2, 36.9)
const TUNNEL_HALF: float = 2.3
## A surge comes up the tunnel as far as here.
const SURGE_REACHES_Z: float = 81.0
const FOOTBRIDGE_Z: Vector2 = Vector2(36.9, 22.5)
const FOOTBRIDGE_HALF: float = 3.0
const FOOTBRIDGE_DECK_HALF: float = 0.75
const BELL_ROOM_SPACE: Rect2 = Rect2(-0.35, 22.5, 6.1, 7.0)
## The place that is boarded up at the end of the right gallery.
const BOARDED_DOOR: Vector2 = Vector2(2.7, -22.5)
const BELL_DOOR: Vector2 = Vector2(2.7, 22.5)

const HALL_ACROSS: float = 17.6
const TIER_ACROSS: float = 9.6
const ALONG: float = 21.4
const HALL_LEFT: float = 336.0

## The line x = 0 and the first z of each plan on the sheet, and its scale along and across the hall.
class Plan:
	var start: Vector2
	var start_z: float
	var scale: Vector2

	func _init(new_start: Vector2, new_start_z: float, new_scale: Vector2) -> void:
		start = new_start
		start_z = new_start_z
		scale = new_scale

	func at(place: Vector2) -> Vector2:
		return start + Vector2((start_z - place.y) * scale.x, place.x * scale.y)

	## A space of the level, given by two of its corners.
	func space(from: Vector2, to: Vector2) -> Rect2:
		return Rect2(at(from), Vector2.ZERO).expand(at(to))


## A thing on the map, with its sign, its name or both.
class Thing:
	var id: StringName
	## A key of texts/, or empty.
	var text: String
	var plan: StringName
	## Where it stands in the level, x and z.
	var place: Vector2
	## &"" for a name alone.
	var sign_name: StringName
	## From the sign to the middle of the text, on the sheet.
	var text_at: Vector2
	var height: float
	var states: Array[WaterSystem.State]
	## The way in MapWays that leads over it. It is red as long as the way is open, and then it has a cross.
	var way: StringName
	## By the language: from the sign to the middle of a text that has no room at "text_at".
	var other_text_at: Dictionary[String, Vector2] = {}

	func _init(
		new_id: StringName, new_text: String, new_plan: StringName, new_place: Vector2, new_sign: StringName,
		new_text_at: Vector2, new_height: float = SMALL, new_states: Array[WaterSystem.State] = ALWAYS,
		new_way: StringName = &""
	) -> void:
		id = new_id
		text = new_text
		plan = new_plan
		place = new_place
		sign_name = new_sign
		text_at = new_text_at
		height = new_height
		states = new_states
		way = new_way

	## In this language the text stands here.
	func in_language(language: String, new_text_at: Vector2) -> Thing:
		other_text_at[language] = new_text_at
		return self

	## In the language of this moment.
	func get_text_at() -> Vector2:
		return other_text_at.get(TranslationServer.get_locale(), text_at)

	func get_sign_size() -> float:
		return LARGE_SIGN if height >= LARGE else SIGN


const SMALL: float = 15.5
const MIDDLING: float = 18.0
const LARGE: float = 23.0
const SIGN: float = 23.0
## Of a thing with a large name.
const LARGE_SIGN: float = 31.0

static var PLANS: Dictionary[StringName, Plan] = {
	TOP: Plan.new(Vector2(HALL_LEFT, 101.0), HALL_END_Z, Vector2(ALONG, TIER_ACROSS)),
	MIDDLE: Plan.new(Vector2(HALL_LEFT, 259.0), HALL_END_Z, Vector2(ALONG, TIER_ACROSS)),
	# As wide as it is high, and its door is at the end of the right gallery.
	BELL_ROOM: Plan.new(Vector2(HALL_LEFT, 237.4), HALL_END_Z, Vector2(ALONG, HALL_ACROSS)),
	LOWEST: Plan.new(Vector2(HALL_LEFT, 417.0), HALL_END_Z, Vector2(ALONG, TIER_ACROSS)),
	QUAYS: Plan.new(Vector2(HALL_LEFT, 673.0), HALL_END_Z, Vector2(ALONG, HALL_ACROSS)),
	FOOTBRIDGE: Plan.new(Vector2(216.0, 673.0), 36.9, Vector2(8.33, HALL_ACROSS)),
	TUNNEL: Plan.new(Vector2(46.0, 673.0), 97.2, Vector2(2.82, HALL_ACROSS)),
}

## From a sign near the wall to its text: beside the wall, on the left and on the right quay, or on the side of
## the canal.
const LEFT: Vector2 = Vector2(0.0, -21.0)
const RIGHT: Vector2 = Vector2(0.0, 21.0)

static var THINGS: Array[Thing] = [
	Thing.new(&"entrance", "MAP_ENTRANCE", TUNNEL, Vector2(0.0, 95.0), &"entrance", Vector2(18.0, -59.0), LARGE),
	Thing.new(&"marks", "MAP_MARKS", TUNNEL, Vector2(2.3, 39.0), &"marks", Vector2(-50.0, 24.0), SMALL, DRY),
	Thing.new(&"guard", "MAP_GUARD", FOOTBRIDGE, Vector2(1.5, 30.55), &"gate", Vector2(16.0, 42.0), SMALL, DRY),
	Thing.new(&"guard", "MAP_GUARD", TUNNEL, Vector2(1.45, 85.0), &"gate", Vector2(6.0, 34.0), SMALL, [SURGE]),
	# The right quay.
	Thing.new(&"oil", "MAP_OIL", QUAYS, Vector2(7.2, 16.2), &"bottle", RIGHT + Vector2(14.0, 0.0), SMALL, DRY),
	Thing.new(&"fish_stall", "MAP_FISH", QUAYS, Vector2(6.96, 12.4), &"fish", RIGHT + Vector2(0.0, 2.0), SMALL, DRY),
	Thing.new(&"cress_right", "MAP_CRESS", QUAYS, Vector2(7.15, 8.0), &"cress", -RIGHT, SMALL, DRY),
	Thing.new(&"stove", "MAP_STOVE", QUAYS, Vector2(7.16, 4.1), &"stove", RIGHT + Vector2(1.0, 0.0), SMALL, DRY).in_language("en", -RIGHT + Vector2(4.0, 0.0)),
	Thing.new(&"food", "MAP_FOOD", QUAYS, Vector2(7.27, 2.7), &"bowl", Vector2(35.0, 4.0), SMALL, DRY).in_language("en", RIGHT),
	Thing.new(&"lamps", "MAP_LAMPS", QUAYS, Vector2(6.95, -0.9), &"lantern", -RIGHT, SMALL, DRY).in_language("en", -RIGHT + Vector2(-6.0, 0.0)),
	Thing.new(&"soap", "MAP_SOAP", QUAYS, Vector2(7.11, -4.6), &"soap", RIGHT, SMALL, DRY),
	Thing.new(&"marks_wall", "MAP_MARKS", QUAYS, Vector2(8.2, -14.5), &"marks", Vector2(-68.0, 0.0), SMALL, DRY),
	Thing.new(&"dynamo", "MAP_DYNAMO", QUAYS, Vector2(8.3, -21.4), &"dynamo", Vector2(-54.0, 2.0), SMALL, DRY),
	# The left quay.
	Thing.new(&"cress_left", "MAP_CRESS", QUAYS, Vector2(-7.15, 15.0), &"cress", LEFT, SMALL, DRY),
	Thing.new(&"fish_rack_near", "MAP_FISH", QUAYS, Vector2(-6.9, 11.3), &"fish", -LEFT, SMALL, DRY),
	Thing.new(&"cloth", "MAP_CLOTHES", QUAYS, Vector2(-7.2, 6.6), &"shirt", LEFT, SMALL, DRY).in_language("en", -LEFT),
	Thing.new(&"matches", "MAP_MATCHES", QUAYS, Vector2(-6.99, 3.2), &"matches", LEFT + Vector2(2.0, -3.0), SMALL, DRY),
	Thing.new(&"cress_far", "MAP_CRESS", QUAYS, Vector2(-7.15, -5.9), &"cress", LEFT, SMALL, DRY),
	Thing.new(&"fish_rack_far", "MAP_FISH", QUAYS, Vector2(-6.9, -9.3), &"fish", -LEFT, SMALL, DRY),
	Thing.new(&"pots", "MAP_POTS", QUAYS, Vector2(-6.96, -13.4), &"pot", LEFT + Vector2(4.0, -3.0), SMALL, DRY),
	Thing.new(&"nets", "MAP_NETS", QUAYS, Vector2(-6.95, -16.6), &"net", LEFT + Vector2(6.0, -3.0), SMALL, DRY),
	Thing.new(&"hnat", "MAP_HNAT", QUAYS, Vector2(-3.75, -19.0), &"key", Vector2(-103.0, -2.0), SMALL, DRY),
	# In a surge the water stands 2.2 m above both quays.
	Thing.new(&"market_flooded", "MAP_FLOODED", QUAYS, Vector2(7.4, 2.0), &"", Vector2.ZERO, LARGE, [SURGE]),
	# In the canal.
	Thing.new(&"cages", "MAP_FISH", QUAYS, Vector2(0.4, -10.8), &"", Vector2.ZERO, SMALL, DRY).in_language("en", Vector2(-20.0, 0.0)),
	Thing.new(&"wheel", "MAP_WHEEL", QUAYS, Vector2(0.0, -20.1), &"wheel", Vector2(-68.0, 0.0), MIDDLING).in_language("en", Vector2(-103.0, 0.0)),
	Thing.new(&"boat", "MAP_BOAT", QUAYS, Vector2(-0.7, -2.0), &"", Vector2(96.0, 2.0), LARGE - 2.0),
	Thing.new(&"ferry", "MAP_FERRY", QUAYS, Vector2(0.1, 1.8), &"", Vector2(10.0, 32.0)),
	# The ladders and the stairs, each with the floor to which it leads.
	Thing.new(&"quay_ladder_near", "MAP_TO_LOWEST", QUAYS, Vector2(7.0, 19.6), &"ladder", Vector2(0.0, 23.0), SMALL, DRY, &"quay_ladders"),
	Thing.new(&"quay_ladder_far", "MAP_TO_LOWEST", QUAYS, Vector2(7.0, -19.6), &"ladder", Vector2(-74.0, -4.0), SMALL, DRY, &"quay_ladders"),
	Thing.new(&"quay_ladder_left", "MAP_TO_LOWEST", QUAYS, Vector2(-7.42, -0.8), &"ladder", Vector2(0.0, 25.0), SMALL, DRY, &"quay_ladders"),
	Thing.new(&"long_ladder_near", "MAP_TO_MIDDLE", QUAYS, Vector2(-3.4, 21.12), &"ladder", Vector2(56.0, -26.0), SMALL, ALWAYS, &"long_ladders"),
	Thing.new(&"long_ladder_far", "MAP_TO_MIDDLE", QUAYS, Vector2(-3.4, -21.12), &"ladder", Vector2(-48.0, -32.0), SMALL, ALWAYS, &"long_ladders"),
	# The lowest tier.
	Thing.new(&"ladder_down_near", "MAP_DOWN", LOWEST, Vector2(7.42, 19.6), &"ladder", Vector2(42.0, 4.0), SMALL, DRY, &"quay_ladders"),
	Thing.new(&"ladder_down_far", "MAP_DOWN", LOWEST, Vector2(7.42, -19.6), &"ladder", Vector2(-42.0, 4.0), SMALL, DRY, &"quay_ladders"),
	Thing.new(&"ladder_down_left", "MAP_DOWN", LOWEST, Vector2(-7.42, -0.8), &"ladder", Vector2(42.0, -4.0), SMALL, DRY, &"quay_ladders"),
	Thing.new(&"stairs_1_near", "MAP_TO_MIDDLE", LOWEST, Vector2(4.875, 19.9), &"stairs", Vector2(52.0, -22.0), SMALL, ALWAYS, &"lower_stairs_up"),
	Thing.new(&"stairs_1_far", "MAP_TO_MIDDLE", LOWEST, Vector2(-4.875, -19.9), &"stairs", Vector2(-52.0, 22.0), SMALL, ALWAYS, &"lower_stairs_up"),
	Thing.new(&"stairs_1_middle", "MAP_TO_MIDDLE", LOWEST, Vector2(-4.875, 0.75), &"stairs", Vector2(-10.0, 22.0), SMALL, ALWAYS, &"lower_stairs_up"),
	# The middle tier.
	Thing.new(&"yurchyk", "MAP_YURCHYK_MAPS", MIDDLE, Vector2(1.87, 16.6), &"map", Vector2(113.0, 5.0), SMALL, DRY),
	Thing.new(&"yurchyk", "MAP_YURCHYK", MIDDLE, Vector2(1.87, 16.6), &"map", Vector2(52.0, -17.0), SMALL, [SURGE]).in_language("en", Vector2(55.0, -18.0)),
	Thing.new(&"hnat", "MAP_HNAT", MIDDLE, Vector2(-1.87, -20.2), &"key", Vector2(-86.0, 18.0), SMALL, [SURGE]),
	Thing.new(&"oil", "MAP_OIL", MIDDLE, Vector2(3.45, 14.3), &"bottle", Vector2(42.0, -5.0), SMALL, [SURGE]),
	Thing.new(&"stairs_down_near", "MAP_TO_LOWEST", MIDDLE, Vector2(4.875, 19.9), &"stairs", Vector2(24.0, 32.0), SMALL, ALWAYS, &"lower_stairs_down"),
	Thing.new(&"stairs_down_far", "MAP_TO_LOWEST", MIDDLE, Vector2(-4.875, -19.9), &"stairs", Vector2(-24.0, -32.0), SMALL, ALWAYS, &"lower_stairs_down"),
	Thing.new(&"stairs_down_middle", "MAP_TO_LOWEST", MIDDLE, Vector2(-4.875, 0.95), &"stairs", Vector2(-54.0, 22.0), SMALL, ALWAYS, &"lower_stairs_down"),
	Thing.new(&"stairs_2_near", "MAP_TO_TOP", MIDDLE, Vector2(-4.875, 19.9), &"stairs", Vector2(24.0, -32.0), SMALL, ALWAYS, &"upper_stairs"),
	Thing.new(&"stairs_2_far", "MAP_TO_TOP", MIDDLE, Vector2(4.875, -19.9), &"stairs", Vector2(-24.0, 32.0), SMALL, ALWAYS, &"upper_stairs"),
	Thing.new(&"stairs_2_middle", "MAP_TO_TOP", MIDDLE, Vector2(-4.875, -0.95), &"stairs", Vector2(54.0, 22.0), SMALL, ALWAYS, &"upper_stairs"),
	Thing.new(&"ladder_quay_near", "MAP_DOWN", MIDDLE, Vector2(-3.4, 21.12), &"ladder", Vector2(42.0, 7.0), SMALL, ALWAYS, &"long_ladders"),
	Thing.new(&"ladder_quay_far", "MAP_DOWN", MIDDLE, Vector2(-3.4, -21.12), &"ladder", Vector2(-62.0, 6.0), SMALL, ALWAYS, &"long_ladders"),
	# The bell room.
	Thing.new(&"bell", "MAP_BELL", BELL_ROOM, Vector2(2.7, 26.5), &"bell", Vector2(-2.0, -34.0), LARGE),
	Thing.new(&"teofila", "MAP_TEOFILA", BELL_ROOM, Vector2(4.5, 27.0), &"book", Vector2(6.0, 40.0)),
	# The top tier.
	Thing.new(&"stairs_from_top_near", "MAP_TO_MIDDLE", TOP, Vector2(-4.875, 19.9), &"stairs", Vector2(52.0, 22.0), SMALL, ALWAYS, &"upper_stairs"),
	Thing.new(&"stairs_from_top_far", "MAP_TO_MIDDLE", TOP, Vector2(4.875, -19.9), &"stairs", Vector2(-52.0, -22.0), SMALL, ALWAYS, &"upper_stairs"),
	Thing.new(&"stairs_from_top_middle", "MAP_TO_MIDDLE", TOP, Vector2(-4.875, -0.75), &"stairs", Vector2(-20.0, 22.0), SMALL, ALWAYS, &"upper_stairs"),
	Thing.new(&"bench", "", TOP, Vector2(3.4, -3.94), &"bench", Vector2.ZERO),
	Thing.new(&"bench", "", TOP, Vector2(3.4, 8.98), &"bench", Vector2.ZERO),
	Thing.new(&"bench", "", TOP, Vector2(-3.4, -12.43), &"bench", Vector2.ZERO),
	Thing.new(&"bench", "", TOP, Vector2(-3.4, -5.69), &"bench", Vector2.ZERO),
]

## The middles of the fish cages in the canal.
const CAGES: Array[Vector2] = [
	Vector2(2.15, 12.6), Vector2(-2.15, 12.3), Vector2(-2.2, 10.2), Vector2(2.2, -7.1), Vector2(2.1, -9.3),
	Vector2(2.2, -12.4), Vector2(-2.15, -13.2), Vector2(2.15, -14.6), Vector2(-2.2, -15.4),
]
## Where the boat is tied up, and the jetty of the other quay to which it crosses.
const BERTHS: Array[Vector2] = [Vector2(-0.7, -2.0), Vector2(0.7, 5.6)]
const BOAT_HALF: Vector2 = Vector2(0.6, 2.15)
const JETTY_END_X: float = 1.42
## The bridge at the entrance side, from quay to quay.
const END_BRIDGE_Z: float = 21.4
const END_BRIDGE_HALF: float = 0.9

## The names of the floors, the banks and the ways in: the plan, the place of their middle and their height, see
## place_and_height().
const NAMES: Array[Array] = [
	["MAP_TIER_TOP", TOP, Vector2(0.0, 0.0), LARGE],
	["MAP_TIER_MIDDLE", MIDDLE, Vector2(0.0, 0.0), LARGE],
	["MAP_TIER_LOWEST", LOWEST, Vector2(0.0, 0.0), LARGE],
	["MAP_LEFT_BANK", QUAYS, Vector2(-4.4, 5.2), LARGE],
	["MAP_RIGHT_BANK", QUAYS, Vector2(4.5, -6.5), LARGE],
	["MAP_CANAL", QUAYS, Vector2(0.0, 16.4), MIDDLING],
	["MAP_MARKET", QUAYS, Vector2(5.5, 14.2), LARGE],
	["MAP_TUNNEL", TUNNEL, Vector2(-3.55, 55.0), MIDDLING, {"en": [Vector2(-1.25, 60.0), MIDDLING]}],
	["MAP_FOOTBRIDGE", FOOTBRIDGE, Vector2(-4.2, 29.7), MIDDLING],
]

## These end in an arrow. The others lead along a floor in both directions.
const WITH_ARROW: Array[StringName] = [&"footbridge", &"boat", &"bell_room"]
## The lines of the ways in MapWays, each a row of places on one plan. The ladders and the stairs have none:
## their signs are red instead.
const WAY_LINES: Dictionary[StringName, Array] = {
	&"footbridge": [
		[TUNNEL, Vector2(0.0, 89.0), Vector2(0.0, 36.9)], [FOOTBRIDGE, Vector2(0.0, 36.9), Vector2(0.0, 23.4)],
	],
	&"quays": [
		[QUAYS, Vector2(0.0, 21.4), Vector2(4.5, 21.0), Vector2(4.5, -17.5)],
		[QUAYS, Vector2(0.0, 21.4), Vector2(-4.5, 21.0), Vector2(-4.5, -17.5)],
	],
	&"boat": [[QUAYS, Vector2(-0.4, 0.6), Vector2(0.6, 5.0)]],
	&"lowest_tier": [
		[LOWEST, Vector2(2.7, 18.0), Vector2(2.7, -18.0)], [LOWEST, Vector2(-2.7, 18.0), Vector2(-2.7, -18.0)],
	],
	&"middle_tier": [
		[MIDDLE, Vector2(2.7, 18.0), Vector2(2.7, -18.0)], [MIDDLE, Vector2(-2.7, 18.0), Vector2(-2.7, -18.0)],
	],
	&"bell_room": [[MIDDLE, Vector2(2.7, 20.6), Vector2(2.7, 24.6)]],
	&"top_tier": [
		[TOP, Vector2(2.7, 18.0), Vector2(2.7, -18.0)], [TOP, Vector2(-2.7, 18.0), Vector2(-2.7, -18.0)],
	],
}
## Where the crosses are if such a way is closed.
const CROSSES: Dictionary[StringName, Array] = {
	&"footbridge": [[FOOTBRIDGE, Vector2(0.0, 31.0)]],
	&"quays": [[QUAYS, Vector2(4.6, 0.8)], [QUAYS, Vector2(-4.6, -3.0)]],
	&"boat": [[QUAYS, Vector2(0.1, 3.0)]],
	&"lowest_tier": [[LOWEST, Vector2(2.7, 7.0)], [LOWEST, Vector2(-2.7, 7.0)]],
}


static func at(plan: StringName, place: Vector2) -> Vector2:
	return PLANS[plan].at(place)


## The place and the height of a name of one of the lists here and in MapTunnels, in the language of this moment.
## They are the last two values of its entry. A dictionary behind them has both for a language in which they differ.
static func place_and_height(entry: Array) -> Array:
	if not entry[-1] is Dictionary:
		return entry.slice(-2)
	return (entry[-1] as Dictionary).get(TranslationServer.get_locale(), entry.slice(-3, -1))


## What is on the map of this water.
static func get_things(state: WaterSystem.State) -> Array[Thing]:
	return THINGS.filter(func(thing: Thing) -> bool: return state in thing.states)
