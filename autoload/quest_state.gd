extends Node
## What has happened in the level so far: the stage of the story, the choice, the last
## checkpoint, what the player knows, and the clock of the bell that Ostap rings. It also writes
## and reads the saved game.
##
## The five stages follow one another. Stages 2 and 4 begin at a checkpoint on the way, stages 3
## and 5 with an event that Story decides about. Each beginning is the checkpoint to which a
## failure leads back. A long stage has more of them on the way, its steps.
##
## In stage 5 the dam has cracked, and the player has choice_time_s to ring the bell or to open the
## old sluice. Whoever does one of them cannot do the other any more.

## The bell begins to ring and drowns out everything for "duration" seconds.
signal bell_rang(duration: float)
## The player has come to a new checkpoint, at the beginning of a stage from 1 to 5 or on the way
## through it.
signal checkpoint_reached(stage: int)
## A stage of the story begins. Stage 5 begins anew after a failure before the choice: then the
## dam cracks once more.
signal stage_changed(stage: int)
## After a failure, or in a loaded game, everything goes back to the last checkpoint. The water
## already stands there as it did then. The player goes to the place, the enemies go back to
## where they began. What the choice has changed stays: ask get_choice().
signal checkpoint_restored(stage: int, place: Transform3D)
## The player has learned something. The names of the facts are in data/talks.json.
signal fact_learned(fact: StringName)
## TRUTH or SILENCE.
signal choice_made(choice: StringName)
## The time for the choice is over. The player fails.
signal choice_missed
## A new game opens with the introduction, which tells what this place is. It has a camera of its
## own: until intro_ended nothing in the level waits for the player or speaks to her.
signal intro_began
signal intro_ended
## The player has seen what her choice has changed, and the final shot begins.
signal level_ended(choice: StringName)
## The game is being saved. Whoever keeps something that the file holds writes it into "save"
## before returning.
signal saving(save: SaveGame)
## A saved game goes on. Whoever keeps something that the file holds takes it out of "save".
## Comes right before checkpoint_restored.
signal loaded(save: SaveGame)

const BALANCE: Balance = preload("res://data/balance.tres")
const SAVE_FILE: String = "user://save.json"
## She has rung the bell and told the truth, or has opened the old sluice without a word.
const TRUTH: StringName = &"truth"
const SILENCE: StringName = &"silence"
## What she knows from then on, for the conditions of lines and talks.
const CHOICE_FACTS: Dictionary[StringName, StringName] = {
	TRUTH: &"bell_was_rung", SILENCE: &"gates_were_closed",
}
const LAST_STAGE: int = 5
## Ostap rings at his set interval in these stages.
const BELL_STAGES: Array[int] = [3, 4]
## The water to which a failure leads back. Stages 3 and 5 begin with an event, whatever the water
## does then, and the place of stage 4 is dry only in a drought. The others begin with the water
## that stands there. After the choice it is the surge.
const WATER_AT_BEGINNING: Dictionary[int, WaterSystem.State] = {
	3: WaterSystem.State.DROUGHT, 4: WaterSystem.State.DROUGHT, 5: WaterSystem.State.DROUGHT,
}

## Where the game is saved. Empty: it is not saved. The app sets it when it starts, so tests and
## tools leave the game of the player alone.
var save_file: String = ""

var _stage: int = 1
## The last checkpoint on the way through the stage, or 0 for its beginning.
var _step: int = 0
var _place: Transform3D = Transform3D.IDENTITY
var _water: WaterSystem.State = WaterSystem.State.WORKING
var _choice: StringName = &""
var _choice_left_s: float = 0.0
## She is at work on a choice that takes a while.
var _is_choosing: bool = false
var _rings_left: int = 0
var _until_next_ring_s: float = 0.0
var _is_ended: bool = false
## A new game has been prepared, and its introduction has not begun yet.
var _intro_is_due: bool = false
var _is_in_intro: bool = false
var _played_s: float = 0.0
var _until_ring_s: float = BALANCE.bell_interval_s
## What the player knows. A failure does not take it away.
var _facts: Array[StringName] = []
var _lines_heard: Array[StringName] = []
## Where the stages begin, from the checkpoints of the level.
var _places: Dictionary[int, Transform3D] = {}
## The checkpoints on the way through a stage, by stage and step.
var _places_on_the_way: Dictionary[Vector2i, Transform3D] = {}
## Where the last stage goes on after each choice.
var _places_after_choice: Dictionary[StringName, Transform3D] = {}
## The saved game that goes on when the level begins.
var _to_load: SaveGame
## The water is being put back after a failure, and the player is still where she failed.
var _is_restoring: bool = false


