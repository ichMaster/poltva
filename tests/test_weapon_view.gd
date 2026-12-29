extends PlayerTest
## What the player sees of herself: hands that hold something or are not there, movements that fit
## the sounds, the lamp that goes to her belt when she needs both hands, and the cost of it all.
## The rules of the weapons and of the lamp are in their own tests.

const HARPOON_MODEL: PackedScene = preload("res://player/weapons/harpoon_model.tscn")
const HAND_PICTURE: Texture2D = preload("res://player/weapons/textures/map_hand.png")
## The steps in which the movements are looked at.
const STEP_S: float = 0.01
## A gun with the lamp beside it may have as many.
const MOST_TRIANGLES: int = 25000
const RIGHT_GRIPS: Array[StringName] = [&"gun", &"gun_pulled", &"wrench", &"crank", &"free"]
const LEFT_GRIPS: Array[StringName] = [&"pump", &"harpoon", &"valve", &"lamp", &"free"]

var weapons: PlayerWeapons
var view: WeaponView
var lamp: PlayerLamp
var lamp_view: PlayerLampView


func after_each() -> void:
	Settings.head_bob = true
	super()


func begin() -> void:
	add_block(Vector3.ZERO, Vector3(40.0, 0.5, 40.0))
	await start_at(Vector3.ZERO)
	pictures_often()
	weapons = player.get_node("Camera/Weapons")
	view = weapons.get_node("View")
	lamp = player.get_node("Camera/Lamp")
	lamp_view = lamp.get_node("View")


## Time as the view counts it: however long a picture takes, nothing moves farther than in a short one.
func let_it_move(seconds: float) -> void:
	var left_s: float = seconds
	while left_s > 0.0:
		await get_tree().process_frame
		left_s -= minf(get_process_delta_time(), WeaponView.LONGEST_FRAME_S)


func take_gun_out() -> void:
	await tap(KEY_Q)
	await let_it_move(1.0)


## From here on the gun moves only when the test says so.
func begin_to_load() -> void:
	await take_gun_out()
	view.set_process(false)
	view.set_loaded(false)
	view.set_reloading(true)


func go_on(seconds: float) -> void:
	for step: int in roundi(seconds / STEP_S):
		view._process(STEP_S)


func seen_hands() -> Array[PlayerHand]:
	var seen: Array[PlayerHand] = []
	for node: Node in player.find_children("*", "Node3D", true, false):
		if node is PlayerHand and (node as PlayerHand).is_visible_in_tree():
			seen.append(node as PlayerHand)
	return seen


func wrist_of(hand: PlayerHand) -> Vector3:
	return hand.transform * hand._skeleton.get_bone_pose_position(PlayerHand.WRIST)


# The hands


func test_every_hand_knows_the_grips_that_it_needs() -> void:
	await begin()
	for path: String in ["Gun/RightHand", "Wrench/Hand"]:
		for grip: StringName in RIGHT_GRIPS:
			assert_true((view.get_node(path) as PlayerHand).has_grip(grip), "%s: %s" % [path, grip])
	for grip: StringName in LEFT_GRIPS:
		assert_true((view.get_node("Gun/LeftHand") as PlayerHand).has_grip(grip), grip)


func test_empty_hands_are_not_seen() -> void:
	await begin()
	await let_it_move(1.0)
	assert_eq(seen_hands().size(), 0, "nothing in them")
	await take_gun_out()
	assert_eq(seen_hands().size(), 2, "both hold the gun")
	await tap(KEY_Q)
	await let_it_move(1.0)
	assert_eq(seen_hands().size(), 0, "the gun is away")
	await tap(KEY_F)
	await let_it_move(1.0)
	assert_eq(seen_hands(), [lamp_view.get_node("Lamp/LeftHand")] as Array[PlayerHand])
	await tap(KEY_F)
	await let_it_move(1.0)
	assert_eq(seen_hands().size(), 0, "the lamp is out")


