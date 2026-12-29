extends LevelWalkTest
## What is drawn on the two maps, held against the level: every thing stands where it is, in every water, and
## neither of them tells what the people of the station would not tell her. Which ways are open in which water,
## how she gets a map and how it is held are in tests/test_trade.gd, the abandoned tunnels, which are only on the
## true one, in tests/test_player_map_tunnels.gd, and what differs from language to language in
## tests/test_player_map_languages.gd.

const STATES: Array[WaterSystem.State] = [DROUGHT, WORKING, SURGE]
## The true map and the other one, each in both languages.
const MAPS_AND_LANGUAGES: Array[Array] = [[true, "uk"], [false, "uk"], [true, "en"], [false, "en"]]
## So far a thing may stand from its place in the level, and so far the name from the thing, on the sheet.
const NEAR_M: float = 1.0
const NAME_NEAR: float = 40.0
## No smaller letters: on a screen that is 720 pixels high they are about 12 pixels.
const LEAST_LETTERS: float = 15.0
## What must not stand on it, in each language. She finds it out herself.
const FORBIDDEN: Dictionary[String, Array] = {
	"uk": ["ШЛЮЗ", "ОСТАП", "ЦЕГЛ", "ОБХІД", "ДВЕРІ", "ГРЕБЛ", "ВОРОТА", "ВУСАТ", "ЗАСУВ", "ЗСЕРЕДИНИ"],
	"en": [
		"SLUICE", "OSTAP", "BRICK", "WALKER", "WALKWAY", "BYPASS", "DOOR", "GATE", "WHISKER", "FEELER", "BOLT", "VALVE",
		"INSIDE", "HIDDEN", "SECRET",
	],
}
## Short words that are also a part of others, like "СЕРЕДНІЙ".
const FORBIDDEN_WORDS: Dictionary[String, Array] = {
	"uk": ["ДНО", "ДНА", "ДНІ", "ДНОМ"], "en": ["BED", "BOTTOM", "DAM", "KEEPER"],
}
## The words that make the difference between the two maps, in each language.
const TUNNELS: Dictionary[String, Array] = {"uk": ["ЗАКИНУТІ", "ТУНЕЛІ"], "en": ["ABANDONED", "TUNNELS"]}
const OF_SYCH: Dictionary[String, String] = {"uk": "МАПА СИЧА", "en": "SYCH'S MAP"}
const OF_YURCHYK: Dictionary[String, String] = {"uk": "МАПА ЮРЧИКА", "en": "YURCHYK'S MAP"}
const KEEP_OUT: Dictionary[String, String] = {"uk": "НЕ ХОДИ!", "en": "KEEP OUT!"}
## The solid parts in level/zones/zone_3_hall.tscn that stand for a thing on the map.
const BODIES: Dictionary[StringName, String] = {
	&"oil": "Stall1", &"fish_stall": "Stall2", &"cloth": "Stall3", &"matches": "Stall4", &"pots": "Stall5",
	&"cress_left": "CressShelves1", &"cress_right": "CressShelves2", &"cress_far": "CressShelves3",
	&"stove": "Stove", &"food": "Bench2", &"lamps": "LampTable", &"soap": "SoapCauldron", &"dynamo": "Dynamo",
	&"fish_rack_near": "FishRack1", &"fish_rack_far": "FishRack2", &"nets": "FishingNet", &"marks": "MarkWorking",
}
const PEOPLE: Dictionary[StringName, String] = {
	&"guard": "FootbridgeGuard", &"hnat": "Hnat", &"yurchyk": "Yurchyk", &"teofila": "Teofila",
}
## The floor on which each plan is, and the one to which a ladder or a stair with this name leads.
const FLOORS: Dictionary[StringName, float] = {
	MapPlaces.QUAYS: QUAY_Y, MapPlaces.LOWEST: LOWEST_TIER_Y, MapPlaces.MIDDLE: MIDDLE_TIER_Y, MapPlaces.TOP: TOP_TIER_Y,
}
const LEADS_TO: Dictionary[String, float] = {
	"ВНИЗ": QUAY_Y, "НА НИЖНІЙ": LOWEST_TIER_Y, "НА СЕРЕДНІЙ": MIDDLE_TIER_Y, "НА ВЕРХНІЙ": TOP_TIER_Y,
}


