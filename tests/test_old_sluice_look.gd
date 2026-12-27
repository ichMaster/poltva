extends GutTest
## The look of the old sluice: the parts of models/old_sluice.glb in level/old_sluice.tscn. They have
## to keep clear of each other while the leaf rises, its racks and pinions have to fit, and its name has
## to be readable although it is eaten by rust. That it is seen from the wheel is in test_sluice_hall.gd, and what the
## sluice does in test_old_sluice.gd.

const SCENE: PackedScene = preload("res://level/old_sluice.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const MATERIALS: String = "res://materials/"
const PALE: String = "zone_7_calcite"
## Every part and the space that it may take, around its own origin.
const PARTS: Dictionary[StringName, AABB] = {
	&"Fixed": AABB(Vector3(-0.55, -0.2, -2.52), Vector3(9.25, 11.95, 5.04)),
	&"Leaf": AABB(Vector3(0.05, 0.0, -2.15), Vector3(0.35, 11.1, 4.3)),
	&"Pinions": AABB(Vector3(-0.19, -0.19, -2.5), Vector3(0.38, 0.38, 5.0)),
	&"Upright": AABB(Vector3(-0.14, 0.0, -0.14), Vector3(0.28, 1.67, 0.28)),
	&"Shaft": AABB(Vector3(0.0, -0.14, -0.14), Vector3(7.96, 0.28, 0.28)),
	&"Cross": AABB(Vector3(-0.14, -0.14, -2.24), Vector3(0.28, 0.28, 2.24)),
	&"Wheel": AABB(Vector3(-0.83, -0.83, -0.2), Vector3(1.66, 1.66, 0.4)),
	&"Stand": AABB(Vector3(-1.2, 0.0, -0.2), Vector3(2.4, 1.7, 0.4)),
	&"Drain": AABB(Vector3(-4.05, -3.5, -2.05), Vector3(3.65, 7.9, 4.1)),
}
const MOST_TRIANGLES: int = 45_000
## The racks stand upright before the wall. There the vault of the tower begins.
const VAULT_Y: float = 14.1
## Nobody may bump into the stones beside the leaf. Higher things are over people's heads.
const PROUD_M: float = 0.12
const HEAD_M: float = 2.2
const AXLE_RADIUS_M: float = 0.045
const TEETH: int = 12
const RACK_Z: float = 1.8
const HALF_LEAF_M: float = 2.1
## Only the shelves of the leaf and its racks stand out farther from the wall than this.
const PLATES_X: float = 0.205
## The plate with the name, inside its rim. What stands out farther than its blisters and its rim are letters.
const PLATE: AABB = AABB(Vector3(0.15, 6.25, -1.57), Vector3(0.2, 1.8, 3.14))
const GROUND_X: float = 0.215
const LETTERS_X: float = 0.243
## They are read from the iron walkway, 3 m away, and from the wheel, 9 m away: the name, and the year below it.
## How large they are on the screen is in test_old_sluice_name.gd.
const NAME_M: float = 0.75
const YEAR_M: float = 0.5
const ACCENT_M: float = 0.12
## The letters are of the same rusty iron as the plate, so she reads them by their relief and because they are
## less dark.
const RELIEF_M: float = 0.055
const LESS_DARK: float = 1.7
## All that is left of the old light paint.
const MOST_PAINT_M2: float = 0.02
## Over the drive the wall is bare, beside the cases of its gears.
const OVER_DRIVE: AABB = AABB(Vector3(-0.1, 11.0, 0.4), Vector3(0.4, 1.6, 1.3))

var _sluice: OldSluice


func before_each() -> void:
	_sluice = add_child_autofree(SCENE.instantiate())


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)


func test_every_part_is_there_and_in_its_place() -> void:
	var triangles: int = 0
	assert_eq(OldSluicePart.names().size(), PARTS.size())
	for title: StringName in PARTS:
		var mesh: Mesh = OldSluicePart.mesh_of(title)
		assert_not_null(mesh, title)
		if mesh == null:
			continue
		assert_true(PARTS[title].encloses(mesh.get_aabb()), "%s takes %s" % [title, mesh.get_aabb()])
		@warning_ignore("integer_division")
		triangles += mesh.get_faces().size() / 3
		for surface: int in mesh.get_surface_count():
			var slot: String = mesh.surface_get_material(surface).resource_name
			assert_true(ResourceLoader.exists(MATERIALS + slot + ".tres"), "%s: %s" % [title, slot])
	assert_lt(triangles, MOST_TRIANGLES)
	gut.p("%d triangles" % triangles)