func _ready() -> void:
	WaterSystem.water_state_changed.connect(_on_water_state_changed)


## The clocks of the level wait for the end of the introduction.
func _physics_process(delta: float) -> void:
	if _is_in_intro:
		return
	_played_s += delta
	_go_on_ringing(delta)
	_go_on_choosing(delta)


# The level


## The level begins: everything from before is forgotten, or a saved game goes on. The player
## calls this when she is ready, after all checkpoints. Stage 1 begins without stage_changed.
func start_level(place: Transform3D) -> void:
	var save: SaveGame = _to_load
	_forget()
	set_place(1, place)
	set_checkpoint(1, place)
	if save != null:
		_go_on_with(save)
	else:
		save_game()


## The stage of the story.
func get_stage() -> int:
	return _stage


## Seconds since the level began, without pauses.
func get_played_s() -> float:
	return _played_s


## Checkpoints say where their stage begins, before the level starts.
func set_place(stage: int, place: Transform3D) -> void:
	_places[stage] = place


## The same for a checkpoint on the way through a stage. Its steps are counted from 1.
func set_place_on_the_way(stage: int, step: int, place: Transform3D) -> void:
	_places_on_the_way[Vector2i(stage, step)] = place


## From this choice on a failure leads back to here, and a saved game goes on here: the place of the last
## stage is under water then, and each choice has a way out of its own.
func set_place_after_choice(choice: StringName, place: Transform3D) -> void:
	_places_after_choice[choice] = place


## Called by the checkpoints of the level. One from an earlier stage, or the same one again,
## does not count, so nobody can heal by walking to and fro. Checkpoints call this only while
## the water stands still, because its state is kept together with the place.
func reach_checkpoint(stage: int, place: Transform3D) -> void:
	if stage <= _stage or stage > LAST_STAGE or _is_restoring:
		return
	set_checkpoint(stage, place)
	_water = WATER_AT_BEGINNING.get(stage, _water)
	checkpoint_reached.emit(stage)
	# Whoever has heard of it may have begun the next stage already.
	if _stage == stage:
		_begin_stage()
	save_game()


## Called by the checkpoints on the way through a stage. It counts only in its own stage, and not
## after a later one. The water is the one with which the stage has begun.
func reach_checkpoint_on_the_way(stage: int, step: int, place: Transform3D) -> void:
	if stage != _stage or step <= _step or not _choice.is_empty() or _is_restoring:
		return
	_step = step
	_place = place
	checkpoint_reached.emit(stage)
	save_game()


## A stage begins with an event of the story, wherever the player is. If no checkpoint has told
## its place, a failure leads back to where the stage before it began.
func begin_stage(stage: int) -> void:
	reach_checkpoint(stage, _places.get(stage, _place))


## Makes this the place to return to, whatever the stage was. For the start and debug keys.
func set_checkpoint(stage: int, place: Transform3D) -> void:
	_stage = stage
	_step = 0
	_place = place
	_water = WaterSystem.get_state()
	if stage != LAST_STAGE:
		# Otherwise she would be too late for a choice that is not there any more.
		_choice_left_s = 0.0


## The player has failed: &"hits", &"drowned" or &"too_late", or she wants to go back herself:
## &"restart". Sends everybody back to the last checkpoint. Nothing leads back from the final shot.
func report_failure(_cause: StringName) -> void:
	if not _is_ended and not _is_restoring:
		_put_back()


## She has seen enough of what her choice has changed. Called by Story.
func end_level() -> void:
	if _choice.is_empty() or _is_ended:
		return
	_is_ended = true
	level_ended.emit(_choice)


func is_ended() -> bool:
	return _is_ended


