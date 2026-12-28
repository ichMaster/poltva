class_name SluiceWays
extends RefCounted
## The rooms of zone 6, the hall and the tunnels beside it, for the tests that ask whether water shuts
## her in there: where she can be in every room, and the way from each room up to the dry landing of the
## stairs, at every height of the water from that of a surge to the end of the flood after the choice.
## From the balcony of the sluice and the long tunnel behind it, which no water reaches, she leaves by the
## tunnel, up to its mouth over the corridor of zone 5.
##
## The way leads from room to room. Where it depends on the height, it is the one that is open then:
## several openings end below the surface when the water stands high, and others can only be reached then.
## The gangway is part of the way from the room of Ostap as long as it stands. Once it has gone, whoever goes on from
## his door falls into the channel. After the truth that is some seconds before the water takes his hut. Then that room
## is a place in the open water between the two parts of the far bank.

## Every room as the space over its floor. Nothing solid but its furniture is in there.
const ROOMS: Dictionary[StringName, AABB] = {
	# The tunnels, in the order of the search.
	&"service": AABB(Vector3(-14.6, 0.3, -78.5), Vector3(4.6, 2.6, 1.2)),
	&"machine": AABB(Vector3(-19.6, 0.3, -83.6), Vector3(5.0, 4.6, 6.6)),
	&"store": AABB(Vector3(-19.6, 0.3, -88.6), Vector3(5.0, 2.5, 4.4)),
	&"drain": AABB(Vector3(-21.4, 0.3, -80.9), Vector3(1.8, 1.2, 1.0)),
	&"settling landing": AABB(Vector3(-26.4, 0.3, -81.4), Vector3(5.0, 5.3, 3.8)),
	# Up to the iron walkway across it, and behind that the water before the leaf of the sluice.
	&"settling": AABB(Vector3(-26.4, -2.0, -97.2), Vector3(5.0, 7.6, 12.4)),
	&"before the leaf": AABB(Vector3(-26.4, -2.0, -100.7), Vector3(3.8, 7.6, 2.4)),
	&"keepers": AABB(Vector3(-20.9, 3.0, -101.0), Vector3(5.7, 2.6, 5.6)),
	&"pipe": AABB(Vector3(-17.4, 3.0, -95.4), Vector3(1.4, 2.6, 6.8)),
	&"lamps": AABB(Vector3(-15.5, 3.0, -91.7), Vector3(4.5, 2.6, 2.7)),
	&"valves": AABB(Vector3(-18.4, 3.0, -88.6), Vector3(3.8, 4.5, 4.4)),
	# The iron walkway: the part across the settling chamber, at the head of the rungs, and the part along the
	# wall to the doorway of the keepers.
	&"walkway": AABB(Vector3(-26.4, 3.0, -98.2), Vector3(5.0, 2.5, 0.95)),
	&"walkway branch": AABB(Vector3(-22.5, 3.0, -100.65), Vector3(1.1, 2.5, 2.35)),
	&"tank": AABB(Vector3(-19.6, 5.3, -83.6), Vector3(9.1, 2.2, 6.6)),
	&"outlet": AABB(Vector3(-11.7, 5.3, -87.2), Vector3(1.2, 2.2, 3.6)),
	&"stair": AABB(Vector3(-13.9, 5.3, -93.4), Vector3(3.4, 2.2, 1.2)),
	# The balcony with the wheel, and the tunnel behind it with the opening to the tank room.
	&"balcony": AABB(Vector3(-26.4, 6.2, -92.8), Vector3(5.0, 2.1, 3.8)),
	&"way back": AABB(Vector3(-25.0, 6.2, -88.7), Vector3(2.2, 1.8, 61.8)),
	# A barricade parts the end with the stairs from the end with the door.
	&"porch": AABB(Vector3(-12.4, 3.0, -95.9), Vector3(1.9, 2.6, 2.2)),
	&"end of the porch": AABB(Vector3(-12.4, 3.0, -97.7), Vector3(1.9, 2.6, 1.5)),
	# In his hut, and later where it stood.
	&"ostap": AABB(Vector3(-10.0, 3.0, -96.0), Vector3(2.4, 1.95, 2.9)),
	# The hall.
	&"entry": AABB(Vector3(-10.0, 0.3, -79.7), Vector3(7.0, 2.6, 3.2)),
	&"near bank": AABB(Vector3(-10.0, 0.3, -88.9), Vector3(7.0, 5.0, 9.2)),
	&"near channel": AABB(Vector3(-3.0, -1.45, -88.9), Vector3(6.0, 9.45, 12.4)),
	&"channel before the gates": AABB(Vector3(-3.0, -1.45, -92.5), Vector3(6.0, 9.45, 3.0)),
	&"far bank": AABB(Vector3(-10.0, 0.3, -92.8), Vector3(6.6, 5.0, 3.3)),
	&"bank by the dam": AABB(Vector3(-7.3, 0.3, -101.5), Vector3(3.9, 7.7, 6.2)),
	&"channel behind the gates": AABB(Vector3(-3.0, -2.6, -101.5), Vector3(6.0, 10.6, 8.0)),
	&"near gallery": AABB(Vector3(-10.0, 5.3, -88.9), Vector3(1.7, 2.7, 3.0)),
	&"far gallery": AABB(Vector3(-10.0, 5.3, -92.8), Vector3(1.7, 2.7, 3.3)),
	&"platform": AABB(Vector3(3.0, 3.0, -96.0), Vector3(3.9, 5.0, 19.5)),
	&"platform behind the wall": AABB(Vector3(7.3, 3.0, -101.5), Vector3(2.7, 5.0, 20.0)),
	&"platform behind the arch": AABB(Vector3(3.0, 3.0, -101.5), Vector3(3.9, 5.0, 5.0)),
}
## The ledges of the tunnels that lie above a room.
const LEDGES: Dictionary[StringName, Vector3] = {
	&"machine": Vector3(-18.9, 3.0, -77.6),
	&"settling landing": Vector3(-25.6, 3.0, -78.7),
}
## The floor below them, which places_in() does not see from above.
const BELOW_LEDGES: Dictionary[StringName, Vector3] = {
	&"machine": Vector3(-18.9, 0.3, -77.6),
	&"settling landing": Vector3(-25.6, 0.3, -78.7),
}
## Where she comes down from them.
const OFF_LEDGES: Dictionary[StringName, Vector2] = {
	&"machine": Vector2(-15.3, -77.6),
	&"settling landing": Vector2(-24.0, -81.0),
}

