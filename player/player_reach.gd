class_name PlayerReach
extends Label
## Finds the thing that the player looks at and can use, and shows its prompt with the key, in the language of
## the settings.

const BLOCKED_BY: int = BodyProbe.GROUND_LAYERS
## A thing can lie in the face of a block, so the block must be nearer by more than this.
const FACE_M: float = 0.02

var _target: Interactable
var _names_key: bool = false
## What look() was told last, to write the same prompt in another language.
var _needless: Array[StringName] = []
var _matches: int = 0
## The key before the prompt, as "E – ".
var _key: String = ""


func _ready() -> void:
	Settings.changed.connect(_on_settings_changed)
	_note_key()


## The thing within reach, or null.
func get_target() -> Interactable:
	return _target if is_instance_valid(_target) else null


## Whether the prompt names the key: it would do something with the thing now.
func names_key() -> bool:
	return visible and _names_key


## "needless" is what the player has no use for now, as in Interactable.gives, and "matches" is
## how many she can pay with.
func look(
	eyes: Vector3, direction: Vector3, reach_m: float, needless: Array[StringName] = [], matches: int = 0
) -> void:
	_target = _find(eyes, direction, reach_m)
	_needless = needless
	_matches = matches
	visible = _target != null and _target.prompt != ""
	if visible:
		_names_key = not _target.only_tells and not _target.is_needless(needless) and matches >= _target.price
		text = _describe(_target)


func look_away() -> void:
	_target = null
	visible = false


## The language or the key can change while the prompt is seen, also in a pause, when nobody calls look().
func _on_settings_changed() -> void:
	_note_key()
	if visible and get_target() != null:
		text = _describe(_target)


func _note_key() -> void:
	_key = "%s – " % Settings.key_name(&"interact")


## The key is there only if it would do something.
func _describe(thing: Interactable) -> String:
	if thing.only_tells:
		return tr(thing.prompt)
	if thing.is_needless(_needless):
		return tr(thing.prompt_without_need)
	var offer: String = (_key if _names_key else "") + tr(thing.prompt)
	if thing.price <= 0:
		return offer
	offer += " – " + PlayerPurse.name_matches(thing.price)
	if _names_key:
		return offer
	return offer + " " + (tr("PROMPT_TOO_FEW_MATCHES") % _matches if _matches > 0 else tr("PROMPT_NO_MATCHES"))


func _find(eyes: Vector3, direction: Vector3, reach_m: float) -> Interactable:
	var space: PhysicsDirectSpaceState3D = get_viewport().find_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		eyes, eyes + direction * reach_m, BLOCKED_BY
	)
	var wall: Dictionary = space.intersect_ray(ray)
	if not wall.is_empty():
		ray.to = (wall["position"] as Vector3) + direction * FACE_M
	ray.collision_mask = Interactable.PHYSICS_LAYER
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	# The eyes can be inside the space of a large thing.
	ray.hit_from_inside = true
	var passed: Array[RID] = []
	while true:
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			return null
		var thing: Interactable = hit["collider"] as Interactable
		if thing != null and thing.enabled:
			return thing
		passed.append(hit["rid"])
		ray.exclude = passed
	return null
