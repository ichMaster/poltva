class_name DamWater
extends RefCounted
## Builds the water that comes through the broken dam: the meshes of the jet and of the foam, and the
## places of the drops and of the mist. Their shaders move them.

const GRAVITY_M_S2: float = 9.8
const JET_STEPS: int = 18
## The jet draws itself together while it falls: to this share of its height at the hole.
const JET_THINS_TO: float = 0.45
const DROPS: int = 260
const MISTS: int = 7
const SEED: int = 5


## What the jet becomes as the pressure behind the dam goes down: a thin stream over the lower edge of
## the hole.
class Rest:
	## As shares of the width and of the height of the hole.
	var width: float
	var height: float
	var speed_m_s: float

	func _init(its_width: float, its_height: float, its_speed_m_s: float) -> void:
		width = its_width
		height = its_height
		speed_m_s = its_speed_m_s


## A thick sheet that falls in a curve, from the middle of the hole down to ends_y. half is half the
## width and half the height of the hole. The water of the level covers the lower part of it, more
## of it the higher it stands. CUSTOM0 holds where each point lies in the rest of the jet, and in w how
## far along it that is, so that the shader can blend between the two.
static func make_jet(hole: Vector3, half: Vector2, speed_m_s: float, ends_y: float, rest: Rest) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var lasts_s: float = sqrt(2.0 * (hole.y + half.y - ends_y) / GRAVITY_M_S2)
	var outline: Array[Vector2] = _outline()
	var way_m: float = 0.0
	var rest_way_m: float = 0.0
	var rest_begins: Vector3 = Vector3(0.0, half.y * (rest.height - 1.0), 0.0)
	for step: int in JET_STEPS + 1:
		var share: float = float(step) / JET_STEPS
		var passed_s: float = lasts_s * share
		var falls_m_s: float = GRAVITY_M_S2 * passed_s
		var middle: Vector3 = _fallen(speed_m_s, passed_s)
		var rest_middle: Vector3 = rest_begins + _fallen(rest.speed_m_s, passed_s)
		# Across the sheet, square to its way.
		var across: Vector3 = Vector3(0.0, speed_m_s, falls_m_s).normalized()
		var rest_across: Vector3 = Vector3(0.0, rest.speed_m_s, falls_m_s).normalized()
		var thick: float = half.y * lerpf(1.0, JET_THINS_TO, sqrt(share))
		var around_m: float = 0.0
		for corner: int in outline.size() + 1:
			var at: Vector2 = outline[corner % outline.size()]
			if corner > 0:
				around_m += (at - outline[corner - 1]).length() * half.x
			tool.set_uv(Vector2(around_m, way_m))
			tool.set_uv2(Vector2(smoothstep(0.08, 0.75, share), smoothstep(0.78, 1.0, absf(at.x)) * smoothstep(0.0, 0.5, share)))
			var in_rest: Vector3 = (rest_middle + Vector3(at.x * half.x * rest.width, 0.0, 0.0)
					+ rest_across * at.y * thick * rest.height)
			tool.set_custom(0, Color(in_rest.x, in_rest.y, in_rest.z, rest_way_m))
			tool.add_vertex(middle + Vector3(at.x * half.x, 0.0, 0.0) + across * at.y * thick)
		way_m += Vector2(speed_m_s, falls_m_s).length() * lasts_s / JET_STEPS
		rest_way_m += Vector2(rest.speed_m_s, falls_m_s).length() * lasts_s / JET_STEPS
	_join(tool, JET_STEPS, outline.size() + 1)
	return tool.commit()


## The way of the middle of a jet that leaves the hole level.
static func _fallen(speed_m_s: float, passed_s: float) -> Vector3:
	return Vector3(0.0, -0.5 * GRAVITY_M_S2 * passed_s * passed_s, speed_m_s * passed_s)


## The boiling water where the jet comes down, in units of its half width and depth: a low ridge that
## runs out into a torn sheet of foam on the surface. The origin is its middle on the surface.
static func make_foam(half: Vector2, ridge_m: float) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS: int = 9
	const SIDES: int = 28
	for ring: int in RINGS + 1:
		var out: float = float(ring) / RINGS
		for side: int in SIDES + 1:
			var turn: float = TAU * side / SIDES
			var up: float = ridge_m * pow(maxf(1.0 - out * 1.35, 0.0), 0.8) + 0.03
			tool.set_uv(Vector2(turn * half.x * 0.6, out * half.y * 1.6))
			tool.set_uv2(Vector2(0.72, smoothstep(0.3, 1.0, out)))
			tool.add_vertex(Vector3(cos(turn) * half.x * out, up, sin(turn) * half.y * out))
	_join(tool, RINGS, SIDES + 1)
	return tool.commit()


## The drops start all along the foot of the jet and fly up and away from the dam.
static func scatter_drops(target: MultiMesh, half: Vector2) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SEED
	target.instance_count = DROPS
	for index: int in DROPS:
		var size: float = random.randf_range(0.012, 0.034)
		var x: float = random.randf_range(-1.0, 1.0)
		var place: Vector3 = Vector3(x * half.x * 0.85, 0.0, random.randf_range(-0.5, 0.6) * half.y)
		target.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * size), place))
		var up: float = random.randf_range(1.0, 3.4) * random.randf_range(0.6, 1.0)
		target.set_instance_custom_data(index, Color(
			x * 0.7 + random.randf_range(-0.7, 0.7), up, random.randf_range(-0.5, 1.6), random.randf()))


static func scatter_mist(target: MultiMesh, half: Vector2) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SEED
	target.instance_count = MISTS
	for index: int in MISTS:
		var x: float = (index + 0.5) / MISTS * 2.0 - 1.0
		var place: Vector3 = Vector3(x * half.x * 0.8, 0.25, random.randf_range(-0.2, 0.6) * half.y)
		target.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * random.randf_range(1.2, 1.7)), place))
		target.set_instance_custom_data(index, Color(random.randf(), random.randf_range(0.25, 0.45), random.randf_range(0.6, 1.0), 0.0))


## Once round the sheet: a flat oval, so that the light runs over its edges.
static func _outline() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for index: int in 28:
		var turn: float = TAU * index / 28
		var at: Vector2 = Vector2(-cos(turn), sin(turn))
		result.append(Vector2(signf(at.x) * pow(absf(at.x), 0.6), signf(at.y) * pow(absf(at.y), 0.7)))
	return result


## Triangles between rows of points, with normals and tangents.
static func _join(tool: SurfaceTool, rows: int, in_row: int) -> void:
	for row: int in rows:
		for corner: int in in_row - 1:
			var first: int = row * in_row + corner
			for index: int in [first, first + 1, first + in_row, first + 1, first + in_row + 1, first + in_row]:
				tool.add_index(index)
	tool.generate_normals()
	tool.generate_tangents()
