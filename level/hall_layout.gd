class_name HallLayout
extends RefCounted
## Reads level/hall_layout.json, the positions shared with the Blender scripts.

const PATH: String = "res://level/hall_layout.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		assert(parsed is Dictionary, "hall_layout.json is not valid")
		_data = parsed
	return _data


static func section(key: String) -> Dictionary:
	return data()[key]


static func vector(values: Array) -> Vector3:
	return Vector3(float(values[0]), float(values[1]), float(values[2]))


## Positions of all station lamps, in a stable order.
static func lamp_positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	var groups: Dictionary = section("lamps")
	for key: String in groups:
		var group: Array = groups[key]
		for values: Array in group:
			result.append(vector(values))
	return result


static func viewpoints() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var entries: Array = data()["viewpoints"]
	for entry: Dictionary in entries:
		result.append(entry)
	return result
