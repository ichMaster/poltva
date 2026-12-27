extends Node
## Builds what is solid in the main hall: the models show it but have no bodies. The blocks go
## below the nodes Floor, Walls, Props and Connections of the zone. The sizes come from
## hall_layout.json; what only the scripts of the models know is in the constants here.
## The water wheel is solid only as long as it can be seen, see _on_water_level_changed().
## The lowest tier rises in a surge, so all its solids are shapes of one body, LowestTierBody.

const BALANCE: Balance = preload("res://data/balance.tres")
const SURGE: int = 1 << WaterSystem.State.SURGE

## Lower edge of the blocks that stand in the ground.
const DEPTH_Y: float = -2.0
const WALL_M: float = 0.3
## Room for the middle of a person beside a wall: the radius of the body and a little more.
const BODY_ROOM_M: float = 0.32

# hall_structure.py: brick pillars on the side walls, with their footing.
const PILASTERS: int = 6
const PILASTER_HALF_M: float = 0.55
const PILASTER_DEPTH_M: float = 0.4
const ARCH_PARTS: int = 8

# hall_tiers.py: the openings above the stairs, for the side +x, and how far they reach beyond
# the foot and the head of the stair.
const OPENING_X: Vector2 = Vector2(4.42, 5.33)
const OPENING_BEYOND_FOOT_M: float = 0.14
const OPENING_BEYOND_HEAD_M: float = 0.05
const STAIR_WIDTH_M: float = 0.76
## Rails: how far their middle is from the edge they guard.
const RAIL_HEIGHT_M: float = 1.0
const RAIL_THICKNESS_M: float = 0.05
const INNER_RAIL_M: float = 0.045
const BRIDGE_RAIL_M: float = 0.05
const END_RAIL_M: float = 0.06
## The rails along an opening end this much before its open side, so that somebody who has
## climbed out can walk away between them and the rail at the end of the deck.
const OPENING_RAIL_SHORT_M: float = 0.2
## How far beside the opening the links of the stairs at the ends of the hall lead to the deck.
const LINK_BESIDE_OPENING_M: float = 0.1
const LADDER_GAP_M: float = 0.8
const LONG_LADDER_GAP_M: float = 0.75
const WINCH_FROM: Vector3 = Vector3(4.12, 0.0, 20.34)
const WINCH_TO: Vector3 = Vector3(5.68, 0.96, 20.9)
const END_BRIDGE_OPEN_X: float = 1.45

# homes.py: the rows of homes end here. On the side -x they leave the middle free, and more of it
# at the foot of a stair.
const HOMES_END_Z: float = 18.5
const HOMES_MIDDLE_Z: float = 1.85
const HOMES_FROM_STAIR_M: float = 0.96

# canal.py: planks and stringers of a jetty, and the frame of the wheel with its pulley.
const JETTY_THICKNESS_M: float = 0.16
const WHEEL_FRAME_X: Vector2 = Vector2(-1.2, 1.5)
## With so much water over the wheel nobody sees it any more. A swimmer passes over it then, although her
## feet hang deeper.
const WHEEL_COVERED_M: float = 0.3
## The layer of everything solid.
const WHEEL_LAYER: int = 1

## What steps on a solid or on rungs sound like, by the title given to _solid(), _block() and
## _rungs(): the materials of the models. Whatever is not here is stone. The lowest tier is one
## body, so it says it in the scene of the zone.
const HEARD_AS: Dictionary[String, Block.Kind] = {
	"CanalBed": Block.Kind.SOFT,
	"TunnelBed": Block.Kind.SOFT,
	"Deck": Block.Kind.WOOD,
	"Bridge": Block.Kind.WOOD,
	"Rail": Block.Kind.WOOD,
	"Homes": Block.Kind.WOOD,
	"Jetty": Block.Kind.WOOD,
	"EndBridge": Block.Kind.WOOD,
	"Landing": Block.Kind.WOOD,
	"WaterWheel": Block.Kind.WOOD,
	"Lid": Block.Kind.WOOD,
	"Stair": Block.Kind.WOOD,
	"StairBody": Block.Kind.WOOD,
	"QuayLadder": Block.Kind.WOOD,
	"QuayLadderBody": Block.Kind.WOOD,
	"LongLadder": Block.Kind.METAL,
	"LongLadderBody": Block.Kind.METAL,
}

