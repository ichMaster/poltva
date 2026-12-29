class_name Asides
extends Node
## What Myroslava says to herself: dry remarks at certain moments. This node only looks and listens:
## at where she is, what her hands do, the enemies around her, and the signals of QuestState, of the
## player and of the weapons. It asks for nothing but a line from VoicePlayer, and tells QuestState the one
## fact that she finds out for herself: that her two maps differ.
##
## Every line of the kind "aside" in data/lines.json names its moment: myroslava_aside_<moment>_<nn>.
## make_moments() is the list of the moments. Here is decided when each of them has come.
##
## She says it with VoicePlayer.play_rumour(), as the residents tell their rumours. So it never
## sounds together with a rumour, does not begin during the bell, and any conversation or event of
## the story breaks it off at once. Nobody has to wait for it, and nothing keeps her from talking to
## somebody meanwhile.
##
## What she has said is known to QuestState, with all other lines heard, and is in the saved game.

## ONCE: each line is said once in a game, one each time. ROW: all of them one after another, once.
## TURNS: another one each time, but only now and then, see Balance.aside_turns_every.
## AGAIN: the same line whenever its moment comes, with a pause between.
enum Kind { ONCE, ROW, TURNS, AGAIN }


## Something that she can have a remark about.
class Moment:
	var name: StringName
	var kind: Kind
	## So long she may wait for silence. After that the remark comes too late and is dropped.
	var waits_s: float
	## A state, such as swimming, must have gone on for so long.
	var after_s: float
	var lines: Array[StringName] = []
	## The state goes on: for how long, and whether it has been counted as a moment already.
	var lasted_s: float = 0.0
	var is_noted: bool = false
	## How long the remark can still be made. Zero: there is nothing to say.
	var left_s: float = 0.0
	## How often it has happened since she had a word for it.
	var times: int = 0

	func _init(its_name: StringName, its_kind: Kind, waits: float, after: float = 0.0) -> void:
		name = its_name
		kind = its_kind
		waits_s = waits
		after_s = after
		for id: StringName in Lines.get_ids():
			if String(id).begins_with("%s%s_" % [PREFIX, name]):
				lines.append(id)


const BALANCE: Balance = preload("res://data/balance.tres")
const PREFIX: String = "myroslava_aside_"

## Short answers to what has just happened. They may also come while an enemy is about to strike,
## and break off her own remark.
const SHOUTS: Array[StringName] = [&"bitten", &"struck", &"miss", &"killed", &"flees"]
## The only ones that are left from the talk with Ostap until the end: what pain makes her say, her fear of
## the water that has risen, and what she shouts at the wall that closes the way back.
const TO_THE_END: Array[StringName] = [&"bitten", &"struck", &"deep", &"bricked"]
## These would be too late after the long pause between two remarks. The short one is enough.
const SOON: Array[StringName] = [&"hall", &"again", &"maps_differ", &"gate"]
## These wait for silence only. After any other pause she has gone on.
const AT_ONCE: Array[StringName] = [&"sluice", &"wayback", &"bricked", &"deep"]
## If something has cut these rows short, she says the rest when she comes back. What they tell matters.
const GOES_ON_LATER: Array[StringName] = [&"sluice", &"bricked"]
## Their time stands still during a conversation and while the bell rings.
const AFTER_TALK: Array[StringName] = [&"guard", &"sych", &"teofila", &"hnat", &"yurchyk", &"hide", &"maps_differ"]

## What she learns in the first talk with somebody, and the moment that follows it.
const FIRST_TALKS: Dictionary[StringName, StringName] = {
	&"water_mark_answered": &"guard", &"sych_sells_maps": &"sych", &"bell_rings_by_itself": &"teofila",
	&"hnat_pays_for_the_answer": &"hnat", &"maps_get_old": &"yurchyk",
}
## She has two maps, and the tunnels are only on that of Sych. She learns it when she says so.
const MAPS_DIFFER: StringName = &"maps_differ"
## With <who> in front: this person has said nothing about the tunnels on the map.
const HIDES_TUNNELS: String = "_hides_the_tunnels"
## How many people have done so when she says the first and the second line about it.
const HIDDEN_BY: Array[int] = [2, 4]
## From here on it is serious.
const OSTAP_IS_KNOWN: Array[StringName] = [&"ostap_is_known", &"ostap_is_alive"]
## The first ring of the bell has been answered. Before that she only listens.
const ARRIVAL: StringName = &"myroslava_arrival_01"
## Teofila has not heard the bell.
const TEOFILA_IS_DEAF: StringName = &"bell_rings_by_itself"

## The nodes that show where a moment is, by the beginning of their name. They stand in the scenes
## of the zones, and one that is missing means that the moment never comes.
const PLACES: Dictionary[StringName, String] = {
	&"door": "AsideDoor", &"dark": "AsideDark", &"lost": "AsideLost", &"gate": "AsideGate",
	&"sluice": "AsideSluice", &"wayback": "AsideWayBack", &"bricked": "AsideBricked",
}
## The place on the iron walkway before the sluice, at the head of the rungs. From there she reads the
## inscription at AsideSluice. Without this node she reads it from below, in the light of her lamp.
const READING_PLACE: String = "AsideSluiceRead"

