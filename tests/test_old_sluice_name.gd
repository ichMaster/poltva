extends LevelWalkTest
## Whoever comes to the old sluice reads its name: from the iron walkway, on which she arrives with the whole leaf
## before her, and from the balcony with the wheel. Nothing of the level may stand between her eyes and the letters
## there, and they have to be large enough on the screen. Out of the water she reads the name as well, and the
## year is partly behind the walkway.
##
## The letters are the raised triangles of the plate on the leaf, and what can hide them is every triangle that is
## seen in the tower, so also a rail, a rung or a shaft. The walls are in test_sluice_hall.gd.

## The space of the tower, up to its vault.
const TOWER: AABB = AABB(Vector3(-27.0, -2.5, -101.6), Vector3(6.2, 16.0, 14.0))
## The letters in the space of the sluice, as in test_old_sluice_look.gd: they stand out farther than this, and the
## name begins at the first height, over the year, and ends at the second one, below its accent.
const PLATE: AABB = AABB(Vector3(0.15, 6.25, -1.57), Vector3(0.2, 1.8, 3.14))
const LETTERS_X: float = 0.243
const NAME_FROM_Y: float = 6.85
const NAME_TO_Y: float = 7.72
## Of so many triangles of the letters one is looked at.
const EVERY: int = 5
## How high they are, in metres: see NAME_M and YEAR_M in test_old_sluice_look.gd.
const NAME_M: float = 0.78
const YEAR_M: float = 0.52
## The picture of the player: its height in pixels, how high it opens in degrees, and its shape.
const SCREEN_PX: float = 1080.0
const FOV_DEG: float = 72.0
const SCREEN_SHAPE: float = 16.0 / 9.0
## Letters are read without effort if they are a thirtieth of the picture high, although rust has eaten their edges.
const READABLE_PX: float = SCREEN_PX / 30.0
const EYES_M: float = 1.58
## Where she stands on the walkway: at the head of the rungs, at both ends, and at the corner to the doorway.
const ON_WALKWAY: Array[Vector3] = [
	Vector3(-23.9, 3.0, -97.65), Vector3(-25.9, 3.0, -97.75), Vector3(-24.9, 3.0, -97.75), Vector3(-22.9, 3.0, -97.75), Vector3(-21.95, 3.0, -97.75),
	Vector3(-21.95, 3.0, -98.4)]
## Where she turns the wheel, and beside that.
const AT_WHEEL: Array[Vector3] = [
	Vector3(-23.9, 6.2, -91.2), Vector3(-24.0, 6.2, -91.2), Vector3(-23.8, 6.2, -91.2), Vector3(-23.9, 6.2, -91.1), Vector3(-24.3, 6.2, -91.2),
	Vector3(-23.5, 6.2, -91.2), Vector3(-22.6, 6.2, -91.2)]
## From the first of these places she looks through between the spokes of the wheel, which hide hardly anything.
const BEFORE_WHEEL: int = 4
const WHEEL_HIDES: float = 0.1
## In the water of a drought, where she comes from. Nearer to it the walkway is before the name, until she is on it.
const IN_WATER: Array[Vector3] = [Vector3(-23.9, -2.0, -87.5), Vector3(-23.9, -2.0, -89.0), Vector3(-24.4, -2.0, -88.5)]
const WALKWAY_HIDES: float = 0.2


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	super()


func test_from_the_walkway_nothing_hides_a_letter() -> void:
	await _be_at(ON_WALKWAY[0])
	var seen: TriangleMesh = _what_is_seen()
	for feet: Vector3 in ON_WALKWAY:
		var eyes: Vector3 = feet + Vector3.UP * EYES_M
		assert_eq(_hidden_share(seen, eyes, _letters()), 0.0, "nothing before the letters from %.2v" % eyes)
		assert_gt(_height_px(eyes, NAME_M), READABLE_PX * 3.0, "the name from %.2v" % eyes)
		assert_gt(_height_px(eyes, YEAR_M), READABLE_PX * 2.0, "the year from %.2v" % eyes)


func test_from_the_wheel_no_shaft_and_no_rail_is_before_the_letters() -> void:
	await _be_at(AT_WHEEL[0])
	var others: TriangleMesh = _what_is_seen("Wheel")
	var wheel: TriangleMesh = _what_is_seen("", "Wheel")
	for index: int in AT_WHEEL.size():
		var eyes: Vector3 = AT_WHEEL[index] + Vector3.UP * EYES_M
		assert_eq(_hidden_share(others, eyes, _letters()), 0.0, "by a shaft or a rail, from %.2v" % eyes)
		var by_wheel: float = _hidden_share(wheel, eyes, _letters())
		gut.p("from %.2v the wheel hides %.0f %%, the name is %.0f px high" % [eyes, by_wheel * 100.0, _height_px(eyes, NAME_M)])
		if index < BEFORE_WHEEL:
			assert_lt(by_wheel, WHEEL_HIDES, "by the wheel, from %.2v" % eyes)
		assert_gt(_height_px(eyes, NAME_M), READABLE_PX, "the name from %.2v" % eyes)