## The rooms whose way is the longest come first: it leads through many of the others.
const OUTER_FIRST: Array[StringName] = [&"balcony", &"way back", &"before the leaf", &"store", &"drain", &"settling landing", &"lamps", &"ostap", &"porch", &"machine",
	&"service", &"settling", &"walkway", &"walkway branch", &"keepers", &"pipe", &"valves", &"tank", &"outlet", &"end of the porch", &"stair",
	&"far gallery", &"near gallery", &"entry", &"far bank", &"channel before the gates", &"near bank", &"near channel",
	&"bank by the dam", &"channel behind the gates", &"platform behind the arch", &"platform behind the wall", &"platform"]

const LANDING: Vector3 = Vector3(4.1, 5.6, -71.0)
## Below the iron walkway: at the wall, as far from the rungs as she can be, and below the part along the other
## wall, in the corner beside the leaf. With the room to which each belongs.
const UNDER_WALKWAY: Dictionary[StringName, Vector3] = {
	&"settling": Vector3(-25.9, -2.0, -97.75), &"before the leaf": Vector3(-21.9, -2.0, -100.2)}
## The edge at the end of the long tunnel, from which she jumps down into the corridor of zone 5.
const MOUTH: Vector3 = Vector3(-9.0, 5.4, -28.0)
const TUNNEL_X: float = -23.9
## The two ends of the ways. Both are dry.
const ENDS: Dictionary[StringName, Vector3] = {&"landing": LANDING, &"mouth": MOUTH}
const GANGWAY_Z: float = -94.85
const PLATFORM_RUNGS: Vector3 = Vector3(3.0, -1.45, -88.2)
const RUNGS_BEHIND_GATES: Vector3 = Vector3(3.0, -2.6, GANGWAY_Z)
const SETTLING_RUNGS: Vector3 = Vector3(-23.9, -2.0, -97.2)
## Up to this height of the water she climbs by the rungs whose top is at 3.0 metres. When it stands
## higher she swims over the edge.
const RUNGS_TO_M: float = 3.9
## Up to this height of the water she passes below the iron walkway with her eyes above the surface. When it
## stands higher she comes against the steps that hang before the end of its rail, and climbs out over them.
const BELOW_WALKWAY_TO_M: float = 2.6
## The part of the walkway along the wall begins here. Whoever is below it comes out in the middle of its open side.
const WALKWAY_BRANCH_X: float = -22.6
const BESIDE_BRANCH: Array[Vector2] = [Vector2(-22.1, -99.0), Vector2(-23.1, -99.0)]
## A swimmer needs so much air above the water.
const AIR_M: float = 0.22
## Put into the water a little deeper than a swimmer hangs in it, she swims at once and does not fall.
const AFLOAT_M: float = 0.05
## The openings that the water closes: the top of the corridor out of the machine chamber, and of the door
## in the wall across the hall. Over it there is a window then.
const SERVICE_TOP_M: float = 2.9
const CROSS_DOOR_TOP_M: float = 3.2
## The planks of the gangway over the far bank stay, with their rails. While the water stands between
## these two heights whoever is on the bank by the dam cannot pass below them any more, and does not
## come over the wall beside the channel yet. Until the hut has gone she floats there in the open; then she
## swims through the place where it stood.
const HELD_FROM_M: float = 2.62
const HELD_TO_M: float = 3.56
## The middle of that place, west of the posts that carry the end of the gangway and south of the gallery.
const WHERE_THE_HUT_STOOD: Vector2 = Vector2(-8.4, -94.6)
## The same at the window between the machine chamber and the valves, whose underside is only 1.8 metres
## above its sill: a swimmer who comes from the machine chamber between these heights strikes the underside
## when she climbs in, or stays on the sill with her head against it. She floats before it in the open
## until the water stands higher. Outward the window is open at every height.
const WINDOW_HELD_FROM_M: float = 3.22
const WINDOW_HELD_TO_M: float = 3.95
const BEFORE_WINDOW: Vector2 = Vector2(-16.8, -82.7)
const WAYS_BY_WINDOW: Array[StringName] = [&"machine", &"store", &"drain"]
## Up to the first of these heights of the flood the doorway of the porch has air, and from the second one on she
## gets out of the water onto the gallery.
const PORCH_TO_M: float = 4.7
const ONTO_GALLERY_M: float = 5.1

