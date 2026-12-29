extends GutTest
## The meaning of the signs of the station, for whoever does not play in Ukrainian: it stands on the screen while
## she is before a sign, looks at it and has light to read it, and never in another case. The places of the signs
## are compared with the paint and the iron of the models, the walls are those of the level, and it covers no other
## text. In Ukrainian there is nothing of all this.
##
## The level is the one of the game and stands there for all tests. The eyes are those of the player where it is
## about what she sees from her way, and otherwise a camera that can be anywhere.

const GAME: PackedScene = preload("res://level/game.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const STAND_EYES_M: float = 1.58
const SOLID: int = 3
## So far the place of a sign may be from the middle of its paint, and its size from the size of that.
const TOLERANCE_M: float = 0.06
## The paint of a sign is looked for so far around its place, and so deep in front of it and behind it.
const AROUND_M: float = 0.4
const DEEP_M: float = 0.08
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1600)]
const ENGLISH: String = "en"
const PLATE: String = "Plate"
const TEXT: String = "Plate/Text"


## What stands where in the station, and from where it is read.
class Inscription:
	## The words on the wall, and what the screen says.
	var words: String
	var english: String
	## The mesh, and a part of the name of the material of its paint. Of a mesh with other things of the same
	## material only what lies between these two heights and near the sign belongs to it.
	var mesh: String
	var material: String
	var heights: Vector2
	## Places of her feet on her way, a little above the floor.
	var feet: Array[Vector3]

	func _init(its_words: String, its_english: String, its_mesh: String, its_material: String, its_heights: Vector2, its_feet: Array[Vector3]) -> void:
		words = its_words
		english = its_english
		mesh = its_mesh
		material = its_material
		heights = its_heights
		feet = its_feet


const EVERYWHERE: Vector2 = Vector2(-10.0, 20.0)

static var _inscriptions: Dictionary[StringName, Inscription] = {
	&"Today": Inscription.new("СЬОГОДНІ", "“Today”", "", "", Vector2(0.06, 0.4), [
		Vector3(0.0, 0.6, 39.0), Vector3(-0.45, 0.6, 39.4), Vector3(0.5, 0.6, 38.6)]),
	&"HighestWater": Inscription.new("НАЙВИЩА ВОДА", "“Highest water”", "MarksWall", "paint", Vector2(2.56, 3.0), [
		Vector3(6.0, 0.6, -15.5), Vector3(5.6, 0.6, -14.0), Vector3(7.4, 0.6, -16.0)]),
	&"Tank": Inscription.new("НА СУХИЙ БРІД", "“To Dry Ford”", "Tank_1", "darkness", Vector2(6.4, 7.0), [
		Vector3(-17.0, 5.6, -78.6), Vector3(-16.4, 5.6, -78.0)]),
	&"Junction": Inscription.new("НА СУХИЙ БРІД", "“To Dry Ford”", "Marks_Junction", "paint", EVERYWHERE, [
		Vector3(-21.6, 6.4, -79.0), Vector3(-22.9, 6.4, -79.0), Vector3(-23.6, 6.4, -78.0)]),
	&"JunctionPlate": Inscription.new("DO ZAWORU ŚLUZY", "“To the sluice valve”", "Plate_Junction", "old_sluice_rust", EVERYWHERE, [
		Vector3(-22.05, 6.4, -78.9), Vector3(-22.9, 6.4, -79.0), Vector3(-23.6, 6.4, -79.6)]),
	&"TunnelStart": Inscription.new("НА СУХИЙ БРІД", "“To Dry Ford”", "Marks_Start", "paint", EVERYWHERE, [
		Vector3(-23.4, 6.4, -84.0), Vector3(-23.4, 6.4, -82.4)]),
	&"StartPlate": Inscription.new("DO ZAWORU ŚLUZY", "“To the sluice valve”", "Plate_Start", "old_sluice_rust", EVERYWHERE, [
		Vector3(-23.4, 6.4, -83.3), Vector3(-23.6, 6.4, -84.0), Vector3(-23.4, 6.4, -85.2)]),
	&"TunnelMiddle": Inscription.new("СУХИЙ БРІД 50 М", "“Dry Ford, 50 m”", "Marks_Half", "paint", EVERYWHERE, [
		Vector3(-23.4, 6.4, -58.5), Vector3(-23.4, 6.4, -56.5)]),
	&"TunnelTurn": Inscription.new("СУХИЙ БРІД", "“Dry Ford”", "Marks_Turn", "paint", EVERYWHERE, [
		Vector3(-23.9, 6.4, -32.0), Vector3(-23.6, 6.4, -29.5)]),
	&"WalledUpExit": Inscription.new("СУХИЙ БРІД", "“Dry Ford”", "WayOut", "paint", Vector2(5.6, 6.5), [
		Vector3(-7.4, 3.3, -27.0), Vector3(-7.4, 3.3, -25.6)]),
}