func after_each() -> void:
	_speak(Settings.FIRST_LANGUAGE)
	super()


func test_every_thing_stands_where_it_is_in_the_level() -> void:
	var held: int = 0
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		await wait_physics_frames(3)
		for thing: MapPlaces.Thing in MapPlaces.get_things(state):
			if thing.way != &"" or thing.id == &"market_flooded":
				continue
			var there: Vector3 = _in_the_level(thing, state)
			assert_lt(thing.place.distance_to(Vector2(there.x, there.z)), NEAR_M, "%s, %s: it is at %.1v" % [thing.id, _name(state), there])
			held += 1
	gut.p("%d things" % held)
	assert_gt(held, 60)


## Each stands at the rungs that lead there, and these are open or shut as the map says.
func test_every_ladder_and_stair_leads_where_its_name_says() -> void:
	var known: Dictionary[Rungs, bool] = {}
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		await wait_physics_frames(3)
		for thing: MapPlaces.Thing in MapPlaces.get_things(state):
			if thing.way == &"":
				continue
			var ends: Array[float] = [FLOORS[thing.plan], LEADS_TO[tr(thing.text)]]
			ends.sort()
			var nearest: Rungs = _rungs_between(thing.place, ends[0], ends[1])
			if nearest == null:
				fail_test("%s: no rungs between these floors at %.1v" % [thing.id, thing.place])
				continue
			known[nearest] = true
			var is_open: bool = nearest.is_open_in(state)
			if thing.way == &"lower_stairs_down":
				# The lid over them lets everybody up, and nobody down.
				is_open = is_open and not (state == SURGE and _has_lid(nearest))
			assert_eq(MapWays.is_open(thing.way, state), is_open, "%s, %s" % [thing.id, _name(state)])
	# All of the hall except those that only lead out of the water of the canal.
	for node: Node in get_tree().get_nodes_in_group(Rungs.GROUP):
		var found: Rungs = node as Rungs
		if absf(found.global_position.z) < 22.0 and found.global_position.y > 0.0:
			assert_true(known.has(found), "the ladder at %.1v is on the map" % found.global_position)


func test_the_boat_is_where_it_lies_in_every_water() -> void:
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		await wait_physics_frames(3)
		var sheet: WatchedMapSheet = await _drawn(state)
		assert_has(sheet.words, "ЧОВЕН", _name(state))
		var hull: Vector3 = (ferry().get_node("Hull") as Node3D).global_position
		assert_almost_eq(MapPlaces.BERTHS[0], Vector2(hull.x, hull.z), Vector2(0.05, 0.05), _name(state))
	for index: int in 2:
		var berth: Array = (HallLayout.section("ferry")["berths"] as Array)[index]
		assert_almost_eq(MapPlaces.BERTHS[index], Vector2(float(berth[0]), float(berth[1])), Vector2(0.01, 0.01))


