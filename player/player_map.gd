class_name PlayerMap
extends Node
## The maps that she has got, see PlayerPurse. She unfolds a new one over most of the view as soon as she has it,
## and the game goes on behind it. M goes round: the first map, the other one if she has two, and away. A weapon
## in her hands folds it too. She needs both hands to swim and to climb, so then it is folded as well.
##
## A map shows the water state in which she got it and does not follow the water. It is drawn once, into a
## texture, when she gets it or takes it out instead of the other one. What she finds out herself never comes on
## it: the boy has drawn it. When the player chooses another language it is drawn anew, also while she holds it.
## Her hands on its edges are a picture as well, from tools/blender/player_map_hands.py: a model would be behind
## the paper, also with its thumb.

## It has been unfolded or folded, or she takes out another one.
signal turned(is_unfolded: bool)

const SHEET: Vector2 = Vector2(MapSheet.WIDTH, MapSheet.HEIGHT)

## The map takes this share of the height of the screen, or less if it is too narrow.
@export_range(0.0, 1.0) var share_of_height: float = 0.9
@export_range(0.0, 1.0) var most_of_width: float = 0.94
## How long it takes to unfold.
@export var unfold_s: float = 0.25
## How bright the paper is where no lamp shines on it. She can still read it there.
@export_range(0.0, 1.0) var least_brightness: float = 0.5
## What her own lamp adds.
@export_range(0.0, 1.0) var lamp_brightness: float = 0.35
## The light of the station with which the paper is as bright as it gets, in the measure of
## PlayerLamp.get_light_at().
@export var full_light: float = 0.6
@export var light_check_s: float = 0.25
## The colour of the paper in the light of the lamps.
@export var light_color: Color = Color(1.0, 0.95, 0.84)

## Where the edge of the paper meets each hand, in the measure of the sheet. No thumb lies on a name there.
@export var left_hand_at: Vector2 = Vector2(9.0, 470.0)
@export var right_hand_at: Vector2 = Vector2(1581.0, 740.0)
## The same place in the picture of the hand, as a share of its size, and the size on the sheet.
@export var hand_edge: Vector2 = Vector2(0.4130, 0.3478)
@export var hand_size: float = 560.0
## The hands are not as bright as the paper.
@export_range(0.0, 1.0) var hand_brightness: float = 0.86

var _is_unfolded: bool = false
## The kind of the map that she looks at, and of the one that is drawn now. While they differ she puts that one
## down and takes up the other.
var _kind: StringName = &""
var _drawn: StringName = &""
## The language in which that one is written.
var _drawn_language: String = ""
## From 0, below the edge of the screen, to 1.
var _shown: float = 0.0
var _brightness: float = 0.0
var _wanted_brightness: float = 0.0
var _until_light_check_s: float = 0.0

@onready var _player: Player = get_parent()
@onready var _purse: PlayerPurse = _player.get_node("Purse")
@onready var _weapons: PlayerWeapons = _player.get_node("Camera/Weapons")
@onready var _lamp: PlayerLamp = _player.get_node("Camera/Lamp")
@onready var _sound: AudioStreamPlayer = $Sound
@onready var _paper: SubViewport = $Paper
@onready var _ground: ColorRect = $Paper/Ground
@onready var _sheet: MapSheet = $Paper/Sheet
@onready var _picture: TextureRect = $Screen/Picture
@onready var _left_hand: TextureRect = $Screen/Picture/LeftHand
@onready var _right_hand: TextureRect = $Screen/Picture/RightHand


func _ready() -> void:
	_picture.texture = _paper.get_texture()
	_picture.visible = false
	set_process(false)
	set_physics_process(false)
	_player.weapon_drawn.connect(_on_weapon_drawn)
	_purse.map_changed.connect(_on_map_changed)
	_purse.map_taken.connect(unfold)
	Settings.changed.connect(_on_settings_changed)
	Sounds.load_early([&"map_unfold", &"map_fold"])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"map") and _player.takes_keys():
		var next: StringName = get_next()
		if next.is_empty():
			fold()
		else:
			unfold(next)


## Runs only while the map is unfolded.
func _physics_process(delta: float) -> void:
	if not _has_free_hands():
		fold()
		return
	_until_light_check_s -= delta
	if _until_light_check_s <= 0.0:
		_until_light_check_s = light_check_s
		_wanted_brightness = _find_brightness()


