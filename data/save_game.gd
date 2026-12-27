class_name SaveGame
extends RefCounted
## What the file of a saved game holds. QuestState writes it at every checkpoint and reads it
## when the player goes on. The fields are described in specification/Architecture.md, "Save file".
##
## QuestState knows the story. Everything else is known to the modules themselves: QuestState
## sends "saving" with this object, and each module writes its part into it. After loading it
## sends "loaded", and each module takes its part out.
##
## Times are kept in whole thousandths of a second. Godot reads such a number from the file as
## exactly the one that it has written, which is not so for a number with more digits.

const VERSION: int = 1
## A larger number in the file is no number of things.
const MOST: int = 1_000_000
## No time in the file is longer than this: a hundred days.
const LONGEST_S: float = 8_640_000.0
## The names of things begin below this scene.
const LEVEL: String = "res://level/dry_ford.tscn"
## What is added to the name of the file while it is being written.
const UNFINISHED: String = ".new"

var stage: int = 1
## The last checkpoint on the way through the stage, or 0 for its beginning. A file that was written
## before there was this field goes on with 0.
var step: int = 0
## The water at the beginning of the stage.
var water: WaterSystem.State = WaterSystem.State.WORKING
var harpoons: int = 0
var has_wrench: bool = true
var lamp_charge_s: float = 0.0:
	set(value):
		lamp_charge_s = roundf(value * 1000.0) / 1000.0
var gun_is_damp: bool = false
var matches: int = 0
var rags: int = 0
## Whether she has a map from Sych, and the water state for which it was drawn.
var has_map: bool = false
var map_water: WaterSystem.State = WaterSystem.State.WORKING
## The same for the one that Yurchyk hands out. A file that was written before there was this field has none.
var has_free_map: bool = false
var free_map_water: WaterSystem.State = WaterSystem.State.WORKING
var lines_heard: Array[StringName] = []
var facts_known: Array[StringName] = []
## &"truth", &"silence", or empty.
var choice: StringName = &""
## What is not on the level any more as it was at the beginning, by name_of(): harpoons and tubes of
## matches that she has taken, lamps that she has shot out, loads that have come down, and the
## brickwork that she has broken.
var things_taken: Array[StringName] = []
## The door from the upper walkway to the hall.
var door_is_open: bool = false
## How long ago she has heard Hnat's offer, before the drought. A file that was written before there
## was this field goes on with 0.
var since_offer_s: float = 0.0:
	set(value):
		since_offer_s = roundf(value * 1000.0) / 1000.0
## The floors of the settlement on which she has been before the drought, by the names in
## FloorsVisited, and how long ago she has been on the last of all of them. In a file that was written
## before there were these fields she has been on none.
var floors_visited: Array[StringName] = []
var since_floors_s: float = 0.0:
	set(value):
		since_floors_s = roundf(value * 1000.0) / 1000.0
## Seconds in the level.
var played_s: float = 0.0:
	set(value):
		played_s = roundf(value * 1000.0) / 1000.0


## The name of a thing of the level in "things_taken": its path below the level, such as
## "Pickups/Tunnel". It is the same in every game and different for each thing.
static func name_of(thing: Node) -> StringName:
	var level: Node = thing
	while level.scene_file_path != LEVEL and level.get_parent() != null:
		level = level.get_parent()
	return StringName(String(level.get_path_to(thing)))


# The file