var _game: Node3D
var _player: Player
var _reader: SignReader
var _usual_size: Vector2i
var _camera: Camera3D
## Where the paint of each sign is, in global coordinates.
var _paint: Dictionary[StringName, PackedVector3Array] = {}


func before_all() -> void:
	_usual_size = get_window().size
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_game = GAME.instantiate()
	add_child(_game)
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()
	_player = _game.get_node("Player")
	_reader = _game.get_node("Signs")
	_camera = Camera3D.new()
	# A lamp that lights what the camera looks at, as hers does.
	var lamp: SpotLight3D = _player.get_node("Camera/Lamp/Light").duplicate()
	lamp.visible = true
	_camera.add_child(lamp)
	_game.add_child(_camera)
	_set_free_camera(false)
	await wait_physics_frames(3)
	for title: StringName in _inscriptions:
		_paint[title] = _paint_of(title)


func after_all() -> void:
	_game.free()


func before_each() -> void:
	_speak(ENGLISH)
	(_reader.get_node("Check") as Timer).paused = true


func after_each() -> void:
	(_reader.get_node("Check") as Timer).paused = false
	_set_free_camera(false)
	VoicePlayer.break_off()
	_speak(Settings.FIRST_LANGUAGE)
	Settings.reset()
	get_window().size = _usual_size
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func _speak(language: String) -> void:
	Settings.language = language
	Settings.save()


func _sign(title: StringName) -> SignText:
	return _reader.get_node("Signs/%s" % title)


## The free camera and its lamp instead of the eyes and the lamp of the player.
func _set_free_camera(is_free: bool) -> void:
	_camera.visible = is_free
	if is_free:
		_camera.make_current()
	else:
		(_player.get_node("Camera") as Camera3D).make_current()


## She stands there and looks at a place.
func _stand(place: Vector3, look_at: Vector3, with_lamp: bool) -> void:
	var lamp: PlayerLamp = _player.get_node("Camera/Lamp")
	lamp.set_charge_s(BALANCE.lamp_charge_s)
	lamp.set_switched_on(with_lamp)
	_player.place_at(place)
	await wait_physics_frames(2)
	var height: float = INF
	while absf(height - _player.get_eyes().y) > 0.0005:
		height = _player.get_eyes().y
		await wait_physics_frames(1)
	var way: Vector3 = look_at - _player.get_eyes()
	_player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
	await wait_physics_frames(2)


func _look(eyes: Vector3, look_at: Vector3) -> void:
	_camera.look_at_from_position(eyes, look_at)


## What the player reads now.
func _text_now() -> String:
	_reader.check()
	return "" if _reader.get_sign() == null else tr((_reader.get_node(TEXT) as Label).text)


func _sees(from: Vector3, to: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to.move_toward(from, 0.05), SOLID)
	return _game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# The signs and the models


func _paint_of(title: StringName) -> PackedVector3Array:
	var inscription: Inscription = _inscriptions[title]
	var meshes: Array[Node] = _game.find_children(inscription.mesh, "MeshInstance3D", true, false)
	if inscription.mesh.is_empty():
		# The paint of today's mark is fresh and a mesh of its own.
		meshes = _game.find_children("*", "WaterMarks", true, false)[0].get_children().slice(2)
	assert_eq(meshes.size(), 1, title)
	var view: MeshInstance3D = meshes[0]
	var sign_text: SignText = _sign(title)
	var half: float = sign_text.size.x * 0.5 + AROUND_M
	var room: AABB = AABB(Vector3(-half, -10.0, -DEEP_M), Vector3(half * 2.0, 20.0, DEEP_M * 2.0))
	var found: PackedVector3Array = []
	for surface: int in view.mesh.get_surface_count():
		if not inscription.material.is_empty() and not view.get_active_material(surface).resource_path.contains(inscription.material):
			continue
		for corner: Vector3 in view.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			var point: Vector3 = view.global_transform * corner
			if point.y > inscription.heights.x and point.y < inscription.heights.y and room.has_point(sign_text.to_local(point)):
				found.append(point)
	return found


