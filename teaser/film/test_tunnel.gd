class_name TeaserTestTunnel
extends RefCounted
## A tunnel as in tools/blender/teaser/flood_places.py, to look at the flood before the sets are there.

static func arch(half_width: float, wall: float, rise: float, steps: int = 10, sag: float = 0.12) -> PackedVector2Array:
	var line: PackedVector2Array = [Vector2(0.0, -sag), Vector2(half_width * 0.6, -sag * 0.55), Vector2(half_width, 0.0),
			Vector2(half_width, wall * 0.5), Vector2(half_width, wall)]
	for k: int in range(1, steps + 1):
		var a: float = PI * k / (2.0 * steps)
		line.append(Vector2(half_width * cos(a), wall + rise * sin(a)))
	var half: int = line.size()
	for k: int in range(half - 2, -1, -1):
		line.append(Vector2(-line[k].x, line[k].y))
	return line


static func bend_way(from: float, to: float, radius: float, turn: float, before: float, step: float = 0.25) -> PackedVector3Array:
	var way: PackedVector3Array = []
	var z: float = from
	while z > -to:
		way.append(Vector3(0, 0, z))
		z -= step
	var count: int = int(radius * turn / step)
	for k: int in range(1, count + 1):
		var a: float = turn * k / count
		way.append(Vector3(radius - radius * cos(a), 0, -to - radius * sin(a)))
	var last: Vector3 = way[way.size() - 1]
	for k: int in range(1, int(before / step) + 1):
		way.append(last + Vector3(sin(turn), 0, -cos(turn)) * step * k)
	return way


static func mesh(way: PackedVector3Array, line: PackedVector2Array, material: Material) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var along_m: float = 0.0
	for k: int in way.size():
		var ahead: Vector3 = (way[mini(k + 1, way.size() - 1)] - way[maxi(k - 1, 0)]).normalized()
		var aside: Vector3 = Vector3(-ahead.z, 0, ahead.x)
		along_m += way[k].distance_to(way[maxi(k - 1, 0)])
		var round_m: float = 0.0
		for j: int in line.size():
			round_m += line[j].distance_to(line[maxi(j - 1, 0)])
			tool.set_uv(Vector2(along_m, round_m))
			tool.add_vertex(way[k] + aside * line[j].x + Vector3.UP * line[j].y)
	var m: int = line.size()
	for k: int in way.size() - 1:
		for j: int in m - 1:
			var a: int = k * m + j
			for i: int in [a, a + m, a + 1, a + 1, a + m, a + m + 1]:
				tool.add_index(i)
	tool.generate_normals()
	tool.set_material(material)
	return tool.commit()