func test_the_scene_shows_every_part_once() -> void:
	var shown: Array[StringName] = []
	for view: Node in _sluice.find_children("*", "MeshInstance3D", true, false):
		if view is OldSluicePart:
			shown.append((view as OldSluicePart).part)
			for surface: int in (view as OldSluicePart).mesh.get_surface_count():
				assert_not_null((view as OldSluicePart).get_surface_override_material(surface), view.name)
	shown.sort()
	var wanted: Array[StringName] = PARTS.keys()
	wanted.sort()
	assert_eq(shown, wanted)
	for path: String in ["Bars", "Leaf/Solid", "Wheel/StandLeft", "Wheel/StandRight", "Wheel/StandBeam", "Wheel/Rim",
			"Drive/CrossSolid", "Drive/Pedestal"]:
		var block: Block = _sluice.get_node(path)
		assert_eq([block.kind, block.heard_as], [Block.Kind.HIDDEN, Block.Kind.METAL], path)
	# What stops the player is what is seen.
	var solid: Block = _sluice.get_node("Leaf/Solid")
	var seen: AABB = OldSluicePart.mesh_of(&"Leaf").get_aabb()
	var top: float = 0.0
	for place: Vector3 in _points(&"Leaf"):
		if absf(absf(place.z) - RACK_Z) > 0.2 and place.x < 0.2:
			top = maxf(top, place.y)
	assert_almost_eq(top, solid.size.y, 0.05, "the height of the leaf without its racks")
	assert_almost_eq(seen.size.z, solid.size.z, 0.03, "the width of the leaf")
	var bars: Block = _sluice.get_node("Bars")
	var in_opening: int = 0
	for place: Vector3 in _points(&"Fixed"):
		in_opening += int(absf(place.x - bars.position.x) < bars.size.x * 0.5 and place.y > 3.0 and absf(place.z) < 1.9)
	assert_gt(in_opening, 14 * 3, "bars stand where the hidden block is")


## The leaf slides upright, so nothing that stands still may be in the space before or behind it.
func test_the_leaf_has_a_free_way_up() -> void:
	var leaf: PackedVector3Array = _points(&"Leaf")
	var axle: Vector3 = (_sluice.get_node("Drive/Pinions") as Node3D).position
	var highest: float = 0.0
	var nearest: float = INF
	var farthest: float = 0.0
	var at_pinions: float = 0.0
	var plates: float = (_sluice.get_node("Leaf/Solid") as Block).size.y
	# The upper side of the shelves and of the nuts on them, in columns of 10 cm along z.
	var shelves: Dictionary[int, float] = {}
	for place: Vector3 in leaf:
		highest = maxf(highest, place.y)
		nearest = minf(nearest, place.x)
		var beside_rack: float = absf(absf(place.z) - RACK_Z)
		if beside_rack > 0.1:
			farthest = maxf(farthest, place.x)
			if place.x > PLATES_X and place.y < plates and beside_rack > 0.2:
				var column: int = roundi(place.z * 10.0)
				shelves[column] = maxf(shelves.get(column, 0.0), place.y)
		var passes_pinion: bool = place.y > axle.y - _sluice.leaf_lift_m - _sluice.pinion_radius_m * 1.2
		if passes_pinion and beside_rack > 0.1 and beside_rack < 0.17:
			at_pinions = maxf(at_pinions, place.x)
	assert_lt(highest + _sluice.leaf_lift_m, VAULT_Y, "below the vault")
	assert_lt(farthest, axle.x - AXLE_RADIUS_M - 0.1, "clear of the axle")
	assert_lt(at_pinions, axle.x - _sluice.pinion_radius_m * 1.16, "clear of the pinions, beside its racks")
	var wrong: Array[Vector3] = []
	for place: Vector3 in _points(&"Fixed"):
		var before_wall: bool = place.x > nearest and place.x < farthest and place.y > 0.03
		# Its shelves end below its upper edge, and over that go only its racks.
		var goes_to: float = plates
		if place.x > PLATES_X:
			goes_to = 0.0
			for beside: int in [-1, 0, 1]:
				goes_to = maxf(goes_to, shelves.get(roundi(place.z * 10.0) + beside, 0.0))
		if absf(absf(place.z) - RACK_Z) < 0.1:
			goes_to = highest
		if before_wall and absf(place.z) < HALF_LEAF_M and place.y < goes_to + _sluice.leaf_lift_m:
			# The guides reach around its edge, in front of the plates and beside the shelves.
			if absf(place.z) < 1.99 or place.x < PLATES_X:
				wrong.append(place)
	assert_eq(wrong.size(), 0, "in its way: %s" % [wrong.slice(0, 5)])


