class_name OverflowWater
extends RefCounted
## Builds the water that leaves a room through an overflow: one sheet that begins as a wide fan on the
## surface before the opening, draws itself together, runs over the lip and either falls down the
## drain or goes on beyond the wall. The shader moves its streaks.
##
## The sheet lies in the space of the Overflow, whose -Z is the way of the water, and its height 0 is
## the surface of the water. UV: metres across at the lip, and along the way in metres that the water
## runs at the speed of the lip, so slower water has shorter ones. UV2: how much of the water below it
## hides, and how much foam it carries, both 0 to 1.

const COLUMNS: int = 16
## The fan before the opening: how far it reaches.
const FAN_M: float = 4.6
const FAN_STEPS: int = 12
## Above the surface, whose waves would come through the sheet.
const LIFT_M: float = 0.05
## The drain behind the wall falls so much for each metre along, and is dark after so many.
const DRAIN_FALLS: float = 0.8
const DRAIN_M: float = 1.45
## The water stands so high above the edge of the drain and is so thin further down.
const DEEP_AT_LIP_M: float = 0.27
const THIN_M: float = 0.07
## Where the water goes on beyond the wall, it is calm again after this way.
const CALM_AFTER_M: float = 3.4
const PLACES_OF_MIST: int = 3
const SEED: int = 11


## One step of the way of the water.
class Step:
	var place: Vector2
	var half_m: float
	## Compared with the speed at the lip.
	var speed: float
	var hides: float
	var foam: float

	## "at" is the place along z and the height.
	func _init(at: Vector2, half: float, its_speed: float, its_hides: float, its_foam: float) -> void:
		place = at
		half_m = half
		speed = its_speed
		hides = its_hides
		foam = its_foam


## "widens" is how much wider the fan is on each side for each metre before the opening.
static func make_sheet(half_m: float, lip_m: float, falls: bool, widens: float) -> ArrayMesh:
	var steps: Array[Step] = []
	for index: int in FAN_STEPS:
		var share: float = 1.0 - float(index) / FAN_STEPS
		var before_m: float = FAN_M * share * share
		var half: float = half_m + widens * before_m
		var near: float = 1.0 - before_m / FAN_M
		steps.append(Step.new(Vector2(before_m, LIFT_M), half, half_m / half, 0.85 * near * near, smoothstep(0.0, 0.5, near) * lerpf(0.55, 0.8, near)))
	for index: int in 5:
		steps.append(Step.new(Vector2(-lip_m * index / 4.0, LIFT_M - 0.02 * index / 4.0), half_m, 1.0 + 0.1 * index, 0.9, 0.8))
	if falls:
		for index: int in range(1, 9):
			var after_m: float = DRAIN_M * index / 8.0
			var thick: float = THIN_M + (DEEP_AT_LIP_M - THIN_M) * exp(-after_m / 0.25)
			steps.append(Step.new(Vector2(-lip_m - after_m, thick - DEEP_AT_LIP_M + LIFT_M - 0.02 - DRAIN_FALLS * after_m), half_m,
				1.4 + 1.2 * after_m, 0.95, 1.0))
	else:
		for index: int in range(1, 8):
			var share: float = index / 7.0
			steps.append(Step.new(Vector2(-lip_m - CALM_AFTER_M * share, LIFT_M), half_m + 0.35 * CALM_AFTER_M * share, 1.4 - 0.8 * share,
				0.7 * (1.0 - share), 0.9 * (1.0 - share)))
	return _join(steps, half_m)


## Fine spray that rises out of the drain.
static func scatter_mist(target: MultiMesh, half_m: float, lip_m: float) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SEED
	target.instance_count = PLACES_OF_MIST
	for index: int in PLACES_OF_MIST:
		var x: float = ((index + 0.5) / PLACES_OF_MIST * 2.0 - 1.0) * half_m * 0.6
		var place: Vector3 = Vector3(x, -0.35, -lip_m - 0.55)
		target.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * random.randf_range(1.1, 1.5)), place))
		target.set_instance_custom_data(index, Color(random.randf(), random.randf_range(0.2, 0.35), random.randf_range(0.7, 1.0), 0.0))


static func _join(steps: Array[Step], half_m: float) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var way_m: float = 0.0
	for index: int in steps.size():
		var step: Step = steps[index]
		if index > 0:
			var before: Step = steps[index - 1]
			way_m += step.place.distance_to(before.place) * 2.0 / (step.speed + before.speed)
		for column: int in COLUMNS + 1:
			var side: float = 2.0 * column / COLUMNS - 1.0
			tool.set_uv(Vector2(side * half_m, way_m))
			# The fan has no edge: it ends where nothing of it is left.
			var beside: float = smoothstep(1.0, 0.55, absf(side)) if step.half_m > half_m + 0.01 else 1.0
			tool.set_uv2(Vector2(step.hides, step.foam) * beside)
			tool.add_vertex(Vector3(side * step.half_m, step.place.y, step.place.x))
	for row: int in steps.size() - 1:
		for column: int in COLUMNS:
			var first: int = row * (COLUMNS + 1) + column
			var below: int = first + COLUMNS + 1
			for corner: int in [first, below, first + 1, first + 1, below, below + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	tool.generate_tangents()
	return tool.commit()