## The walls, the galleries, the bridges, the cages and the two doors of the middle tier.
func test_the_plans_have_the_measures_of_the_level() -> void:
	var hall: Dictionary = HallLayout.section("hall")
	assert_almost_eq(MapPlaces.HALL_END_Z * 2.0, float(hall["length"]), 0.01)
	assert_almost_eq(MapPlaces.HALL_HALF * 2.0, float(hall["width"]), 0.01)
	assert_almost_eq(MapPlaces.CANAL_HALF, float(hall["canal_half_width"]), 0.01)
	var tiers: Dictionary = HallLayout.section("tiers")
	assert_almost_eq(MapPlaces.RAIL_X, float(tiers["inner_x"]), 0.01)
	assert_almost_eq(MapPlaces.OUTER_X, float(tiers["outer_x"]), 0.01)
	assert_almost_eq(MapPlaces.HOMES_X, float((tiers["homes_x"] as Array)[0]), 0.01)
	assert_almost_eq(MapPlaces.TIER_END_Z, float(tiers["end_z"]), 0.01)
	for z: float in tiers["bridge_z"]:
		assert_has(MapPlaces.BRIDGES_Z, z)
	assert_almost_eq(MapPlaces.END_BRIDGE_Z, float(HallLayout.section("end_bridge")["z"]), 0.01)
	var cages: Array[Node] = _cages_of_the_hall()
	assert_eq(cages.size(), MapPlaces.CAGES.size())
	for cage: Node3D in cages:
		var place: Vector2 = Vector2(cage.global_position.x, cage.global_position.z)
		assert_true(MapPlaces.CAGES.any(func(drawn: Vector2) -> bool: return drawn.distance_to(place) < 0.1), cage.name)
	var door: Vector3 = (level.find_child("DoorToHall", true, false) as Node3D).global_position
	assert_lt(MapPlaces.BOARDED_DOOR.distance_to(Vector2(door.x, door.z)), 0.5)
	assert_almost_eq(door.y, MIDDLE_TIER_Y, 0.01)
	var bell_room: Vector3 = _zone(4).get_entry(WORKING)
	assert_true(MapPlaces.BELL_ROOM_SPACE.has_point(Vector2(bell_room.x, bell_room.z)))


## On the true map something is boarded up at the end of the middle tier, and there are abandoned tunnels
## behind it. In every water the same. Nobody has told the boy how to get in.
func test_the_boarded_door_has_its_name_and_no_way_leads_through_it(language: String = use_parameters(["uk", "en"])) -> void:
	_speak(language)
	var tunnels: Array[String] = Array(TUNNELS[language], TYPE_STRING, &"", null)
	var boarded: Vector2 = MapPlaces.at(MapPlaces.MIDDLE, MapPlaces.BOARDED_DOOR)
	for state: WaterSystem.State in STATES:
		var sheet: WatchedMapSheet = await _drawn(state)
		var title: String = _name(state)
		for word: String in tunnels + [OF_SYCH[language]]:
			assert_eq(sheet.words.count(word), 1, "%s: %s" % [title, word])
		assert_gt(sheet.words.count("?"), 0, "%s: he does not know all of it" % title)
		var name_box: Rect2 = _box_of(sheet, tunnels[0]).merge(_box_of(sheet, tunnels[1]))
		assert_lt(_distance_to(name_box, boarded), 110.0, "%s: the name stands beside the door" % title)
		assert_gt(name_box.position.x, boarded.x, "%s: behind the end wall of the hall" % title)
		var boards: int = 0
		for index: int in sheet.lines.size():
			if sheet.lines[index][0].distance_to(boarded) < 26.0 and sheet.lines[index][-1].distance_to(boarded) < 26.0:
				assert_ne(sheet.colors[index], MapSheet.RED, title)
				boards += 1
		assert_gt(boards, 4, "%s: boards are drawn over the door" % title)
		for point: Vector2 in sheet.get_red_points():
			assert_gt(point.distance_to(boarded), 60.0, "%s: no way leads to the door" % title)
			# The dash of the legend is the only red line on that side.
			if point.x > boarded.x:
				assert_lt(point.distance_to(MapSheet.LEGEND[0][1] as Vector2), 25.0, "%s: no way leads behind the end wall" % title)


