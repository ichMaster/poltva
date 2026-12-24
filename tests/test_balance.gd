extends GutTest
## Compares data/balance.tres with the "Balance values" table of specification/Design.md,
## so that neither can change without the other.

const BALANCE: Balance = preload("res://data/balance.tres")
const DESIGN_PATH: String = "res://specification/Design.md"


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


func _documented_values() -> Dictionary[String, String]:
	var result: Dictionary[String, String] = {}
	var text: String = FileAccess.get_file_as_string(DESIGN_PATH)
	var section: String = text.get_slice("## Balance values", 1).get_slice("\n## ", 0)
	var row: RegEx = RegEx.create_from_string("(?m)^\\| `(\\w+)` \\| ([^|]+) \\|")
	for found: RegExMatch in row.search_all(section):
		var value: String = found.get_string(2).replace("−", "-").get_slice(" ", 0).strip_edges()
		result[found.get_string(1)] = value
	return result
