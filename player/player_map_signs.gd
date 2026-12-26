class_name MapSigns
extends RefCounted
## The small signs that Yurchyk draws on his map beside the names, as strokes.
##
## A stroke is a row of points, a sign has one or more strokes with "|" between them. Each point is two
## hexadecimal digits: x from the left and y from the top, both from 0 to f.

const STROKES: Dictionary[StringName, String] = {
	## An arrow: here one comes in.
	&"entrance": "08 e8|a4 e8 ac",
	## A rule with its lines, for the marks of the water.
	&"marks": "51 5f|51 b1|54 85|57 b7|5a 8a|5d bd",
	## A leaf of iron bars, for the guard.
	&"gate": "1f 12 e2 ef|52 5f|82 8f|b2 bf|19 e9",
	&"stove": "2f 26 d6 df 2f|5f 5a aa af|95 90 c0 c5|7e 8b 9e",
	## A bowl that steams, where people eat.
	&"bowl": "08 28 d8 f8|18 3d 5f af cd e8|54 63 52 61|a4 b3 a2 b1",
	&"fish": "08 34 73 a5 c8 ab 7d 3c 08|c8 f4 fc c8|37 47",
	&"cress": "8f 85|89 45 14 28 89|89 c5 f4 d8 89|85 52 81 b2 85",
	&"bottle": "61 a1|71 75 48 4f cf c8 95 91|4a ca",
	&"shirt": "51 73 93 b1 f4 d7 c6 cf 4f 46 37 14 51",
	&"matches": "1e a4|a4 a2 c0 d3 a4|6f e7|e7 e5 f4 f7 e7",
	&"pot": "43 b3|53 57 29 2c 4f bf dc d9 a7 a3|b5 e6 d9",
	&"net": "11 f1|11 88 f1|11 2e|f1 ee|18 8f f8|18 81 f8",
	&"soap": "29 b9 be 2e 29|29 56 e6 b9|e6 eb be|c2 d1 e2 d3 c2",
	&"lantern": "55 b5 cd 4d 55|65 61 a1 a5|87 7a 9a 87|4f cf",
	&"wheel": "f8 ec be 8f 5e 2c 18 24 52 81 b2 e4 f8|18 f8|81 8f|33 dd|d3 3d",
	&"dynamo": "a0 49 89 6f d7 97 a0",
	&"key": "28 45 78 4b 28|78 f8|c8 cc|f8 fc",
	&"map": "13 62 a4 f3 fc ad 6b 1c 13|62 6b|a4 ad",
	&"book": "83 52 13 1d 5c 8e bc fd f3 b2 83|83 8e|35 64|38 67|a4 d5|a7 d8",
	&"bell": "1d 3a 44 62 a2 c4 da fd 1d|7d 8f 9d|81 82",
	## Two beds, one above the other.
	&"bunk": "11 1f|f1 ff|16 f6|1d fd|16 24 54 66|1d 2b 5b 6d",
	&"bench": "17 f7 fa 1a 17|3a 3f|da df",
	&"ladder": "41 4f|b1 bf|44 b4|47 b7|4a ba|4d bd",
	&"stairs": "0f 0c 4c 48 88 84 c4 c0 f0 ff 0f",
}
const LAST: float = 15.0


## The strokes of a sign that is this large, with its middle at the origin.
static func write(sign_name: StringName, size: float) -> Array[PackedVector2Array]:
	var written: Array[PackedVector2Array] = []
	for stroke: String in STROKES[sign_name].split("|"):
		var points: PackedVector2Array = []
		for pair: String in stroke.split(" "):
			var point: Vector2 = Vector2(pair[0].hex_to_int(), pair[1].hex_to_int())
			points.append((point / LAST - Vector2(0.5, 0.5)) * size)
		written.append(points)
	return written