## An opening that the rising water has just closed opens again when it covers her eyes: then she can dive
## through. So whoever does not get on tries again, but not for ever.
const TRIES: int = 4

var _test: LevelWalkTest


func _init(test: LevelWalkTest) -> void:
	_test = test


## Where the way out of a room ends.
static func end_of(room: StringName) -> Vector3:
	return MOUTH if room in ([&"balcony", &"way back"] as Array[StringName]) else LANDING


## The way from a room to the landing while the water stands at this height, for somebody in the middle
## of the room. Out of the room of Ostap there are two while his hut stands: over the gangway, and by the porch.
func from(room: StringName, height_m: float, by_the_porch: bool = false) -> Array[WalkStep]:
	var route: Array[WalkStep] = []
	_go_on_from(room, height_m, by_the_porch, route)
	return route


## Whether a place that places_in() gave is on the ledge above that room.
static func is_on_ledge(room: StringName, place: Vector3) -> bool:
	return LEDGES.has(room) and absf(place.y - LEDGES[room].y) < 0.1


## How she came out of the rooms while the water moved.
class Escape:
	var is_out: bool = false
	var seconds: float = 0.0
	var under_water_s: float = 0.0
	## The rooms in which she had to try more than once, because the water had just closed the way out.
	var held_in: Array[StringName] = []
	## What went wrong at each try.
	var said: PackedStringArray = []

	func describe() -> String:
		return "%s after %.1f s, %.1f s under water, held in %s%s" % ["out" if is_out else "not out",
			seconds, under_water_s, held_in, "".join(said)]