## The leaf carries its name up, and she sees from the wheel what she has done. Only its accent is as high as the thin
## axle of the pinions then.
func test_the_name_is_still_seen_from_the_wheel_when_the_sluice_is_open() -> void:
	level.get_node("Story").free()
	QuestState.begin_stage(QuestState.LAST_STAGE)
	while _sluice().get_lift() < 1.0:
		_sluice().turn(1.0)
	await _be_at(AT_WHEEL[0])
	var eyes: Vector3 = AT_WHEEL[0] + Vector3.UP * EYES_M
	assert_eq(_hidden_share(_what_is_seen("Wheel"), eyes, _letters(NAME_FROM_Y, NAME_TO_Y)), 0.0, "by a shaft or a rail")
	assert_lt(_hidden_share(_what_is_seen("", "Wheel"), eyes, _letters(NAME_FROM_Y, NAME_TO_Y)), WHEEL_HIDES, "by the wheel")


func test_the_name_is_read_from_the_water() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	await _be_at(IN_WATER[0])
	var seen: TriangleMesh = _what_is_seen()
	for feet: Vector3 in IN_WATER:
		var eyes: Vector3 = feet + Vector3.UP * EYES_M
		var hidden: float = _hidden_share(seen, eyes, _letters(NAME_FROM_Y))
		gut.p("from %.2v %.0f %% of the name is hidden, %.0f px" % [eyes, hidden * 100.0, _height_px(eyes, NAME_M)])
		assert_lt(hidden, WALKWAY_HIDES, "from %.2v" % eyes)
		assert_gt(_height_px(eyes, NAME_M), READABLE_PX, "from %.2v" % eyes)


## She wades to the rungs, climbs with her own keys, and never turns: as soon as her eyes are over the rail the whole
## plate is in the picture, and she arrives on the marker at which her remark about it begins.
func test_she_climbs_up_with_the_whole_name_before_her() -> void:
	var climbs: Rungs = rungs(SETTLING_RUNGS)
	assert_almost_eq(climbs.get_forward(), Vector3.FORWARD, Vector3.ONE * 0.001, "toward the leaf")
	var rail_y: float = (level.find_child("WalkwayRail", true, false) as Block).bounds().end.y
	var places: Array[Transform3D] = []
	var watch: Callable = func() -> void:
		if player.get_motion() == Player.Motion.CLIMB or player.is_stepping_over_edge() or not places.is_empty():
			if player.get_eyes().y > rail_y + 0.1:
				places.append(Transform3D(player.global_basis, player.get_eyes()))
	get_tree().physics_frame.connect(watch)
	var up: WalkResult = await walk(DROUGHT, Vector3(-23.9, -2.0, -96.0), [WalkStep.climb_up(climbs)])
	get_tree().physics_frame.disconnect(watch)
	assert_true(up.is_ok(), up.describe())
	assert_gt(places.size(), 5, "moments at the head of the rungs")
	var outside: Array[String] = []
	for eyes: Transform3D in places:
		for corner: Vector3 in _corners_of_plate():
			if not _is_in_picture(eyes, corner):
				outside.append("%.2v from %.2v" % [corner, eyes.origin])
	assert_eq(outside.size(), 0, ", ".join(outside.slice(0, 4)))
	if not places.is_empty():
		assert_eq(_hidden_share(_what_is_seen(), places[0].origin, _letters()), 0.0, "nothing before the letters with her head just over the edge")
	var marker: Marker3D = level.find_child("AsideSluiceRead", true, false)
	assert_eq(marker.get_parent(), level.get_node("SluiceHall/Props"))
	assert_almost_eq(player.global_position, marker.global_position, Vector3.ONE * 0.3, "at the marker")
	assert_almost_eq((_sluice().get_node("AsideSluice") as Marker3D).global_position, _middle(_corners_of_plate()), Vector3.ONE * 0.2,
		"the other marker is in the middle of the letters")


## While she reads, no text about the wheel is before the letters. It comes when she looks at the wheel.
func test_the_text_of_the_wheel_does_not_come_while_she_reads() -> void:
	player.place_at(AT_WHEEL[0])
	await _look_at(_sluice().to_global(Vector3(0.25, 7.4, 0.0)))
	assert_null(player.get_target(), "she looks at the name")
	var wheel: Interactable = _sluice().get_node("Wheel/Interactable")
	await _look_at(wheel.global_position)
	assert_same(player.get_target(), wheel, "she looks at the wheel")


# Tools of this test


func _sluice() -> OldSluice:
	return level.get_node("SluiceHall/Props/OldSluice")


## Turned as a player who looks at a point, for two ticks.
func _look_at(point: Vector3) -> void:
	await wait_physics_frames(2)
	var way: Vector3 = point - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
	await wait_physics_frames(3)


## Puts her there, so that what the level hides from other places is drawn.
func _be_at(feet: Vector3) -> void:
	player.place_at(feet)
	await wait_physics_frames(4)
	assert_true((_sluice().get_node("Leaf/Look") as Node3D).is_visible_in_tree(), "the leaf is drawn")
	assert_true((level.get_node("SluiceHall/Model/Tower/Tower_Walkway") as Node3D).is_visible_in_tree(), "the walkway is drawn")