func test_every_sign_has_a_place_and_every_place_a_sign() -> void:
	var titles: Array[String] = []
	for node: Node in _reader.get_node("Signs").get_children():
		titles.append(String(node.name))
	assert_eq(titles.size(), _inscriptions.size())
	for title: StringName in _inscriptions:
		assert_has(titles, String(title))
	# All marks and plates of the long tunnel are among them, also one that comes later.
	var named: Array[String] = []
	for inscription: Inscription in _inscriptions.values():
		named.append(inscription.mesh)
	for view: Node in _game.get_node("DryFord/WayBack").find_children("*", "MeshInstance3D", true, false):
		if view.name.begins_with("Marks_") or view.name.begins_with("Plate_"):
			assert_has(named, String(view.name))


## Whoever moves a mark in a Blender script and forgets level/signs/signs.tscn learns it here.
func test_the_places_are_those_of_the_paint() -> void:
	for title: StringName in _inscriptions:
		var sign_text: SignText = _sign(title)
		assert_gt(_paint[title].size(), 7, title)
		var box: AABB = AABB(sign_text.to_local(_paint[title][0]), Vector3.ZERO)
		for point: Vector3 in _paint[title]:
			box = box.expand(sign_text.to_local(point))
		gut.p("%s: the paint is at %.3v, %.3v large" % [title, box.get_center(), box.size])
		assert_lt(box.get_center().length(), TOLERANCE_M, "%s: its middle" % title)
		assert_almost_eq(box.size.x, sign_text.size.x, TOLERANCE_M * 2.0, "%s: its width" % title)
		assert_almost_eq(box.size.y, sign_text.size.y, TOLERANCE_M * 2.0, "%s: its height" % title)
		# The letters are smaller than all of it, and not much smaller than one of its rows.
		assert_between(sign_text.letters_m, sign_text.size.y * 0.2, sign_text.size.y, "%s: its letters" % title)


## The Ukrainian text of the same key says what stands there. So a key at the wrong sign fails.
func test_the_texts_are_those_of_the_signs() -> void:
	var said: Dictionary[StringName, String] = {}
	for title: StringName in _inscriptions:
		var inscription: Inscription = _inscriptions[title]
		assert_eq(tr(_sign(title).text), inscription.english, title)
		said[title] = inscription.words
	assert_eq(_inscriptions[&"Today"].words, WaterMarks.LABELS[WaterMarks.TODAY])
	assert_eq(_inscriptions[&"StartPlate"].words, WayBack.PLATE_TEXT)
	_speak(Settings.FIRST_LANGUAGE)
	for title: StringName in _inscriptions:
		if said[title] != WayBack.PLATE_TEXT:
			assert_eq(tr(_sign(title).text).to_upper().replace(",", ""), said[title], title)


# From where they are read


func test_each_is_read_from_her_way_in_the_light_of_her_lamp() -> void:
	for title: StringName in _inscriptions:
		for place: Vector3 in _inscriptions[title].feet:
			await _stand(place, _sign(title).global_position, true)
			var what: String = "%s from %.2v" % [title, _player.get_eyes()]
			assert_almost_eq(_player.get_eyes().y, _floor_below(_player.get_eyes()) + STAND_EYES_M, 0.1, what + ": she stands on the floor")
			assert_eq(_text_now(), _inscriptions[title].english, what)
			assert_eq(_reader.get_sign(), _sign(title), what)


func _floor_below(place: Vector3) -> float:
	var hit: Dictionary = _game.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(place, place + Vector3.DOWN * 4.0, SOLID))
	return -100.0 if hit.is_empty() else (hit["position"] as Vector3).y