var _hall: Dictionary = HallLayout.section("hall")
var _tiers: Dictionary = HallLayout.section("tiers")
var _decks: Array = _tiers["deck_y"]
var _quay_y: float = _hall["quay_y"]
var _bed_y: float = _hall["canal_bed_y"]
var _half_width: float = float(_hall["width"]) * 0.5
var _half_length: float = float(_hall["length"]) * 0.5
var _top_y: float = _hall["vault_apex_y"]
var _inner_x: float = _tiers["inner_x"]
var _outer_x: float = _tiers["outer_x"]
var _end_z: float = _tiers["end_z"]
var _is_built: bool = false
## The stairs that the lids close from above, and their lids.
var _closed_stairs: Dictionary[Rungs, StairLid] = {}
## The stairs whose head is near the rail at the end of the deck.
var _end_stairs: Array[Rungs] = []

var _floor: Node3D
var _wheel: Block


## Everything stands before the first _ready, so that other scripts find it there.
func _enter_tree() -> void:
	if _is_built:
		return
	_is_built = true
	_floor = $"../Floor"
	_build_ground($"../Walls")
	_build_stubs($"../Connections")
	for index: int in _decks.size():
		_build_tier(index)
	_build_canal($"../Props")
	_build_ladders($"../Connections")


func _ready() -> void:
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	_on_water_level_changed(WaterSystem.get_height())
	for stair: Rungs in _end_stairs:
		_link_beside_the_opening(stair)
	for stair: Rungs in _closed_stairs:
		_let_only_up(stair, _closed_stairs[stair])


# --- Ground and walls ---------------------------------------------------------------------


func _build_ground(walls: Node3D) -> void:
	var canal_x: float = _hall["canal_half_width"]
	_solid(_floor, "CanalBed", Vector3(-canal_x, DEPTH_Y, -_half_length), Vector3(canal_x, _bed_y, _half_length))
	for side: float in [-1.0, 1.0]:
		# The sides of the quays are the walls of the canal.
		_solid(_floor, "Quay", Vector3(side * canal_x, DEPTH_Y, -_half_length),
				Vector3(side * _half_width, _quay_y, _half_length))
		_solid(walls, "SideWall", Vector3(side * _half_width, DEPTH_Y, -_half_length - WALL_M),
				Vector3(side * (_half_width + WALL_M), _top_y, _half_length + WALL_M))
		for index: int in PILASTERS:
			var z: float = _half_length * ((index + 0.5) * 2.0 / PILASTERS - 1.0)
			_solid(walls, "Pilaster", Vector3(side * (_half_width - PILASTER_DEPTH_M), _quay_y, z - PILASTER_HALF_M),
					Vector3(side * _half_width, _top_y, z + PILASTER_HALF_M))
	for end: float in [-1.0, 1.0]:
		var wall: Rect2 = _span(-_half_width, DEPTH_Y, _half_width, _top_y)
		for part: Rect2 in _cut(wall, _openings_in_end_wall(end)):
			_solid(walls, "EndWall", Vector3(part.position.x, part.position.y, end * _half_length),
					Vector3(part.end.x, part.end.y, end * (_half_length + WALL_M)))


func _openings_in_end_wall(end: float) -> Array[Rect2]:
	var radius: float = _hall["tunnel_radius"]
	var result: Array[Rect2] = [_span(-radius, DEPTH_Y, radius, _quay_y + radius)]
	var doors: Dictionary = HallLayout.section("openings")
	for key: String in doors:
		var door: Dictionary = doors[key]
		if float(door["end"]) == end:
			result.append(Rect2(float(door["x"]) - float(door["width"]) * 0.5, door["y"], door["width"], door["height"]))
	return result


## The tunnels behind both end walls, as far as they belong to the hall.
func _build_stubs(connections: Node3D) -> void:
	var radius: float = _hall["tunnel_radius"]
	var depth: float = _hall["tunnel_depth"]
	for end: float in [-1.0, 1.0]:
		var near: float = end * _half_length
		var far: float = near + end * depth
		_solid(connections, "TunnelBed", Vector3(-radius, DEPTH_Y, near), Vector3(radius, _bed_y, far))
		for side: float in [-1.0, 1.0]:
			_solid(connections, "TunnelWall", Vector3(side * radius, DEPTH_Y, near),
					Vector3(side * (radius + WALL_M), _quay_y, far))
		# Flat parts whose edges lie on the arch. They are thick enough to fill the corners of
		# the square opening in the end wall.
		var half_angle: float = PI / ARCH_PARTS * 0.5
		var inner: float = radius * cos(half_angle)
		var thickness: float = radius * sqrt(2.0) - inner
		for index: int in ARCH_PARTS:
			var angle: float = (2 * index + 1) * half_angle
			var size: Vector3 = Vector3(2.0 * (inner + thickness) * tan(half_angle), thickness, depth)
			var middle: Vector3 = Vector3(cos(angle), sin(angle), 0.0) * (inner + thickness * 0.5)
			_block(connections, "Arch", size, Transform3D(Basis(Vector3.BACK, angle - PI * 0.5),
					middle + Vector3(0.0, _quay_y, near + end * depth * 0.5)))