## The share of the letters that something is before.
func _hidden_share(things: TriangleMesh, eyes: Vector3, letters: PackedVector3Array) -> float:
	var hidden: int = 0
	for letter: Vector3 in letters:
		var hit: Dictionary = things.intersect_segment(eyes, letter.move_toward(eyes, 0.02))
		if hidden == 0 and not hit.is_empty():
			gut.p("from %.2v %.2v is behind something at %.2v" % [eyes, letter, hit["position"]])
		hidden += int(not hit.is_empty())
	return float(hidden) / letters.size()


## Every triangle that is drawn in the tower but the letters themselves, without the things below one node of the
## sluice, or only those.
func _what_is_seen(without: String = "", only: String = "") -> TriangleMesh:
	var root: Node = _sluice().get_node(only) if not only.is_empty() else level
	var left_out: Node = _sluice().get_node(without) if not without.is_empty() else null
	var faces: PackedVector3Array = PackedVector3Array()
	var plate: AABB = _plate_in_level().grow(0.01)
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var view: MeshInstance3D = node as MeshInstance3D
		if view.mesh == null or not view.is_visible_in_tree() or (left_out != null and left_out.is_ancestor_of(view)) or _is_light(view):
			continue
		if not TOWER.intersects(view.global_transform * view.get_aabb()):
			continue
		var corners: PackedVector3Array = view.global_transform * view.mesh.get_faces()
		for index: int in range(0, corners.size(), 3):
			var a: Vector3 = corners[index]
			var b: Vector3 = corners[index + 1]
			var c: Vector3 = corners[index + 2]
			var is_letter: bool = plate.has_point(a) and plate.has_point(b) and plate.has_point(c)
			if not is_letter and TOWER.intersects(AABB(a, Vector3.ZERO).expand(b).expand(c)):
				faces.append_array(PackedVector3Array([a, b, c]))
	var result: TriangleMesh = TriangleMesh.new()
	assert_true(result.create_from_faces(faces), "%d triangles in the tower" % (faces.size() / 3.0))
	return result


## The haze around a flame is light that is added, and one sees through it.
func _is_light(view: MeshInstance3D) -> bool:
	for surface: int in view.mesh.get_surface_count():
		var material: Material = view.get_active_material(surface)
		if material is ShaderMaterial and (material as ShaderMaterial).shader.code.contains("blend_add"):
			return true
		if material is BaseMaterial3D and (material as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return true
	return false


func _plate_in_level() -> AABB:
	return (_sluice().get_node("Leaf") as Node3D).global_transform * PLATE


## The middles of triangles of the raised letters between two heights of the leaf.
func _letters(from_y: float = 0.0, to_y: float = INF) -> PackedVector3Array:
	var result: PackedVector3Array = PackedVector3Array()
	var leaf: Transform3D = (_sluice().get_node("Leaf") as Node3D).global_transform
	var faces: PackedVector3Array = OldSluicePart.mesh_of(&"Leaf").get_faces()
	var count: int = 0
	for index: int in range(0, faces.size(), 3):
		var middle: Vector3 = (faces[index] + faces[index + 1] + faces[index + 2]) / 3.0
		if middle.y < from_y or middle.y > to_y or not [faces[index], faces[index + 1], faces[index + 2]].all(func(place: Vector3) -> bool:
				return place.x > LETTERS_X and PLATE.has_point(place)):
			continue
		count += 1
		if count % EVERY == 0:
			result.append(leaf * middle)
	assert_gt(result.size(), 100, "places on the letters")
	return result


## The four corners of what is written, in the level.
func _corners_of_plate() -> Array[Vector3]:
	var written: AABB = AABB()
	for letter: Vector3 in _letters():
		written = AABB(letter, Vector3.ZERO) if not written.has_volume() and written.size == Vector3.ZERO and written.position == Vector3.ZERO \
			else written.expand(letter)
	var result: Array[Vector3] = []
	for x: float in [written.position.x, written.end.x]:
		for y: float in [written.position.y, written.end.y]:
			result.append(Vector3(x, y, written.get_center().z))
	return result


func _middle(places: Array[Vector3]) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for place: Vector3 in places:
		sum += place
	return sum / places.size()


## Whether a point is in the picture of somebody who looks level.
func _is_in_picture(eyes: Transform3D, point: Vector3) -> bool:
	var there: Vector3 = eyes.affine_inverse() * point
	var half: float = tan(deg_to_rad(FOV_DEG * 0.5)) * -there.z
	return there.z < 0.0 and absf(there.y) < half and absf(there.x) < half * SCREEN_SHAPE


## How high something on the leaf is on the screen.
func _height_px(eyes: Vector3, height_m: float) -> float:
	var away_m: float = eyes.distance_to(_plate_in_level().get_center())
	return SCREEN_PX * height_m / (2.0 * tan(deg_to_rad(FOV_DEG * 0.5)) * away_m)