## The guard asks for the colour of today's mark, so whoever comes along the tunnel without her lamp reads it too:
## a shaft above the marks lets a little light in.
func test_todays_mark_is_read_without_a_lamp() -> void:
	for place: Vector3 in _inscriptions[&"Today"].feet:
		await _stand(place, _sign(&"Today").global_position, false)
		assert_eq(_text_now(), "“Today”", "%.2v" % place)
		# She can also look at the line of paint at the water below the word.
		await _stand(place, Vector3(2.55, 0.0, 39.0), false)
		assert_eq(_text_now(), "“Today”", "%.2v" % place)


## The other two marks have only dates, and dates need no translation.
func test_the_other_marks_have_no_text() -> void:
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.DROUGHT]:
		await _stand(Vector3(0.0, 0.6, 39.0), Vector3(2.57, WaterSystem.level_of(state) + 0.1, 39.0), true)
		assert_eq(_text_now(), "", WaterSystem.State.keys()[state])


## Where no lamp burns a sign needs her own. The lantern near the beginning of the tunnel is enough for its signs.
func test_in_the_dark_nothing_is_read() -> void:
	for title: StringName in [&"Tank", &"TunnelMiddle", &"TunnelTurn", &"WalledUpExit"] as Array[StringName]:
		for place: Vector3 in _inscriptions[title].feet:
			await _stand(place, _sign(title).global_position, false)
			assert_eq(_text_now(), "", "%s from %.2v" % [title, place])
	for title: StringName in [&"TunnelStart", &"StartPlate"] as Array[StringName]:
		await _stand(_inscriptions[title].feet[0], _sign(title).global_position, false)
		assert_eq(_text_now(), _inscriptions[title].english, title)


func test_it_goes_when_she_looks_away() -> void:
	for title: StringName in _inscriptions:
		var place: Vector3 = _inscriptions[title].feet[0]
		var middle: Vector3 = _sign(title).global_position
		await _stand(place, middle, true)
		assert_eq(_text_now(), _inscriptions[title].english, title)
		var eyes: Vector3 = _player.get_eyes()
		await _stand(place, eyes + (middle - eyes).rotated(Vector3.UP, PI), true)
		assert_eq(_text_now(), "", "%s behind her" % title)
		await _stand(place, middle, true)
		await _stand(place, eyes + Vector3(0.1, -1.0, 0.0), true)
		assert_eq(_text_now(), "", "%s, and she looks at her feet" % title)


## Around every sign the eyes are put everywhere, inside of rooms and walls and beyond them. Whenever a text
## comes, the middle and at least a third of the paint of its sign are in sight, from the front and large enough to be
## read.
func test_it_comes_only_where_the_paint_is_in_sight() -> void:
	_set_free_camera(true)
	var wrong: Array[String] = []
	for title: StringName in _inscriptions:
		var sign_text: SignText = _sign(title)
		var farthest: float = BALANCE.sign_read_at_letters * sign_text.letters_m
		var read: int = 0
		var hidden: int = 0
		for x: float in _steps(-farthest - 1.0, farthest + 1.0, 0.9):
			for y: float in _steps(-3.0, 2.0, 0.8):
				for z: float in _steps(-3.0, farthest + 2.0, 0.45):
					var eyes: Vector3 = sign_text.to_global(Vector3(x, y, z))
					_reader._read = null
					_look(eyes, sign_text.global_position)
					_reader.check()
					# Another one can be nearly behind it. That one is in sight then.
					var found: SignText = _reader.get_sign()
					read += int(found == sign_text)
					hidden += int(found != sign_text)
					if found == null:
						continue
					var share: float = _share_seen(eyes, _paint[found.name])
					var away_m: float = eyes.distance_to(found.nearest_to_view(eyes, -_camera.global_basis.z))
					var letters_px: float = found.letters_m / (2.0 * away_m * tan(deg_to_rad(36.0))) * 1080.0
					if share < 0.33 or not _sees(eyes, found.global_position) or found.to_local(eyes).z <= 0.0 or letters_px < 20.0:
						wrong.append("%s from %.2v at %s: %.0f %% of it, letters of %.0f px" % [found.name, Vector3(x, y, z), title, share * 100.0, letters_px])
		gut.p("%s: read from %d places, not from %d" % [title, read, hidden])
		assert_gt(read, 5, "%s is read from somewhere" % title)
		assert_gt(hidden, read, "%s is not read from everywhere" % title)
	assert_eq(wrong.slice(0, 12), [] as Array[String], "%d places" % wrong.size())