# --- Tiers --------------------------------------------------------------------------------


func _build_tier(index: int) -> void:
	var is_lowest: bool = index == 0
	var deck: Node3D = $"../Connections/LowestTierBody" if is_lowest else _floor
	var walls: Node3D = deck if is_lowest else $"../Walls"
	var top: float = _decks[index]
	var under: float = top - float(_tiers["deck_thickness"])
	var end_z: float = _end_z + END_RAIL_M
	for z: float in _tiers["bridge_z"]:
		# Its floor reaches the rails, as the longer boards of the model do.
		var half: float = float(_tiers["bridge_width"]) * 0.5 + BRIDGE_RAIL_M
		_solid(deck, "Bridge", Vector3(-_inner_x, under, z - half), Vector3(_inner_x, top, z + half))
		for edge: float in [z - half, z + half]:
			_rail(walls, top, Vector2(-_inner_x - INNER_RAIL_M, edge), Vector2(_inner_x + INNER_RAIL_M, edge))
	for side: float in [-1.0, 1.0]:
		var stairs: Array[Dictionary] = _stairs_to(index, side)
		var openings: Array[Rect2] = []
		for stair: Dictionary in stairs:
			openings.append(_opening(stair))
			_rails_around(walls, top, side, stair)
		for part: Rect2 in _cut(_span(_inner_x, -_end_z, _outer_x, _end_z), openings):
			_solid(deck, "Deck", Vector3(side * part.position.x, under, part.position.y),
					Vector3(side * part.end.x, top, part.end.y))
		_build_edges(walls, index, side, end_z)
		_build_homes(walls, index, side)
	if is_lowest:
		for side: float in [-1.0, 1.0]:
			for end: float in [-1.0, 1.0]:
				var turn: Vector3 = Vector3(side, 1.0, end)
				_solid(walls, "Winch", Vector3.UP * top + WINCH_FROM * turn, Vector3.UP * top + WINCH_TO * turn)


## Rails along the canal and at both ends, and a wall along the outer edge: the model has no
## rail there, but nothing may fall behind the homes.
func _build_edges(walls: Node3D, index: int, side: float, end_z: float) -> void:
	var top: float = _decks[index]
	var bridges: PackedVector2Array = []
	for z: float in _tiers["bridge_z"]:
		var half: float = float(_tiers["bridge_width"]) * 0.5 + BRIDGE_RAIL_M
		bridges.append(Vector2(z - half, z + half))
	var rail_x: float = side * (_inner_x + INNER_RAIL_M)
	_rail(walls, top, Vector2(rail_x, -end_z), Vector2(rail_x, end_z), bridges)
	var steps: PackedVector2Array = []
	if index == 0:
		for place: Array in HallLayout.section("quay_ladders")["places"]:
			if float(place[0]) == side:
				steps.append(_gap(place[1], LADDER_GAP_M))
	_rail(walls, top, Vector2(side * _outer_x, -end_z), Vector2(side * _outer_x, end_z), steps)
	for end: float in [-1.0, 1.0]:
		var gaps: PackedVector2Array = []
		if index == 1:
			gaps = _gaps_in_end_rail(side, end)
		_rail(walls, top, Vector2(side * _inner_x, end * end_z), Vector2(side * _outer_x, end * end_z), gaps)


## Gaps of the middle tier: at the landings to the doors and at the long ladders.
func _gaps_in_end_rail(side: float, end: float) -> PackedVector2Array:
	var result: PackedVector2Array = []
	var across: Array = HallLayout.section("landings")["x"]
	if signf(across[0]) == side:
		result.append(Vector2(across[0], across[1]))
	for place: Array in HallLayout.section("long_ladders")["places"]:
		if signf(place[0]) == side and signf(place[1]) == end:
			result.append(_gap(place[0], LONG_LADDER_GAP_M))
	return result


