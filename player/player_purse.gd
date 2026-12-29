class_name PlayerPurse
extends Node
## What the player pays with and what she has got for it: dry matches, maps, oiled rags. She brings
## some matches along, and gets the rest from things that she uses, by Interactable.gives. A
## failure takes nothing away.
##
## No number stays on the screen. A short note at the edge shows what has changed, as the number
## of harpoons does. The note keeps its width, so that it never reaches the subtitles: what is too
## long for it, such as the name of a mouse button, goes on in another row above the edge.

signal matches_changed(count: int)
## She has another map of this kind than before: a new one, or one from a saved game.
signal map_changed(kind: StringName)
## She has just got one of this kind, and holds it in her hand.
signal map_taken(kind: StringName)

const BALANCE: Balance = preload("res://data/balance.tres")
## The two kinds of maps, as Interactable.gives has them: the true one that Sych sells, and the one that Yurchyk
## hands out for nothing, without the abandoned tunnels. She keeps one of each. The key goes through them in
## this order.
const TRUE_MAP: StringName = &"true_map"
const FREE_MAP: StringName = &"free_map"
const MAPS: Array[StringName] = [TRUE_MAP, FREE_MAP]
## The abandoned tunnels are drawn only on a true map, and she can ask about them from now on.
const ON_THE_MAP: StringName = &"tunnels_are_on_the_map"
## The keys in texts/ of the lines of a note that tell a number.
const NOTE_MATCHES: String = "NOTE_MATCHES"
const NOTE_RAGS: String = "NOTE_RAGS"

## How long a note about a number is seen.
@export var note_shown_s: float = 2.0
## The same for a note that tells a key.
@export var hint_shown_s: float = 6.0
## Keys in texts/ of hints with the name of a key in front. The first one is for the map in her hands.
@export var fold_hint: String = "HINT_FOLD_MAP"
## While she looks at the first of two maps. The other one is always the one of Yurchyk.
@export var next_map_hint: String = "HINT_NEXT_MAP"
@export var map_hint: String = "HINT_MAP"
@export var rag_hint: String = "HINT_WIPE_GUN"
## So far the note stands from the lower edge of the screen while she looks at a map: below its last word, and
## no higher, because then the note stays there.
@export var edge_over_map: float = 10.0

var _matches: int = BALANCE.matches_at_start
var _rags: int = 0
## The maps that she has, by their kind, with the water state for which each was drawn.
var _maps: Dictionary[StringName, WaterSystem.State] = {}
var _newest_map: StringName = &""
var _note_left_s: float = 0.0
## The numbers that the note tells, by the key of each line, and the action whose key its last line tells, or
## empty.
var _note_counts: Dictionary[String, int] = {}
var _note_action: StringName = &""

@onready var _player: Player = get_parent()
@onready var _weapons: PlayerWeapons = _player.get_node("Camera/Weapons")
@onready var _map: PlayerMap = _player.get_node("Map")
@onready var _note: Label = $Screen/Note
@onready var _usual_edge: float = -_note.offset_bottom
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


## Whether she has a map of this kind, or any at all.
func has_map(kind: StringName = &"") -> bool:
	return not _maps.is_empty() if kind.is_empty() else _maps.has(kind)


## The kinds that she has, in the order in which the key goes through them.
func get_maps() -> Array[StringName]:
	return MAPS.filter(func(kind: StringName) -> bool: return _maps.has(kind))


## The kind that she got last, or empty.
func get_newest_map() -> StringName:
	return _newest_map


## The water state for which her map of this kind was drawn. Ask has_map() first.
func get_map_state(kind: StringName = TRUE_MAP) -> WaterSystem.State:
	return _maps.get(kind, WaterSystem.State.WORKING)


## Gives her a map for a water state, instead of the one of the same kind that she has. She knows what is drawn
## on a true one, also in a loaded game.
func set_map(state: WaterSystem.State, kind: StringName = TRUE_MAP) -> void:
	_maps[kind] = state
	_newest_map = kind
	if kind == TRUE_MAP:
		QuestState.learn(ON_THE_MAP)
	_note_need_for_maps()
	map_changed.emit(kind)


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
	_show_note({NOTE_RAGS: _rags})
	return true


