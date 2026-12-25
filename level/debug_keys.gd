class_name DebugKeys
extends CanvasLayer
## Keys for whoever checks the level. They work in the release build too:
##   F1, F2, F3     ask WaterSystem for the drought, the working level and the surge; with
##                  Shift the water is there at once
##   Shift + 1 … 7  put the player at the start of that zone, and a failure sends her back there;
##                  from zone 3 on the guard of the footbridge counts as answered
##   B              the bell rings now, in any water state
##   H              hides and shows the text
## Keys are read by their place on the keyboard, so a Ukrainian layout works as well. The probe
## camera has the keys for the water and the zones too and takes them from the static functions
## here.

const PLAYER_GROUP: StringName = &"player"
const WATER_KEYS: Dictionary[Key, WaterSystem.State] = {
	KEY_F1: WaterSystem.State.DROUGHT,
	KEY_F2: WaterSystem.State.WORKING,
	KEY_F3: WaterSystem.State.SURGE,
}
## The stage in which the route enters each zone. The checkpoints that follow still count.
const STAGES: Dictionary[int, int] = {1: 1, 2: 1, 3: 2, 4: 2, 5: 4, 6: 4, 7: 5}
const WATER_NAMES: Dictionary[WaterSystem.State, String] = {
	WaterSystem.State.DROUGHT: "посуха",
	WaterSystem.State.WORKING: "робочий рівень",
	WaterSystem.State.SURGE: "приплив",
}

@export var status_interval_s: float = 0.25

var _status_age_s: float = 0.0

@onready var _status: Label = %Status


func _ready() -> void:
	_show_status()


func _process(delta: float) -> void:
	_status_age_s += delta
	if visible and _status_age_s >= status_interval_s:
		_show_status()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var zone: Zone = find_zone(get_tree(), key)
	if zone != null:
		var start: Transform3D = start_of(zone)
		get_tree().call_group(PLAYER_GROUP, &"place_at", start.origin, start.basis.get_euler().y)
		QuestState.set_checkpoint(STAGES[zone.number], start)
		if zone.number > 2:
			# She must be able to come back over the footbridge.
			QuestState.learn(&"water_mark_answered")
	elif key.physical_keycode == KEY_B:
		QuestState.ring_bell()
	elif key.physical_keycode == KEY_H:
		visible = not visible
	elif not change_water(key):
		return
	_show_status()
	get_viewport().set_input_as_handled()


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


func _show_status() -> void:
	_status_age_s = 0.0
	_status.text = describe_water()