func _steps(from: float, to: float, step: float) -> Array[float]:
	var steps: Array[float] = []
	var at: float = from
	while at <= to:
		steps.append(at)
		at += step
	return steps


func _share_seen(from: Vector3, places: PackedVector3Array) -> float:
	var every: int = maxi(places.size() / 24, 1)
	var asked: int = 0
	var seen: int = 0
	for index: int in range(0, places.size(), every):
		asked += 1
		seen += int(_sees(from, places[index]))
	return float(seen) / asked


## From the edge of the distance on a sign that is read stays so for a little longer, so the text does not flicker.
func test_the_text_does_not_waver_at_the_edge() -> void:
	_set_free_camera(true)
	var sign_text: SignText = _sign(&"TunnelTurn")
	var farthest: float = BALANCE.sign_read_at_letters * sign_text.letters_m
	var eyes: Callable = func(m: float) -> Vector3: return sign_text.to_global(Vector3(0.0, 0.0, m))
	_look(eyes.call(farthest + 0.2), sign_text.global_position)
	assert_eq(_text_now(), "", "too far away")
	_look(eyes.call(farthest - 0.2), sign_text.global_position)
	assert_eq(_text_now(), "“Dry Ford”")
	_look(eyes.call(farthest + 0.2), sign_text.global_position)
	assert_eq(_text_now(), "“Dry Ford”", "still")
	_look(eyes.call(farthest * _reader.keeps_share + 0.2), sign_text.global_position)
	assert_eq(_text_now(), "", "far away")


## The same from the side.
func test_the_text_does_not_waver_at_the_side() -> void:
	_set_free_camera(true)
	var sign_text: SignText = _sign(&"TunnelTurn")
	var stand: Callable = func(aside_deg: float) -> void:
		var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(aside_deg)) * 1.5
		_look(sign_text.to_global(way), sign_text.global_position)
	var side: float = 1.0
	stand.call(BALANCE.sign_read_aside_deg - 2.0)
	if _text_now().is_empty():
		side = -1.0
	stand.call(side * (BALANCE.sign_read_aside_deg - 2.0))
	assert_eq(_text_now(), "“Dry Ford”")
	stand.call(side * (BALANCE.sign_read_aside_deg + 2.0))
	assert_eq(_text_now(), "“Dry Ford”", "still")
	_look(sign_text.to_global(Vector3(0.0, 0.0, 40.0)), sign_text.global_position)
	assert_eq(_text_now(), "")
	stand.call(side * (BALANCE.sign_read_aside_deg + 2.0))
	assert_eq(_text_now(), "", "it does not come there")


## A lamp that grows a little weaker, as all of them do again and again.
func test_the_text_does_not_waver_in_weak_light() -> void:
	_set_free_camera(true)
	var sign_text: SignText = _sign(&"TunnelTurn")
	_look(sign_text.to_global(Vector3(0.0, 0.0, 2.0)), sign_text.global_position)
	var lamp: SpotLight3D = _camera.get_child(0)
	var energy: float = lamp.light_energy
	# The place that is looked at, a little weaker than what is enough.
	var brightest: float = SignReader._light_from(lamp, sign_text.global_position, sign_text.get_front())
	lamp.light_energy = energy * BALANCE.sign_read_light / brightest * 0.9
	var first: String = _text_now()
	lamp.light_energy = energy
	var bright: String = _text_now()
	lamp.light_energy = energy * BALANCE.sign_read_light / brightest * 0.9
	var weaker: String = _text_now()
	lamp.light_energy = energy * BALANCE.sign_read_light / brightest * 0.5
	var dark: String = _text_now()
	lamp.light_energy = energy
	assert_eq([first, bright, weaker, dark], ["", "“Dry Ford”", "“Dry Ford”", ""])


func test_a_sign_under_water_is_not_read() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_set_free_camera(true)
	_look(Vector3(0.5, 2.9, 39.0), _sign(&"Today").global_position)
	assert_eq(_text_now(), "")
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	assert_eq(_text_now(), "“Today”")


# The language