## "1 match", "3 matches": the number with the form of the noun that the language of the moment needs for it.
static func name_matches(count: int) -> String:
	return TranslationServer.translate_plural(&"COUNT_MATCHES", &"COUNT_MATCHES", count) % count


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
			_show_note({NOTE_MATCHES: _matches})
		TRUE_MAP, FREE_MAP:
			_take_map(thing)
		&"rag":
			add_rags(thing.amount)
			_show_note({NOTE_MATCHES: _matches, NOTE_RAGS: _rags}, &"interact" if _can_wipe() else &"")
		_:
			return
	if thing.gives == &"matches":
		Sounds.play(_pickup_sound, &"matches_take")
	elif thing.price > 0:
		Sounds.play(_pickup_sound, &"matches_pay")


## The key is told with the first map. With the second one _on_map_turned() tells it, as long as she looks at one.
func _take_map(offer: Interactable) -> void:
	var is_first: bool = not has_map()
	set_map(WaterSystem.get_state(), offer.gives)
	var paid: Dictionary[String, int] = {}
	if offer.price > 0:
		paid[NOTE_MATCHES] = _matches
	if is_first or not paid.is_empty():
		_show_note(paid, &"map" if is_first else &"")
	map_taken.emit(offer.gives)


## The key is told each time the wet gun comes out, because she seldom needs it.
func _on_weapon_drawn(_is_drawn: bool) -> void:
	if _can_wipe():
		_show_note({}, &"interact")


func _on_saving(save: SaveGame) -> void:
	save.matches = _matches
	save.rags = _rags
	save.has_map = has_map(TRUE_MAP)
	save.map_water = get_map_state(TRUE_MAP)
	save.has_free_map = has_map(FREE_MAP)
	save.free_map_water = get_map_state(FREE_MAP)


## Without a note: nothing here is new to her.
func _on_loaded(save: SaveGame) -> void:
	_set_matches(save.matches)
	_rags = save.rags
	if save.has_map:
		set_map(save.map_water)
	if save.has_free_map:
		set_map(save.free_map_water, FREE_MAP)


func _on_water_state_changed(_state: WaterSystem.State) -> void:
	_note_need_for_maps()


## She needs no second map of the same kind for the same water. While the water moves, the new state counts.
func _note_need_for_maps() -> void:
	for kind: StringName in MAPS:
		_player.set_need(kind, not _maps.has(kind) or get_map_state(kind) != WaterSystem.get_state())


## "action" is &"map" or &"interact" if the note also tells the key for it.
func _show_note(counts: Dictionary[String, int], action: StringName = &"") -> void:
	_note_counts = counts
	_note_action = action
	_write_note()
	_note.visible = true
	_note_left_s = note_shown_s if action.is_empty() else hint_shown_s
	set_physics_process(true)


## As long as she looks at one of two maps the note tells what the key does next. It goes away with the map.
func _on_map_turned(is_unfolded: bool) -> void:
	if is_unfolded and _maps.size() > 1:
		if not _note.visible:
			_note_counts = {}
		_show_note(_note_counts, &"map")
		_note_left_s = 0.0
	elif not is_unfolded and _note_left_s <= 0.0:
		_note.visible = false
	_write_note()


## The key can get another one while the note is seen, and the game another language.
func _write_note() -> void:
	var lines: PackedStringArray = []
	for text_key: String in _note_counts:
		lines.append(tr(text_key) % _note_counts[text_key])
	if not _note_action.is_empty():
		var hint: String = rag_hint
		if _note_action == &"map":
			hint = map_hint
			if _map.is_unfolded():
				hint = fold_hint if _map.get_next().is_empty() else next_map_hint
		lines.append(tr(hint) % Settings.key_name(_note_action))
	_note.text = "\n".join(lines)
	var height: float = _note.offset_bottom - _note.offset_top
	_note.offset_bottom = -(edge_over_map if _map.is_unfolded() else _usual_edge)
	_note.offset_top = _note.offset_bottom - height