## The numbers of the zones.
const ENTRANCE: Array[int] = [1, 2]
const TUNNEL: int = 1
const HALL: int = 3
const PASSAGE: int = 5
const SLUICE: int = 6
const WALKWAY: int = 7
const LOOK_EVERY_S: float = 0.1
## Physics layers of the ground and of moving ground. Nothing is seen through them.
const SOLID: int = 1 | 2
## In so many directions around her she looks for the edge of the flood.
const BRINK_WAYS: int = 8
## Whoever looks at a plate on a wall meets the wall this near to it.
const AT_WALL_M: float = 0.3
## The blow of an enemy comes from where it is, up to this distance.
const STRIKES_FROM_M: float = 1.0
## Less than this between two looks is no movement: metres, and radians of the view.
const UNMOVED: float = 0.005
const DEAD: int = -1

## It must have been quiet for so long before a remark, except for a shout. Longer than the breath
## between two talks, and than the pause after which Story speaks about a ring of the bell.
@export var quiet_before_s: float = 1.0
## A ring that is due may be late by so much, and until then she still expects it.
@export var ring_is_late_s: float = 1.0
@export_group("Water")
@export var knees_m: float = 0.45
@export var chest_m: float = 1.1
## After the silence she is at the edge of the flood when it stands no lower than this below her feet, and so
## near to her it lies open and is deep.
@export var brink_m: float = 0.6
@export var brink_within_m: float = 1.5
@export_group("Enemies")
## An enemy that attacks from nearer than this is about to strike.
@export var strikes_soon_m: float = 4.0
## So near she hears a feeler in any light, and so far she sees one in the light of her lamp.
@export var feeler_heard_m: float = 4.0
@export var feeler_seen_m: float = 8.0
## So many of them within this distance are a crowd. In the water she minds one of them so near.
@export var swarm_from: int = 3
@export var swarm_within_m: float = 12.0
## A guard who searches this near to her makes her keep still.
@export var searched_within_m: float = 10.0
@export_group("Places")
## How near she must come to the node of each place.
@export var door_seen_at_m: float = 2.5
@export var dark_within_m: float = 3.0
@export var fork_within_m: float = 2.5
@export var gate_seen_at_m: float = 8.0
## From here she can read the letters on the leaf of the sluice in the light of her lamp, if there is no
## place on the walkway.
@export var sluice_read_at_m: float = 14.0
## With it: as near to it, in plan, she has come up onto the walkway, and as near she is still beside it. She
## speaks of the inscription when she looks at it, and after so long also when she does not.
@export var walkway_within_m: float = 1.5
@export var walkway_left_at_m: float = 5.0
@export var walkway_looked_at_s: float = 1.0
@export var way_back_seen_at_m: float = 6.0
## The end of the way back is dark. So near she sees the wall in the light of her lamp, and so near she
## touches it without. After the first word about it she looks at it for a while.
@export var bricked_seen_at_m: float = 4.0
@export var bricked_felt_at_m: float = 1.5
@export var bricked_looked_at_s: float = 2.0
## She looks at a thing when it is no farther from the middle of the picture than this.
@export var looks_within_deg: float = 25.0
## She is back at a fork if she has been away from it for so long.
@export var back_after_s: float = 10.0
@export_group("Ladder")
## So much of one ladder she has climbed when it gets too long for her, and it is not the first one.
@export var long_climb_m: float = 2.5
@export var tired_of_climbs: int = 2

var _moments: Dictionary[StringName, Moment] = {}
## Her line that sounds now, or empty, and its moment.
var _sounds: StringName = &""
var _speaks_of: Moment
## The row in which she is, and the number of its next line.
var _row: Moment
var _row_next: int = 0
## When each line was said last, counted in lines.
var _said: Dictionary[StringName, int] = {}
var _said_count: int = 0
## How long the recordings take that she has had to weigh against the next ring, by their files.
var _lengths_s: Dictionary[String, float] = {}
var _since_words_s: float = INF
var _since_shout_s: float = INF
## How long nobody has talked and the bell has been silent.
var _quiet_s: float = 0.0

var _bell_left_s: float = 0.0
var _since_ring_s: float = INF
var _rings: int = 0

var _until_look_s: float = 0.0
var _time_s: float = 0.0
## The zone in which she was last. The thresholds between two zones belong to none of them.
var _zone: int = 0
var _visited: Array[int] = []
var _is_first_visit: bool = false
var _target: Target
var _player: Player
var _view: PlayerView
var _lamp: PlayerLamp
var _weapons: PlayerWeapons
var _map: PlayerMap
var _purse: PlayerPurse
## What she did when it was looked at last.
var _was_at: Vector3
var _view_was: Vector2
var _idle_s: float = 0.0
var _has_swum: bool = false
var _was_climbing: bool = false
var _climbs: int = 0
var _climbed_from_y: float = 0.0
var _gun_was_damp: bool = false
var _gun_was_loaded: bool = true

