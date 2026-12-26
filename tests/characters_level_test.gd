class_name CharactersLevelTest
extends LevelWalkTest
## What the tests of the named characters in the level share: who is where, what is solid or
## free around a place, what has been said, and the light of the lanterns.

const SOLID: int = BodyProbe.GROUND_LAYERS
## What has to stay free beside a character, and what a character takes.
const FREE_M: float = 0.9
const BODY_M: float = 0.3

## All lines of conversations that began, in order.
var _heard: Array[StringName] = []
## The lines that Story says by itself, for example about the arrival, and what Myroslava says to
## herself.
var _events: Array[StringName] = []
var _clock: WalkClock = WalkClock.new()


func before_all() -> void:
	for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(Lines.FILE)):
		if entry["kind"] in ["event", "aside"]:
			_events.append(StringName(entry["id"] as String))


func before_each() -> void:
	super()
	_heard.clear()
	VoicePlayer.line_began.connect(_on_line_began)


func after_each() -> void:
	_clock.restore()
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.break_off()
	super()


## What the residents tell each other meanwhile does not belong to the conversations, nor does
## what Story says, nor what she says to herself.
func _on_line_began(id: StringName) -> void:
	if not Lines.find(id).is_rumour and not Lines.find(id).is_whisper and not id in _events:
		_heard.append(id)


func _find(character_name: String) -> Character:
	return level.find_child(character_name, true, false) as Character


func _all() -> Array[Character]:
	var found: Array[Character] = []
	found.assign(get_tree().get_nodes_in_group(Character.GROUP))
	return found


func _ground_below(place: Vector3) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		place + Vector3.UP * 0.5, place + Vector3.DOWN * 2.0, SOLID)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


## What solid things a standing body of this width touches.
func _touched(place: Vector3, radius: float) -> PackedStringArray:
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = radius
	shape.height = 1.7 - Player.STEP_SPACE_M
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = SOLID
	query.transform.origin = place + Vector3.UP * (Player.STEP_SPACE_M + shape.height * 0.5)
	var names: PackedStringArray = []
	for hit: Dictionary in player.get_world_3d().direct_space_state.intersect_shape(query):
		names.append((hit["collider"] as Node).name)
	return names


func _level_distance(from: Vector3, to: Vector3) -> float:
	return Vector2(to.x - from.x, to.z - from.z).length()


func _is_beside_rungs(feet: Vector3) -> bool:
	for node: Node in get_tree().get_nodes_in_group(Rungs.GROUP):
		var found: Rungs = node as Rungs
		if found.get_landing().distance_to(feet) < 1.0 or found.climber_at(0.0).distance_to(feet) < 0.6:
			return true
	return false


func _talk_to(character_name: String) -> WalkStep:
	return WalkStep.use(_find(character_name).get_node("Interactable") as Interactable)


func _silence() -> WalkStep:
	return WalkStep.wait_until(func() -> bool: return not VoicePlayer.is_talking(), 90.0).named("wait for the end of the talk")


func _lanterns() -> Array[OmniLight3D]:
	var lanterns: Array[OmniLight3D] = []
	for character: Character in _all():
		for node: Node in character.find_children("*", "OmniLight3D", true, false):
			if (node as OmniLight3D).is_visible_in_tree():
				lanterns.append(node as OmniLight3D)
	return lanterns


## The renderer lights a mesh with at most 8 omni lights, and one of them can be the lamp of the
## player. Which ones it takes is described in tests/test_hall.gd. The lanterns of the characters
## take no place from a lamp that would be missed.
func _lamps_lost_to_lanterns() -> PackedStringArray:
	const AT_ONCE: int = 7
	var lanterns: Array[OmniLight3D] = _lanterns()
	var lamps: Array[OmniLight3D] = []
	for node: Node in level.find_children("*", "OmniLight3D", true, false):
		if (node as OmniLight3D).is_visible_in_tree() and not player.is_ancestor_of(node):
			lamps.append(node as OmniLight3D)
	var problems: PackedStringArray = []
	var reached: int = 0
	for node: Node in level.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		if not lanterns.any(func(light: OmniLight3D) -> bool: return _reaches(light, box, 1.0)):
			continue
		# The water finds its lamps itself.
		if mesh.is_in_group(&"water_surface"):
			continue
		reached += 1
		var near: Array[OmniLight3D] = lamps.filter(func(light: OmniLight3D) -> bool: return _reaches(light, box, 1.0))
		near.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool: return _rank(a, box) < _rank(b, box))
		var before: Array[OmniLight3D] = near.filter(func(light: OmniLight3D) -> bool: return light not in lanterns)
		for light: OmniLight3D in before.slice(0, AT_ONCE):
			if near.find(light) >= AT_ONCE and _reaches(light, box, 0.85):
				problems.append("%s loses the lamp at %.1v" % [level.get_path_to(mesh), light.global_position])
	assert_gt(reached, 5, "the lanterns light something")
	return problems


func _reaches(light: OmniLight3D, box: AABB, share: float) -> bool:
	var place: Vector3 = light.global_position
	return place.distance_to(place.clamp(box.position, box.end)) < light.omni_range * share


func _rank(light: OmniLight3D, box: AABB) -> float:
	return light.global_position.distance_to(box.get_center()) / (light.omni_range * light.light_energy)
