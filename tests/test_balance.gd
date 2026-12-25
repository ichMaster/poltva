extends GutTest
## Compares data/balance.tres with the "Balance values" table of specification/Design.md,
## so that neither can change without the other.

const BALANCE: Balance = preload("res://data/balance.tres")
const DESIGN_PATH: String = "res://specification/Design.md"
const CODE: PackedStringArray = ["res://player", "res://level", "res://actors", "res://autoload"]
## Fields for things that later phases build. Take them out of this list along with the feature.
const FOR_LATER: PackedStringArray = ["crowd_cycle_s"]


func test_every_documented_value_matches() -> void:
	var documented: Dictionary[String, String] = _documented_values()
	assert_gt(documented.size(), 20, "the table was found and read")
	for field: String in documented:
		assert_true(field in BALANCE, field + " exists in balance.gd")
		if documented[field] == "TBD":
			continue
		assert_almost_eq(float(BALANCE.get(field)), float(documented[field]), 0.0001, field)


func test_every_field_is_documented() -> void:
	var documented: Dictionary[String, String] = _documented_values()
	for property: Dictionary in BALANCE.get_script().get_script_property_list():
		var usage: int = property["usage"]
		if usage & PROPERTY_USAGE_EDITOR and usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var field: String = property["name"]
			assert_true(documented.has(field), field + " is in the Design.md table")


## The acceptance criteria of phase 2 name these numbers, and its tests take them from the file.
func test_the_numbers_of_the_criteria() -> void:
	assert_eq(BALANCE.lamp_charge_s, 240.0)
	assert_eq(BALANCE.bell_mask_s, 6.0)
	assert_eq(BALANCE.enemy_search_s, 12.0)
	assert_eq(BALANCE.enemy_lose_s, 5.0)
	assert_eq(BALANCE.guard_hits_to_retreat, 1)
	assert_eq(BALANCE.feeler_hits_to_die, 2)
	assert_eq(BALANCE.harpoon_reload_s, 3.0)
	assert_eq(BALANCE.damp_misfire_chance, 0.25)
	assert_eq(BALANCE.player_max_hits, 3)
	assert_eq(BALANCE.air_s, 20.0)


## A number that is copied into the code leaves its field without a reader.
func test_every_field_is_read_by_the_code() -> void:
	var code: String = ""
	for folder: String in CODE:
		code += _read_scripts(folder)
	assert_gt(code.length(), 10000, "the scripts were found")
	for field: String in _documented_values():
		var is_read: bool = RegEx.create_from_string("\\bBALANCE\\.%s\\b" % field).search(code) != null
		assert_eq(is_read, field not in FOR_LATER, field + " is read as BALANCE.%s" % field)


func _read_scripts(folder: String) -> String:
	var result: String = ""
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			result += FileAccess.get_file_as_string(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		result += _read_scripts(folder.path_join(inner))
	return result


func _documented_values() -> Dictionary[String, String]:
	var result: Dictionary[String, String] = {}
	var text: String = FileAccess.get_file_as_string(DESIGN_PATH)
	var section: String = text.get_slice("## Balance values", 1).get_slice("\n## ", 0)
	var row: RegEx = RegEx.create_from_string("(?m)^\\| `(\\w+)` \\| ([^|]+) \\|")
	for found: RegExMatch in row.search_all(section):
		var value: String = found.get_string(2).replace("−", "-").get_slice(" ", 0).strip_edges()
		result[found.get_string(1)] = value
	return result