## Three sides of the opening above a stair have a rail. Its head is open.
func _rails_around(walls: Node3D, top: float, side: float, stair: Dictionary) -> void:
	var toward: float = signf(float(stair["head_z"]) - float(stair["foot_z"]))
	var foot: float = float(stair["foot_z"]) - toward * (OPENING_BEYOND_FOOT_M + INNER_RAIL_M)
	var head: float = float(stair["head_z"]) + toward * (OPENING_BEYOND_HEAD_M - OPENING_RAIL_SHORT_M)
	var near: float = side * (OPENING_X.x - INNER_RAIL_M)
	var far: float = side * (OPENING_X.y + INNER_RAIL_M)
	_rail(walls, top, Vector2(near, foot), Vector2(far, foot))
	_rail(walls, top, Vector2(near, foot), Vector2(near, head))
	_rail(walls, top, Vector2(far, foot), Vector2(far, head))


## The homes are closed: each row is one solid from the front to the outer edge. The rows of
## the upper tiers are as high as the walls, so that no floor is found on top of them.
func _build_homes(walls: Node3D, index: int, side: float) -> void:
	var top: float = _decks[index]
	var roof: float = _top_y
	if index == 0:
		roof = _tiers["lowest_homes_top_y"]
	elif index + 1 < _decks.size():
		roof = float(_decks[index + 1]) - float(_tiers["deck_thickness"])
	var rows: Array[Vector2] = [Vector2(-HOMES_END_Z, HOMES_END_Z)]
	if side < 0.0:
		rows = [Vector2(-HOMES_END_Z, _middle_end_of_homes(index, -1.0)), Vector2(_middle_end_of_homes(index, 1.0), HOMES_END_Z)]
	for row: Vector2 in rows:
		_solid(walls, "Homes", Vector3(side * float(_tiers["homes_x"][0]), top, row.x),
				Vector3(side * _outer_x, roof, row.y))


## Where the homes on the side -x stop before the middle of the hall.
func _middle_end_of_homes(index: int, end: float) -> float:
	var result: float = HOMES_MIDDLE_Z
	for stair: Dictionary in HallLayout.data()["stairs"]:
		var foot: float = float(stair["foot_z"]) * end
		if int(stair["from_tier"]) == index + 1 and float(stair["x"]) < 0.0 and foot > 0.0 and foot < HOMES_MIDDLE_Z:
			result = maxf(result, foot + HOMES_FROM_STAIR_M)
	return result * end


# --- Canal --------------------------------------------------------------------------------


func _build_canal(props: Node3D) -> void:
	var canal_x: float = _hall["canal_half_width"]
	var stairs: Dictionary = HallLayout.section("canal_stairs")
	for place: Array in stairs["places"]:
		_build_canal_stair(stairs, place[0], place[1], place[2])
	var ferry: Dictionary = HallLayout.section("ferry")
	for berth: Array in ferry["berths"]:
		var side: float = signf(berth[0])
		var half: float = float(ferry["jetty_width"]) * 0.5
		_solid($"../Connections", "Jetty", Vector3(side * float(ferry["jetty_end_x"]), _quay_y - JETTY_THICKNESS_M, float(berth[1]) - half),
				Vector3(side * canal_x, _quay_y, float(berth[1]) + half))
	_build_end_bridge($"../Connections", canal_x)
	var wheel: Dictionary = HallLayout.section("water_wheel")
	var axle: Vector3 = HallLayout.vector(wheel["position"])
	var reach: float = minf(wheel["radius"], _half_length + axle.z)
	_solid(props, "WaterWheel", Vector3(axle.x + WHEEL_FRAME_X.x, _bed_y, axle.z - reach),
			Vector3(axle.x + WHEEL_FRAME_X.y, axle.y + reach, axle.z + reach))
	_wheel = props.get_child(-1) as Block


## The wheel stands in the canal before the end wall, and in a surge its top is half a metre below the
## surface. Nobody would understand what holds her there.
func _on_water_level_changed(height: float) -> void:
	if not is_inside_tree():
		return
	var is_covered: bool = height > _wheel.bounds().end.y + WHEEL_COVERED_M
	if is_covered:
		_wheel.collision_layer = 0
	set_physics_process(not is_covered and _wheel.collision_layer == 0)


