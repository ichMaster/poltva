class_name MapWays
extends RefCounted
## Which ways through the station are open in which water state: the table of
## specification/Design.md, sections "Level layout" and "Water states", as the maps show it.
## tests/test_trade.gd compares it with the navigation of the level.
##
## Only the ways that everybody in the station knows. That the bed of the canal leads on behind the end
## wall of the hall, and that the boarded place on the middle tier is a door, is not among them.

const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE

const OPEN_IN: Dictionary[StringName, Array] = {
	## From the entrance tunnel over the footbridge into the hall.
	&"footbridge": [DROUGHT, WORKING],
	## Along both quays of the hall.
	&"quays": [DROUGHT, WORKING],
	## The ferry from quay to quay.
	&"boat": [WORKING],
	## The ladders from the quays to the lowest tier.
	&"quay_ladders": [DROUGHT, WORKING],
	## Along the galleries of the lowest tier.
	&"lowest_tier": [DROUGHT, WORKING],
	## The stairs between the lowest and the middle tier. In a surge they have lids, which let everybody
	## out who is still below and nobody down.
	&"lower_stairs_up": [DROUGHT, WORKING, SURGE],
	&"lower_stairs_down": [DROUGHT, WORKING],
	## The ladders at both ends of the left quay, past the lowest tier to the middle one. In a surge they
	## lead out of the water.
	&"long_ladders": [DROUGHT, WORKING, SURGE],
	## Along the galleries of the middle tier, the lowest floor that every water leaves dry.
	&"middle_tier": [DROUGHT, WORKING, SURGE],
	## From the middle tier into the bell room.
	&"bell_room": [DROUGHT, WORKING, SURGE],
	## The stairs between the middle and the top tier.
	&"upper_stairs": [DROUGHT, WORKING, SURGE],
	## Along the galleries of the top tier.
	&"top_tier": [DROUGHT, WORKING, SURGE],
}


static func get_ways() -> Array[StringName]:
	return OPEN_IN.keys()


static func is_open(way: StringName, state: WaterSystem.State) -> bool:
	return state in OPEN_IN[way]
