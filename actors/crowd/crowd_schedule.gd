class_name CrowdSchedule
extends RefCounted
## What each of the thirty residents does at which moment of the cycle, and where. The places
## and the plan are in data/crowd.json. It only answers questions; CrowdDirector keeps the
## time and moves the people.
##
## Reading the file checks it: every wrong entry is named in an error and in get_problems().
## Whoever has no usable day stays asleep, so nobody is seen where nothing is right.

const FILE: String = "res://data/crowd.json"
const BALANCE: Balance = preload("res://data/balance.tres")
const RESIDENTS: int = 30
## Two people are never nearer to each other than this.
const LEAST_APART_M: float = 0.7
## Positions in the file are rounded to centimetres.
const ROUNDING_M: float = 0.01
const CLIPS: Array[StringName] = [&"idle", &"sit", &"eat", &"work_table", &"work_low", &"trade", &"talk", &"look"]
const ACTIVITIES: Dictionary[String, Resident.Activity] = {
	"work": Resident.Activity.WORK,
	"eat": Resident.Activity.EAT,
	"trade": Resident.Activity.TRADE,
	"sleep": Resident.Activity.SLEEP,
}
const STATES: Dictionary[String, WaterSystem.State] = {
	"drought": WaterSystem.State.DROUGHT,
	"working": WaterSystem.State.WORKING,
	"surge": WaterSystem.State.SURGE,
}
## The field of an entry of the day that names another place for a state of the water.
const OTHER_PLACE: Dictionary[WaterSystem.State, String] = {
	WaterSystem.State.DROUGHT: "in_drought",
	WaterSystem.State.SURGE: "in_surge",
}
const HOME: String = "home"


class Place:
	var id: StringName
	var activity: Resident.Activity = Resident.Activity.WORK
	## Where the feet stand. On the lowest tier this is the height of the resting tier.
	var position: Vector3
	## Rotation around y in radians. Zero looks along -z.
	var heading: float = 0.0
	## The clip of the figure there, as in Figure.act().
	var clip: StringName = &"idle"
	## 0 for the quays and the bed of the canal, 1 to 3 for the tiers.
	var tier: int = 0
	## The states of the water in which it is dry and can be reached, as a bit mask.
	var open_in: int = 0

	func is_open(water: WaterSystem.State) -> bool:
		return open_in & (1 << water) != 0


## What a resident does from one moment until the next entry.
class Entry:
	var from_s: float = 0.0
	## One for each state of the water.
	var places: Array[Place] = []


class Person:
	var home: Place
	var voice: StringName = &""
	var sells: StringName = &""
	var day: Array[Entry] = []


## One of the floors that people stand on.
class Ground:
	var y: float
	var tier: int
	var open_in: int

	func _init(height: float, tier_number: int, states: Array[WaterSystem.State]) -> void:
		y = height
		tier = tier_number
		for state: WaterSystem.State in states:
			open_in |= 1 << state


var _file: String
var _grounds: Dictionary[String, Ground] = {}
var _places: Dictionary[StringName, Place] = {}
var _people: Array[Person] = []
var _cycle_s: float = BALANCE.crowd_cycle_s
var _problems: PackedStringArray = []


func _init(file: String = FILE) -> void:
	_file = file
	_survey_grounds()
	_read()
	for problem: String in _problems:
		push_error("%s: %s" % [_file, problem])


## The activity of a resident at a moment of the cycle, in seconds from its beginning.
func activity_at(resident: int, time_s: float) -> Resident.Activity:
	return _entry_at(resident, time_s).places[WaterSystem.State.WORKING].activity


## Where this resident does it in a water state. Nobody is sent to a place that is under water
## in that state or that cannot be reached then, and no two people to the same place.
func place_at(resident: int, time_s: float, water: WaterSystem.State) -> Place:
	return _entry_at(resident, time_s).places[water]


## The door of the home. In a surge those from the lowest tier sleep behind another one, which
## place_at() gives.
func home_of(resident: int) -> Place:
	return _people[resident].home


func get_places() -> Array[Place]:
	return _places.values()


## The resident who sells something to the player, such as &"rag", or -1.
func seller_of(what: StringName) -> int:
	for index: int in _people.size():
		if _people[index].sells == what:
			return index
	return -1


## The voice that this resident must have, or an empty name if any voice will do.
func voice_of(resident: int) -> StringName:
	return _people[resident].voice


## What is wrong in the file, one line for each entry.
func get_problems() -> PackedStringArray:
	return _problems


func _entry_at(resident: int, time_s: float) -> Entry:
	var moment: float = fposmod(time_s, _cycle_s)
	var day: Array[Entry] = _people[resident].day
	for index: int in range(day.size() - 1, -1, -1):
		if day[index].from_s <= moment:
			return day[index]
	# The last entry goes on over the end of the cycle.
	return day[-1]


# --- Reading ------------------------------------------------------------------------------


