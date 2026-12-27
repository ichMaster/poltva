class_name TeaserTown
extends TeaserShot
## What the shots 07, 08 and 10 have in common: the town around the reservoir and the people in it.
## Angles as in the set: 0 lies at the large tunnel, 90 to the right.

const MOUTH: Vector3 = Vector3(0.0, 3.0, -31.0)
const COLD: Color = Color(0.36, 0.62, 0.74)
const RESIDENTS: int = 12
const WORKS: Array[StringName] = [&"work_table", &"work_low", &"trade", &"work_table"]
const STANDS: Array[StringName] = [&"talk", &"idle", &"look", &"talk", &"stroll"]
## What belongs to a person at a place, from the feet: nothing of it may be in the picture when the person is hidden.
const NEAR_PERSON_M: Array[Vector3] = [Vector3(0.0, 1.0, 0.0), Vector3(1.8, 1.0, 0.0), Vector3(-1.8, 1.0, 0.0), Vector3(0.0, 1.0, 1.8),
		Vector3(0.0, 1.0, -1.8), Vector3(0.0, 2.5, 0.0), Vector3(0.0, -0.8, 0.0)]

## Everybody who has a place, in the order of the places.
var crowd: Array[TeaserFigure] = []
var _count: int = 20


## Radius, degrees and height as a place.
static func at(radius_m: float, degrees: float, height_m: float) -> Vector3:
	var angle: float = deg_to_rad(degrees)
	return Vector3(sin(angle) * radius_m, height_m, -cos(angle) * radius_m)


func add_town() -> void:
	add_set("07_town")
	# The light in the opening of the dome would look like daylight.
	light("Opening").visible = false
	# Less mist, and light only where the lanterns hang: dark between them.
	air.volumetric_fog_density *= 0.36
	air.ambient_light_energy *= 0.4
	# What lies beyond their reach is cold, so that they look warm.
	light("LiftMiddle").light_energy *= 0.3
	light("LiftMiddle").light_color = COLD
	light("LiftDome").light_energy *= 2.6
	light("LiftDome").light_color = COLD
	air.adjustment_contrast = 1.16
	air.adjustment_saturation = 0.95
	air.volumetric_fog_albedo = Color(0.42, 0.62, 0.80)


## Lanterns that hang near the camera would drown the rest of the picture.
func dim_lights_near(place: Vector3, reach_m: float, share: float) -> void:
	for node: Node in stage.find_children("*", "OmniLight3D", true, false):
		if (node as Node3D).global_position.distance_to(place) < reach_m:
			(node as OmniLight3D).light_energy *= share


## Takes away the house whose bay is nearest to a place, so that the camera can stand in it.
func remove_house(place: Vector3) -> void:
	var nearest: Node3D = null
	for node: Node in stage.find_children("Bay*", "Node3D", true, false):
		if nearest == null or (node as Node3D).global_position.distance_to(place) < nearest.global_position.distance_to(place):
			nearest = node as Node3D
	nearest.visible = false


func somebody() -> StringName:
	_count += 1
	return StringName("resident_%d" % (_count * 5 % RESIDENTS + 1))


## Puts somebody at each place whose name begins so.
func fill_places(prefix: String, clips: Array[StringName]) -> void:
	for node: Node in stage.get_node("Places").get_children():
		if not String(node.name).begins_with(prefix):
			continue
		var who: StringName = somebody()
		if _count % 9 == 0:
			who = StringName("child_%d" % (_count % 3 + 1))
		var person: TeaserFigure = add_person_at(who, _count, "Places/" + node.name, clips[_count % clips.size()], fposmod(_count * 1.37, 4.0))
		crowd.append(person)


## Somebody who goes along a way of the set.
func add_walker(way_name: String, clip: StringName, from_m: float, metres_per_s: float, things: StringName = &"none", aside_m: float = 0.0) -> TeaserFigure:
	var who: StringName = somebody()
	var person: TeaserFigure = add_person(who, _count, things)
	person.aside_m = aside_m
	person.walk_along(way(way_name), clip, from_m, metres_per_s)
	return person


## Only people in or near the picture are drawn. With all of them the GPU made a page fault in shot 07: more than
## about sixty bodies are too much for one picture, also when they only throw shadows into it.
func settle(_time_s: float) -> void:
	for node: Node in find_children("*", "TeaserFigure", true, false):
		var person: Node3D = node as Node3D
		person.visible = NEAR_PERSON_M.any(func(aside: Vector3) -> bool: return camera.is_position_in_frustum(person.global_position + aside))