## The state of each enemy when it was looked at last, or DEAD, by its instance.
var _enemies: Dictionary[int, int] = {}
var _was_bitten: bool = false
var _strikes_soon: bool = false
var _is_hunted: bool = false

## The zone in which she is now, or 0.
var _here: int = 0

## How long ago she last spoke of the deep water.
var _since_deep_s: float = INF

## The nodes of PLACES that the level has, and when she was last at each fork.
var _places: Dictionary[StringName, Array] = {}
var _was_at_fork: Dictionary[Node3D, float] = {}
## What the last of the places is about. Once it is open there is nothing to remark on.
var _brickwork: ThinBrickwork
## The node READING_PLACE, or null, and how long ago she came up there. Below zero: she is not there.
var _reading_place: Node3D
var _on_walkway_s: float = -1.0
## A saved game goes on. That is no failure.
var _is_loading: bool = false


## All moments. Of two at the same time the one that comes first here is spoken of.
static func make_moments() -> Array[Moment]:
	return [
		Moment.new(&"bitten", Kind.TURNS, 1.5),
		Moment.new(&"struck", Kind.TURNS, 1.5),
		Moment.new(&"flees", Kind.ONCE, 3.0),
		Moment.new(&"killed", Kind.TURNS, 3.0),
		Moment.new(&"miss", Kind.TURNS, 2.0),
		Moment.new(&"again", Kind.TURNS, 8.0),
		# What she sees in front of her.
		Moment.new(&"swarm", Kind.ONCE, 5.0, 0.5),
		Moment.new(&"feeler", Kind.ONCE, 3.0, 0.3),
		Moment.new(&"mason", Kind.ONCE, 3.0),
		Moment.new(&"deep", Kind.AGAIN, 30.0, 0.5),
		Moment.new(&"pool", Kind.ONCE, 3.0),
		Moment.new(&"water", Kind.ONCE, 3.0),
		Moment.new(&"swim", Kind.ONCE, 6.0, 1.0),
		Moment.new(&"wade", Kind.ONCE, 1.5),
		Moment.new(&"bed", Kind.ONCE, 5.0, 0.5),
		# The inscription, which she reads and thinks about. After the warnings, because it takes a while.
		Moment.new(&"sluice", Kind.ROW, 15.0, 0.5),
		# The year below it, only after that, and only while she still looks up there. The bell can come between.
		Moment.new(&"gate", Kind.ONCE, 45.0, 0.5),
		Moment.new(&"door", Kind.ONCE, 6.0, 0.5),
		# She runs past the first one, and up to the second.
		Moment.new(&"wayback", Kind.ONCE, 8.0),
		Moment.new(&"bricked", Kind.ROW, 15.0, 0.2),
		Moment.new(&"dark", Kind.ONCE, 5.0, 0.5),
		Moment.new(&"lost", Kind.ONCE, 5.0),
		# What her hands do.
		Moment.new(&"misfire", Kind.ONCE, 2.5),
		Moment.new(&"empty", Kind.ONCE, 3.0),
		Moment.new(&"last", Kind.ONCE, 4.0),
		Moment.new(&"lamp", Kind.ONCE, 3.0),
		Moment.new(&"crank", Kind.ONCE, 4.0, 3.0),
		Moment.new(&"matches", Kind.ONCE, 4.0),
		Moment.new(&"stove", Kind.ONCE, 4.0),
		# As long as she looks at the map. Which of its lines fits depends on the map, see _next_line().
		Moment.new(&"maps_differ", Kind.ONCE, 30.0, 0.5),
		Moment.new(&"map", Kind.ONCE, 5.0, 1.0),
		Moment.new(&"weapon", Kind.ONCE, 5.0, 1.0),
		Moment.new(&"boat", Kind.ONCE, 4.0, 1.0),
		Moment.new(&"ladder", Kind.ONCE, 4.0),
		Moment.new(&"hiding", Kind.ONCE, 5.0, 2.0),
		# People, and what is left when nothing happens. What she thinks of the guard she says only
		# behind his gate, where stage 2 begins.
		Moment.new(&"guard", Kind.ONCE, 15.0),
		Moment.new(&"sych", Kind.ONCE, 8.0),
		Moment.new(&"teofila", Kind.ONCE, 8.0),
		Moment.new(&"hnat", Kind.ONCE, 8.0),
		Moment.new(&"yurchyk", Kind.ONCE, 8.0),
		Moment.new(&"hide", Kind.ONCE, 8.0),
		Moment.new(&"hall", Kind.ROW, 15.0, 1.5),
		Moment.new(&"bell", Kind.ONCE, 3.0),
		# The bell comes between its lines.
		Moment.new(&"tunnel", Kind.ROW, 30.0),
		Moment.new(&"passage", Kind.ONCE, 20.0, 4.0),
		Moment.new(&"wait", Kind.ROW, 30.0, 6.0),
		Moment.new(&"idle", Kind.TURNS, 5.0),
	]