func test_nobody_bumps_into_the_portal() -> void:
	var wrong: Array[Vector3] = []
	for place: Vector3 in _points(&"Fixed"):
		if place.x > PROUD_M and place.y > 0.03 and place.y < HEAD_M:
			wrong.append(place)
	assert_eq(wrong.size(), 0, "stands out: %s" % [wrong.slice(0, 5)])


## The drive goes around the leaf: from the wheel to the side, along the side wall, up at the far wall, and over the
## leaf. At each of the four corners the two shafts end in the same case, in which their bevel gears are.
func test_the_drive_goes_from_the_wheel_around_to_the_pinions() -> void:
	var wheel: Vector3 = _sluice.to_local((_sluice.get_node("Wheel/Turning") as Node3D).global_position)
	var cross: AABB = _in_sluice(&"Cross")
	var shaft: AABB = _in_sluice(&"Shaft")
	var upright: AABB = _in_sluice(&"Upright")
	var axle: AABB = _in_sluice(&"Pinions")
	var at: Array[Vector3] = [
		(_sluice.get_node("Drive/Cross") as Node3D).position, Vector3.ZERO, (_sluice.get_node("Drive/Shaft") as Node3D).position, Vector3.ZERO]
	at[1] = Vector3(at[0].x, at[2].y, at[2].z)
	at[3] = Vector3(at[2].x, (_sluice.get_node("Drive/Pinions") as Node3D).position.y, at[2].z)
	assert_almost_eq(Vector2(wheel.y, wheel.z), Vector2(at[0].y, at[0].z), Vector2.ONE * 0.001, "the first is behind the hub")
	assert_between(wheel.x - at[0].x, 0.2, 0.6)
	assert_almost_eq(at[0].y, at[1].y, 0.001, "the cross shaft lies level")
	assert_eq((_sluice.get_node("Drive/Upright") as Node3D).position, at[2], "the upright shaft stands on the long one")
	assert_almost_eq((_sluice.get_node("Drive/Pinions") as Node3D).position.x, at[2].x, 0.001, "and ends at the axle")
	for gap: Array in [
			["wheel to cross shaft", at[0].z - cross.end.z], ["cross shaft to long shaft", cross.position.z - at[1].z],
			["long shaft to cross shaft", at[1].x - shaft.end.x], ["long shaft to upright", shaft.position.x - at[2].x],
			["upright to long shaft", upright.position.y - at[2].y], ["upright to axle", at[3].y - upright.end.y],
			["axle to upright", axle.position.z - at[3].z]]:
		assert_between(gap[1] as float, 0.0, 0.25, "%s: it ends in the case" % gap[0])
	for corner: Vector3 in at:
		var there: int = 0
		for place: Vector3 in _points(&"Fixed"):
			there += int(place.distance_to(corner) < 0.32)
		assert_gt(there, 20, "a case at %.2v" % corner)


## Nothing of the drive that is as high as the name is before the leaf, so it cannot be before the name.
func test_no_shaft_crosses_the_leaf_below_its_axle() -> void:
	for part: StringName in [&"Cross", &"Shaft", &"Upright"] as Array[StringName]:
		var takes: AABB = _in_sluice(part)
		var is_beside: bool = takes.position.z > HALF_LEAF_M or takes.end.z < -HALF_LEAF_M
		assert_true(is_beside or takes.position.x > 8.0, "%s takes %s" % [part, takes])
	assert_gt(_in_sluice(&"Pinions").position.y, (_sluice.get_node("Leaf/Solid") as Block).size.y + 1.5, "the axle is over the leaf")