## The scene of the introduction asks this once when the level begins, after start_level. True if a
## new game has been prepared with it: then the introduction begins now, and end_intro has to follow. A
## saved game, a test or a tool that opens the level goes on without it.
func begin_intro() -> bool:
	if not _intro_is_due:
		return false
	_intro_is_due = false
	_is_in_intro = true
	intro_began.emit()
	return true


func end_intro() -> void:
	if not _is_in_intro:
		return
	_is_in_intro = false
	intro_ended.emit()


func is_in_intro() -> bool:
	return _is_in_intro


func _begin_stage() -> void:
	if _stage == LAST_STAGE and _choice.is_empty():
		_choice_left_s = BALANCE.choice_time_s
	stage_changed.emit(_stage)


func _put_back() -> void:
	# Before the water, so that nobody can choose in answer to it.
	_choice_left_s = 0.0
	_is_choosing = false
	_rings_left = 0
	_put_water_back(_water)
	checkpoint_restored.emit(_stage, _place)
	# Whoever has heard of it may have begun the last stage already.
	if _stage == LAST_STAGE and _choice.is_empty() and _choice_left_s <= 0.0:
		_begin_stage()


## The water stands still from here on, and a checkpoint in which she has failed would take her
## for somebody who has reached it.
func _put_water_back(state: WaterSystem.State) -> void:
	_is_restoring = true
	WaterSystem.set_state_immediately(state)
	_is_restoring = false


## Everything is as before the first game. The places belong to the level and are there before
## it starts, so they stay.
func _forget() -> void:
	_to_load = null
	_stage = 1
	_step = 0
	_place = Transform3D.IDENTITY
	_water = WaterSystem.State.WORKING
	_choice = &""
	_choice_left_s = 0.0
	_is_choosing = false
	_rings_left = 0
	_is_ended = false
	_is_in_intro = false
	_played_s = 0.0
	_until_ring_s = BALANCE.bell_interval_s
	_facts.clear()
	_lines_heard.clear()


# The choice


## The player rings the bell (TRUTH) or has opened the old sluice (SILENCE). False if she cannot any
## more, or not yet.
func choose(choice: StringName) -> bool:
	if not can_choose() or not CHOICE_FACTS.has(choice):
		return false
	_choice = choice
	_choice_left_s = 0.0
	_is_choosing = false
	# From here on the surge is there, whatever happens to her.
	_water = WaterSystem.State.SURGE
	_place = _places_after_choice.get(choice, _place)
	learn(CHOICE_FACTS[choice])
	if choice == TRUTH:
		_rings_left = BALANCE.truth_rings
		_until_next_ring_s = 0.0
	choice_made.emit(choice)
	save_game()
	return true


## Whether the dam has cracked and she has done neither yet.
func can_choose() -> bool:
	return _stage == LAST_STAGE and _choice.is_empty() and _choice_left_s > 0.0


## Her choice takes a while, and she is at work on it or lets go of it. The time does not run out under
## her hands: whoever has begun in time can finish, and it is over as soon as she lets go.
func keep_choosing(is_at_work: bool) -> void:
	_is_choosing = is_at_work and can_choose()


## Whether she is at work on her choice now.
func is_choosing() -> bool:
	return _is_choosing


## TRUTH, SILENCE, or empty before the choice.
func get_choice() -> StringName:
	return _choice


## Seconds that are left for the choice, or 0.
func get_choice_left_s() -> float:
	return _choice_left_s


func _go_on_choosing(delta: float) -> void:
	if _choice_left_s <= 0.0:
		return
	_choice_left_s -= delta
	if _is_choosing:
		_choice_left_s = maxf(_choice_left_s, delta)
	if _choice_left_s <= 0.0:
		_choice_left_s = 0.0
		choice_missed.emit()


# The bell


## The bell rings now, in any water state. The rhythm of the drought goes on as if it had not.
func ring_bell() -> void:
	bell_rang.emit(BALANCE.bell_mask_s)


## Nobody is at the cable now. The rhythm of the drought begins anew when this was last called.
func hold_bell() -> void:
	_until_ring_s = BALANCE.bell_interval_s