## Runs only while the map is seen.
func _process(delta: float) -> void:
	_shown = move_toward(_shown, 1.0 if _is_unfolded and _drawn == _kind else 0.0, delta / unfold_s)
	if _shown <= 0.0 and _is_unfolded:
		_draw(_kind)
	_brightness = lerpf(_brightness, _wanted_brightness, 1.0 - exp(-delta / light_check_s))
	_show()
	if _shown <= 0.0 and not _is_unfolded:
		_picture.visible = false
		set_process(false)


func is_unfolded() -> bool:
	return _is_unfolded


## The kind of the map that she looks at, or empty.
func get_kind() -> StringName:
	return _kind if _is_unfolded else &""


## The kind of the map that the key takes out next. Empty: it folds the one that is unfolded, or she has none.
func get_next() -> StringName:
	var maps: Array[StringName] = _purse.get_maps()
	var index: int = maps.find(_kind) + 1 if _is_unfolded else 0
	return maps[index] if index < maps.size() else &""


## Takes out the map of this kind, or the first one if she looks at none. Without a map nothing happens.
func unfold(kind: StringName = &"") -> void:
	if kind.is_empty():
		if _is_unfolded:
			return
		kind = get_next()
	if not _purse.has_map(kind) or not _has_free_hands():
		return
	_kind = kind
	Sounds.play(_sound, &"map_unfold")
	if not _is_unfolded:
		_weapons.put_away()
		_is_unfolded = true
		_until_light_check_s = light_check_s
		_wanted_brightness = _find_brightness()
		if not _picture.visible:
			_draw(kind)
			_brightness = _wanted_brightness
			_picture.visible = true
			_show()
		set_process(true)
		set_physics_process(true)
	turned.emit(true)


func fold() -> void:
	if not _is_unfolded:
		return
	Sounds.play(_sound, &"map_fold")
	_is_unfolded = false
	set_physics_process(false)
	turned.emit(false)


func _has_free_hands() -> bool:
	return (
		_player.takes_keys() and _player.get_motion() == Player.Motion.WALK
		and not _player.is_stepping_over_edge()
	)


func _show() -> void:
	var screen: Vector2 = _picture.get_viewport_rect().size
	var sheet: Vector2 = SHEET
	var enlarged: float = minf(screen.y * share_of_height / sheet.y, screen.x * most_of_width / sheet.x)
	_picture.size = sheet * enlarged
	_picture.position.x = (screen.x - _picture.size.x) * 0.5
	_picture.position.y = screen.y - _picture.size.y * smoothstep(0.0, 1.0, _shown)
	_picture.self_modulate = Color(light_color * _brightness, 1.0)
	_put_hand(_left_hand, left_hand_at, Vector2(1.0 - hand_edge.x, hand_edge.y), enlarged)
	_put_hand(_right_hand, right_hand_at, hand_edge, enlarged)


func _put_hand(hand: TextureRect, at: Vector2, edge: Vector2, enlarged: float) -> void:
	hand.size = Vector2.ONE * hand_size * enlarged
	hand.position = (at - edge * hand_size) * enlarged
	hand.self_modulate = Color(light_color * _brightness * hand_brightness, 1.0)


func _find_brightness() -> float:
	var station: float = minf(_lamp.get_light_at(_player.get_eyes()) / full_light, 1.0)
	var own: float = lamp_brightness if _lamp.is_lit() else 0.0
	return minf(least_brightness + own + (1.0 - least_brightness) * sqrt(station), 1.0)


func _on_weapon_drawn(is_drawn: bool) -> void:
	if is_drawn:
		fold()


## The one that the key takes out first is drawn at once, so that it need not be done while she unfolds it.
func _on_map_changed(kind: StringName) -> void:
	if kind == _drawn:
		_drawn = &""
	if not _picture.visible:
		_draw(get_next())


## Also the one that she holds now.
func _on_settings_changed() -> void:
	if not _drawn.is_empty() and _drawn_language != TranslationServer.get_locale():
		_draw(_drawn)


func _draw(kind: StringName) -> void:
	var language: String = TranslationServer.get_locale()
	if kind == _drawn and language == _drawn_language:
		return
	_drawn = kind
	_drawn_language = language
	var state: WaterSystem.State = _purse.get_map_state(kind)
	_sheet.show_map(state, kind == PlayerPurse.TRUE_MAP)
	# Each of the two has stains of its own.
	var number: int = state + PlayerPurse.MAPS.find(kind) * WaterSystem.State.size()
	(_ground.material as ShaderMaterial).set_shader_parameter(&"number", float(number))
	_paper.render_target_update_mode = SubViewport.UPDATE_ONCE