func test_racks_and_pinions_have_the_same_teeth() -> void:
	var axle: Vector3 = (_sluice.get_node("Drive/Pinions") as Node3D).position
	var pitch: float = TAU * _sluice.pinion_radius_m / TEETH
	for side: float in [-1.0, 1.0]:
		var tops: Array[float] = _rack_teeth(side * RACK_Z)
		assert_gt(tops.size(), 35, "teeth of the rack")
		for index: int in tops.size() - 1:
			assert_almost_eq(tops[index + 1] - tops[index], pitch, 0.001, "pitch of the rack")
		assert_lt(tops[0], axle.y - _sluice.leaf_lift_m, "it reaches down to the pinion when the leaf is up")
		assert_gt(tops[-1], axle.y, "and up to it at rest")
		var angles: Array[float] = _pinion_teeth(side * RACK_Z)
		assert_eq(angles.size(), TEETH, "teeth of the pinion")
		for index: int in angles.size() - 1:
			assert_almost_eq(angles[index + 1] - angles[index], TAU / TEETH, 0.01, "pitch of the pinion")


## Wherever the leaf is, a tooth of the pinion stands in a gap of the rack.
func test_the_teeth_never_meet() -> void:
	var pinions: Node3D = _sluice.get_node("Drive/Pinions")
	var leaf: Node3D = _sluice.get_node("Leaf")
	var pitch: float = TAU * _sluice.pinion_radius_m / TEETH
	var tooth_y: float = _rack_teeth(RACK_Z)[0]
	var tooth_angle: float = _pinion_teeth(RACK_Z)[0]
	for step: int in 12:
		# A tooth at PI points at the rack, and one a little before that stands above it.
		var over_axle: float = (PI - tooth_angle - pinions.rotation.z) * _sluice.pinion_radius_m
		var rack: float = tooth_y + leaf.position.y - pinions.position.y
		var apart: float = fposmod(over_axle - rack, pitch)
		assert_almost_eq(apart, pitch * 0.5, 0.004, "at %.2f of the way" % _sluice.get_lift())
		_sluice.turn(BALANCE.old_wheel_turn_s * 0.08)
	assert_gt(_sluice.get_lift(), 0.6, "the leaf has moved")


## Two bevel gears of one size turn by the same angle. Where their teeth meet both move the same way, so of two
## shafts that leave a corner one turns to the right as seen from the corner, and the other one to the left. The
## wheel lies toward +X of its corner, the cross shaft leads from there toward -Z, and the long shaft toward -X.
func test_the_shafts_turn_with_the_wheel() -> void:
	var wheel: Node3D = _sluice.get_node("Wheel/Turning")
	var cross: Node3D = _sluice.get_node("Drive/Cross")
	var shaft: Node3D = _sluice.get_node("Drive/Shaft")
	var upright: Node3D = _sluice.get_node("Drive/Upright")
	var pinions: Node3D = _sluice.get_node("Drive/Pinions")
	assert_almost_eq(wheel.global_basis.z.dot(Vector3.RIGHT), 1.0, 0.001)
	for step: int in 11:
		_sluice.turn(BALANCE.old_wheel_turn_s * 0.08)
		var title: String = "at %.2f of the way" % _sluice.get_lift()
		assert_almost_eq(cross.rotation.z, wheel.rotation.z, 0.04, "the cross shaft, " + title)
		assert_almost_eq(shaft.rotation.x, cross.rotation.z, 0.001, "the long shaft, " + title)
		# Here the gears are not of one size.
		assert_true(is_zero_approx(_sluice.get_lift()) or signf(upright.rotation.y) == -signf(shaft.rotation.x), "the upright one, " + title)
		assert_almost_eq(absf(upright.rotation.y), absf(pinions.rotation.z), 0.001, "the axle, " + title)
	assert_gt(absf(shaft.rotation.x), 3.0, "they have turned")