## Yurchyk hands out what he is told to draw: a wall with the earth behind it, as everywhere.
func test_the_map_of_yurchyk_leaves_the_tunnels_out(language: String = use_parameters(["uk", "en"])) -> void:
	_speak(language)
	var boarded: Vector2 = MapPlaces.at(MapPlaces.MIDDLE, MapPlaces.BOARDED_DOOR)
	var middle: MapPlaces.Plan = MapPlaces.PLANS[MapPlaces.MIDDLE]
	var end_of_gallery: Vector2 = middle.at(Vector2(2.7, -MapPlaces.TIER_END_Z))
	# The paper right of the hall, below the name of the water and above the legend.
	var free: Rect2 = Rect2(end_of_gallery.x + 12.0, 95.0, MapSheet.WIDTH, 405.0)
	for state: WaterSystem.State in STATES:
		var sheet: WatchedMapSheet = await _drawn(state, false)
		var title: String = _name(state)
		assert_has(sheet.words, OF_YURCHYK[language], title)
		for word: String in TUNNELS[language] + ["?", KEEP_OUT[language], OF_SYCH[language]]:
			assert_does_not_have(sheet.words, word, title)
		var drawn: PackedVector2Array = sheet.waves.duplicate()
		drawn.append_array(sheet.crosses)
		for line: PackedVector2Array in sheet.lines:
			drawn.append_array(line)
		for entry: Array in sheet.signs:
			drawn.append(entry[1] as Vector2)
		for entry: Array in sheet.get_names():
			drawn.append((entry[1] as Rect2).get_center())
		for point: Vector2 in drawn:
			assert_false(free.has_point(point), "%s: something is drawn at %.0v" % [title, point])
		# The wall is the same as that of the hall below: nothing tells that a door is there.
		assert_true(_has_earth(sheet, end_of_gallery), "%s: earth behind the wall" % title)
		var on_the_true_one: WatchedMapSheet = await _drawn(state)
		assert_false(_has_earth(on_the_true_one, end_of_gallery), title)
		for line: PackedVector2Array in sheet.lines:
			assert_false(line[0].distance_to(boarded) < 26.0 and line[-1].distance_to(boarded) < 26.0, "%s: no boards" % title)
		# Everything else is the same.
		var other_words: Array[String] = on_the_true_one.words.duplicate()
		for entry: Array in MapTunnels.get_names():
			other_words.erase(tr(entry[0] as String))
		other_words[other_words.find(OF_SYCH[language])] = OF_YURCHYK[language]
		assert_eq(_sorted(sheet.words), _sorted(other_words), title)
		assert_eq(sheet.ways, on_the_true_one.ways, title)
		assert_eq(sheet.get_red_points().size(), on_the_true_one.get_red_points().size(), title)


## The people know what is in their station, and each of them would keep quiet about the rest.
func test_neither_map_tells_what_she_has_to_find_out(case: Array = use_parameters(MAPS_AND_LANGUAGES)) -> void:
	var is_true: bool = case[0]
	var language: String = case[1]
	_speak(language)
	var quays: MapPlaces.Plan = MapPlaces.PLANS[MapPlaces.QUAYS]
	var bed: Rect2 = quays.space(Vector2(-2.6, 20.0), Vector2(2.6, -22.4))
	var basins: Array[Rect2] = [
		MapTunnels.space(MapTunnels.HALL_BASIN),
		MapTunnels.LOWER.space(MapTunnels.LOWER_ROOMS[&"basin"].position, MapTunnels.LOWER_ROOMS[&"basin"].end)]
	for state: WaterSystem.State in STATES:
		var sheet: WatchedMapSheet = await _drawn(state, is_true)
		var title: String = _name(state)
		for word: String in sheet.words:
			for part: String in FORBIDDEN[language]:
				assert_false(word.contains(part), "%s: %s" % [title, word])
			for part: String in word.split(" "):
				assert_does_not_have(FORBIDDEN_WORDS[language], part, "%s: %s" % [title, word])
		for index: int in sheet.lines.size():
			for point: Vector2 in sheet.lines[index]:
				if sheet.colors[index] == MapSheet.RED and bed.has_point(point):
					assert_eq(state, WORKING, "%s: a way in the canal at %.0v" % [title, point])
					assert_between(point.x, quays.at(MapPlaces.BERTHS[1]).x - 5.0, quays.at(MapPlaces.BERTHS[0]).x + 5.0, "%s: only the ferry" % title)
				# On the paper right of the hall there is the earth beside its wall and then the legend.
				if point.y > 520.0 and point.x > quays.at(Vector2(0.0, -23.2)).x:
					assert_gt(point.x, 1325.0, "%s: nothing is drawn behind the end wall at the canal" % title)
		var in_basins: int = 0
		for point: Vector2 in sheet.waves:
			var is_in_basin: bool = basins.any(func(basin: Rect2) -> bool: return basin.has_point(point))
			in_basins += int(is_in_basin)
			assert_true(state != DROUGHT or is_in_basin, "%s: the canal has no water in a drought, and no pools are drawn, %.0v" % [title, point])
		assert_eq(in_basins > 0, is_true, "%s: the basins behind the wall" % title)
		assert_eq(sheet.waves.size() > in_basins, state != DROUGHT, title)
	for thing: MapPlaces.Thing in MapPlaces.THINGS:
		assert_between(thing.place.y, -22.5, 97.2, "%s is in front of the end wall" % thing.id)