## In a surge the lids shut the lowest tier from above, so nobody can go back to it.
func _survey_grounds() -> void:
	var drought: WaterSystem.State = WaterSystem.State.DROUGHT
	var working: WaterSystem.State = WaterSystem.State.WORKING
	var surge: WaterSystem.State = WaterSystem.State.SURGE
	var hall: Dictionary = HallLayout.section("hall")
	var decks: Array = HallLayout.section("tiers")["deck_y"]
	_grounds["bed"] = Ground.new(hall["canal_bed_y"], 0, [drought])
	_grounds["quay"] = Ground.new(hall["quay_y"], 0, [drought, working])
	_grounds["tier_1"] = Ground.new(decks[0], 1, [drought, working])
	_grounds["tier_2"] = Ground.new(decks[1], 2, [drought, working, surge])
	_grounds["tier_3"] = Ground.new(decks[2], 3, [drought, working, surge])


func _read() -> void:
	var json: JSON = JSON.new()
	var people: Array = []
	if not FileAccess.file_exists(_file):
		_wrong("the file", "does not exist")
	elif json.parse(FileAccess.get_file_as_string(_file)) != OK:
		_wrong("line %d" % (json.get_error_line() + 1), json.get_error_message())
	elif json.data is not Dictionary:
		_wrong("the file", "is not an object with \"places\" and \"residents\"")
	else:
		var data: Dictionary = json.data
		var places: Dictionary = _field(data, "places", TYPE_DICTIONARY, "the file", {})
		for id: String in places:
			_read_place(id, places[id])
		people = _field(data, "residents", TYPE_ARRAY, "the file", [])
		if people.size() != RESIDENTS:
			_wrong("residents", "%d entries instead of %d" % [people.size(), RESIDENTS])
		var written_for_s: float = _field(data, "cycle_s", TYPE_FLOAT, "the file", BALANCE.crowd_cycle_s)
		if written_for_s <= 0.0:
			_wrong("the file", "\"cycle_s\" is %s" % written_for_s)
			written_for_s = BALANCE.crowd_cycle_s
		for index: int in mini(people.size(), RESIDENTS):
			_people.append(_read_person(_name_of(index, people[index]), people[index], written_for_s))
	while _people.size() < RESIDENTS:
		_people.append(Person.new())
	for person: Person in _people:
		if person.day.is_empty():
			_let_sleep(person)
	_look_for_meetings(people)


func _read_place(id: String, value: Variant) -> void:
	var title: String = "place \"%s\"" % id
	if value is not Dictionary:
		_wrong(title, "is not an object")
		return
	var entry: Dictionary = value
	var place: Place = Place.new()
	place.id = StringName(id)
	var activity: String = _one_of(entry, "do", ACTIVITIES.keys(), title)
	var clip: String = _one_of(entry, "clip", CLIPS, title)
	var ground: String = _one_of(entry, "on", _grounds.keys(), title)
	var at: Vector2 = _point(entry, "at", title)
	var looks_at: Vector2 = _point(entry, "looks_at", title)
	if activity == "" or clip == "" or ground == "" or not at.is_finite() or not looks_at.is_finite():
		return
	if at.is_equal_approx(looks_at):
		_wrong(title, "\"looks_at\" is the place itself")
	place.activity = ACTIVITIES[activity]
	place.clip = StringName(clip)
	place.tier = _grounds[ground].tier
	place.position = Vector3(at.x, _grounds[ground].y, at.y)
	place.heading = atan2(at.x - looks_at.x, at.y - looks_at.y)
	place.open_in = _grounds[ground].open_in
	if entry.has("water"):
		place.open_in = 0
		for state: Variant in _field(entry, "water", TYPE_ARRAY, title, []):
			if state is not String or not STATES.has(state):
				_wrong(title, "\"water\" has %s, which is none of %s" % [state, ", ".join(STATES.keys())])
			elif _grounds[ground].open_in & (1 << STATES[state]) == 0:
				_wrong(title, "\"%s\" cannot be used in the state %s" % [ground, state])
			else:
				place.open_in |= 1 << STATES[state]
	_places[place.id] = place


func _read_person(title: String, value: Variant, written_for_s: float) -> Person:
	var person: Person = Person.new()
	if value is not Dictionary:
		_wrong(title, "is not an object")
		return person
	var entry: Dictionary = value
	person.voice = StringName(str(entry.get("voice", "")))
	person.sells = StringName(str(entry.get("sells", "")))
	var home: Variant = _find_place(entry, "home", title)
	if home != null:
		person.home = home
		if person.home.activity != Resident.Activity.SLEEP:
			_wrong(title, "\"home\" is not a place to sleep")
	var last_s: float = -1.0
	for each: Variant in _field(entry, "day", TYPE_ARRAY, title, []):
		if each is not Dictionary:
			_wrong(title, "\"day\" has an entry that is not an object")
			continue
		var from_s: float = _field(each, "from_s", TYPE_FLOAT, title, NAN)
		var part: String = "%s, from_s %s" % [title, from_s]
		if from_s <= last_s or from_s < 0.0 or from_s >= written_for_s:
			_wrong(part, "the times do not rise from 0 to %s" % written_for_s)
		last_s = from_s
		var added: Entry = _read_entry(part, each, person.home)
		if added != null:
			added.from_s = from_s * _cycle_s / written_for_s
			person.day.append(added)
	for activity: String in ACTIVITIES:
		if not person.day.any(func(part: Entry) -> bool:
				return part.places[WaterSystem.State.WORKING].activity == ACTIVITIES[activity]):
			_wrong(title, "the day has nothing to %s" % activity)
	return person