## She goes from the place where she is to the landing while the water rises: in every room by the way
## that is open at that moment. The test looks whether she has drowned.
func leave(room: StringName) -> Escape:
	var escape: Escape = Escape.new()
	var now: StringName = room
	var tries: int = 0
	while not ENDS.has(now) and tries < TRIES:
		var route: Array[WalkStep] = []
		if now == room and tries == 0 and is_on_ledge(room, _test.player.global_position):
			_go(route, [OFF_LEDGES[room]])
		if now == &"before the leaf" and _test.player.global_position.x > WALKWAY_BRANCH_X:
			_go(route, BESIDE_BRANCH)
		if now == &"bank by the dam" and WaterSystem.get_sluice_height() >= HELD_FROM_M:
			route.append(WalkStep.wait_until(func() -> bool:
				return _hut().is_broken() or WaterSystem.get_sluice_height() >= HELD_TO_M).named("float until the hut has gone"))
		var next: StringName = _add_leg(now, WaterSystem.get_sluice_height(), false, route)
		var result: WalkResult = await _test.walker.walk(route)
		escape.seconds += result.seconds
		escape.under_water_s += result.under_water_s
		if result.is_ok():
			now = next
			tries = 0
			continue
		# She was on the gangway when the dam tore open, or has gone off its end since, and is in the channel.
		if now == &"ostap" and _gangway().is_broken() and ROOMS[&"channel behind the gates"].has_point(_test.player.global_position):
			now = &"channel behind the gates"
			tries = 0
			continue
		tries += 1
		escape.said.append("\n    %.2f m, %s: %s" % [WaterSystem.get_sluice_height(), now, result.describe()])
		if now not in escape.held_in:
			escape.held_in.append(now)
	escape.is_out = ENDS.has(now)
	return escape


## How many steps of that way lead to the next room. From there on it is the same for everybody.
func count_first_steps(room: StringName, height_m: float, by_the_porch: bool = false) -> int:
	var route: Array[WalkStep] = []
	_add_leg(room, height_m, by_the_porch, route)
	return route.size()


## The way back from the landing after the silence, when the vault has come down before the walkway: down the stairs
## into the water, across the hall, and up to the gallery. It leads through the place where the hut stood and the
## porch behind it as long as that has air, or straight out of the water as soon as that is high enough. From the
## gallery it goes past the tank up to the long tunnel.
func landing_to_junction(height_m: float, by_the_porch: bool) -> Array[WalkStep]:
	var route: Array[WalkStep] = []
	_go(route, [Vector2(4.1, -78.0), Vector2(5.6, -82.0), Vector2(4.4, -88.2)])
	if height_m <= RUNGS_TO_M:
		route.append(WalkStep.climb_down(_test.rungs(PLATFORM_RUNGS)))
	_go(route, [Vector2(-0.1, -87.4)])
	if not by_the_porch:
		_go(route, [Vector2(-7.0, -86.7)])
		route.append(WalkStep.wait_until(func() -> bool: return WaterSystem.get_sluice_height() >= ONTO_GALLERY_M - 0.001,
			LevelWalkTest.BALANCE.sluice_flood_full_s).named("float before the gallery"))
		_go(route, [Vector2(-9.1, -86.7)])
	else:
		if height_m < CROSS_DOOR_TOP_M - AIR_M:
			_go(route, [Vector2(-6.0, -87.4), Vector2(-6.0, -90.4)])
		else:
			_go(route, [Vector2(-0.1, -90.4)])
		_go(route, [Vector2(-6.4, -91.6), Vector2(-7.3, -92.9), Vector2(-7.95, -94.0), WHERE_THE_HUT_STOOD,
			Vector2(-9.4, GANGWAY_Z), Vector2(-11.0, GANGWAY_Z), Vector2(-11.0, -96.9),
			Vector2(-12.55, -97.25), Vector2(-13.3, -97.2), Vector2(-13.3, -92.8), Vector2(-11.0, -92.8), Vector2(-9.55, -92.5)])
	for place: Vector3 in LastWays.TO_WHEEL.slice(LastWays.UP_TO_GALLERY, -1):
		route.append(WalkStep.to(place))
	return route


