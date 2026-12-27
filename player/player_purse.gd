class_name PlayerPurse
extends Node
## What the player pays with and what she has bought: dry matches, a map, oiled rags. She brings
## some matches along, and gets the rest from things that she uses, by Interactable.gives. A
## failure takes nothing away.
##
## No number stays on the screen. A short note at the edge shows what has changed, as the number
## of harpoons does. The note keeps its width, so that it never reaches the subtitles: what is too
## long for it, such as the name of a mouse button, goes on in another row above the edge.

signal matches_changed(count: int)
## She has another map than before: bought, or from a saved game.
signal map_changed
## She has just bought one, and holds it in her hand.
signal map_bought

const BALANCE: Balance = preload("res://data/balance.tres")
## The abandoned tunnels are drawn on every map, and she can ask about them from now on.
const ON_THE_MAP: StringName = &"tunnels_are_on_the_map"

## How long a note about a number is seen.
@export var note_shown_s: float = 2.0
## The same for a note that tells a key.
@export var hint_shown_s: float = 6.0
## With the key in front. The first one is for the map in her hands.
@export var fold_hint: String = "%s – скласти"
@export var map_hint: String = "%s – мапа"
@export var rag_hint: String = "%s – протерти рушницю"

var _matches: int = BALANCE.matches_at_start
var _rags: int = 0
var _has_map: bool = false
## The water state for which her map was drawn.
var _map_state: WaterSystem.State = WaterSystem.State.WORKING
var _note_left_s: float = 0.0
## What the note tells, and the action whose key its last line tells, or empty.
var _note_lines: PackedStringArray = []
var _note_action: StringName = &""

@onready var _player: Player = get_parent()
@onready var _weapons: PlayerWeapons = _player.get_node("Camera/Weapons")
@onready var _map: PlayerMap = _player.get_node("Map")
@onready var _note: Label = $Screen/Note
@onready var _pickup_sound: AudioStreamPlayer = $PickupSound


func _ready() -> void:
	set_physics_process(false)
	_player.used.connect(_on_used)
	_player.weapon_drawn.connect(_on_weapon_drawn)
	_map.turned.connect(_on_map_turned)
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	Settings.changed.connect(_write_note)
	QuestState.saving.connect(_on_saving)
	QuestState.loaded.connect(_on_loaded)


## Runs only while a note is seen. The key that puts the map away is told as long as she holds the
## map that has come into her hands without a key.
func _physics_process(delta: float) -> void:
	if _note_action == &"map" and _map.is_unfolded():
		return
	_note_left_s -= delta
	if _note_left_s <= 0.0:
		_note.visible = false
		set_physics_process(false)


func get_matches() -> int:
	return _matches


func add_matches(count: int) -> void:
	_set_matches(_matches + count)


## Takes the matches if she has enough. Otherwise nothing happens.
func pay(count: int) -> bool:
	if count > _matches:
		return false
	_set_matches(_matches - count)
	return true


func has_map() -> bool:
	return _has_map


## The water state for which her map was drawn. Ask has_map() first.
func get_map_state() -> WaterSystem.State:
	return _map_state


## Gives her a map for a water state, instead of the one she has. Whoever sold it and also in a
## loaded game, she knows what is drawn on it.
func set_map(state: WaterSystem.State) -> void:
	_has_map = true
	_map_state = state
	QuestState.learn(ON_THE_MAP)
	_note_need_for_map()
	map_changed.emit()


func get_rags() -> int:
	return _rags


func add_rags(count: int) -> void:
	_rags = maxi(_rags + count, 0)


## Uses up a rag if she holds a wet gun. True if it is dry now.
func wipe_gun() -> bool:
	if not _can_wipe():
		return false
	_weapons.wipe_dry()
	add_rags(-1)
	_show_note([_describe_rags()])
	return true


## "1 сірник", "3 сірники", "5 сірників".
static func name_matches(count: int) -> String:
	var last: int = count % 10
	if count % 100 in [11, 12, 13, 14]:
		last = 0
	match last:
		1:
			return "%d сірник" % count
		2, 3, 4:
			return "%d сірники" % count
		_:
			return "%d сірників" % count


func _can_wipe() -> bool:
	return _rags > 0 and _weapons.is_gun_out() and _weapons.is_damp()


func _set_matches(count: int) -> void:
	if count != _matches:
		_matches = maxi(count, 0)
		matches_changed.emit(_matches)


func _on_used(thing: Interactable) -> void:
	match thing.gives:
		&"matches":
			add_matches(thing.amount)
			_show_note([_describe_matches()])
		&"map":
			var is_first: bool = not _has_map
			set_map(WaterSystem.get_state())
			_show_note([_describe_matches()], &"map" if is_first else &"")
			map_bought.emit()
		&"rag":
			add_rags(thing.amount)
			_show_note([_describe_matches(), _describe_rags()], &"interact" if _can_wipe() else &"")
		_:
			return
	Sounds.play(_pickup_sound, &"matches_take" if thing.gives == &"matches" else &"matches_pay")


## The key is told each time the wet gun comes out, because she seldom needs it.
func _on_weapon_drawn(_is_drawn: bool) -> void:
	if _can_wipe():
		_show_note([], &"interact")


func _on_saving(save: SaveGame) -> void:
	save.matches = _matches
	save.rags = _rags
	save.has_map = _has_map
	save.map_water = _map_state


## Without a note: nothing here is new to her.
func _on_loaded(save: SaveGame) -> void:
	_set_matches(save.matches)
	_rags = save.rags
	if save.has_map:
		set_map(save.map_water)


func _on_water_state_changed(_state: WaterSystem.State) -> void:
	_note_need_for_map()


## She needs no second map for the same water. While the water moves, the new state counts.
func _note_need_for_map() -> void:
	_player.set_need(&"map", not _has_map or _map_state != WaterSystem.get_state())


func _describe_matches() -> String:
	return "Сірники: %d" % _matches


func _describe_rags() -> String:
	return "Ганчірки: %d" % _rags


## "action" is &"map" or &"interact" if the note also tells the key for it.
func _show_note(lines: PackedStringArray, action: StringName = &"") -> void:
	_note_lines = lines
	_note_action = action
	_write_note()
	_note.visible = true
	_note_left_s = note_shown_s if action.is_empty() else hint_shown_s
	set_physics_process(true)


func _on_map_turned(_is_unfolded: bool) -> void:
	_write_note()


## The key can get another one while the note is seen.
func _write_note() -> void:
	var lines: PackedStringArray = _note_lines.duplicate()
	if not _note_action.is_empty():
		var hint: String = rag_hint
		if _note_action == &"map":
			hint = fold_hint if _map.is_unfolded() else map_hint
		lines.append(hint % Settings.key_name(_note_action))
	_note.text = "\n".join(lines)
