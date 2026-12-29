class_name Captions
extends CanvasLayer
## Texts for important sounds, for players who cannot hear them: "[feeler nearby, left]". Shown
## while Settings.captions_on, at most three at a time, the most important ones.
##
## A caption tells what somebody who hears would hear at that moment, and no more. So most of them
## come from the sounds themselves: from a sound player below a node of the groups in SOUNDS that
## plays one of the sounds listed there and is loud enough at her ears. A guard who stands still in
## the dark makes no sound and gets no caption. The volumes of the settings do not count, because
## whoever does not hear may have turned them down.
##
## The bell, the water and her own noise are taken from NoiseBus and from WaterSystem.
##
## A few times per second everything is looked at once. While the setting is off, nothing runs.


## A sound that is heard, or that was heard a moment ago.
class Caption:
	var kind: StringName
	## Grows with each new caption, so that those on the screen keep their order.
	var number: int
	## Where the sound was heard last, or NOWHERE.
	var place: Vector3 = NOWHERE
	## One of SIDES, or empty.
	var side: String = ""
	## The sound player to which the place belongs, if there is one, and how loud it was.
	var source: Node
	var loudness_db: float
	var stood_s: float = 0.0
	## Since this source was heard, and since any of this kind was. 0 if that was in this check.
	var source_silent_s: float = 0.0
	var silent_s: float = 0.0


const NOWHERE: Vector3 = Vector3.INF
const BELL_ZONE: int = 4
## Above the edge of the picture, which darkens after a hit, like the subtitles.
const SCREEN_LAYER: int = 3
## For Settings.text_scale 1.
const LETTER_SIZE: int = 28

## What each caption says, as a key of texts/, the most important first. The number tells how much weaker than its
## recording a sound may arrive at her ears and still be heard, in dB: a click of whiskers is quiet
## by itself, a hammer on iron is not. It counts only for the sounds in SOUNDS.
const KINDS: Dictionary[StringName, Array] = {
	&"feeler_strikes": ["CAPTION_FEELER_STRIKES", -28.0],
	&"feeler_comes_out": ["CAPTION_FEELER_COMES_OUT", -28.0],
	&"guard_alert": ["CAPTION_GUARD_ALERT", -28.0],
	&"feeler_alert": ["CAPTION_FEELER_ALERT", -28.0],
	&"breathless": ["CAPTION_BREATHLESS", -14.0],
	&"dam_cracks": ["CAPTION_DAM_CRACKS", -28.0],
	&"bell": ["CAPTION_BELL", 0.0],
	&"water_rises": ["CAPTION_WATER_RISES", 0.0],
	&"sluice_turns": ["CAPTION_SLUICE_TURNS", -28.0],
	&"sluice_groans": ["CAPTION_SLUICE_GROANS", -28.0],
	&"vault_falls": ["CAPTION_VAULT_FALLS", -28.0],
	&"hut_breaks": ["CAPTION_HUT_BREAKS", -28.0],
	&"gangway_breaks": ["CAPTION_GANGWAY_BREAKS", -28.0],
	&"tier_breaks": ["CAPTION_TIER_BREAKS", -28.0],
	&"load_falls": ["CAPTION_LOAD_FALLS", -28.0],
	&"guard_steps": ["CAPTION_GUARD_STEPS", -20.0],
	&"feeler_crawls": ["CAPTION_FEELER_CRAWLS", -20.0],
	&"swarm": ["CAPTION_SWARM", -16.0],
	&"feeler_near": ["CAPTION_FEELER_NEAR", -14.0],
	&"feeler_dies": ["CAPTION_FEELER_DIES", -28.0],
	&"feeler_hurt": ["CAPTION_FEELER_HURT", -28.0],
	&"guard_hurt": ["CAPTION_GUARD_HURT", -28.0],
	&"lamps_fail": ["CAPTION_LAMPS_FAIL", -26.0],
	&"water_falls": ["CAPTION_WATER_FALLS", 0.0],
	&"lamp_breaks": ["CAPTION_LAMP_BREAKS", -26.0],
	&"misfire": ["CAPTION_MISFIRE", -20.0],
	&"own_strike": ["CAPTION_OWN_STRIKE", 0.0],
	&"own_shot": ["CAPTION_OWN_SHOT", 0.0],
	&"own_water": ["CAPTION_OWN_WATER", 0.0],
	&"own_run": ["CAPTION_OWN_RUN", 0.0],
	&"own_crank": ["CAPTION_OWN_CRANK", 0.0],
	&"rope_creaks": ["CAPTION_ROPE_CREAKS", -12.0],
}