## The places of one entry, or null if one of them is wrong.
func _read_entry(title: String, entry: Dictionary, home: Place) -> Entry:
	var usual: Variant = _find_place(entry, "at", title, home)
	if usual == null:
		return null
	var result: Entry = Entry.new()
	for state_name: String in STATES:
		var state: WaterSystem.State = STATES[state_name]
		var place: Variant = usual
		var field: String = OTHER_PLACE.get(state, "")
		if entry.has(field):
			place = _find_place(entry, field, title, home)
		if place == null:
			return null
		var found: Place = place
		if not found.is_open(state):
			_wrong(title, "\"%s\" cannot be used in the state %s" % [found.id, state_name])
			return null
		if found.activity != (usual as Place).activity:
			_wrong(title, "\"%s\" is for another activity than \"%s\"" % [found.id, (usual as Place).id])
		result.places.append(found)
	return result


func _let_sleep(person: Person) -> void:
	if person.home == null:
		person.home = Place.new()
		person.home.activity = Resident.Activity.SLEEP
	var asleep: Entry = Entry.new()
	asleep.places.assign([person.home, person.home, person.home])
	person.day.append(asleep)


# --- Two people at one place --------------------------------------------------------------


## Names everybody who would stand in somebody else at some moment of the cycle.
func _look_for_meetings(people: Array) -> void:
	var nearest: float = LEAST_APART_M - ROUNDING_M
	for state_name: String in STATES:
		var state: WaterSystem.State = STATES[state_name]
		var visits: Dictionary[Place, Array] = {}
		for index: int in mini(people.size(), RESIDENTS):
			var day: Array[Entry] = _people[index].day
			for number: int in day.size():
				var place: Place = day[number].places[state]
				if not visits.has(place):
					visits[place] = []
				visits[place].append([index, day[number].from_s, _end_of(day, number)])
		var used: Array[Place] = visits.keys()
		for first: int in used.size():
			for second: int in range(first, used.size()):
				if used[first].position.distance_to(used[second].position) >= nearest:
					continue
				for one: Array in visits[used[first]]:
					for other: Array in visits[used[second]]:
						if (first != second or one[0] < other[0]) and _is_shared(one, other):
							_wrong("%s and %s" % [_name_of(one[0], people[one[0]]), _name_of(other[0], people[other[0]])],
									"stand in each other at \"%s\" and \"%s\" in the state %s" % [used[first].id, used[second].id, state_name])


## When an entry ends. It lies behind the end of the cycle for the last one.
func _end_of(day: Array[Entry], number: int) -> float:
	return day[number + 1].from_s if number + 1 < day.size() else day[0].from_s + _cycle_s


## Whether two visits, each a resident, a beginning and an end, have a moment in common.
func _is_shared(one: Array, other: Array) -> bool:
	if one[0] == other[0]:
		return false
	for shift: float in [-_cycle_s, 0.0, _cycle_s]:
		if one[1] < other[2] + shift and other[1] + shift < one[2]:
			return true
	return false


# --- Fields of the file -------------------------------------------------------------------


func _wrong(where: String, what: String) -> void:
	_problems.append("%s: %s" % [where, what])


func _name_of(index: int, entry: Variant) -> String:
	var who: String = str((entry as Dictionary).get("who", "")) if entry is Dictionary else ""
	return "resident %d (%s)" % [index, who]


## A field of the expected type, or the given value if it is missing or of another type.
func _field(entry: Dictionary, field: String, type: Variant.Type, title: String, otherwise: Variant) -> Variant:
	if typeof(entry.get(field)) == type:
		return entry[field]
	_wrong(title, "\"%s\" is missing or is not what it should be" % field)
	return otherwise


## The text of a field that must be one of the allowed ones, or "".
func _one_of(entry: Dictionary, field: String, allowed: Array, title: String) -> String:
	var value: String = str(entry.get(field, "nothing"))
	if allowed.any(func(one: Variant) -> bool: return str(one) == value):
		return value
	_wrong(title, "\"%s\" is %s and not one of %s" % [field, value, ", ".join(allowed)])
	return ""


## A point of two numbers, or INF.
func _point(entry: Dictionary, field: String, title: String) -> Vector2:
	var value: Variant = entry.get(field)
	if value is Array and value.size() == 2 and value[0] is float and value[1] is float:
		return Vector2(value[0], value[1])
	_wrong(title, "\"%s\" is not a pair of numbers [x, z]" % field)
	return Vector2.INF


## The place named in a field, or null.
func _find_place(entry: Dictionary, field: String, title: String, home: Place = null) -> Variant:
	var id: String = str(entry.get(field, "nothing"))
	if id == HOME and home != null:
		return home
	if _places.has(StringName(id)):
		return _places[StringName(id)]
	_wrong(title, "\"%s\" is %s, and there is no such place or it is wrong itself" % [field, id])
	return null
