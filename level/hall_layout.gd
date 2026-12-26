class_name HallLayout
extends RefCounted
## Reads level/hall_layout.json, the positions shared with the Blender scripts, and
## level/zone_viewpoints.json, the places for pictures and measurements in all zones.

const PATH: String = "res://level/hall_layout.json"
const ZONE_VIEWPOINTS_PATH: String = "res://level/zone_viewpoints.json"

static var _data: Dictionary = {}
static var _zone_data: Dictionary = {}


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


## Viewpoints in the other zones. Each has "zone" and, in "water", the names of the states in which
## a player can stand there.
static func zone_viewpoints() -> Array[Dictionary]:
	return _zone_entries("viewpoints")


## What a measurement of all zones goes through, in this order. Each entry has "water", the name
## of a state, and "viewpoints", names from viewpoints() and zone_viewpoints().
static func measured_viewpoints() -> Array[Dictionary]:
	return _zone_entries("measured")


## The legs of a way through all zones. Each has "zone", "water" and "points", the places of the
## eyes, and begins at the last point of the leg before it.
static func walk() -> Array[Dictionary]:
	return _zone_entries("walk")


## The zones that a player sees by the light of the lamp in the hand.
static func lamp_zones() -> PackedInt32Array:
	return PackedInt32Array(_zones_section("lamp_zones"))


static func _zone_entries(key: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	entries.assign(_zones_section(key))
	return entries


static func _zones_section(key: String) -> Array:
	if _zone_data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ZONE_VIEWPOINTS_PATH))
		assert(parsed is Dictionary, "zone_viewpoints.json is not valid")
		_zone_data = parsed
	return _zone_data[key]