## Whose sounds have captions: a node group, and the names in audio/effects/ with their captions.
## Only the steps of the enemies are here, not hers.
const SOUNDS: Dictionary[StringName, Dictionary] = {
	&"enemies": {
		&"feeler_idle": &"feeler_near", &"feeler_alert": &"feeler_alert", &"feeler_strike": &"feeler_strikes",
		&"feeler_hiss": &"feeler_strikes", &"feeler_burst": &"feeler_comes_out", &"feeler_crawl": &"feeler_crawls",
		&"feeler_hurt": &"feeler_hurt", &"feeler_die": &"feeler_dies", &"guard_alert": &"guard_alert",
		&"guard_hurt": &"guard_hurt", &"step_stone": &"guard_steps", &"step_wood": &"guard_steps",
		&"step_metal": &"guard_steps", &"step_soft": &"guard_steps", &"step_water": &"guard_steps",
	},
	&"zones": {
		&"dam_crack": &"dam_cracks", &"sluice_turn": &"sluice_turns", &"sluice_groan": &"sluice_groans", &"gangway_break": &"gangway_breaks",
		&"tier_break": &"tier_breaks", &"hut_break": &"hut_breaks", &"walkway_collapse": &"vault_falls",
	},
	&"level_sounds": {
		&"lamp_crackle": &"lamps_fail",
		&"lamp_out": &"lamps_fail", &"swarm": &"swarm",
	},
	&"light_grid": {&"lamp_break": &"lamp_breaks"},
	&"hanging_loads": {
		&"load_falls": &"load_falls", &"load_splash": &"load_falls", &"rope_creak": &"rope_creaks",
	},
	&"player": {&"breath_strained": &"breathless", &"gun_misfire": &"misfire"},
}
## Her own noise, by the source that NoiseBus tells.
const OWN: Dictionary[StringName, StringName] = {
	&"player_shot": &"own_shot", &"player_water": &"own_water", &"player_run": &"own_run",
	&"player_crank": &"own_crank", &"harpoon_strike": &"own_strike",
}

## Their texts go in the moment in which the sound is over: after the bell every step can be heard
## again, and water that turns round does not rise and fall at once.
const END_AT_ONCE: Array[StringName] = [&"bell", &"water_rises", &"water_falls"]

## The directions as keys of texts/, by the angle to the right of where she looks.
const SIDES: Dictionary[String, float] = {
	"SIDE_AHEAD": 0.0, "SIDE_RIGHT": 90.0, "SIDE_BEHIND": 180.0, "SIDE_LEFT": -90.0,
}
const HALF_SIDE_DEG: float = 45.0
## A direction stays until the sound is so far beyond its edge, so that the text does not change to
## and fro.
const SIDE_MARGIN_DEG: float = 10.0

@export_group("Heard")
## The bell drowns out what is not so much louder than usual.
@export var bell_drowns_db: float = 20.0
## What has been heard once is still heard when it is weaker by this much. And of two guards the
## text stays with the same one until the steps of the other are louder by this much.
@export var keeps_db: float = 3.0
## Her own noise is worth a text if others hear it this far away.
@export var own_noise_from_m: float = 8.0
## Nearer than this in plan, or more steeply above or below her, a sound has no clear direction.
@export var side_from_m: float = 1.0
@export var side_steepest_deg: float = 60.0

@export_group("Shown")
## A short sound has its text for so long at least.
@export var shortest_s: float = 2.0
## A text stays for so long after its sound: between two steps of a guard it does not go.
@export var stays_s: float = 1.0
## After so long a text that still stands gets paler, so that a new one is noticed.
@export var fresh_s: float = 4.0
@export_range(0.0, 1.0) var paler: float = 0.7
## Her own noise is told for so long, and again only after she has been quiet for a while.
@export var own_shown_s: float = 3.0
@export var own_again_after_s: float = 10.0

var _is_on: bool = false
var _has_ended: bool = false
var _count: int = 0
var _captions: Dictionary[StringName, Caption] = {}
var _ears: Vector3

## The sound players below the nodes of each group, and what each sound there is.
var _sounds: Dictionary[StringName, Array] = {}
var _streams: Dictionary[StringName, Dictionary] = {}
var _bell_room: AABB

@onready var _check: Timer = $Check
@onready var _rows: Array[Node] = $Rows.get_children()


func _ready() -> void:
	layer = SCREEN_LAYER
	_check.timeout.connect(check)
	Settings.changed.connect(_on_settings_changed)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	QuestState.intro_began.connect(_update_switch)
	QuestState.intro_ended.connect(_update_switch)
	QuestState.level_ended.connect(_on_level_ended)
	_on_settings_changed()