func test_one_hand_for_the_gun_and_one_for_the_lamp() -> void:
	await begin()
	await tap(KEY_F)
	await take_gun_out()
	assert_true(lamp.is_in_hand())
	assert_eq(seen_hands().size(), 2)
	assert_false((view.get_node("Gun/LeftHand") as PlayerHand).is_visible_in_tree(), "it holds the lamp")


func test_the_lamp_hangs_on_her_belt_while_she_loads() -> void:
	await begin()
	weapons.set_harpoons(5)
	await tap(KEY_F)
	await take_gun_out()
	var light: SpotLight3D = lamp.get_node("Light")
	var place: Transform3D = light.transform
	click()
	assert_true(await until(weapons.needs_both_hands, 5.0))
	await let_it_move(0.4)
	assert_false(lamp.is_in_hand())
	assert_false((lamp_view.get_node("Lamp") as Node3D).is_visible_in_tree())
	assert_true(lamp.is_lit(), "it still shines")
	assert_eq(light.transform, place, "from the same place")
	assert_true(await until(lamp.is_in_hand, 5.0), "she takes it again")


# The movements


func test_the_harpoon_goes_in_with_its_sound() -> void:
	await begin()
	await begin_to_load()
	var harpoon: Node3D = view.get_node("Gun/NewHarpoon")
	var seat: Vector3 = (view.get_node("Gun/Harpoon") as Node3D).position
	go_on(WeaponView.HARPOON_SLIDES.x)
	assert_true(harpoon.visible)
	var beside: Vector3 = harpoon.position - seat
	assert_lt(Vector2(beside.x, beside.y).length(), 0.003, "before the mouth")
	assert_lt(beside.z, -0.4, "and still outside")
	go_on(WeaponView.HARPOON_SLIDES.y - WeaponView.HARPOON_SLIDES.x)
	assert_almost_eq(harpoon.position, seat, Vector3.ONE * 0.003, "where the loaded one is")


func test_the_pump_goes_with_its_sound_and_the_hand_with_the_pump() -> void:
	await begin()
	await begin_to_load()
	var pump: Node3D = view.get_node("Gun/Pump")
	var hand: PlayerHand = view.get_node("Gun/LeftHand")
	var rest: float = pump.position.z
	var time: float = 0.0
	var last_pressure: float = WeaponView.PRESSURE_LEFT
	for stroke: Vector2 in WeaponView.PUMP_STROKES:
		go_on(stroke.x - time)
		assert_almost_eq(pump.position.z, rest, 0.004, "before the stroke")
		var held: Vector3 = wrist_of(hand) - pump.position
		go_on(stroke.y - stroke.x)
		time = stroke.y
		assert_almost_eq(pump.position.z, rest + WeaponView.PUMP_WAY_M, 0.004, "at the end of the stroke")
		assert_almost_eq(wrist_of(hand) - pump.position, held, Vector3.ONE * 0.003, "the hand stays on it")
		assert_gt(view._pressure, last_pressure + 0.3, "more air")
		last_pressure = view._pressure
	assert_almost_eq(last_pressure, 1.0, 0.01)


func test_the_valve_closes_with_its_sound_and_the_gun_comes_back() -> void:
	await begin()
	await take_gun_out()
	view.set_process(false)
	go_on(1.0)
	var valve: Node3D = view.get_node("Gun/Valve")
	assert_almost_eq(valve.rotation_degrees.x, 0.0, 0.5, "closed on a loaded gun")
	view.set_loaded(false)
	view.set_reloading(true)
	go_on(WeaponView.VALVE_CLOSES_S - 0.05)
	assert_almost_eq(valve.rotation_degrees.x, -WeaponView.VALVE_OPEN_DEG, 0.5, "open after the shot")
	go_on(0.15)
	assert_almost_eq(valve.rotation_degrees.x, 0.0, 0.5)
	go_on(BALANCE.harpoon_reload_s - WeaponView.VALVE_CLOSES_S - 0.10)
	assert_almost_eq(view._loading[0], Vector3.ZERO, Vector3.ONE * 0.001, "ready when she can shoot again")