func _ready() -> void:
	for moment: Moment in make_moments():
		_moments[moment.name] = moment
	_find_places()
	QuestState.bell_rang.connect(_on_bell_rang)
	QuestState.fact_learned.connect(_on_fact_learned)
	QuestState.loaded.connect(func(_save: SaveGame) -> void: _is_loading = true)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	VoicePlayer.line_ended.connect(_on_line_ended)


## The VoicePlayer outlives the level, and would go on with the line.
func _exit_tree() -> void:
	_fall_silent()


func _physics_process(delta: float) -> void:
	_count(delta)
	# She is not found either during the introduction, and while the picture is dark after a failure.
	var her: Target = Target.find_player(get_tree())
	if her == null or QuestState.is_ended():
		return
	if her != _target:
		_meet(her)
	_until_look_s -= delta
	if _until_look_s <= 0.0:
		_until_look_s += LOOK_EVERY_S
		_look_around(her)
	_let_time_pass(delta)
	_speak_if_she_can(her)


## The nodes that a zone does not have, by moment.
func get_missing_places() -> Array[StringName]:
	return PLACES.keys().filter(func(what: StringName) -> bool: return _places[what].is_empty())


func _find_places() -> void:
	var found: Array[Node] = get_parent().find_children("Aside*", "Node3D", true, false)
	for what: StringName in PLACES:
		_places[what] = found.filter(func(node: Node) -> bool:
				return node.name.begins_with(PLACES[what]) and not node.name.begins_with(READING_PLACE))
	_reading_place = get_parent().find_child(READING_PLACE + "*", true, false) as Node3D
	_brickwork = get_parent().find_child("ThinBrickwork", true, false) as ThinBrickwork


func _count(delta: float) -> void:
	_time_s += delta
	_since_ring_s += delta
	_since_deep_s += delta
	if _sounds.is_empty():
		_since_words_s += delta
		_since_shout_s += delta
	if _bell_left_s > 0.0:
		_bell_left_s -= delta
		if _bell_left_s <= 0.0 and _rings >= BALANCE.aside_bell_rings and QuestState.knows(TEOFILA_IS_DEAF):
			_happens(&"bell")
	var is_quiet: bool = not VoicePlayer.is_busy() and not VoicePlayer.is_asking() and _bell_left_s <= 0.0
	_quiet_s = _quiet_s + delta if is_quiet else 0.0


# What has happened


## Something that is over at once, or that begins now.
func _happens(what: StringName) -> void:
	var moment: Moment = _moments[what]
	moment.times += 1
	if (moment.kind == Kind.TURNS and moment.lines.any(QuestState.has_heard)
			and moment.times < BALANCE.aside_turns_every):
		return
	moment.left_s = moment.waits_s


## Something that goes on for a while. When it is over there is nothing more to say about it.
func _while(what: StringName, is_so: bool) -> void:
	var moment: Moment = _moments[what]
	if not is_so:
		moment.lasted_s = 0.0
		moment.is_noted = false
		moment.left_s = 0.0
		return
	if not moment.is_noted and moment.lasted_s >= moment.after_s:
		moment.is_noted = true
		_happens(what)
	moment.lasted_s += LOOK_EVERY_S


## Something that she has looked at for a while. She can still speak of it when she looks elsewhere, and
## every new look counts, until she has said it.
func _once_seen(what: StringName, is_seen: bool) -> void:
	var moment: Moment = _moments[what]
	var left_s: float = moment.left_s
	_while(what, is_seen)
	moment.left_s = maxf(moment.left_s, left_s)


## Somebody else stands for the player in a test: then only the Target is known.
func _meet(her: Target) -> void:
	_target = her
	_target.was_hit.connect(_on_was_hit)
	_player = her.get_parent() as Player
	if _player == null:
		return
	_view = _player.get_node("Camera")
	_lamp = _player.get_node("Camera/Lamp")
	_weapons = _player.get_node("Camera/Weapons")
	_map = _player.get_node("Map")
	_purse = _player.get_node("Purse")
	_player.used.connect(_on_used)
	_weapons.sounded.connect(_on_weapon_sounded)


func _look_around(her: Target) -> void:
	var zone: int = Zone.number_at(get_tree(), her.global_position)
	_here = zone
	if zone != 0 and zone != _zone:
		_zone = zone
		_is_first_visit = not zone in _visited
		_visited.append(zone)
	_look_at_enemies(her)
	_look_at_places(her)
	var stage: int = QuestState.get_stage()
	var is_wading: bool = her.depth_m >= BALANCE.wade_from_m
	_while(&"tunnel", stage == 1 and _zone == TUNNEL and QuestState.has_heard(ARRIVAL))
	_while(&"hall", stage == 2 and _zone == HALL and _is_first_visit)
	_while(&"passage", _zone == PASSAGE)
	_while(&"water", _zone == PASSAGE and is_wading)
	_while(&"wait", stage == 2 and _zone == HALL and QuestState.knows(Story.OFFER)
			and her.velocity.is_zero_approx())
	_while(&"weapon", _zone == HALL and her.holds_weapon and _frightens_people(her))
	if _player != null:
		_look_at_herself(her)