## The text of a caption in the language of this moment, with the direction, one of SIDES, if there is one. The
## settings menu shows a sample.
static func text_of(kind: StringName, side: String = "") -> String:
	var sound: String = TranslationServer.translate(KINDS[kind][0])
	return "[%s]" % sound if side.is_empty() else "[%s, %s]" % [sound, TranslationServer.translate(side)]


## What is on the screen now, from top to bottom.
func get_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for row: Control in _rows:
		if row.visible and visible:
			texts.append((row.get_child(0) as Label).text)
	return texts


## Listens once and writes the texts. The timer calls it; tests can call it too.
func check() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	_ears = camera.global_position
	for caption: Caption in _captions.values():
		caption.stood_s += _check.wait_time
		caption.silent_s += _check.wait_time
		caption.source_silent_s += _check.wait_time
	_listen()
	_watch_water()
	_forget_old()
	_write(camera.global_basis.x)


func _on_settings_changed() -> void:
	if not is_inside_tree():
		return
	for row: Control in _rows:
		(row.get_child(0) as Label).add_theme_font_size_override(
				&"font_size", roundi(LETTER_SIZE * Settings.text_scale))
	_update_switch()


## In the introduction and in the final shots a camera of their own shows the level: what stands
## round the player is then not what is seen, and nothing there is dangerous.
func _update_switch() -> void:
	_switch(Settings.captions_on and not _has_ended and not QuestState.is_in_intro())


func _switch(is_on: bool) -> void:
	visible = is_on
	if is_on == _is_on:
		return
	_is_on = is_on
	_clear()
	if is_on:
		_find_sounds()
		NoiseBus.noise_emitted.connect(_on_noise_emitted)
		_check.start()
	else:
		NoiseBus.noise_emitted.disconnect(_on_noise_emitted)
		_check.stop()


func _clear() -> void:
	_captions.clear()
	for row: Control in _rows:
		row.visible = false


func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_clear()


func _on_level_ended(_choice: StringName) -> void:
	_has_ended = true
	_update_switch()


# What is heard


## A search of the whole level, so only once.
func _find_sounds() -> void:
	for group: StringName in SOUNDS:
		var found: Array[Node] = []
		for node: Node in get_tree().get_nodes_in_group(group):
			found.append_array(node.find_children("*", "AudioStreamPlayer3D", true, false))
			found.append_array(node.find_children("*", "AudioStreamPlayer", true, false))
		_sounds[group] = found
		var kinds: Dictionary[AudioStream, StringName] = {}
		for sound: StringName in SOUNDS[group]:
			var stream: AudioStream = Sounds.of(sound)
			if stream != null:
				kinds[stream] = SOUNDS[group][sound]
		_streams[group] = kinds
	for zone: Zone in get_tree().get_nodes_in_group(Zone.GROUP):
		if zone.number == BELL_ZONE:
			_bell_room = zone.get_floor_bounds()


func _listen() -> void:
	if NoiseBus.is_masked():
		_hear(&"bell", _place_of_bell())
	for group: StringName in _sounds:
		var kinds: Dictionary[AudioStream, StringName] = _streams[group]
		for sound: Node in _sounds[group]:
			if is_instance_valid(sound):
				_listen_to(sound, kinds)


func _listen_to(sound: Node, kinds: Dictionary[AudioStream, StringName]) -> void:
	var place: Vector3 = NOWHERE
	var loudness_db: float
	if sound is AudioStreamPlayer3D:
		var in_level: AudioStreamPlayer3D = sound
		place = in_level.global_position
		# Most of them are too far away, so this comes first.
		loudness_db = loudness_of(in_level, _ears.distance_to(place))
		if loudness_db == -INF or not in_level.playing or not kinds.has(in_level.stream):
			return
	else:
		var at_her_ears: AudioStreamPlayer = sound
		loudness_db = at_her_ears.volume_db
		if not at_her_ears.playing or not kinds.has(at_her_ears.stream):
			return
	var kind: StringName = kinds[sound.get(&"stream")]
	var limit_db: float = KINDS[kind][1]
	if NoiseBus.is_masked():
		limit_db += bell_drowns_db
	if _captions.has(kind):
		limit_db -= keeps_db
	if loudness_db >= limit_db:
		_hear(kind, place, sound, loudness_db)