## On the true map. What is behind the wall is drawn without a red line, with no sign but ladders, and with
## nothing of what she is to find there: the gates, the dam, the old wheel, the bolt, the cable and the room of
## the one who hides. Each of them has a place where something is missing or a wall is drawn.
func test_the_tunnels_give_none_of_their_secrets_away() -> void:
	var hall: Rect2 = MapTunnels.space(MapTunnels.HALL)
	var old_passage: Rect2 = MapTunnels.space(MapTunnels.OLD_PASSAGE)
	for state: WaterSystem.State in STATES:
		var sheet: WatchedMapSheet = await _drawn(state)
		var title: String = _name(state)
		var behind: float = MapPlaces.at(MapPlaces.MIDDLE, MapPlaces.BOARDED_DOOR).x + 26.0
		for entry: Array in sheet.signs:
			var place: Vector2 = entry[1]
			if place.x > behind and place.y < 520.0:
				assert_eq(entry[0], &"ladder", "%s: the sign at %.0v" % [title, place])
				assert_eq(entry[2], MapSheet.PENCIL, title)
		for index: int in sheet.lines.size():
			for point: Vector2 in sheet.lines[index]:
				if point.x > behind and point.y > 95.0 and point.y < 530.0:
					assert_ne(sheet.colors[index], MapSheet.RED, "%s: no way, %.0v" % [title, point])
		assert_eq(sheet.crosses.filter(func(cross: Vector2) -> bool: return cross.x > behind and cross.y < 520.0), [] as Array[Vector2], title)
		# The passage under the canal: only its end at the old hall, and a question mark before the other one.
		assert_true(MapTunnels.QUESTIONS.any(func(mark: Vector2) -> bool:
			return mark.x < old_passage.position.x and absf(mark.y - old_passage.get_center().y) < 10.0), "he does not know how it goes on")
		assert_gt(old_passage.position.x - behind, 50.0, "far from the hall")
	# One who hides there: his door in the wall of the bank, and the back door of his room, are drawn as walls.
	for secret: String in ["KeeperDoor", "BackDoor"]:
		var there: Vector3 = (_zone(6).get_node("Props/" + secret) as Node3D).global_position
		for door: StringName in MapTunnels.DOORS:
			var space: Rect2 = MapTunnels.DOORS[door].space
			assert_false(space.grow(0.4).has_point(Vector2(there.x, there.z)), "%s is on the map as %s" % [secret, door])
	assert_true(hall.has_point(MapTunnels.at(Vector2(0.0, -93.0))), "the gates are in the hall")
	var said: String = FileAccess.get_file_as_string("res://player/player_map_tunnels_drawing.gd").to_lower()
	for secret: String in ["gate", "dam", "sluice", "wheel", "bolt", "bell", "keeper_", "ostap"]:
		assert_false(said.contains("maptunnels.%s" % secret) or said.contains("_draw_%s" % secret), "nothing draws %s" % secret)