## The water has fallen. The wheel is solid again as soon as nobody is in it.
func _physics_process(_delta: float) -> void:
	var her: Target = get_tree().get_first_node_in_group(Target.PLAYER_GROUP) as Target
	if her != null and _wheel.bounds().grow(her.radius_m).has_point(her.global_position):
		return
	_wheel.collision_layer = WHEEL_LAYER
	set_physics_process(false)


## A ramp through the middles of the steps, behind the flat first one.
func _build_canal_stair(stairs: Dictionary, side: float, top_z: float, direction: float) -> void:
	var outer: float = side * float(_hall["canal_half_width"])
	var inner: float = outer - side * float(stairs["width"])
	var rise: float = (_quay_y - _bed_y) / (float(stairs["steps"]) + 1.0)
	var landing_z: float = top_z + direction * float(stairs["landing"])
	_solid($"../Connections", "CanalStairLanding", Vector3(inner, DEPTH_Y, top_z), Vector3(outer, _quay_y - rise, landing_z))
	var height: float = _quay_y - rise * 1.5 - _bed_y
	var length: float = height / rise * float(stairs["tread"])
	var ramp: Block = _block($"../Connections", "CanalStair", Vector3(absf(outer - inner), height, length), Transform3D(
			Basis(Vector3.UP, PI if direction < 0.0 else 0.0),
			Vector3((inner + outer) * 0.5, _bed_y + height * 0.5, landing_z + direction * length * 0.5)))
	ramp.form = Block.Form.RAMP


## The bridge at the arrival end. Its outer rail is open in the middle, where the footbridge of
## zone 2 arrives.
func _build_end_bridge(connections: Node3D, canal_x: float) -> void:
	var bridge: Dictionary = HallLayout.section("end_bridge")
	var top: float = bridge["y"]
	var inner: float = float(bridge["z"]) - float(bridge["width"]) * 0.5
	var outer: float = inner + float(bridge["width"])
	_solid(connections, "EndBridge", Vector3(-canal_x, top - 0.24, inner), Vector3(canal_x, top, outer))
	_rail(connections, top, Vector2(-canal_x, inner + BRIDGE_RAIL_M), Vector2(canal_x, inner + BRIDGE_RAIL_M))
	_rail(connections, top, Vector2(-canal_x, outer - BRIDGE_RAIL_M), Vector2(canal_x, outer - BRIDGE_RAIL_M),
			[Vector2(-END_BRIDGE_OPEN_X, END_BRIDGE_OPEN_X)])


# --- Ways up ------------------------------------------------------------------------------


func _build_ladders(connections: Node3D) -> void:
	var landing: Dictionary = HallLayout.section("landings")
	var y: float = landing["y"]
	for end: float in [-1.0, 1.0]:
		var from: Vector3 = Vector3(landing["x"][0], y - float(_tiers["deck_thickness"]), end * float(landing["z"][0]))
		var to: Vector3 = Vector3(landing["x"][1], y, end * float(landing["z"][1]))
		_solid(connections, "Landing", from, to)
		for x: float in [from.x + RAIL_THICKNESS_M * 0.5, to.x - RAIL_THICKNESS_M * 0.5]:
			_rail(connections, y, Vector2(x, end * (_end_z + END_RAIL_M)), Vector2(x, to.z))
	var quay: Dictionary = HallLayout.section("quay_ladders")
	for place: Array in quay["places"]:
		var side: float = place[0]
		var foot: Vector3 = Vector3(side * float(quay["foot_x"]), _quay_y, place[1])
		var lean: float = float(quay["foot_x"]) - float(quay["edge_x"])
		var ladder: Rungs = _ladder(connections, "QuayLadder", foot, Vector3(-side, 0.0, 0.0), float(_decks[0]) - _quay_y, lean, 0.6)
		ladder.closed_in = SURGE
		# Shut together with the lids until the tier is down again.
		ladder.add_to_group(StairLid.GROUP)
	var long: Dictionary = HallLayout.section("long_ladders")
	for place: Array in long["places"]:
		_ladder(connections, "LongLadder", Vector3(place[0], long["bottom_y"], place[1]), Vector3(0.0, 0.0, -signf(place[1])),
				float(long["top_y"]) - float(long["bottom_y"]), 0.0, long["width"])
	for stair: Dictionary in HallLayout.data()["stairs"]:
		_build_stair(connections, stair)


