extends GutTest
## The look of the old sluice: the parts of models/old_sluice.glb in level/old_sluice.tscn. They have
## to keep clear of each other while the leaf rises, its racks and pinions have to fit, and whoever
## comes with a lamp has to be able to read what it is. What the sluice does is not tested here.

const SCENE: PackedScene = preload("res://level/old_sluice.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const MATERIALS: String = "res://materials/"
const PALE: String = "zone_7_calcite"
## Every part and the space that it may take, around its own origin.
const PARTS: Dictionary[StringName, AABB] = {
	&"Fixed": AABB(Vector3(-0.55, -0.2, -6.5), Vector3(12.4, 7.95, 10.0)),
	&"Leaf": AABB(Vector3(0.05, 0.0, -2.15), Vector3(0.27, 4.42, 4.3)),
	&"Pinions": AABB(Vector3(-0.19, -0.19, -4.0), Vector3(0.38, 0.38, 6.7)),
	&"Shaft": AABB(Vector3(0.2, -0.14, -0.14), Vector3(14.0, 0.28, 0.28)),
	&"Wheel": AABB(Vector3(-0.83, -0.83, -0.2), Vector3(1.66, 1.66, 0.4)),
	&"Stand": AABB(Vector3(-0.45, 0.0, -0.95), Vector3(0.9, 3.1, 1.3)),
	&"Drain": AABB(Vector3(-4.05, -3.5, -2.05), Vector3(3.65, 7.9, 4.1)),
}
const MOST_TRIANGLES: int = 45_000
const CEILING_Y: float = 7.7
## Nobody may bump into the stones beside the leaf. Higher things are over people's heads.
const PROUD_M: float = 0.12
const HEAD_M: float = 2.2
const AXLE_RADIUS_M: float = 0.045
const TEETH: int = 12
const RACK_Z: float = 1.3
const HALF_LEAF_M: float = 2.1
## The letters on the leaf are read from 6 to 8 m, those at the wheel from half of that.
const LETTERS_ON_LEAF_M: float = 0.2
const LETTERS_AT_WHEEL_M: float = 0.12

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
	for path: String in ["Bars", "Leaf/Solid", "Wheel/Stand"]:
		var block: Block = _sluice.get_node(path)
		assert_eq([block.kind, block.heard_as], [Block.Kind.HIDDEN, Block.Kind.METAL], path)
	# What stops the player is what is seen.
	var solid: Block = _sluice.get_node("Leaf/Solid")
	var seen: AABB = OldSluicePart.mesh_of(&"Leaf").get_aabb()
	assert_almost_eq(seen.size.y, solid.size.y, 0.03, "the height of the leaf")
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
	for place: Vector3 in leaf:
		highest = maxf(highest, place.y)
		nearest = minf(nearest, place.x)
		var beside_rack: float = absf(absf(place.z) - RACK_Z)
		if beside_rack > 0.1:
			farthest = maxf(farthest, place.x)
		var passes_pinion: bool = place.y > axle.y - _sluice.leaf_lift_m - _sluice.pinion_radius_m * 1.2
		if passes_pinion and beside_rack > 0.1 and beside_rack < 0.17:
			at_pinions = maxf(at_pinions, place.x)
	assert_lt(highest + _sluice.leaf_lift_m, CEILING_Y, "below the ceiling")
	assert_lt(farthest, axle.x - AXLE_RADIUS_M - 0.1, "clear of the axle")
	assert_lt(at_pinions, axle.x - _sluice.pinion_radius_m * 1.16, "clear of the pinions, beside its racks")
	var wrong: Array[Vector3] = []
	for place: Vector3 in _points(&"Fixed"):
		var before_wall: bool = place.x > nearest and place.x < farthest and place.y > 0.03
		if before_wall and absf(place.z) < HALF_LEAF_M and place.y < highest + _sluice.leaf_lift_m:
			# The guides reach around its edge, in front of the plates and beside the shelves.
			if absf(place.z) < 1.99 or place.x < 0.205:
				wrong.append(place)
	assert_eq(wrong.size(), 0, "in its way: %s" % [wrong.slice(0, 5)])


func test_nobody_bumps_into_the_portal() -> void:
	var wrong: Array[Vector3] = []
	for place: Vector3 in _points(&"Fixed"):
		if place.x > PROUD_M and place.y > 0.03 and place.y < HEAD_M:
			wrong.append(place)
	assert_eq(wrong.size(), 0, "stands out: %s" % [wrong.slice(0, 5)])
	wrong.clear()
	for place: Vector3 in _points(&"Stand"):
		if place.y > 1.65 and Vector2(place.x, place.z).length() > 0.3 and place.y < HEAD_M:
			wrong.append(place)
	assert_eq(wrong.size(), 0, "the plates hang over people's heads: %s" % [wrong.slice(0, 5)])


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


## They are one piece of iron.
func test_shaft_and_wheel_turn_alike() -> void:
	var shaft: Node3D = _sluice.get_node("Drive/Shaft")
	var wheel: Node3D = _sluice.get_node("Wheel/Turning")
	assert_almost_eq(wheel.global_position.y, shaft.global_position.y, 0.001, "on one axis")
	assert_almost_eq(wheel.global_position.z, shaft.global_position.z, 0.001, "on one axis")
	assert_almost_eq(wheel.global_basis.z.dot(Vector3.RIGHT), 1.0, 0.001)
	var on_shaft: Vector3 = shaft.global_basis.inverse() * Vector3.UP
	var on_wheel: Vector3 = wheel.global_basis.inverse() * Vector3.UP
	for step: int in 11:
		_sluice.turn(BALANCE.old_wheel_turn_s * 0.08)
		var apart: float = (shaft.global_basis * on_shaft).angle_to(wheel.global_basis * on_wheel)
		assert_lt(apart, 0.04, "at %.2f of the way" % _sluice.get_lift())
	assert_gt(absf(shaft.rotation.x), 3.0, "they have turned")


func test_the_letters_can_be_read() -> void:
	var on_leaf: Dictionary[float, float] = _rows_of_letters(&"Leaf", Vector3.RIGHT, 0.23)
	assert_eq(on_leaf.size(), 2, "the name and the year: %s" % on_leaf)
	for foot: float in on_leaf:
		assert_gt(foot, HEAD_M, "over the line of the water")
		assert_gt(on_leaf[foot], LETTERS_ON_LEAF_M)
	# One plate for whoever stands at the wheel, and one for each side of the platform.
	for toward: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT]:
		var rows: Dictionary[float, float] = _rows_of_letters(&"Stand", toward, 0.016)
		assert_eq(rows.size(), 2, "toward %s: %s" % [toward, rows])
		for foot: float in rows:
			assert_gt(foot, HEAD_M, "neither the rim nor a grip of the wheel is before it")
			assert_gt(rows[foot], LETTERS_AT_WHEEL_M)
	var wheel: Node3D = _sluice.get_node("Wheel/Turning")
	var grips_m: float = 0.0
	for place: Vector3 in _points(&"Wheel"):
		grips_m = maxf(grips_m, Vector2(place.x, place.y).length())
	assert_lt(wheel.position.y + grips_m, HEAD_M, "also while it turns")
	var pale: ShaderMaterial = load(MATERIALS + PALE + ".tres")
	var rust: ShaderMaterial = load(MATERIALS + "old_sluice_rust.tres")
	var light: float = (pale.get_shader_parameter(&"color") as Color).get_luminance()
	assert_gt(light, (rust.get_shader_parameter(&"rust_color") as Color).get_luminance() * 1.8, "pale letters on dark iron")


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


## The rows of the raised letters that look this way and lie farther out than the plate: the height of
## their foot, and how high they are.
func _rows_of_letters(part: StringName, toward: Vector3, out_m: float) -> Dictionary[float, float]:
	var heights: Array[float] = []
	var mesh: Mesh = OldSluicePart.mesh_of(part)
	for surface: int in mesh.get_surface_count():
		if mesh.surface_get_material(surface).resource_name != PALE:
			continue
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for index: int in points.size():
			if normals[index].dot(toward) > 0.98 and points[index].dot(toward) > out_m and points[index].y > HEAD_M:
				heights.append(points[index].y)
	heights.sort()
	var rows: Dictionary[float, float] = {}
	var foot: float = NAN
	var last: float = -INF
	for height: float in heights:
		if height - last > 0.04 and (is_nan(foot) or height - foot > 0.1):
			foot = height
		rows[foot] = height - foot
		last = height
	return rows