## The names of the floors and the banks, of the ways in and of the most important things.
func test_what_a_newcomer_looks_for_is_on_it(case: Array = use_parameters(MAPS_AND_LANGUAGES)) -> void:
	var is_true: bool = case[0]
	var is_english: bool = case[1] == "en"
	_speak(case[1] as String)
	var always: Array[String] = [
		"СУХИЙ БРІД", "ВЕРХНІЙ ЯРУС", "СЕРЕДНІЙ ЯРУС", "НИЖНІЙ ЯРУС", "ЛІВИЙ БЕРІГ", "ПРАВИЙ БЕРІГ", "ВХІД", "МІСТОК", "ВАРТА",
		"ДЗВІН", "ТЕОФІЛА", "СТАРШИНА ГНАТ", "ОЛІЯ", "КОЛЕСО", "ЧОВЕН", "НАРИ", "СХОДИ", "ДРАБИНА", "РИНОК", "Є ХІД",
		"НЕМА ХОДУ", "ПЕРЕВІЗ",
	]
	var only_dry: Array[String] = ["ПІЧ", "ЇЖА", "РИБА", "КРЕС-САЛАТ", "ПОЗНАЧКИ"]
	if is_english:
		always = [
			"DRY FORD", "TOP TIER", "MIDDLE TIER", "LOWEST TIER", "LEFT BANK", "RIGHT BANK", "WAY IN", "BRIDGE", "GUARD",
			"BELL", "TEOFILA", "HNAT, THE HEAD", "OIL", "WATER WHEEL", "BOAT", "BUNKS", "STAIRS", "LADDER", "MARKET", "WAY OPEN",
			"NO WAY THROUGH", "FERRY",
		]
		only_dry = ["STOVE", "FOOD", "FISH", "CRESS", "MARKS"]
	for state: WaterSystem.State in STATES:
		var sheet: WatchedMapSheet = await _drawn(state, is_true)
		for word: String in always:
			assert_has(sheet.words, word, _name(state))
		for word: String in only_dry:
			assert_eq(sheet.words.has(word), state != SURGE, "%s, %s: it is under water in a surge" % [word, _name(state)])
		assert_true(sheet.words.any(func(word: String) -> bool: return word.begins_with("YURCHYK" if is_english else "ЮРЧИК")), _name(state))
		assert_gt(sheet.signs.filter(func(entry: Array) -> bool: return entry[0] == &"bunk").size(), 20, "the homes on the tiers")


func test_every_name_can_be_read(case: Array = use_parameters(MAPS_AND_LANGUAGES)) -> void:
	var is_true: bool = case[0]
	_speak(case[1] as String)
	for state: WaterSystem.State in STATES:
		var sheet: WatchedMapSheet = await _drawn(state, is_true)
		var paper: Rect2 = Rect2(Vector2.ZERO, Vector2(MapSheet.WIDTH, MapSheet.HEIGHT)).grow(-18.0)
		var names: Array[Array] = sheet.get_names()
		for index: int in names.size():
			var box: Rect2 = names[index][1]
			var title: String = "%s: %s" % [_name(state), names[index][0]]
			assert_gte(names[index][2] as float, LEAST_LETTERS, title)
			assert_true(paper.encloses(box), "%s is on the paper, %s" % [title, box])
			# Where two folds meet, the paper has a hole.
			for hole: float in [MapSheet.WIDTH / 3.0, MapSheet.WIDTH * 2.0 / 3.0]:
				assert_gt(_distance_to(box, Vector2(hole, MapSheet.HEIGHT * 0.5)), 10.0, title)
			for other: int in index:
				assert_false(box.intersects(names[other][1] as Rect2), "%s and %s" % [title, names[other][0]])
		for thing: MapPlaces.Thing in MapPlaces.get_things(state):
			var sign_place: Vector2 = MapSheet.get_sign_place(thing)
			var sign_box: Rect2 = Rect2(sign_place, Vector2.ZERO).grow(thing.get_sign_size() * 0.5 - 2.0)
			var title: String = "%s: %s" % [_name(state), thing.id]
			if thing.text != "" and thing.sign_name != &"":
				var long: float = MapLetters.measure(tr(thing.text), thing.height)
				var box: Rect2 = Rect2(sign_place + thing.get_text_at(), Vector2.ZERO).grow_individual(
					long * 0.5, thing.height * 0.5, long * 0.5, thing.height * 0.5)
				assert_lt(_gap(box, sign_box), NAME_NEAR, "%s: the name is beside its sign" % title)
			if thing.sign_name == &"":
				continue
			for entry: Array in names:
				assert_false(sign_box.intersects(entry[1] as Rect2), "%s lies under %s" % [title, entry[0]])