## The rooms that this way leads through, from the given one on. Whoever has walked it needs no second
## walk from any of them, only the first steps from the other places there.
func rooms_on_way(room: StringName, height_m: float, by_the_porch: bool = false) -> Array[StringName]:
	var rooms: Array[StringName] = []
	var now: StringName = room
	while not ENDS.has(now):
		rooms.append(now)
		now = _add_leg(now, height_m, by_the_porch, [])
	return rooms


## The part of the way out of the machine chamber, or of a room beside it, that ends before the window.
func to_window(room: StringName, height_m: float, is_from_ledge: bool = false) -> Array[WalkStep]:
	var route: Array[WalkStep] = []
	if is_from_ledge:
		_go(route, [OFF_LEDGES[room]])
	if room != &"machine":
		_add_leg(room, height_m, false, route)
	_go(route, [BEFORE_WINDOW])
	return route


## The same from the ledge above a room: over its open end, past the rungs that lead up to it.
func from_ledge(room: StringName, height_m: float) -> Array[WalkStep]:
	var route: Array[WalkStep] = []
	_go(route, [OFF_LEDGES[room]])
	_go_on_from(room, height_m, false, route)
	return route


func _go_on_from(room: StringName, height_m: float, by_the_porch: bool, route: Array[WalkStep]) -> void:
	var now: StringName = room
	while not ENDS.has(now):
		now = _add_leg(now, height_m, by_the_porch, route)


