class_name Resident
extends RefCounted
## One of the thirty residents: what this person does now, and the body that shows it.
## CrowdDirector moves all of them.

enum Activity { WORK, EAT, TRADE, SLEEP }
## ROUTINE follows the schedule. HUSHED has seen a weapon, is silent and backs away. WATCHING
## looks at the water while the bell rings. LOOKING has seen that the water runs away, and looks
## down at it from the nearest rail. FLEEING goes up from the water, and HELPING goes with somebody
## who falls behind.
enum Mood { ROUTINE, HUSHED, WATCHING, LOOKING, FLEEING, HELPING }
## What a resident in the mood ROUTINE is about: still where they were, on the way, at the place,
## going behind the curtain of the home, asleep there, or coming out again.
enum Step { SETTING_OUT, WALKING, AT_PLACE, GOING_IN, ASLEEP, COMING_OUT }
## The same for the mood LOOKING: has stopped and listens, on the way to the rail, or looks down there
## or, if no rail is near, from where they are.
enum Look { LISTENING, WALKING, STANDING }

var index: int = 0
## The voice of this person's rumours, as Lines.Line.speaker.
var voice: StringName = &"resident_1"
var activity: Activity = Activity.WORK
var mood: Mood = Mood.ROUTINE
## Whether this person is at the place of the activity, or still on the way.
var is_there: bool = false
## Behind the curtain of the home, where nobody is seen.
var is_hidden: bool = false
var figure: Figure
## The player does not walk through this person while it is active. Nobody listens to its blows.
var body: Target
## A rumour is being told or a word is whispered, so this person stands still and moves the hands.
var is_speaking: bool = false
## Somebody answers this person, who stands still and looks at her, but with quiet hands.
var is_listening: bool = false
## A point that the head turns to, for whoever finds a reason: the quarrel, or something that falls. It
## holds for one step, so it is set anew in every step. Only CrowdDirector moves the head.
var sight: Vector3 = Vector3.INF

# Kept by CrowdDirector, which is the only one to read what follows.

var walker: ResidentWalker
## Where the schedule wants this person now. Null until the plan has been read again.
var place: CrowdSchedule.Place
var step: Step = Step.SETTING_OUT
## So long the person goes on with what they did, before they begin with what is new.
var wait_s: float = 0.0
## The way through the curtain: 0 in front of the home, 1 behind it.
var behind_curtain: float = 0.0
## The side of the hall of the home where this person sleeps or slept last: 1 or -1 along x.
var home_side: float = 0.0
## The pace of this person, metres per second.
var pace: float = 1.0
## Whether the walker was told to stop on the way.
var is_halted: bool = false
## What the figure shows while the person stands.
var clip: StringName = &"idle"
## The direction to the water for somebody who stands and looks at it, or zero before that.
var looks_to: Vector3 = Vector3.ZERO
## Where the figure was drawn last.
var shown_at: Vector3 = Vector3.INF
var shown_heading: float = 0.0
## HUSHED: how far from her this person wants to be, and how much longer the fright lasts.
var keeps_m: float = 0.0
var hush_left_s: float = 0.0
## HUSHED: where the next step back leads, and the time until the next one can be looked for.
var step_back_to: Vector3 = Vector3.INF
var next_step_s: float = 0.0
## LOOKING: what they are about, and the place at the rail, or INF.
var look: Look = Look.LISTENING
var rail: Vector3 = Vector3.INF
## LOOKING: how much longer they look, the least that is left of it when the whispers are over, and how
## long they may still be on the way to the rail.
var looks_left_s: float = 0.0
var lingers_s: float = 0.0
var way_left_s: float = 0.0
## LOOKING: the index of the neighbour to whom they lean over, or -1 for the water, and how much longer.
var leans_to: int = -1
var leans_left_s: float = 0.0
## FLEEING and HELPING: the way to a dry place has begun, and the number of that shelter, or -1.
var is_fleeing: bool = false
var shelter: int = -1
## FLEEING: somebody goes along with this person.
var is_helped: bool = false
## HELPING: the index of the one who falls behind, how long the helper may still wait for them,
## how much way was left where the helper stopped for that, and where the last stair or ladder
## ended.
var helps: int = -1
var patience_s: float = 0.0
var halted_at_m: float = 0.0
var climbed_out_at: Vector3 = Vector3.INF


## Whether a rumour can come from here now. Nobody begins one on a ladder or in the curtain.
func can_speak() -> bool:
	return mood == Mood.ROUTINE and not is_hidden and behind_curtain == 0.0 and not is_climbing()


## Whether a whisper can come from here now: somebody who has seen the water run away.
func can_whisper() -> bool:
	return has_seen_water() and not is_speaking and not is_climbing()


## Whether this person has noticed that the water runs away and is silent since then.
func has_seen_water() -> bool:
	return mood == Mood.LOOKING and wait_s == 0.0


func is_climbing() -> bool:
	return walker != null and walker.motion == ResidentWalker.Motion.CLIMBING


func get_position() -> Vector3:
	return figure.global_position