## The builders of 1889 wrote ŚLUZA, with an accent over the first letter.
func test_the_letters_can_be_read() -> void:
	var rows: Dictionary[float, float] = _rows_of_letters()
	assert_eq(rows.size(), 3, "the year, the name and its accent: %s" % [rows])
	if rows.size() != 3:
		return
	var feet: Array[float] = rows.keys()
	feet.sort()
	assert_gt(rows[feet[0]], YEAR_M, "the year")
	assert_gt(rows[feet[1]], NAME_M, "the name")
	assert_gt(rows[feet[2]], ACCENT_M, "the accent")
	# Whoever looks at the wall has +Z on the left. Mirrored letters would have the accent on the right.
	var name_z: Vector2 = _breadth(feet[1], feet[1] + rows[feet[1]])
	var accent_z: Vector2 = _breadth(feet[2], feet[2] + rows[feet[2]])
	assert_between(accent_z.x, name_z.y - (name_z.y - name_z.x) / 5.0, name_z.y, "over the first letter")


## They are of the same material as the plate, without paint.
func test_the_name_is_eaten_by_rust() -> void:
	var ground_x: float = 0.0
	var ground: float = 0.0
	var letters_x: float = 0.0
	var letters: float = 0.0
	var on_ground: int = 0
	var on_letters: int = 0
	var paint_m2: float = 0.0
	var mesh: Mesh = OldSluicePart.mesh_of(&"Leaf")
	for surface: int in mesh.get_surface_count():
		var slot: String = mesh.surface_get_material(surface).resource_name
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for index: int in points.size():
			if slot != "old_sluice_rust" or not PLATE.has_point(points[index]):
				continue
			if points[index].x > LETTERS_X:
				letters += colours[index].get_luminance()
				letters_x += points[index].x
				on_letters += 1
			elif points[index].x > 0.19 and points[index].x < GROUND_X:
				ground += colours[index].get_luminance()
				ground_x += points[index].x
				on_ground += 1
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for index: int in range(0, corners.size(), 3):
			var a: Vector3 = points[corners[index]]
			if slot == PALE and PLATE.has_point(a):
				paint_m2 += (points[corners[index + 1]] - a).cross(points[corners[index + 2]] - a).length() * 0.5
	assert_gt(on_letters, 500, "points of the letters")
	assert_gt(on_ground, 500, "points of the plate")
	assert_gt(letters_x / on_letters - ground_x / on_ground, RELIEF_M, "they stand out")
	assert_gt((letters / on_letters) / (ground / on_ground), LESS_DARK, "and are less dark")
	assert_between(paint_m2, 0.0005, MOST_PAINT_M2, "a few flakes of paint are left")


## Only the leaf bears it.
func test_the_name_stands_there_once() -> void:
	for side: float in [-1.0, 1.0]:
		var there: Array = Array(_points(&"Fixed")).filter(func(place: Vector3) -> bool:
			return OVER_DRIVE.has_point(Vector3(place.x, place.y, place.z * side)))
		assert_eq(there.size(), 0, "nothing hangs on the wall over the drive")


## No paint, and not the colour of the wheel that the keeper uses.
func test_the_wheel_is_not_like_the_red_one() -> void:
	var slots: Array[String] = _slots(&"Wheel")
	assert_true("old_sluice_rust" in slots, str(slots))
	assert_false("sluice_works_red" in slots, str(slots))
	var red: ShaderMaterial = load(MATERIALS + "sluice_works_red.tres")
	var rust: ShaderMaterial = load(MATERIALS + "old_sluice_rust.tres")
	var paint: Color = red.get_shader_parameter(&"color")
	for shade: StringName in [&"rust_color", &"deep_rust_color", &"metal_color"]:
		assert_gt((rust.get_shader_parameter(shade) as Color).h, paint.h + 0.03, "%s is more yellow" % shade)
	assert_gt(OldSluicePart.mesh_of(&"Wheel").get_aabb().get_longest_axis_size(), 1.5, "and three times as wide")


# Tools of this test


## The space that a part of the drive takes in the sluice.
func _in_sluice(part: StringName) -> AABB:
	var holder: Node3D = _sluice.get_node("Drive/" + part)
	return Transform3D(Basis.IDENTITY, holder.position) * OldSluicePart.mesh_of(part).get_aabb()


func _slots(part: StringName) -> Array[String]:
	var result: Array[String] = []
	var mesh: Mesh = OldSluicePart.mesh_of(part)
	for surface: int in mesh.get_surface_count():
		result.append(mesh.surface_get_material(surface).resource_name)
	return result