## Adds the steps to the next room and returns its name.
func _add_leg(room: StringName, height_m: float, by_the_porch: bool, route: Array[WalkStep]) -> StringName:
	var climbs: bool = height_m <= RUNGS_TO_M
	match room:
		&"service":
			_go(route, [Vector2(-12.0, -77.9), Vector2(-9.3, -77.9), Vector2(-7.0, -79.0)])
			return &"near bank"
		&"store":
			_go(route, [Vector2(-15.65, -85.4), Vector2(-15.65, -82.9)])
			return &"machine"
		&"drain":
			_go(route, [Vector2(-18.95, -80.4), Vector2(-18.95, -82.7)])
			return &"machine"
		&"machine":
			if height_m < SERVICE_TOP_M - AIR_M:
				_go(route, [Vector2(-15.4, -82.4), Vector2(-15.4, -77.9), Vector2(-13.8, -77.9)])
				return &"service"
			_go(route, [BEFORE_WINDOW, Vector2(-16.8, -85.2)])
			return &"valves"
		&"settling landing":
			_go(route, [Vector2(-24.0, -82.0), Vector2(-24.0, -86.0)])
			return &"settling"
		&"settling":
			_go(route, [Vector2(-23.9, -96.2)])
			if climbs:
				route.append(WalkStep.climb_up(_test.rungs(SETTLING_RUNGS)))
			else:
				_go(route, [Vector2(-23.9, -97.75)])
			return &"walkway"
		&"before the leaf":
			if height_m < BELOW_WALKWAY_TO_M:
				_go(route, [Vector2(-22.8, -97.75), Vector2(-22.8, -96.4)])
				return &"settling"
			# Between the end of the rail and the leaf.
			_go(route, [Vector2(-23.1, -100.2), Vector2(-21.95, -100.2)])
			return &"walkway branch"
		&"keepers":
			_go(route, [Vector2(-18.0, -98.8), Vector2(-16.7, -96.4)])
			return &"pipe"
		&"walkway":
			_go(route, [Vector2(-21.95, -97.75), Vector2(-21.95, -98.9)])
			return &"walkway branch"
		&"walkway branch":
			_go(route, [Vector2(-21.95, -99.8), Vector2(-20.2, -99.8)])
			return &"keepers"
		&"balcony":
			_go(route, [Vector2(TUNNEL_X, -89.8), Vector2(TUNNEL_X, -87.4)])
			return &"way back"
		&"way back":
			_go(route, [Vector2(TUNNEL_X, MOUTH.z), Vector2(MOUTH.x, MOUTH.z)])
			return &"mouth"
		&"lamps":
			_go(route, [Vector2(-14.9, -90.4)])
			return &"pipe"
		&"pipe":
			_go(route, [Vector2(-16.7, -90.4), Vector2(-16.7, -87.8)])
			return &"valves"
		&"valves":
			_go(route, [Vector2(-17.8, -88.2), Vector2(-19.0, -88.35), Vector2(-19.0, -83.0)])
			return &"tank"
		&"tank":
			_go(route, [Vector2(-18.4, -79.2), Vector2(-13.0, -79.0), Vector2(-11.1, -83.0)])
			return &"outlet"
		&"outlet":
			_go(route, [Vector2(-11.1, -86.6), Vector2(-9.6, -86.7)])
			return &"near gallery"
		&"near gallery":
			_go(route, [Vector2(-9.1, -86.7), Vector2(-7.0, -86.7)])
			return &"near bank"
		&"porch":
			_go(route, [Vector2(-11.0, -95.2), Vector2(-11.0, -96.9)])
			return &"end of the porch"
		&"end of the porch":
			_go(route, [Vector2(-12.55, -97.25), Vector2(-13.3, -97.2), Vector2(-13.3, -92.8)])
			return &"stair"
		&"stair":
			_go(route, [Vector2(-11.0, -92.8), Vector2(-9.55, -92.5)])
			return &"far gallery"
		&"far gallery":
			_go(route, [Vector2(-9.55, -90.6), Vector2(-9.55, -88.2)])
			return &"near gallery"
		&"ostap":
			if _hut().is_broken():
				_go(route, [WHERE_THE_HUT_STOOD])
				_go_on_from_hut(route)
				return &"far bank"
			if by_the_porch:
				_go(route, [Vector2(-9.4, GANGWAY_Z), Vector2(-11.0, GANGWAY_Z)])
				return &"porch"
			_go(route, [Vector2(-8.0, -94.7), Vector2(-6.6, GANGWAY_Z), Vector2(5.4, GANGWAY_Z), Vector2(5.6, -88.2)])
			return &"platform"
		&"entry":
			_go(route, [Vector2(-6.0, -80.6)])
			return &"near bank"
		&"near bank":
			_go(route, [Vector2(-5.6, -86.7)])
			return &"near channel"
		&"far bank", &"channel before the gates":
			if height_m < CROSS_DOOR_TOP_M - AIR_M:
				_go(route, [Vector2(-6.0, -90.2), Vector2(-6.0, -88.2)])
				return &"near bank"
			_go(route, [Vector2(-0.1, -90.3), Vector2(-0.1, -88.2)])
			return &"near channel"
		&"near channel":
			_go(route, [Vector2(-1.5, -86.7)])
			if climbs:
				route.append(WalkStep.climb_up(_test.rungs(PLATFORM_RUNGS)))
			_go(route, [Vector2(5.6, -88.2)])
			return &"platform"
		&"channel behind the gates":
			if climbs:
				route.append(WalkStep.climb_up(_test.rungs(RUNGS_BEHIND_GATES)))
			_go(route, [Vector2(5.4, GANGWAY_Z), Vector2(5.6, -88.2)])
			return &"platform"
		&"bank by the dam":
			if height_m < HELD_FROM_M:
				_go(route, [Vector2(-5.0, -97.0), Vector2(-5.0, -91.0)])
				return &"far bank"
			if height_m < HELD_TO_M and _hut().is_broken():
				_go(route, [Vector2(-6.6, -97.2), Vector2(WHERE_THE_HUT_STOOD.x, -96.8), WHERE_THE_HUT_STOOD])
				_go_on_from_hut(route)
				return &"far bank"
			# Over the wall beside the channel, as soon as the water stands high enough.
			_go(route, [Vector2(-5.0, -97.5), Vector2(-1.6, -97.5)])
			return &"channel behind the gates"
		&"platform behind the arch":
			_go(route, [Vector2(5.0, -97.4), Vector2(5.0, -94.6), Vector2(5.6, -88.2)])
			return &"platform"
		&"platform behind the wall":
			_go(route, [Vector2(8.1, -88.0), Vector2(8.1, -80.6), Vector2(6.0, -79.6)])
			return &"platform's end"
		&"platform":
			_go(route, [Vector2(5.6, -82.0)])
			return &"platform's end"
		&"platform's end":
			_go(route, [Vector2(4.1, -78.0)])
			route.append(WalkStep.to(LANDING))
			return &"landing"
	_test.fail_test("no way out of a room called %s" % room)
	return &"landing"