## A steep stair. At the ends of the hall its rungs are a little steeper than what the model shows:
## a person at the head would stand in the rail at the end of the deck.
func _build_stair(connections: Node3D, stair: Dictionary) -> void:
	var tier: int = int(stair["from_tier"])
	var low: float = _decks[tier - 1]
	var height: float = float(_decks[tier]) - low
	var foot: float = stair["foot_z"]
	var head: float = stair["head_z"]
	var toward: Vector3 = Vector3(0.0, 0.0, signf(head - foot))
	_ladder_body(connections, "StairBody", Vector3(stair["x"], low, foot), toward, height, absf(head - foot), STAIR_WIDTH_M)
	var head_limit: float = _end_z + END_RAIL_M - RAIL_THICKNESS_M * 0.5 - BODY_ROOM_M - Rungs.LANDING_M
	head = clampf(head, -head_limit, head_limit)
	var rungs: Rungs = _rungs(connections, "Stair", Vector3(stair["x"], low, foot), toward, height, absf(head - foot), STAIR_WIDTH_M)
	if absf(head) < absf(float(stair["head_z"])):
		_end_stairs.append(rungs)
	if tier > 1:
		return
	var opening: Rect2 = _opening(stair)
	var lid: StairLid = StairLid.new()
	lid.name = "Lid_%d" % (_closed_stairs.size() + 1)
	lid.setup(opening.size)
	lid.add_to_group(_surface_of("Lid"))
	lid.position = Vector3(signf(stair["x"]) * opening.get_center().x, _decks[tier], opening.get_center().y)
	connections.add_child(lid)
	_closed_stairs[rungs] = lid


## In a surge the lid lets people pass only from below, from the deck that has been lifted. The
## link that the rungs make themselves leads both ways, so it is closed then.
func _let_only_up(stair: Rungs, lid: StairLid) -> void:
	var both_ways: RouteLink = _link_of(stair)
	both_ways.closed_in |= SURGE
	var way_up: RouteLink = RouteLink.new()
	way_up.name = "WayUp"
	way_up.one_way = true
	way_up.closed_in = ~SURGE & 7
	lid.add_child(way_up)
	way_up.global_position = stair.climber_at(BALANCE.lowest_tier_lift_m)
	way_up.target = way_up.to_local(both_ways.get_to())


## Between the opening and the rail at the end of the deck there is room for a person, but the
## navigation mesh keeps 0.3 m away from both and has no floor there. So the link of the stair
## ends one step further, beside the opening.
func _link_beside_the_opening(stair: Rungs) -> void:
	var landing: Vector3 = stair.get_landing()
	landing.x = signf(landing.x) * (OPENING_X.x - LINK_BESIDE_OPENING_M)
	var link: RouteLink = _link_of(stair)
	link.target = link.to_local(landing)


func _link_of(rungs: Rungs) -> RouteLink:
	return rungs.find_children("*", "RouteLink", true, false)[0]


## Rungs together with the solid ladder that nobody can walk through.
func _ladder(place: Node3D, title: String, foot: Vector3, toward: Vector3, height: float, lean: float, width: float) -> Rungs:
	_ladder_body(place, title + "Body", foot, toward, height, lean, width)
	return _rungs(place, title, foot, toward, height, lean, width)


func _rungs(place: Node3D, title: String, foot: Vector3, toward: Vector3, height: float, lean: float, width: float) -> Rungs:
	var rungs: Rungs = Rungs.new()
	rungs.name = title
	rungs.height = height
	rungs.lean = lean
	rungs.width = width
	rungs.shown = false
	rungs.transform = Transform3D(Basis.looking_at(toward), foot)
	rungs.add_to_group(_surface_of(title))
	place.add_child(rungs, true)
	return rungs


## A thin slab just behind the line from the foot to the head, seen from the climber.
func _ladder_body(place: Node3D, title: String, foot: Vector3, toward: Vector3, height: float, lean: float, width: float) -> void:
	var thickness: float = 0.06
	# It ends below the floor at the head, so that nobody stumbles over it there.
	var up: float = height - 0.12
	var ahead: float = lean * up / height
	var slope: Transform3D = Transform3D(Basis(Vector3.RIGHT, -atan2(lean, height)), Vector3(0.0, up * 0.5, -ahead * 0.5))
	_block(place, title, Vector3(width, Vector2(up, ahead).length(), thickness),
			Transform3D(Basis.looking_at(toward), foot) * slope.translated_local(Vector3(0.0, 0.0, -thickness * 0.5)))