## What the player does, and what is in her hands.
func _look_at_herself(her: Target) -> void:
	var motion: Player.Motion = _player.get_motion()
	_has_swum = _has_swum or motion == Player.Motion.SWIM
	_while(&"swim", motion == Player.Motion.SWIM)
	_while(&"wade", not _has_swum and her.depth_m >= knees_m)
	_while(&"deep", QuestState.get_choice() == QuestState.SILENCE and _here == SLUICE and _fears_water(her, motion))
	var bed_y: float = HallLayout.section("hall")["canal_bed_y"]
	_while(&"bed", _zone == HALL and WaterSystem.get_state() == WaterSystem.State.DROUGHT
			and _player.is_on_ground() and her.global_position.y < bed_y + BALANCE.step_height_m)
	var is_climbing: bool = motion == Player.Motion.CLIMB
	if is_climbing and not _was_climbing:
		_climbs += 1
		_climbed_from_y = her.global_position.y
	_was_climbing = is_climbing
	_while(&"ladder", is_climbing and _climbs >= tired_of_climbs
			and absf(her.global_position.y - _climbed_from_y) >= long_climb_m)
	var ground: Node3D = _player.get_ground()
	var boat: Ferry = ground.get_parent() as Ferry if ground != null else null
	_while(&"boat", boat != null and boat.is_crossing())
	_while(&"lamp", _lamp.is_switched_on() and _lamp.get_charge_s() <= BALANCE.aside_lamp_below_s)
	_while(&"crank", _lamp.is_cranking())
	_while(&"map", _map.is_unfolded())
	# With the one in her hands that came second: with the first one there is nothing to wonder about.
	_while(MAPS_DIFFER, _map.is_unfolded() and _purse.get_maps().size() > 1
			and _map.get_kind() == _purse.get_newest_map() and not QuestState.knows(MAPS_DIFFER))
	if _weapons.is_loaded() and not _gun_was_loaded and _weapons.get_harpoons() == 1:
		_happens(&"last")
	_gun_was_loaded = _weapons.is_loaded()
	_gun_was_damp = _weapons.is_damp()
	_watch_idleness(her)


## The water that she has let into the rooms of the old waterworks stands between her and Ostap, who calls.
## The first time it is enough to stand at its edge, and later she says it only when she is in it.
func _fears_water(her: Target, motion: Player.Motion) -> bool:
	if motion == Player.Motion.SWIM or her.depth_m >= chest_m:
		return _since_deep_s >= BALANCE.aside_pause_s
	return (her.is_on_ground and not _moments[&"deep"].lines.any(QuestState.has_heard)
			and (her.depth_m > 0.0 or _is_at_deep_water(her)))


## Not where the water stands under a floor: she has to be able to fall into it.
func _is_at_deep_water(her: Target) -> bool:
	for index: int in BRINK_WAYS:
		var over_it: Vector3 = her.eyes + Vector3.FORWARD.rotated(Vector3.UP, TAU * index / BRINK_WAYS) * brink_within_m
		var surface_y: float = WaterSystem.get_height_at(over_it)
		if (her.global_position.y - surface_y <= brink_m and _hit_between(her, her.eyes, over_it).is_empty()
				and _hit_between(her, over_it, Vector3(over_it.x, surface_y - chest_m, over_it.z)).is_empty()):
			return true
	return false


## She neither moves nor looks around, and nobody talks to her.
func _watch_idleness(her: Target) -> void:
	var view: Vector2 = Vector2(_player.rotation.y, _view.rotation.x)
	var is_idle: bool = (her.global_position.distance_to(_was_at) < UNMOVED
			and view.distance_to(_view_was) < UNMOVED and not VoicePlayer.is_talking()
			and not VoicePlayer.is_asking() and not _map.is_unfolded() and not _lamp.is_cranking()
			and not _is_hunted)
	_was_at = her.global_position
	_view_was = view
	_idle_s = _idle_s + LOOK_EVERY_S if is_idle else 0.0
	_while(&"idle", _idle_s >= BALANCE.aside_idle_after_s)


func _frightens_people(her: Target) -> bool:
	for node: Node in get_tree().get_nodes_in_group(CrowdDirector.GROUP):
		for resident: Resident in (node as CrowdDirector).get_residents():
			if (resident.mood == Resident.Mood.HUSHED
					and resident.get_position().distance_to(her.global_position) < BALANCE.hush_radius_m):
				return true
	return false