func test_every_sign_can_be_drawn() -> void:
	for thing: MapPlaces.Thing in MapPlaces.THINGS:
		if thing.sign_name != &"":
			assert_has(MapSigns.STROKES, thing.sign_name)
		assert_true(MapPlaces.PLANS.has(thing.plan), thing.id)
	for sign_name: StringName in MapSigns.STROKES:
		for stroke: PackedVector2Array in MapSigns.write(sign_name, 20.0):
			assert_gt(stroke.size(), 1, sign_name)
			for point: Vector2 in stroke:
				assert_true(Rect2(-10.0, -10.0, 20.0, 20.0).grow(0.01).has_point(point), sign_name)


## Wherever she has been, and whatever she has seen: the map stays the one that the boy has drawn.
func test_her_own_map_is_the_same_wherever_she_has_been(kind: StringName = use_parameters(PlayerPurse.MAPS)) -> void:
	var purse: PlayerPurse = player.get_node("Purse")
	var sheet: MapSheet = player.get_node("Map/Paper/Sheet")
	for state: WaterSystem.State in STATES:
		purse.set_map(state, kind)
		assert_eq(sheet.get_state(), state)
		assert_eq(sheet.is_true_one(), kind == PlayerPurse.TRUE_MAP)
		var before: Array[Array] = sheet.get_names()
		for place: Vector3 in [Vector3(0.0, BED_Y, -40.0), Vector3(5.2, PLATFORM_Y, -80.0), Vector3(2.7, MIDDLE_TIER_Y, -40.0)]:
			WaterSystem.set_state_immediately(DROUGHT)
			player.place_at(place)
			await wait_physics_frames(5)
		assert_eq(sheet.get_names(), before)
	var paper: SubViewport = player.get_node("Map/Paper")
	assert_eq(Vector2(paper.size_2d_override), Vector2(MapSheet.WIDTH, MapSheet.HEIGHT))
	assert_almost_eq(float(paper.size.x) / paper.size.y, MapSheet.WIDTH / MapSheet.HEIGHT, 0.001)


# --- Helpers ------------------------------------------------------------------------------

func _speak(language: String) -> void:
	Settings.language = language
	Settings.apply()


func _drawn(state: WaterSystem.State, is_true: bool = true) -> WatchedMapSheet:
	var sheet: WatchedMapSheet = WatchedMapSheet.new()
	add_child_autofree(sheet)
	sheet.show_map(state, is_true)
	sheet.size = Vector2(MapSheet.WIDTH, MapSheet.HEIGHT)
	await wait_process_frames(2)
	assert_gt(sheet.words.size(), 0, "it is drawn")
	return sheet


## Whether a wall with earth behind it goes through this point.
func _has_earth(sheet: WatchedMapSheet, point: Vector2) -> bool:
	for wall: PackedVector2Array in sheet.earth:
		for index: int in wall.size() - 1:
			if Geometry2D.get_closest_point_to_segment(point, wall[index], wall[index + 1]).distance_to(point) < 2.0:
				return true
	return false


func _sorted(words: Array[String]) -> Array[String]:
	var sorted: Array[String] = words.duplicate()
	sorted.sort()
	return sorted


func _name(state: WaterSystem.State) -> String:
	return tr(MapSheet.WATER_NAMES[state])