## How loud a sound of the level is at this distance against its recording, in dB, by the rules of
## the engine: 6 dB less with each doubling of the distance beyond unit_size, never more than max_db,
## and an even fall to nothing at max_distance.
static func loudness_of(sound: AudioStreamPlayer3D, distance_m: float) -> float:
	if sound.max_distance > 0.0 and distance_m >= sound.max_distance:
		return -INF
	var loudness_db: float = minf(
			sound.volume_db + linear_to_db(sound.unit_size / maxf(distance_m, 0.01)), sound.max_db)
	if sound.max_distance > 0.0:
		loudness_db += linear_to_db(1.0 - distance_m / sound.max_distance)
	return loudness_db


## The bell itself is not in any group, but its room is. In the room it is everywhere.
func _place_of_bell() -> Vector3:
	var middle: Vector3 = _bell_room.get_center()
	var off: Vector3 = (_ears - middle).abs()
	var is_inside: bool = off.x <= _bell_room.size.x * 0.5 and off.z <= _bell_room.size.z * 0.5
	return NOWHERE if is_inside or _bell_room.size == Vector3.ZERO else middle


func _watch_water() -> void:
	if WaterSystem.is_sluice_filling() and WaterSystem.get_height_at(_ears) != WaterSystem.get_height():
		_hear(&"water_rises")
	if not WaterSystem.is_moving():
		return
	var rises: bool = WaterSystem.get_goal() > WaterSystem.get_height()
	_hear(&"water_rises" if rises else &"water_falls")


func _on_noise_emitted(_place: Vector3, radius: float, source: StringName) -> void:
	if OWN.has(source) and radius >= own_noise_from_m:
		_hear(OWN[source])


## Of several sources of one kind the loudest counts, and the direction is the one of its place.
func _hear(kind: StringName, place: Vector3 = NOWHERE, source: Node = null, loudness_db: float = 0.0) -> void:
	var caption: Caption = _captions.get(kind)
	var is_new: bool = caption == null
	if is_new:
		_count += 1
		caption = Caption.new()
		caption.kind = kind
		caption.number = _count
		_captions[kind] = caption
	caption.silent_s = 0.0
	if (is_new or source == caption.source or caption.source_silent_s >= stays_s
			or loudness_db > caption.loudness_db + keeps_db):
		caption.place = place
		caption.source = source
		caption.loudness_db = loudness_db
		caption.source_silent_s = 0.0


func _forget_old() -> void:
	for caption: Caption in _captions.values():
		var is_over: bool = caption.silent_s >= stays_s and caption.stood_s >= shortest_s
		if _is_own(caption):
			is_over = caption.silent_s >= own_again_after_s
		elif caption.kind in END_AT_ONCE:
			is_over = caption.silent_s > 0.0
		if is_over:
			_captions.erase(caption.kind)


func _is_own(caption: Caption) -> bool:
	return caption.kind in OWN.values()


# What is seen


func _write(right: Vector3) -> void:
	var chosen: Array[Caption] = _choose()
	for index: int in _rows.size():
		var row: Control = _rows[index]
		row.visible = index < chosen.size()
		if not row.visible:
			continue
		var caption: Caption = chosen[index]
		caption.side = _side_of(caption, right)
		var text: String = text_of(caption.kind, caption.side)
		var label: Label = row.get_child(0)
		if label.text != text:
			label.text = text
		row.modulate.a = 1.0 if caption.stood_s < fresh_s else paler


## The most important ones, in the order in which they have come.
func _choose() -> Array[Caption]:
	var chosen: Array[Caption] = []
	for kind: StringName in KINDS:
		var caption: Caption = _captions.get(kind)
		if caption != null and chosen.size() < _rows.size() and (not _is_own(caption) or caption.stood_s < own_shown_s):
			chosen.append(caption)
	chosen.sort_custom(func(one: Caption, other: Caption) -> bool: return one.number < other.number)
	return chosen


## Where the sound comes from, seen from where she looks. "right" is the right side of her view: that
## is level also when she looks straight up or down.
func _side_of(caption: Caption, right: Vector3) -> String:
	if caption.place == NOWHERE:
		return ""
	var way: Vector3 = caption.place - _ears
	var level_m: float = Vector2(way.x, way.z).length()
	if level_m < side_from_m or absf(way.y) > level_m * tan(deg_to_rad(side_steepest_deg)):
		return ""
	var angle: float = rad_to_deg(atan2(way.dot(right), way.dot(Vector3.UP.cross(right))))
	if not caption.side.is_empty() and _is_within(angle, caption.side, HALF_SIDE_DEG + SIDE_MARGIN_DEG):
		return caption.side
	for side: String in SIDES:
		if _is_within(angle, side, HALF_SIDE_DEG):
			return side
	return ""


static func _is_within(angle: float, side: String, half_deg: float) -> bool:
	return absf(wrapf(angle - SIDES[side], -180.0, 180.0)) <= half_deg