func _look_at_enemies(her: Target) -> void:
	var feelers: int = 0
	var notices_feeler: bool = false
	var is_attacked: bool = false
	var is_searched: bool = false
	_strikes_soon = false
	_is_hunted = false
	for node: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var enemy: Enemy = node as Enemy
		_compare(enemy)
		if enemy.is_dead():
			continue
		var distance: float = enemy.global_position.distance_to(her.global_position)
		var state: Enemy.State = enemy.get_state()
		var hunts: bool = state == Enemy.State.SEARCH or state == Enemy.State.ATTACK
		_is_hunted = _is_hunted or (hunts and distance < searched_within_m)
		if enemy.get_strike() == Enemy.Strike.WINDUP or (state == Enemy.State.ATTACK and distance < strikes_soon_m):
			_strikes_soon = true
		if enemy is Feeler:
			var is_seen: bool = not (enemy as Feeler).is_hidden() and not (enemy as Feeler).is_lurking()
			feelers += int(is_seen and distance < swarm_within_m)
			notices_feeler = notices_feeler or _notices(her, enemy, distance)
		elif enemy is MasonGuard:
			is_attacked = is_attacked or state == Enemy.State.ATTACK
			is_searched = is_searched or (state == Enemy.State.SEARCH and distance < searched_within_m)
	_while(&"feeler", notices_feeler and not _was_bitten and not _moments[&"bitten"].lines.any(QuestState.has_heard))
	_while(&"swarm", _zone == SLUICE and feelers >= swarm_from)
	_while(&"pool", _zone == SLUICE and feelers > 0 and her.depth_m >= BALANCE.wade_from_m)
	_while(&"mason", is_attacked)
	_while(&"hiding", is_searched and not is_attacked and not her.lamp_is_on
			and her.velocity.length() < BALANCE.guard_still_m_s)


## What has become of an enemy since the last look.
func _compare(enemy: Enemy) -> void:
	var id: int = enemy.get_instance_id()
	var state: int = DEAD if enemy.is_dead() else int(enemy.get_state())
	var before: int = _enemies.get(id, state)
	_enemies[id] = state
	if state == before:
		return
	if state == DEAD and enemy is Feeler:
		_happens(&"killed")
	elif state == Enemy.State.RETREAT and enemy is MasonGuard:
		_happens(&"flees")


func _notices(her: Target, enemy: Enemy, distance: float) -> bool:
	return distance < feeler_heard_m or (
			distance < feeler_seen_m and her.lamp_is_on and _looks_at(her, enemy.global_position))


func _look_at_places(her: Target) -> void:
	_while(&"door", _is_before(&"door", door_seen_at_m, her))
	_once_seen(&"sluice", not _is_hunted and _reads_inscription(her))
	_while(&"gate", _has_read_inscription() and _is_before(&"gate", gate_seen_at_m, her))
	_while(&"wayback", _is_before(&"wayback", way_back_seen_at_m, her))
	_once_seen(&"bricked", _is_near(&"bricked", bricked_felt_at_m, her)
			or (her.lamp_is_on and _is_before(&"bricked", bricked_seen_at_m, her)))
	if _brickwork != null and _brickwork.is_open():
		_moments[&"bricked"].left_s = 0.0
	_while(&"dark", _places[&"dark"].any(func(place: Node3D) -> bool:
			return place.global_position.distance_to(her.global_position) < dark_within_m))
	for fork: Node3D in _places[&"lost"]:
		if fork.global_position.distance_to(her.global_position) < fork_within_m:
			if _time_s - _was_at_fork.get(fork, INF) > back_after_s:
				_happens(&"lost")
			_was_at_fork[fork] = _time_s


## She stands on the iron walkway before the sluice, where a lantern burns, and looks at the inscription, or
## has come up there a moment ago. Whoever goes straight on through the door must not miss it.
func _reads_inscription(her: Target) -> bool:
	if _reading_place == null:
		return her.lamp_is_on and _is_before(&"sluice", sluice_read_at_m, her)
	var way: Vector3 = _reading_place.global_position - her.global_position
	var distance: float = Vector2(way.x, way.z).length()
	# The node may be anywhere between her feet and her eyes. In the water below she is not there.
	var is_up_there: bool = absf(way.y) < her.eyes.y - her.global_position.y
	if not is_up_there or distance > walkway_left_at_m:
		_on_walkway_s = -1.0
	elif _on_walkway_s >= 0.0:
		_on_walkway_s += LOOK_EVERY_S
	elif distance < walkway_within_m and her.is_on_ground:
		_on_walkway_s = 0.0
	return _on_walkway_s >= walkway_looked_at_s or (
			_on_walkway_s >= 0.0 and _is_before(&"sluice", sluice_read_at_m, her))


## Or there is nothing to read.
func _has_read_inscription() -> bool:
	return ((_reading_place == null and _places[&"sluice"].is_empty())
			or _moments[&"sluice"].lines.all(QuestState.has_heard))


func _is_near(what: StringName, within_m: float, her: Target) -> bool:
	return _places[what].any(func(place: Node3D) -> bool:
			return place.global_position.distance_to(her.eyes) < within_m)


## Whether she stands before one of the nodes of a moment and looks at it.
func _is_before(what: StringName, within_m: float, her: Target) -> bool:
	return _places[what].any(func(place: Node3D) -> bool:
			return (place.global_position.distance_to(her.eyes) < within_m
					and _looks_at(her, place.global_position)))