# --- Helpers ------------------------------------------------------------------------------


func _heard_as(title: String) -> Block.Kind:
	return HEARD_AS.get(title, Block.Kind.STONE)


func _surface_of(title: String) -> StringName:
	return Block.SURFACES[_heard_as(title)]


func _stairs_to(index: int, side: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for stair: Dictionary in HallLayout.data()["stairs"]:
		if int(stair["from_tier"]) == index and signf(stair["x"]) == side:
			result.append(stair)
	return result


## The opening above a stair as x and z, for the side +x.
func _opening(stair: Dictionary) -> Rect2:
	var toward: float = signf(float(stair["head_z"]) - float(stair["foot_z"]))
	return _span(OPENING_X.x, float(stair["foot_z"]) - toward * OPENING_BEYOND_FOOT_M,
			OPENING_X.y, float(stair["head_z"]) + toward * OPENING_BEYOND_HEAD_M)


## A thin wall along a line parallel to x or z, given as (x, z), with gaps along that line.
func _rail(place: Node3D, floor_y: float, from: Vector2, to: Vector2, gaps: PackedVector2Array = []) -> void:
	var along_x: bool = is_equal_approx(from.y, to.y)
	var start: float = minf(from.x, to.x) if along_x else minf(from.y, to.y)
	var end: float = maxf(from.x, to.x) if along_x else maxf(from.y, to.y)
	var holes: Array[Rect2] = []
	for gap: Vector2 in gaps:
		holes.append(_span(gap.x, 0.0, gap.y, RAIL_HEIGHT_M))
	var half: float = RAIL_THICKNESS_M * 0.5
	for part: Rect2 in _cut(_span(start, 0.0, end, RAIL_HEIGHT_M), holes):
		var low: Vector3 = Vector3(part.position.x, floor_y, from.y - half)
		var high: Vector3 = Vector3(part.end.x, floor_y + RAIL_HEIGHT_M, from.y + half)
		if not along_x:
			low = Vector3(from.x - half, floor_y, part.position.x)
			high = Vector3(from.x + half, floor_y + RAIL_HEIGHT_M, part.end.x)
		_solid(place, "Rail", low, high)


func _gap(middle: float, width: float) -> Vector2:
	return Vector2(middle - width * 0.5, middle + width * 0.5)


## The rectangle between two corners given in any order.
func _span(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	return Rect2(x0, y0, x1 - x0, y1 - y0).abs()


## Divides a rectangle into rectangles that leave the holes free.
func _cut(outline: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var lines: Array[float] = [outline.position.x, outline.end.x]
	for hole: Rect2 in holes:
		for x: float in [hole.position.x, hole.end.x]:
			if x > outline.position.x and x < outline.end.x and x not in lines:
				lines.append(x)
	lines.sort()
	var result: Array[Rect2] = []
	for index: int in lines.size() - 1:
		var column: Rect2 = _span(lines[index], outline.position.y, lines[index + 1], outline.end.y)
		var inside: Array[Rect2] = holes.filter(func(hole: Rect2) -> bool:
			return hole.position.x < column.get_center().x and hole.end.x > column.get_center().x)
		inside.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.y < b.position.y)
		var from: float = column.position.y
		for hole: Rect2 in inside:
			if hole.position.y > from:
				result.append(_span(column.position.x, from, column.end.x, hole.position.y))
			from = maxf(from, hole.end.y)
		if from < column.end.y:
			result.append(_span(column.position.x, from, column.end.x, column.end.y))
	return result


## A solid box between two corners: a shape of the moving body, or a block of its own.
func _solid(place: Node3D, title: String, from: Vector3, to: Vector3) -> void:
	var box: AABB = AABB(from, to - from).abs()
	if place is not AnimatableBody3D:
		_block(place, title, box.size, Transform3D(Basis.IDENTITY, box.get_center()))
		return
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = title
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = box.size
	shape.position = box.get_center()
	place.add_child(shape, true)


func _block(place: Node3D, title: String, size: Vector3, transform: Transform3D) -> Block:
	var block: Block = Block.new()
	block.name = title
	block.kind = Block.Kind.HIDDEN
	block.heard_as = _heard_as(title)
	block.size = size
	block.transform = transform
	place.add_child(block, true)
	return block
