class_name DebugKeys
extends CanvasLayer
## Keys for whoever checks the level. They work only in an app that was started with --debug-keys;
## otherwise Start switches them off, and this node does nothing and shows nothing:
##   F1, F2, F3     ask WaterSystem for the drought, the working level and the surge; with
##                  Shift the water is there at once
##   F4             the great surge begins: she stands on the gangway before Ostap's door, and the
##                  dam cracks. After the choice it only brings her back above the water
##   Shift + 1 … 7  put the player at the start of that zone, and a failure sends her back there.
##                  The stage is the one in which the route enters the zone, and she knows what
##                  she has learned before it, so the story goes on from there. After the choice
##                  the stage stays the last one
##   B              the bell rings now, in any water state
##   H              hides and shows the text
## A key that the player has given to an action in the settings is no debug key any more. After the
## end of the level the text is gone and no debug key works, so nothing disturbs the last pictures.
## Keys are read by their place on the keyboard, so a Ukrainian layout works as well. The probe
## camera has the keys for the water and the zones too and takes them from the static functions
## here, which always work.

## With this argument the app has the debug keys.
const ARGUMENT: String = "--debug-keys"
const PLAYER_GROUP: StringName = &"player"
const WATER_KEYS: Dictionary[Key, WaterSystem.State] = {
	KEY_F1: WaterSystem.State.DROUGHT,
	KEY_F2: WaterSystem.State.WORKING,
	KEY_F3: WaterSystem.State.SURGE,
}
## The stage in which the route enters each zone. The checkpoints that follow still count.
const STAGES: Dictionary[int, int] = {1: 1, 2: 1, 3: 2, 4: 2, 5: 4, 6: 4, 7: 4}
## What she has learned before each stage, as far as the story or a gate asks for it.
const FACTS_BEFORE: Dictionary[int, Array] = {
	2: [&"water_mark_answered"],
	3: [&"bell_was_seen_ringing", &"bell_rings_by_itself", &"hnat_pays_for_the_answer"],
	5: [
		&"ostap_is_known", &"ostap_is_alive", &"keeper_taken_by_water", &"ostap_rings_the_bell",
		&"ostap_made_the_drought", &"dam_will_break",
	],
}
const WATER_NAMES: Dictionary[WaterSystem.State, String] = {
	WaterSystem.State.DROUGHT: "посуха",
	WaterSystem.State.WORKING: "робочий рівень",
	WaterSystem.State.SURGE: "приплив",
}

## Start sets this before any level is loaded. Tests and scenes that are run alone have the keys.
static var are_on: bool = true

@export var status_interval_s: float = 0.25

var _status_age_s: float = 0.0

@onready var _status: Label = %Status
@onready var _progress: Label = %Progress


func _ready() -> void:
	if not are_on:
		visible = false
		set_process(false)
		set_process_unhandled_key_input(false)
		return
	QuestState.level_ended.connect(_on_level_ended)
	_show_status()


func _process(delta: float) -> void:
	_status_age_s += delta
	if visible and _status_age_s >= status_interval_s:
		_show_status()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if QuestState.is_ended() or _is_given_by_player(key):
		return
	var zone: Zone = find_zone(get_tree(), key)
	if zone != null:
		var start: Transform3D = start_of(zone)
		var stage: int = STAGES[zone.number] if QuestState.get_choice().is_empty() else QuestState.LAST_STAGE
		get_tree().call_group(PLAYER_GROUP, &"place_at", start.origin, start.basis.get_euler().y)
		_teach(stage)
		QuestState.set_checkpoint(stage, start)
	elif key.physical_keycode == KEY_F4:
		_begin_great_surge()
	elif key.physical_keycode == KEY_B:
		QuestState.ring_bell()
	elif key.physical_keycode == KEY_H:
		visible = not visible
	elif not change_water(key):
		return
	_show_status()
	get_viewport().set_input_as_handled()


## Whether the player has given this key to an action. The keys that an action has in the project
## do not count: 1, 2 and 3 are answers, and with Shift they lead to a zone.
static func _is_given_by_player(key: InputEventKey) -> bool:
	for action: StringName in Settings.ACTIONS:
		if InputMap.event_is_action(key, action):
			var usual: Array = ProjectSettings.get_setting("input/" + action)["events"]
			if not usual.any(func(event: InputEvent) -> bool: return event.is_match(key, false)):
				return true
	return false


## She learns what comes before a stage.
func _teach(stage: int) -> void:
	for earlier: int in FACTS_BEFORE:
		if earlier <= stage:
			for fact: StringName in FACTS_BEFORE[earlier]:
				QuestState.learn(fact)


## The same as a failure in stage 5: everybody is where they are at its beginning, the water has
## fallen, and then the dam cracks.
func _begin_great_surge() -> void:
	_teach(QuestState.LAST_STAGE)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	QuestState.report_failure(&"restart")


## Carries out F1, F2 and F3. Returns false for any other key.
static func change_water(key: InputEventKey) -> bool:
	if not WATER_KEYS.has(key.physical_keycode):
		return false
	var state: WaterSystem.State = WATER_KEYS[key.physical_keycode]
	if key.shift_pressed:
		WaterSystem.set_state_immediately(state)
	else:
		WaterSystem.request_state(state)
	return true


## The zone that Shift and a number ask for, or null.
static func find_zone(tree: SceneTree, key: InputEventKey) -> Zone:
	if key.shift_pressed:
		for node: Node in tree.get_nodes_in_group(Zone.GROUP):
			var zone: Zone = node as Zone
			if zone != null and key.physical_keycode == KEY_0 + zone.number:
				return zone
	return null


## The place where the route enters a zone in the water state of the moment, turned toward the
## middle of the zone.
static func start_of(zone: Zone) -> Transform3D:
	var entry: Vector3 = zone.get_entry(WaterSystem.get_state())
	var ahead: Vector3 = (zone.get_floor_bounds().get_center() - entry) * Vector3(1.0, 0.0, 1.0)
	if ahead.is_zero_approx():
		return Transform3D(Basis.IDENTITY, entry)
	return Transform3D(Basis.looking_at(ahead), entry)


## The height and the state of the water, and how long it still moves.
static func describe_water() -> String:
	var height: String = ("%+.2f" % WaterSystem.get_height()).replace("-", "−").replace(".", ",")
	var state: String = WATER_NAMES[WaterSystem.get_state()]
	if WaterSystem.is_moving():
		state = "перехід до стану «%s», ще %d с" % [state, ceili(WaterSystem.get_time_left())]
	return "Вода: %s м, %s" % [height, state]


## The stage of the story, and how long the level has been played.
static func describe_progress() -> String:
	var played_s: int = floori(QuestState.get_played_s())
	@warning_ignore("integer_division")
	return "Етап %d, у рівні %d:%02d" % [QuestState.get_stage(), played_s / 60, played_s % 60]


func _show_status() -> void:
	_status_age_s = 0.0
	_status.text = describe_water()
	_progress.text = describe_progress()


func _on_level_ended(_choice: StringName) -> void:
	visible = false