## A ring that sounds goes on to its end, but no other one follows it: somebody has something to say to her.
func end_ringing() -> void:
	_rings_left = 0


func _go_on_ringing(delta: float) -> void:
	if _rings_left > 0:
		_until_next_ring_s -= delta
		if _until_next_ring_s <= 0.0:
			_until_next_ring_s += BALANCE.bell_mask_s + BALANCE.truth_ring_pause_s
			_rings_left -= 1
			ring_bell()
		return
	if WaterSystem.get_state() != WaterSystem.State.DROUGHT and not _stage in BELL_STAGES:
		return
	_until_ring_s -= delta
	if _until_ring_s <= 0.0:
		_until_ring_s += BALANCE.bell_interval_s
		ring_bell()


## The rhythm begins anew with every drought.
func _on_water_state_changed(state: WaterSystem.State) -> void:
	if state == WaterSystem.State.DROUGHT:
		_until_ring_s = BALANCE.bell_interval_s


# What she knows


## The player knows this from now on. Learning it again changes nothing.
func learn(fact: StringName) -> void:
	if not knows(fact):
		_facts.append(fact)
		fact_learned.emit(fact)


func knows(fact: StringName) -> bool:
	return fact in _facts


func get_facts() -> Array[StringName]:
	return _facts.duplicate()


## VoicePlayer calls this when a line begins.
func hear(line: StringName) -> void:
	if not has_heard(line):
		_lines_heard.append(line)


func has_heard(line: StringName) -> bool:
	return line in _lines_heard


# The saved game


func has_save() -> bool:
	return not save_file.is_empty() and FileAccess.file_exists(save_file)


## Prepares a new game: the level that is loaded next begins from the beginning.
func prepare_new_game(with_intro: bool = false) -> void:
	_prepare(WaterSystem.State.WORKING)
	_intro_is_due = with_intro


## Prepares the saved game: the level that is loaded next goes on with it. False if the file is
## missing or broken.
func prepare_saved_game() -> bool:
	var save: SaveGame = SaveGame.read_from(save_file) if has_save() else null
	if save == null:
		_to_load = null
		return false
	_prepare(_water_of(save))
	_to_load = save
	return true


## If it fails, the game that was saved before stays.
func save_game() -> void:
	if save_file.is_empty():
		return
	var save: SaveGame = SaveGame.new()
	save.stage = _stage
	save.step = _step
	save.water = _water
	save.choice = _choice
	save.facts_known = _facts.duplicate()
	save.lines_heard = _lines_heard.duplicate()
	save.played_s = _played_s
	saving.emit(save)
	if not save.write_to(save_file):
		push_warning("QuestState: cannot save to %s" % save_file)


## The game has been played to the end, or the file is broken.
func delete_save() -> void:
	if not save_file.is_empty():
		SaveGame.delete(save_file)


## The parts of the level ask for the stage, the choice and the water as soon as they are there,
## before the level starts. So nothing of another game may be left by then.
func _prepare(water: WaterSystem.State) -> void:
	_forget()
	_intro_is_due = false
	_places.clear()
	_places_on_the_way.clear()
	_places_after_choice.clear()
	_put_water_back(water)


## The water to begin with. The file counts only where the stage leaves it open, so a file that
## somebody has changed cannot drown her again and again.
func _water_of(save: SaveGame) -> WaterSystem.State:
	if not save.choice.is_empty():
		return WaterSystem.State.SURGE
	return WATER_AT_BEGINNING.get(save.stage, save.water)


func _go_on_with(save: SaveGame) -> void:
	_stage = save.stage
	_place = _places.get(save.stage, _place)
	var on_the_way: Vector2i = Vector2i(save.stage, save.step)
	if _places_on_the_way.has(on_the_way):
		_step = save.step
		_place = _places_on_the_way[on_the_way]
	_choice = save.choice
	# The file names the choice and no place, so a game that was saved with other places goes on too.
	_place = _places_after_choice.get(_choice, _place)
	_water = _water_of(save)
	_facts = save.facts_known.duplicate()
	_lines_heard = save.lines_heard.duplicate()
	_played_s = save.played_s
	loaded.emit(save)
	_put_back()