func test_the_wrench_is_fastest_with_its_sound() -> void:
	var head: Vector3 = Vector3(0.0, 0.30, 0.0)
	var fastest_s: float = 0.0
	var most: float = 0.0
	var step: int = 1
	while step * STEP_S < BALANCE.wrench_swing_s:
		var way: Vector3 = (
			ViewPath.transform_at(WeaponView.SWING, step * STEP_S) * head
			- ViewPath.transform_at(WeaponView.SWING, (step - 1) * STEP_S) * head
		)
		if way.length() > most:
			most = way.length()
			fastest_s = (step - 0.5) * STEP_S
		step += 1
	assert_almost_eq(fastest_s, 0.21, 0.035)
	var hit: Transform3D = ViewPath.transform_at(WeaponView.SWING, BALANCE.wrench_windup_s)
	assert_lt((hit * head).z, -0.6, "far ahead of her when it hits")
	assert_eq(WeaponView.SWING[-1][0] as float, BALANCE.wrench_swing_s)


func test_no_movement_goes_farther_than_its_moments() -> void:
	for path: Array[Array] in [WeaponView.SWING, WeaponView.HELD_BACK, WeaponView.LOADING, WeaponView.NEW_HARPOON]:
		for index: int in path.size() - 1:
			var from: Vector3 = path[index][1]
			var to: Vector3 = path[index + 1][1]
			var least: Vector3 = from.min(to) - Vector3.ONE * 0.0001
			var most: Vector3 = from.max(to) + Vector3.ONE * 0.0001
			for part: int in 11:
				var time: float = lerpf(path[index][0] as float, path[index + 1][0] as float, part / 10.0)
				var place: Vector3 = ViewPath.at(path, time)[0]
				assert_eq(place.clamp(least, most), place, "at %.3f s" % time)


func test_without_the_head_bob_nothing_moves_by_itself() -> void:
	await begin()
	Settings.head_bob = false
	await tap(KEY_F)
	await take_gun_out()
	await let_it_move(1.0)
	var gun: Node3D = view.get_node("Gun")
	var held: Node3D = lamp_view.get_node("Lamp")
	var before: Array[Transform3D] = [gun.transform, held.transform]
	await let_it_move(1.5)
	assert_almost_eq(gun.position, before[0].origin, Vector3.ONE * 0.0001)
	assert_almost_eq(held.position, before[1].origin, Vector3.ONE * 0.0001)


## Without it the open end of the sleeve could be seen in the air.
func test_her_arms_come_from_outside_of_the_picture() -> void:
	await begin()
	await begin_to_load()
	var hand: PlayerHand = view.get_node("Gun/LeftHand")
	var camera: Camera3D = player.get_node("Camera")
	var worst: float = INF
	for step: int in 280:
		go_on(STEP_S)
		if not hand.is_visible_in_tree():
			continue
		var skeleton: Skeleton3D = hand._skeleton
		var elbow: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(PlayerHand.ELBOW))
		var end: Vector3 = skeleton.global_transform * elbow * (Vector3.UP * (PlayerHand.SLEEVE_M - 0.12))
		var seen: Vector3 = camera.global_transform.affine_inverse() * end
		var edge: float = tan(deg_to_rad(camera.fov * 0.5)) * -seen.z
		# How far below the lower edge it ends, or behind her eyes.
		worst = minf(worst, INF if seen.z >= 0.0 else -seen.y / edge)
	assert_gt(worst, 1.0, "the end of the sleeve is below the picture")


# What it costs, and what must fit


func test_the_view_stays_within_its_triangles() -> void:
	await begin()
	await tap(KEY_F)
	await take_gun_out()
	var triangles: int = 0
	for node: Node in player.get_node("Camera").find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.is_visible_in_tree():
			assert_eq(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, mesh.name)
			triangles += mesh.mesh.get_faces().size() / 3
	gut.p("%d triangles" % triangles)
	assert_gt(triangles, 10000, "the gun, the lamp and two hands")
	assert_lt(triangles, MOST_TRIANGLES)


