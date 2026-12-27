class_name PlayerRescue
extends Node3D
## What happens to the player at the end of the silence, when Hnat takes her out of the water. She keeps her
## keys until he has her. Then her body goes where this node leads it, softly and through everything: to his
## hand, up over the edge of the deck, and to the place where she stands before him. Her view goes along, and
## after that she can only look around a little.
##
## Listens to Rescue, which says when. If the level has no such node, for example in a test, nothing of this
## happens.

## The water that comes up with her: a stroke of a swimmer, played slower. After it single drops fall.
const WATER_SOUND: StringName = &"swim"
const DRIP_SOUND: StringName = &"gun_drip"
## Where she looks while he pulls her: first at his hand and face above her, from the edge of the deck.
const HAND_ABOVE_DECK_M: float = 0.45
## His face when he stands before her.
const FACE_ABOVE_DECK_M: float = 1.62
## So far below the surface a swimmer has her feet.
const FEET_BELOW_M: float = Player.BALANCE.swim_from_m

## How far she can look around when she stands before him: aside, and up or down.
@export var looks_around_deg: Vector2 = Vector2(40.0, 25.0)
## How far down she looks when she stands: at him, and at the mark beside him.
@export var looks_down_deg: float = 13.0
## How long drops fall from her, and the pauses between them at the beginning and at the end.
@export var drips_s: float = 5.0
@export var drip_pause_s: Vector2 = Vector2(0.18, 1.1)

var _how: Rescue.How = Rescue.How.IN_THE_DARK
var _time_s: float = INF
var _from: Vector3
var _from_view: Vector2
## In front of his hand, and where she stands in the end.
var _in_water: Vector3
var _to: Transform3D
var _is_led: bool = false
## How long ago she has come out of the water, or INF, and when the next drop falls.
var _dry_s: float = INF
var _until_drip_s: float = 0.0

@onready var _player: Player = get_parent()
@onready var _camera: PlayerView = _player.get_node("Camera")
@onready var _condition: PlayerCondition = _player.get_node("Condition")
@onready var _drops: CPUParticles3D = $Drops
@onready var _water_sound: AudioStreamPlayer = $WaterSound
@onready var _drip_sound: AudioStreamPlayer = $DripSound


func _ready() -> void:
	Sounds.load_early([WATER_SOUND, DRIP_SOUND])
	_drops.finished.connect(_drops.hide)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	var rescue: Rescue = get_tree().get_first_node_in_group(Rescue.GROUP) as Rescue
	if rescue != null:
		rescue.spared_her.connect(_on_spared_her)
		rescue.took_her.connect(_on_took_her.bind(rescue.get_place_in_water()))


func _physics_process(delta: float) -> void:
	if not _is_led:
		return
	_time_s += delta
	_drip(delta)
	match _how:
		Rescue.How.BY_THE_HAND:
			_be_pulled()
		Rescue.How.ON_FOOT:
			_come_to_a_stand(_time_s / Rescue.STOPS_S)


func is_led() -> bool:
	return _is_led


func _on_spared_her() -> void:
	_condition.is_spared = true
	_player.get_target_body().is_active = false


func _on_took_her(how: Rescue.How, to: Transform3D, in_water: Vector3) -> void:
	_how = how
	_is_led = true
	_time_s = 0.0
	_from = _player.global_position
	_from_view = Vector2(_player.rotation.y, _camera.rotation.x)
	_in_water = in_water + Vector3.DOWN * FEET_BELOW_M
	_to = to
	_player.set_held(true)
	(_player.get_node("Camera/Weapons") as PlayerWeapons).put_away()
	(_player.get_node("Map") as PlayerMap).fold()
	_player.keep_view_near(_from_view.x, _from_view.y, Vector2.ZERO)
	_player.lead_to(_from, how == Rescue.How.BY_THE_HAND)
	if how == Rescue.How.IN_THE_DARK:
		_player.place_at(to.origin, _get_last_view().x)
		_player.lead_to(to.origin)
		_stand()


func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	if _condition.is_spared:
		_condition.is_spared = false
		_player.get_target_body().is_active = true
	if _is_led:
		_is_led = false
		_dry_s = INF
		_player.set_held(false)
		_player.let_go()


## To his hand, up, and over the edge to the place before him.
func _be_pulled() -> void:
	var there: float = smoothstep(0.0, Rescue.HAS_HAND_S, _time_s)
	var up: float = smoothstep(Rescue.HAS_HAND_S, lerpf(Rescue.HAS_HAND_S, Rescue.STANDS_S, 0.75), _time_s)
	var over: float = smoothstep(lerpf(Rescue.HAS_HAND_S, Rescue.STANDS_S, 0.3), Rescue.STANDS_S, _time_s)
	var feet: Vector3 = _from.lerp(_in_water, there).lerp(_to.origin, over)
	feet.y = lerpf(lerpf(_from.y, _in_water.y, there), _to.origin.y, up)
	_player.lead_to(feet, _time_s < Rescue.STANDS_S)
	_look_along(there, over)
	if up > 0.0 and _dry_s == INF:
		_let_water_run_off()
	if _time_s >= Rescue.PULL_S:
		_stand()


## From where she looked to his hand, and from there to where she looks in the end.
func _look_along(to_hand: float, to_end: float) -> void:
	var hand: Vector3 = _in_water.lerp(_to.origin, 0.6)
	hand.y = _to.origin.y + HAND_ABOVE_DECK_M
	var view: Vector2 = _between(_from_view, _view_of(hand), to_hand)
	view = _between(view, _get_last_view(), to_end)
	_player.turn_to(view.x, view.y)


func _come_to_a_stand(share: float) -> void:
	var soft: float = smoothstep(0.0, 1.0, share)
	_player.lead_to(_from.lerp(_to.origin, soft))
	var view: Vector2 = _between(_from_view, _get_last_view(), soft)
	_player.turn_to(view.x, view.y)
	if share >= 1.0:
		_stand()


## From here on she stays where she is and can look around a little.
func _stand() -> void:
	_how = Rescue.How.IN_THE_DARK
	var view: Vector2 = _get_last_view()
	_player.lead_to(_to.origin)
	_player.turn_to(view.x, view.y)
	_player.keep_view_near(view.x, view.y, Vector2(deg_to_rad(looks_around_deg.x), deg_to_rad(looks_around_deg.y)))


## Yaw and pitch.
func _get_last_view() -> Vector2:
	return Vector2(_to.basis.get_euler().y, -deg_to_rad(looks_down_deg))


func _view_of(place: Vector3) -> Vector2:
	var way: Vector3 = place - _player.get_eyes()
	return Vector2(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


func _between(from: Vector2, to: Vector2, share: float) -> Vector2:
	return Vector2(lerp_angle(from.x, to.x, share), lerpf(from.y, to.y, share))


func _let_water_run_off() -> void:
	_dry_s = 0.0
	_until_drip_s = drip_pause_s.x
	_drops.show()
	_drops.emitting = true
	Sounds.play(_water_sound, WATER_SOUND)


## More and more seldom.
func _drip(delta: float) -> void:
	if _dry_s >= drips_s:
		return
	_dry_s += delta
	_until_drip_s -= delta
	if _until_drip_s <= 0.0:
		_until_drip_s = lerpf(drip_pause_s.x, drip_pause_s.y, minf(_dry_s / drips_s, 1.0))
		Sounds.play(_drip_sound, DRIP_SOUND)