## Whether a point is near the middle of the picture, with nothing solid in front of it.
func _looks_at(her: Target, point: Vector3) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var way: Vector3 = point - her.eyes
	if camera == null or (-camera.global_basis.z).angle_to(way) > deg_to_rad(looks_within_deg):
		return false
	return _sees(her, point)


## Whether nothing solid is between her eyes and a point.
func _sees(her: Target, point: Vector3) -> bool:
	var hit: Dictionary = _hit_between(her, her.eyes, point)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(point) < AT_WALL_M


## The first solid thing on the way from one point to another.
func _hit_between(her: Target, from: Vector3, to: Vector3) -> Dictionary:
	return her.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, SOLID))


# Speaking


## What she could have said gets old, but not while she says it, and what she thinks about somebody
## only while she could say it.
func _let_time_pass(delta: float) -> void:
	var is_talk: bool = VoicePlayer.is_talking() or VoicePlayer.is_asking() or _bell_left_s > 0.0
	for moment: Moment in _moments.values():
		if moment.left_s <= 0.0 or (is_talk and moment.name in AFTER_TALK):
			continue
		if moment != _speaks_of:
			moment.left_s -= delta
	if _row != null and _row.left_s <= 0.0:
		_row = null


func _speak_if_she_can(her: Target) -> void:
	for moment: Moment in _moments.values():
		if moment.left_s <= 0.0 or moment == _speaks_of or not _may_speak_of(moment, her):
			continue
		var line: StringName = _next_line(moment)
		if line.is_empty():
			moment.left_s = 0.0
		elif (Lines.find(line).stage <= QuestState.get_stage()
				and (moment.name in SHOUTS or not _bell_rings_within(_length_of(line)))):
			_say(line, moment, her)
			return


func _may_speak_of(moment: Moment, her: Target) -> bool:
	if VoicePlayer.is_talking() or VoicePlayer.is_asking() or _bell_left_s > 0.0:
		return false
	if _is_serious() and not moment.name in TO_THE_END:
		return false
	# Not with the mouth under water.
	if her.eyes.y < WaterSystem.get_height_at(her.eyes):
		return false
	if moment.name in SHOUTS:
		return _since_shout_s >= BALANCE.aside_shout_pause_s and (not VoicePlayer.is_busy() or not _sounds.is_empty())
	if _strikes_soon or not _is_still_there(moment, her):
		return false
	if _quiet_s < (bricked_looked_at_s if moment == _row and moment.name == &"bricked" else quiet_before_s):
		return false
	if _row != null:
		return moment == _row
	if moment.name in AT_ONCE:
		return true
	return _since_words_s >= (BALANCE.aside_shout_pause_s if moment.name in SOON else BALANCE.aside_pause_s)


## Nobody has time to read while somebody hunts them. What she has read she thinks about while she goes on,
## but she does not begin when she has gone away. The wall she has before her all the time.
func _is_still_there(moment: Moment, her: Target) -> bool:
	match moment.name:
		&"sluice":
			return not _is_hunted and (moment == _row or (_on_walkway_s >= 0.0 if _reading_place != null
					else _is_near(&"sluice", sluice_read_at_m, her)))
		&"bricked":
			return _is_near(&"bricked", bricked_seen_at_m, her)
	return true


func _is_serious() -> bool:
	return QuestState.get_stage() == QuestState.LAST_STAGE or OSTAP_IS_KNOWN.any(QuestState.knows)


## Empty if there is nothing left to say.
func _next_line(moment: Moment) -> StringName:
	if moment.kind == Kind.ROW:
		if moment == _row:
			return moment.lines[_row_next]
		if moment.name in GOES_ON_LATER:
			var left: int = moment.lines.find_custom(func(line: StringName) -> bool: return not QuestState.has_heard(line))
			return moment.lines[left] if left >= 0 else &""
		return &"" if moment.lines.any(QuestState.has_heard) else moment.lines[0]
	if moment.kind == Kind.AGAIN:
		return moment.lines[0]
	if moment.name == MAPS_DIFFER:
		# The tunnels are missing on the one, or they are there on the other.
		return moment.lines[0 if _map.get_kind() == PlayerPurse.FREE_MAP else 1]
	for line: StringName in moment.lines:
		if not QuestState.has_heard(line):
			return line
	if moment.kind == Kind.ONCE:
		return &""
	# All of them have been said: the one that was said the longest ago.
	var oldest: StringName = moment.lines[0]
	for line: StringName in moment.lines:
		if _said.get(line, 0) < _said.get(oldest, 0):
			oldest = line
	return oldest