## The points of a part, or only those of one material.
func _points(part: StringName, slot: String = "") -> PackedVector3Array:
	var result: PackedVector3Array = PackedVector3Array()
	var mesh: Mesh = OldSluicePart.mesh_of(part)
	for surface: int in mesh.get_surface_count():
		if slot.is_empty() or mesh.surface_get_material(surface).resource_name == slot:
			result.append_array(mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return result


## The heights of the tips of the teeth of the rack at this z, from below, in the leaf.
func _rack_teeth(z: float) -> Array[float]:
	var tips: Dictionary[int, Vector2] = {}
	var axle: Vector3 = (_sluice.get_node("Drive/Pinions") as Node3D).position
	var pitch: float = TAU * _sluice.pinion_radius_m / TEETH
	for place: Vector3 in _points(&"Leaf", "old_sluice_rust"):
		if absf(place.z - z) < 0.09 and place.x > axle.x - _sluice.pinion_radius_m + 0.01:
			var tooth: int = floori((place.y - axle.y) / pitch)
			tips[tooth] = tips.get(tooth, Vector2.ZERO) + Vector2(place.y, 1.0)
	var result: Array[float] = []
	for tooth: int in tips:
		result.append(tips[tooth].x / tips[tooth].y)
	result.sort()
	return result


## The angles of the teeth of the pinion at this z, from -PI to PI around the axle.
func _pinion_teeth(z: float) -> Array[float]:
	var tips: Dictionary[int, Vector2] = {}
	var step: float = TAU / TEETH
	for place: Vector3 in _points(&"Pinions"):
		var away: Vector2 = Vector2(place.x, place.y)
		if absf(place.z - z) < 0.1 and away.length() > _sluice.pinion_radius_m + 0.01:
			var tooth: int = roundi(away.angle() / step)
			var beside: float = away.angle() - tooth * step
			tooth = posmod(tooth, TEETH)
			tips[tooth] = tips.get(tooth, Vector2.ZERO) + Vector2(beside, 1.0)
	var result: Array[float] = []
	for tooth: int in tips:
		result.append(tooth * step + tips[tooth].x / tips[tooth].y)
	result.sort()
	return result


## The corners of the raised letters, three for every triangle.
func _letters() -> PackedVector3Array:
	var result: PackedVector3Array = PackedVector3Array()
	var mesh: Mesh = OldSluicePart.mesh_of(&"Leaf")
	for surface: int in mesh.get_surface_count():
		if mesh.surface_get_material(surface).resource_name != "old_sluice_rust":
			continue
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for index: int in range(0, corners.size(), 3):
			var triangle: Array[Vector3] = [points[corners[index]], points[corners[index + 1]], points[corners[index + 2]]]
			if triangle.all(func(place: Vector3) -> bool: return place.x > LETTERS_X and PLATE.has_point(place)):
				result.append_array(PackedVector3Array(triangle))
	return result


## From where to where along Z the letters between two heights are.
func _breadth(low: float, high: float) -> Vector2:
	var result: Vector2 = Vector2(INF, -INF)
	for place: Vector3 in _letters():
		if place.y >= low - 0.001 and place.y <= high + 0.001:
			result = Vector2(minf(result.x, place.z), maxf(result.y, place.z))
	return result


## The rows of the letters from below: the height of their foot, and how high they are. The triangles of
## one row overlap, and between two rows is a gap. The accent over the first letter is a row of its own.
func _rows_of_letters() -> Dictionary[float, float]:
	var corners: PackedVector3Array = _letters()
	var spans: Array[Vector2] = []
	for index: int in range(0, corners.size() - 2, 3):
		var heights: Array[float] = [corners[index].y, corners[index + 1].y, corners[index + 2].y]
		spans.append(Vector2(heights.min(), heights.max()))
	spans.sort()
	var rows: Dictionary[float, float] = {}
	var foot: float = 0.0
	for span: Vector2 in spans:
		if rows.is_empty() or span.x > foot + rows[foot] + 0.005:
			foot = span.x
			rows[foot] = 0.0
		rows[foot] = maxf(rows[foot], span.y - foot)
	return rows