func test_in_ukrainian_nothing_is_there_and_nothing_runs() -> void:
	var timer: Timer = _reader.get_node("Check")
	timer.paused = false
	_speak(Settings.FIRST_LANGUAGE)
	assert_true(timer.is_stopped())
	assert_false(_reader.visible)
	assert_false(_reader.is_processing() or _reader.is_physics_processing())
	await _stand(_inscriptions[&"Today"].feet[0], _sign(&"Today").global_position, true)
	await wait_seconds(0.5)
	assert_null(_reader.get_sign())
	assert_false(_reader.visible)


## She stands before the mark and opens the settings.
func test_the_language_changes_while_she_reads() -> void:
	var timer: Timer = _reader.get_node("Check")
	var label: Label = _reader.get_node(TEXT)
	var plate: Control = _reader.get_node(PLATE)
	_speak(Settings.FIRST_LANGUAGE)
	timer.paused = false
	await _stand(_inscriptions[&"Today"].feet[0], _sign(&"Today").global_position, true)
	_speak(ENGLISH)
	assert_true(await wait_until(func() -> bool: return _reader.get_sign() != null and plate.modulate.a == 1.0, 3.0), "it comes by itself")
	assert_true(label.is_visible_in_tree())
	assert_eq(tr(label.text), "“Today”")
	_speak(Settings.FIRST_LANGUAGE)
	assert_false(label.is_visible_in_tree(), "gone at once")
	assert_null(_reader.get_sign())
	assert_true(timer.is_stopped())
	Settings.brightness = 1.2
	Settings.save()
	assert_true(timer.is_stopped(), "another setting does not bring it back")
	_speak(ENGLISH)
	assert_true(await wait_until(func() -> bool: return _reader.get_sign() != null, 3.0), "and there again")


func test_it_comes_and_goes_softly_and_stands_still_in_a_pause() -> void:
	var timer: Timer = _reader.get_node("Check")
	var label: Label = _reader.get_node(TEXT)
	var plate: Control = _reader.get_node(PLATE)
	timer.paused = false
	assert_between(timer.wait_time, 0.1, 0.3, "a few times per second")
	await _stand(_inscriptions[&"Today"].feet[0], _sign(&"Today").global_position, true)
	assert_true(await wait_until(func() -> bool: return plate.modulate.a == 1.0, 3.0))
	get_tree().paused = true
	assert_false(timer.can_process())
	get_tree().paused = false
	await _stand(_inscriptions[&"Today"].feet[0], Vector3(-2.0, 1.5, 39.0), true)
	assert_true(await wait_until(func() -> bool: return _reader.get_sign() == null, 3.0))
	assert_eq(tr(label.text), "“Today”", "the words stay while they fade")
	assert_true(await wait_until(func() -> bool: return plate.modulate.a == 0.0, 3.0))


## A camera of their own shows the level then.
func test_the_introduction_and_the_final_shots_have_none() -> void:
	var reader: SignReader = (load("res://level/signs/signs.tscn") as PackedScene).instantiate()
	var timer: Timer = reader.get_node("Check")
	QuestState.prepare_new_game(true)
	QuestState.begin_intro()
	add_child_autofree(reader)
	assert_true(timer.is_stopped())
	Settings.save()
	assert_true(timer.is_stopped(), "the settings can be opened meanwhile")
	QuestState.end_intro()
	assert_false(timer.is_stopped())
	reader._on_level_ended(QuestState.TRUTH)
	assert_true(timer.is_stopped())
	assert_false(reader.visible)
	Settings.save()
	assert_true(timer.is_stopped())
	QuestState._forget()


# On the screen and in the level