## Between the end of the gallery and the posts, to the bank under the gallery.
func _go_on_from_hut(route: Array[WalkStep]) -> void:
	_go(route, [Vector2(-7.95, -94.0), Vector2(-7.3, -92.9), Vector2(-6.4, -91.6)])


func _gangway() -> Gangway:
	return _test.level.find_child("Gangway", true, false) as Gangway


func _hut() -> KeeperHut:
	return _test.level.find_child("KeeperHut", true, false) as KeeperHut


## On foot or swimming.
func _go(route: Array[WalkStep], places: Array[Vector2]) -> void:
	for place: Vector2 in places:
		route.append(WalkStep.to(Vector3(place.x, 0.0, place.y)).at_any_height())


## Places on a grid all over a room where her body has room while the water stands at this height: on the
## floor, or in the water at its surface or below the ceiling. "step_m" is about how far apart they are,
## and "edge_m" how far the outer ones are from the walls. With a step longer than the room these are its
## corners.
func places_in(room: StringName, height_m: float, step_m: float, edge_m: float = 0.36) -> Array[Vector3]:
	var box: AABB = ROOMS[room]
	var places: Array[Vector3] = []
	for x: float in _spread(box.position.x + edge_m, box.end.x - edge_m, step_m):
		for z: float in _spread(box.position.z + edge_m, box.end.z - edge_m, step_m):
			var place: Vector3 = feet_at(room, Vector2(x, z), height_m)
			if place.is_finite():
				places.append(place)
	return places


## Where her feet are if she is at this place in plan: on the highest thing in the room that she stands
## on without swimming, or as deep below the surface as a swimmer is. INF where there is no room for her.
func feet_at(room: StringName, plan: Vector2, height_m: float) -> Vector3:
	var box: AABB = ROOMS[room]
	var swims_at: float = height_m - LevelWalkTest.BALANCE.swim_from_m
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(plan.x, box.end.y - 0.05, plan.y), Vector3(plan.x, box.position.y - 2.6, plan.y), BodyProbe.GROUND_LAYERS)
	var hit: Dictionary = _test.player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return Vector3.INF
	var ground_y: float = (hit["position"] as Vector3).y
	if ground_y >= swims_at:
		var stands: Vector3 = Vector3(plan.x, ground_y, plan.y)
		if _has_room(stands, LevelWalkTest.BALANCE.stand_height_m):
			return stands
		# Crouching with her eyes under water she is nowhere by herself. Who crouches there when the water
		# comes is a case for moving water.
		var is_dry: bool = height_m - ground_y < LevelWalkTest.BALANCE.crouch_height_m - Player.EYES_BELOW_TOP_M
		return stands if is_dry and _has_room(stands, LevelWalkTest.BALANCE.crouch_height_m) else Vector3.INF
	# Below a ceiling she is as high as it lets her.
	var body_m: float = LevelWalkTest.BALANCE.swim_from_m + LevelWalkTest.BALANCE.swim_eyes_m + Player.EYES_BELOW_TOP_M
	var floats: Vector3 = Vector3(plan.x, minf(swims_at - AFLOAT_M, box.end.y - body_m - 0.01), plan.y)
	return floats if _has_room(floats, body_m) else Vector3.INF


func _has_room(feet: Vector3, body_m: float) -> bool:
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = LevelWalkTest.BALANCE.body_radius_m
	body.height = body_m - Player.STEP_SPACE_M
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = BodyProbe.GROUND_LAYERS
	query.transform.origin = feet + Vector3.UP * (Player.STEP_SPACE_M + body.height * 0.5)
	return _test.player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


static func _spread(from_m: float, to_m: float, step_m: float) -> Array[float]:
	if to_m <= from_m:
		return [(from_m + to_m) * 0.5]
	var count: int = maxi(ceili((to_m - from_m) / step_m), 1)
	var result: Array[float] = []
	for index: int in count + 1:
		result.append(lerpf(from_m, to_m, float(index) / count))
	return result