## Where the thing is in the level now.
func _in_the_level(thing: MapPlaces.Thing, state: WaterSystem.State) -> Vector3:
	if PEOPLE.has(thing.id):
		return (level.find_child(PEOPLE[thing.id], true, false) as Node3D).global_position
	if thing.id == &"oil" and state == SURGE:
		return _in_the_crowd("rag_seller_surge")
	if BODIES.has(thing.id):
		return (level.find_child(BODIES[thing.id], true, false) as Node3D).global_position
	match thing.id:
		&"entrance":
			return _zone(1).get_entry(state)
		&"bell":
			return (level.find_child("BellBody", true, false) as Node3D).global_position
		&"wheel":
			var place: Array = HallLayout.section("water_wheel")["position"]
			return Vector3(float(place[0]), 0.0, float(place[2]))
		&"marks_wall":
			return Vector3(float(HallLayout.section("marks_wall")["x"]), 0.0, float(HallLayout.section("marks_wall")["z"]))
		&"boat":
			return (ferry().get_node("Hull") as Node3D).global_position
		&"ferry":
			var middle: Vector2 = (MapPlaces.BERTHS[0] + MapPlaces.BERTHS[1]) * 0.5
			return Vector3(middle.x, 0.0, middle.y)
		&"cages":
			# The name stands in the middle of the four cages at the right quay.
			var sum: Vector3 = Vector3.ZERO
			var near: Array[Node] = _cages_of_the_hall().filter(
				func(cage: Node3D) -> bool: return cage.global_position.z < 0.0 and cage.global_position.x > 0.0)
			for cage: Node3D in near:
				sum += cage.global_position / near.size()
			return Vector3(thing.place.x, 0.0, sum.z)
		&"bench":
			var nearest: Vector3 = Vector3.INF
			for name: String in ["bench_right_2a", "bench_right_4a", "bench_left_2a", "bench_left_4a"]:
				var bench: Vector3 = _in_the_crowd(name)
				if Vector2(bench.x, bench.z).distance_to(thing.place) < Vector2(nearest.x, nearest.z).distance_to(thing.place):
					nearest = bench
			return nearest
	fail_test("the test does not know where %s is" % thing.id)
	return Vector3.INF


## Those behind the end wall are not on the map: she has to find them out herself.
func _cages_of_the_hall() -> Array[Node]:
	return level.find_children("FishCage*", "StaticBody3D", true, false).filter(
		func(cage: Node3D) -> bool: return absf(cage.global_position.z) < MapPlaces.HALL_END_Z)


func _has_lid(stair: Rungs) -> bool:
	var top: Vector3 = stair.get_landing()
	return level.find_children("*", "StairLid", true, false).any(func(lid: Node3D) -> bool:
		return Vector2(lid.global_position.x - top.x, lid.global_position.z - top.z).length() < 2.0)


func _zone(number: int) -> Zone:
	return level.find_children("*", "Zone", true, false).filter(func(zone: Zone) -> bool: return zone.number == number)[0]


## A place of data/crowd.json.
func _in_the_crowd(place_name: String) -> Vector3:
	var crowd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/crowd.json"))
	var place: Array = ((crowd["places"] as Dictionary)[place_name] as Dictionary)["at"]
	return Vector3(float(place[0]), 0.0, float(place[1]))


## The rungs at this place that join two floors, or null.
func _rungs_between(place: Vector2, low: float, high: float) -> Rungs:
	for node: Node in get_tree().get_nodes_in_group(Rungs.GROUP):
		var found: Rungs = node as Rungs
		var foot: Vector3 = found.global_position
		var top: Vector3 = found.get_landing()
		var is_there: bool = Vector2(foot.x, foot.z).distance_to(place) < 1.2 or Vector2(top.x, top.z).distance_to(place) < 1.2
		if is_there and absf(foot.y - low) < 0.3 and absf(foot.y + found.height - high) < 0.3:
			return found
	return null


func _box_of(sheet: MapSheet, text: String) -> Rect2:
	for entry: Array in sheet.get_names():
		if entry[0] == text:
			return entry[1]
	return Rect2()


func _distance_to(box: Rect2, point: Vector2) -> float:
	return point.distance_to(point.clamp(box.position, box.end))


func _gap(a: Rect2, b: Rect2) -> float:
	var apart: Vector2 = (a.position - b.end).max(b.position - a.end)
	return apart.max(Vector2.ZERO).length()