## It is no thing that she could use, and nobody meets it.
func test_it_does_nothing_else() -> void:
	assert_eq(_reader.find_children("*", "CollisionObject3D", true, false).size(), 0, "so the navigation does not know it")
	assert_eq(_reader.find_children("*", "VisualInstance3D", true, false).size(), 0)
	assert_eq(_reader.find_children("*", "AudioStreamPlayer", true, false).size(), 0)
	assert_eq(_reader.find_children("*", "AudioStreamPlayer3D", true, false).size(), 0)
	var reach: PlayerReach = _player.get_node("Screen/Reach")
	await _stand(_inscriptions[&"Today"].feet[0], _sign(&"Today").global_position, true)
	assert_eq(_text_now(), "“Today”")
	assert_null(reach.get_target())
	for part: String in [PLATE, TEXT] as Array[String]:
		assert_eq((_reader.get_node(part) as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, part)


## Everything that has a layer of its own lies over it: the map, the dark after a failure, the menus.
func test_every_other_layer_lies_over_it() -> void:
	var layers: Array[Node] = _game.find_children("*", "CanvasLayer", true, false)
	layers.append_array(VoicePlayer.find_children("*", "CanvasLayer", true, false))
	assert_gt(layers.size(), 8)
	for other: CanvasLayer in layers:
		if other != _reader:
			assert_gt(other.layer, _reader.layer, String(other.get_path()))


## All texts of the game that can be there while she plays, each with more words than it ever has, in every size
## and window. None of them meets the longest meaning of a sign.
func test_it_covers_no_other_text() -> void:
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	var captions: Captions = _game.get_node("Captions")
	var quick: QuickSettings = _game.get_node("QuickSettings")
	quick.set_physics_process(false)
	var texts: Array[String] = []
	for inscription: Inscription in _inscriptions.values():
		texts.append(inscription.english)
	texts.sort_custom(func(one: String, other: String) -> bool: return one.length() > other.length())
	var label: Label = _reader.get_node(TEXT)
	label.text = texts[0]
	for screen: Vector2i in WINDOWS:
		get_window().size = screen
		for text_scale: float in Settings.TEXT_SCALES:
			Settings.text_scale = text_scale
			Settings.captions_on = true
			Settings.save()
			VoicePlayer.break_off()
			VoicePlayer.play(_longest_line(), _player, 0.0, true)
			VoicePlayer.offer_skip(true)
			VoicePlayer.ask(["Помаранчева", "Помаранчева", "Помаранчева"])
			(captions.get_node("Check") as Timer).stop()
			for row: Control in captions.get_node("Rows").get_children():
				row.visible = true
				(row.get_child(0) as Label).text = Captions.text_of(&"own_run", "SIDE_BEHIND")
			quick._tell(quick._dials[-1], null)
			var places: Dictionary[String, Control] = {
				"subtitle": VoicePlayer.get_node("Parts/Subtitle"), "answers": VoicePlayer.get_node("Parts/Answers"),
				"skipping": VoicePlayer.get_node("Parts/SkipHint"), "captions": captions.get_node("Rows"),
				"settings": quick.get_node("%Display"), "keys": quick.get_node("%Hint"),
				"prompt": _player.get_node("Screen/Reach"), "lamp": _player.get_node("Camera/Lamp/Hints/Hint"),
				"harpoons": _player.get_node("Camera/Weapons/Screen/Count"), "note": _player.get_node("Purse/Screen/Note"),
			}
			for title: String in ["prompt", "lamp", "note", "keys", "skipping"] as Array[String]:
				(places[title] as Label).text = "middle mouse button – put the weapon away to take a map"
				places[title].visible = true
			places["harpoons"].visible = true
			await wait_process_frames(3)
			var own: Rect2 = (_reader.get_node(PLATE) as Control).get_global_rect()
			assert_gt(own.size.x, 100.0)
			assert_true(get_viewport().get_visible_rect().encloses(own))
			for title: String in places:
				var other: Rect2 = places[title].get_global_rect()
				assert_true(places[title].is_visible_in_tree() and other.has_area(), "%s is there" % title)
				assert_false(own.intersects(other), "%s %s and the sign %s in %s at %s" % [title, other, own, screen, text_scale])
	quick.set_physics_process(true)
	_player.process_mode = Node.PROCESS_MODE_INHERIT


func _longest_line() -> StringName:
	var ids: Array = Array(Lines.get_ids())
	ids.sort_custom(func(one: StringName, other: StringName) -> bool: return Lines.find(one).text.length() > Lines.find(other).text.length())
	return ids[0]


## Limit of Architecture.md: 0.6 ms for everything besides the crowd, the enemies and the physics, in each frame.
## The reader works a few times per second, and longest before a sign with every lamp of the level to ask.
func test_a_look_takes_little_time() -> void:
	await _stand(_inscriptions[&"Junction"].feet[0], _sign(&"Junction").global_position, false)
	var begin: int = Time.get_ticks_usec()
	for index: int in 50:
		_reader.check()
	var each: float = (Time.get_ticks_usec() - begin) / 50.0
	gut.p("%.0f µs before a sign in weak light" % each)
	assert_lt(each, 1500.0)