func _say(line: StringName, moment: Moment, her: Target) -> void:
	if moment != _row:
		# Only her own remark can sound now, and this is a shout.
		_fall_silent()
	if not VoicePlayer.play_rumour(line, her.get_parent() as Node3D):
		return
	_said_count += 1
	_said[line] = _said_count
	_sounds = line
	_speaks_of = moment
	moment.times = 0
	if moment.name == MAPS_DIFFER:
		QuestState.learn(MAPS_DIFFER)
	if moment.kind != Kind.ROW:
		moment.left_s = 0.0
	elif moment != _row:
		_row = moment
		_row_next = moment.lines.find(line)


## Ends her own line and the row to which it belongs.
func _fall_silent() -> void:
	if not _sounds.is_empty():
		VoicePlayer.break_off_rumour()
	_end_row()


## If it is worth going on with, that she still stands there counts as a new moment.
func _end_row() -> void:
	if _row == null:
		return
	_row.left_s = 0.0
	if _row.name in GOES_ON_LATER:
		_row.is_noted = false
		_row.lasted_s = 0.0
	_row = null


func _on_line_ended(id: StringName) -> void:
	if id != _sounds:
		return
	_since_words_s = 0.0
	if _speaks_of.name == &"deep":
		_since_deep_s = 0.0
	if _speaks_of.name in SHOUTS:
		_since_shout_s = 0.0
	if _speaks_of == _row:
		_row_next += 1
		if _row_next < _row.lines.size() and not VoicePlayer.is_talking():
			_row.left_s = _row.waits_s
		else:
			# It is over, or a conversation has broken it off.
			_end_row()
	_sounds = &""
	_speaks_of = null


## In the tunnel and in the drought the bell rings in a rhythm that she knows after the first ring.
## She does not begin what it would drown out.
func _bell_rings_within(seconds: float) -> bool:
	var every_s: float = 0.0
	if QuestState.get_stage() == 1 and _zone in ENTRANCE:
		every_s = BALANCE.arrival_bell_every_s
	elif QuestState.get_stage() in QuestState.BELL_STAGES:
		every_s = BALANCE.bell_interval_s
	var until_s: float = every_s - _since_ring_s
	return until_s > -ring_is_late_s and until_s < seconds


func _length_of(line: StringName) -> float:
	var entry: Lines.Line = Lines.find(line)
	if not _lengths_s.has(entry.audio):
		_lengths_s[entry.audio] = entry.text.length() / VoicePlayer.LETTERS_PER_S
		if ResourceLoader.exists(entry.audio):
			_lengths_s[entry.audio] = (load(entry.audio) as AudioStream).get_length()
	return _lengths_s[entry.audio]


# What the others tell


func _on_bell_rang(duration: float) -> void:
	_rings += 1
	_bell_left_s = duration
	_since_ring_s = 0.0
	if _speaks_of != null and _speaks_of.name in SHOUTS:
		# VoicePlayer would go on with it after the ring.
		_fall_silent()


## With the drought the rhythm of the bell begins anew.
func _on_water_state_changed(state: WaterSystem.State) -> void:
	if state == WaterSystem.State.DROUGHT:
		_since_ring_s = 0.0


func _on_fact_learned(fact: StringName) -> void:
	if FIRST_TALKS.has(fact):
		_happens(FIRST_TALKS[fact])
	elif String(fact).ends_with(HIDES_TUNNELS):
		var said: int = _moments[&"hide"].lines.filter(QuestState.has_heard).size()
		var hiding: int = QuestState.get_facts().filter(func(known: StringName) -> bool:
				return String(known).ends_with(HIDES_TUNNELS)).size()
		if said < HIDDEN_BY.size() and hiding >= HIDDEN_BY[said]:
			_happens(&"hide")


## She is somewhere else now, and nothing of what was before is worth a word.
func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_fall_silent()
	for moment: Moment in _moments.values():
		moment.left_s = 0.0
		moment.lasted_s = 0.0
		moment.is_noted = false
	_zone = 0
	_on_walkway_s = -1.0
	_quiet_s = 0.0
	_idle_s = 0.0
	_was_at_fork.clear()
	if not _is_loading:
		_happens(&"again")
	_is_loading = false


## The blow that sends her back to the checkpoint is not answered: then she is not active any more. A
## load that falls on her has nobody whom she could scold.
func _on_was_hit(from: Vector3) -> void:
	if not _target.is_active:
		return
	var nearest: Enemy = null
	for node: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var enemy: Enemy = node as Enemy
		if enemy.global_position.distance_to(from) > STRIKES_FROM_M:
			continue
		if nearest == null or enemy.global_position.distance_to(from) < nearest.global_position.distance_to(from):
			nearest = enemy
	_was_bitten = _was_bitten or nearest is Feeler
	if nearest != null:
		_happens(&"bitten" if nearest is Feeler else &"struck")


func _on_used(thing: Interactable) -> void:
	if thing.gives == &"matches":
		_happens(&"matches")
	elif thing.gives == &"dry_gun" and _gun_was_damp:
		_happens(&"stove")


func _on_weapon_sounded(sound: StringName) -> void:
	match sound:
		&"harpoon_wall":
			_happens(&"miss")
		&"gun_misfire":
			_happens(&"misfire")
		&"gun_empty":
			_happens(&"empty")