func test_the_lamp_does_not_reach_into_a_wall() -> void:
	await begin()
	await tap(KEY_F)
	await let_it_move(1.0)
	var camera: Camera3D = player.get_node("Camera")
	for node: Node in lamp_view.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var box: AABB = camera.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		for corner: int in 8:
			var place: Vector3 = box.get_endpoint(corner)
			assert_lt(Vector2(place.x, place.z).length(), BALANCE.body_radius_m, mesh.name)


func test_the_model_of_the_harpoon_is_as_long_as_the_harpoon() -> void:
	var model: Node3D = HARPOON_MODEL.instantiate()
	add_child_autofree(model)
	var shape: MeshInstance3D = model.get_node("Shape")
	var box: AABB = shape.transform * shape.get_aabb()
	assert_almost_eq(box.position.z, 0.0, 0.002, "the origin is the tip")
	assert_almost_eq(box.end.z, Harpoon.LENGTH_M, 0.005)


## The thumbs lie on the paper. What is written there could not be read. In every water and in both languages.
func test_her_thumbs_cover_no_word_of_the_map() -> void:
	await begin()
	var map: PlayerMap = player.get_node("Map")
	var picture: Image = HAND_PICTURE.get_image()
	if picture.is_compressed():
		picture.decompress()
	var pixels: float = picture.get_width() / map.hand_size
	var boxes: Dictionary[Rect2, String] = {}
	var sheet: MapSheet = MapSheet.new()
	add_child_autofree(sheet)
	for language: String in Settings.LANGUAGES:
		Settings.language = language
		Settings.apply()
		for state: WaterSystem.State in MapSheet.WATER_NAMES:
			for is_true: bool in [true, false]:
				sheet.show_map(state, is_true)
				for entry: Array in sheet.get_names():
					boxes[entry[1] as Rect2] = entry[0]
	Settings.language = Settings.FIRST_LANGUAGE
	Settings.apply()
	# Everything else that is drawn is inside of the plans.
	boxes[MapTunnels.space(MapTunnels.HALL)] = "old hall"
	for room: StringName in MapTunnels.ROOMS:
		boxes[MapTunnels.space(MapTunnels.ROOMS[room])] = String(room)
	for room: StringName in MapTunnels.LOWER_ROOMS:
		var area: Rect2 = MapTunnels.LOWER_ROOMS[room]
		boxes[MapTunnels.LOWER.space(area.position, area.end)] = String(room)
	boxes[MapPlaces.PLANS[MapPlaces.BELL_ROOM].space(MapPlaces.BELL_ROOM_SPACE.position, MapPlaces.BELL_ROOM_SPACE.end)] = "bell room"
	boxes[MapPlaces.PLANS[MapPlaces.TUNNEL].space(
		Vector2(-MapPlaces.TUNNEL_HALF, MapPlaces.TUNNEL_Z.x), Vector2(MapPlaces.TUNNEL_HALF, MapPlaces.TUNNEL_Z.y))] = "tunnel"
	boxes[MapPlaces.PLANS[MapPlaces.QUAYS].space(
		Vector2(-MapPlaces.HALL_HALF, MapPlaces.HALL_END_Z), Vector2(MapPlaces.HALL_HALF, -MapPlaces.HALL_END_Z))] = "hall"
	var covered: int = 0
	var hidden: Dictionary[String, Vector2] = {}
	for is_left: bool in [true, false]:
		var at: Vector2 = map.left_hand_at if is_left else map.right_hand_at
		for x: int in range(0, int(MapSheet.WIDTH), 5):
			for y: int in range(0, int(MapSheet.HEIGHT), 5):
				var from: Vector2 = Vector2(x, y) - at
				if is_left:
					from.x = -from.x
				var pixel: Vector2i = Vector2i((from + map.hand_edge * map.hand_size) * pixels)
				if not Rect2i(Vector2i.ZERO, picture.get_size()).has_point(pixel) or picture.get_pixelv(pixel).a < 0.5:
					continue
				covered += 1
				for box: Rect2 in boxes:
					if box.has_point(Vector2(x, y)):
						hidden[boxes[box]] = Vector2(x, y)
	assert_eq(hidden, {} as Dictionary[String, Vector2])
	assert_gt(covered, 100, "the thumbs do lie on the paper")