## Puts the game into the file. False if that fails: then the file is as it was before.
##
## Nobody can tell when the app is ended or the disk is full. So the text goes to a second file,
## which takes the place of the first one only when a whole game can be read from it.
func write_to(path: String) -> bool:
	var unfinished: String = path + UNFINISHED
	var file: FileAccess = FileAccess.open(unfinished, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(to_text())
	file.close()
	if read_from(unfinished) != null and DirAccess.rename_absolute(unfinished, path) == OK:
		return true
	DirAccess.remove_absolute(unfinished)
	return false


## Null if there is no such file or if it holds no game, whatever else is in it.
static func read_from(path: String) -> SaveGame:
	return _quietly(func() -> SaveGame: return from_text(FileAccess.get_file_as_string(path)))


## Also removes what is left if the app was ended while it wrote.
static func delete(path: String) -> void:
	for each: String in [path, path + UNFINISHED]:
		if FileAccess.file_exists(each):
			DirAccess.remove_absolute(each)


## The text of the file.
func to_text() -> String:
	var fields: Dictionary[String, Variant] = {
		"version": VERSION,
		"stage": stage,
		"step": step,
		"water": Lines.name_of(water),
		"equipment": {
			"harpoons": harpoons,
			"wrench": has_wrench,
			"lamp_charge_s": lamp_charge_s,
			"gun_damp": gun_is_damp,
			"matches": matches,
			"rags": rags,
			"map": Lines.name_of(map_water) if has_map else null,
			"free_map": Lines.name_of(free_map_water) if has_free_map else null,
		},
		"lines_heard": lines_heard,
		"facts_known": facts_known,
		"choice": null if choice.is_empty() else choice,
		"things_taken": things_taken,
		"door_is_open": door_is_open,
		"since_offer_s": since_offer_s,
		"floors_visited": floors_visited,
		"since_floors_s": since_floors_s,
		"played_s": played_s,
	}
	return JSON.stringify(fields, "  ", false)


## Null if the text is no saved game of this version: cut off, no JSON, an unknown version, or
## a field that is missing or makes no sense. Only "step", "free_map", "since_offer_s",
## "floors_visited" and "since_floors_s" may be missing.
static func from_text(text: String) -> SaveGame:
	var json: JSON = JSON.new()
	var error: Error = _quietly(json.parse.bind(text))
	if error != OK or not json.data is Dictionary:
		return null
	var fields: Dictionary = json.data
	if not _is_complete(fields):
		return null
	var save: SaveGame = SaveGame.new()
	save.stage = int(fields["stage"] as float)
	save.step = int(fields.get("step", 0.0) as float)
	save.water = _water_called(fields["water"])
	save.lines_heard = _names(fields["lines_heard"])
	save.facts_known = _names(fields["facts_known"])
	save.choice = StringName(fields["choice"] as String) if fields["choice"] != null else &""
	save.things_taken = _names(fields["things_taken"])
	save.door_is_open = fields["door_is_open"]
	save.since_offer_s = fields.get("since_offer_s", 0.0)
	save.floors_visited = _names(fields.get("floors_visited", []) as Array)
	save.since_floors_s = fields.get("since_floors_s", 0.0)
	save.played_s = fields["played_s"]
	var equipment: Dictionary = fields["equipment"]
	save.harpoons = int(equipment["harpoons"] as float)
	save.has_wrench = equipment["wrench"]
	save.lamp_charge_s = equipment["lamp_charge_s"]
	save.gun_is_damp = equipment["gun_damp"]
	save.matches = int(equipment["matches"] as float)
	save.rags = int(equipment["rags"] as float)
	save.has_map = equipment["map"] != null
	if save.has_map:
		save.map_water = _water_called(equipment["map"])
	save.has_free_map = equipment.get("free_map") != null
	if save.has_free_map:
		save.free_map_water = _water_called(equipment["free_map"])
	return save


# What the fields may hold. A field that is missing counts as null.


static func _is_complete(fields: Dictionary) -> bool:
	return (
		_is_count(fields.get("version"), VERSION, VERSION)
		and _is_count(fields.get("stage"), 1, QuestState.LAST_STAGE)
		and _is_count(fields.get("step", 0.0))
		and _is_water(fields.get("water"))
		and fields.get("equipment") is Dictionary
		and _is_equipment(fields["equipment"])
		and _are_names(fields.get("lines_heard"))
		and _are_names(fields.get("facts_known"))
		and fields.has("choice")
		and _is_choice(fields["choice"], fields["stage"])
		and _are_names(fields.get("things_taken"))
		and fields.get("door_is_open") is bool
		and _is_time(fields.get("since_offer_s", 0.0))
		and _are_names(fields.get("floors_visited", []))
		and _is_time(fields.get("since_floors_s", 0.0))
		and _is_time(fields.get("played_s"))
	)


static func _is_equipment(fields: Dictionary) -> bool:
	return (
		_is_count(fields.get("harpoons"))
		and fields.get("wrench") is bool
		and _is_time(fields.get("lamp_charge_s"))
		and fields.get("gun_damp") is bool
		and _is_count(fields.get("matches"))
		and _is_count(fields.get("rags"))
		and fields.has("map")
		and (fields["map"] == null or _is_water(fields["map"]))
		and (fields.get("free_map") == null or _is_water(fields["free_map"]))
	)


## JSON has only one kind of number, and Godot reads it as a float.
static func _is_count(value: Variant, least: int = 0, most: int = MOST) -> bool:
	return value is float and value >= least and value <= most and value == floorf(value as float)


static func _is_time(value: Variant) -> bool:
	return value is float and value >= 0.0 and value <= LONGEST_S


static func _is_water(value: Variant) -> bool:
	return value is String and WaterSystem.State.values().any(
		func(state: WaterSystem.State) -> bool: return String(Lines.name_of(state)) == value)


## There is nothing to choose before the last stage.
static func _is_choice(value: Variant, at_stage: float) -> bool:
	return value == null or (
		value is String
		and QuestState.CHOICE_FACTS.has(StringName(value as String))
		and int(at_stage) == QuestState.LAST_STAGE)


static func _are_names(value: Variant) -> bool:
	return value is Array and (value as Array).all(func(name: Variant) -> bool: return name is String)


static func _names(values: Array) -> Array[StringName]:
	var names: Array[StringName] = []
	for value: String in values:
		names.append(StringName(value))
	return names


static func _water_called(water_name: String) -> WaterSystem.State:
	return WaterSystem.State[water_name.to_upper()]


## Godot writes into the log what it does not like about a text, for example bytes that are no
## letters or a number with too many digits. Here a broken file is nothing unusual.
static func _quietly(read: Callable) -> Variant:
	var was_loud: bool = Engine.print_error_messages
	Engine.print_error_messages = false
	var result: Variant = read.call()
	Engine.print_error_messages = was_loud
	return result
