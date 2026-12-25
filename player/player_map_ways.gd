class_name MapWays
extends RefCounted
## Which ways through the station are open in which water state: the table of
## specification/Design.md, sections "Level layout" and "Water states", as the maps of Yurchyk
## show it. tests/test_trade.gd compares it with the navigation of the level.

const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE

const OPEN_IN: Dictionary[StringName, Array] = {
	## From the entrance tunnel over the footbridge into the hall.
	&"footbridge": [DROUGHT, WORKING],
	## Along the quays of the hall to the stalls.
	&"market": [DROUGHT, WORKING],
	## The ferry from quay to quay.
	&"boat": [WORKING],
	## From the quays up to the lowest tier.
	&"lowest_tier": [DROUGHT, WORKING],
	## Along the galleries of the middle tier, the lowest floor that every water leaves dry.
	&"middle_tier": [DROUGHT, WORKING, SURGE],
	## From the middle tier into the bell room.
	&"bell_room": [DROUGHT, WORKING, SURGE],
	## From the quay down and along the bed to the brickwork.
	&"canal_bed": [DROUGHT],
	## Through the gap in the brickwork and the passage to the sluice hall.
	&"passage": [DROUGHT],
	## From the sluice hall up to the upper walkway.
	&"stairs": [DROUGHT, WORKING, SURGE],
	## Back to the hall. The door at its end opens only from the side of the walkway.
	&"upper_walkway": [DROUGHT, WORKING, SURGE],
}


static func get_ways() -> Array[StringName]:
	return OPEN_IN.keys()


static func is_open(way: StringName, state: WaterSystem.State) -> bool:
	return state in OPEN_IN[way]
