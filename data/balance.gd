class_name Balance
extends Resource
## Every gameplay number of the game. The values are in data/balance.tres and are
## described in specification/Design.md, section "Balance values".

@export_group("Water")
@export var water_level_drought_m: float
@export var water_level_working_m: float
@export var water_level_surge_m: float
@export var water_transition_s: float

## How far the residents winch the lowest tier up in a surge, and how long it takes.
@export var lowest_tier_lift_m: float
@export var lowest_tier_lift_s: float
## The tier comes down once the falling water is this far below the beams of the resting tier.
@export var lowest_tier_clearance_m: float
## How long the boat takes from one jetty to the other.
@export var ferry_crossing_s: float

## Once the level stands at the surge, so much is left of the jet that comes through the broken dam,
## as a share of its thickness: about as much water as leaves through the overflow.
@export var dam_jet_left: float
## So long after the bell, and so long after the old sluice has been opened, the hole in the dam tears
## further open and takes the gangway with it. After the bell that is so soon that she cannot run back over it.
@export var dam_tears_after_truth_s: float
## So long after the bell the water takes Ostap's hut, and the cable of the bell with it. He has left it by then.
## After the old sluice it goes together with the gangway.
@export var hut_goes_after_truth_s: float
@export var dam_tears_after_silence_s: float
## So long after the old sluice has been opened the vault before the upper walkway comes down.
@export var walkway_falls_after_silence_s: float
## The flood of the sluice hall after the choice: so high it stands so long after it. First it reaches
## the floor of the platform and of Ostap's room, and then its last height below the landing of the stairs.
@export var sluice_flood_deck_m: float
@export var sluice_flood_deck_s: float
@export var sluice_flood_full_m: float
@export var sluice_flood_full_s: float
## It rises no faster than this if the passage out of the hall has held it up.
@export var sluice_flood_m_s: float
## After the bell the whole level fills to the same height. While she is on the upper walkway it rises so fast that
## it stands there before she can be at the door to the hall.
@export var flood_rush_m_s: float
## But not so fast that it comes over the floor of Ostap's hut earlier than this after the bell: he has to get out.
@export var flood_over_deck_from_s: float

## How long the door of the upper walkway and the gate of the footbridge open.
@export var door_open_s: float
## Ostap draws the bolt of his door so long after he has sent her out to look at the dam. Until then he gets up
## and goes to the door.
@export var keeper_door_waits_s: float
## How many blows with the wrench break the thin brickwork at the end of the corridor behind the
## passage.
@export var brickwork_blows: int

@export_group("Movement")
@export var walk_speed_m_s: float
@export var run_speed_m_s: float
@export var crouch_speed_m_s: float
@export var wade_speed_m_s: float
@export var swim_speed_m_s: float
@export var climb_speed_m_s: float
@export var stand_height_m: float
@export var crouch_height_m: float
## Half her width.
@export var body_radius_m: float
## The steepest ground that is walked on.
@export var steepest_slope_deg: float
## The highest step that is walked over.
@export var step_height_m: float
## The highest edge above the water that a swimmer climbs out over.
@export var climb_out_m: float
## Depth from which walking turns into wading, and wading into swimming.
@export var wade_from_m: float
@export var swim_from_m: float
## How fast she comes to her speed on the ground, in the water and, much less, in the air.
@export var walk_acceleration_m_s2: float
@export var swim_acceleration_m_s2: float
@export var fall_acceleration_m_s2: float
## How far the eyes of a swimmer are above the water, and how fast she floats up to it.
@export var swim_eyes_m: float
@export var float_speed_m_s: float
## How strongly water slows a fall: the speed falls to 1/e of itself in 1 / water_drag seconds.
@export var water_drag: float
## How long it takes to climb out of the water, and to step off the rungs at their top.
@export var climb_out_s: float
@export var step_off_rungs_s: float
## A press of the crouch key up to this long keeps her crouched; a longer one only while held.
@export var crouch_tap_s: float
## How far away a thing can be used.
@export var reach_m: float

@export_group("Lamp")
@export var lamp_charge_s: float
## Seconds of light for a second of cranking.
@export var crank_recharge_rate: float
## How often enemies can hear the crank while it turns.
@export var crank_noises_per_s: float

## How long the station lamps burn bright once the water stands at the surge level.
@export var surge_bright_s: float
## The time over which they then go out, one after another.
@export var surge_failing_s: float
## The charge she starts with, so that it runs low in the tunnel.
@export var lamp_start_charge_s: float
## Below this charge the light gets weaker and flickers.
@export var lamp_dims_below_s: float

@export_group("Noise")
@export var crank_noise_radius_m: float
@export var step_noise_radius_m: float
@export var run_noise_radius_m: float
@export var wade_noise_radius_m: float
## A footstep while she walks crouched.
@export var crouch_noise_radius_m: float
## The same through water in which she can stand.
@export var crouch_wade_noise_radius_m: float
## A shot of the harpoon gun.
@export var shot_noise_radius_m: float
## Where a harpoon strikes stone, wood or water, and where it strikes iron.
@export var harpoon_strike_noise_radius_m: float
@export var harpoon_iron_noise_radius_m: float
## A hanging load that comes down.
@export var load_noise_radius_m: float
## The way between two footsteps, and between two sounds of water.
@export var step_length_m: float
@export var run_step_length_m: float
## The way on rungs between two of them.
@export var rung_step_length_m: float
## A fall from this height on is as loud as running.
@export var loud_drop_m: float

@export_group("Bell")
@export var bell_mask_s: float
@export var bell_interval_s: float

@export_group("Weapons")
@export var damp_misfire_chance: float
@export var harpoon_capacity: int
@export var harpoon_reload_s: float
## How long after a flood a stove is lit again.
@export var stove_relight_s: float
## Harpoons at the start, one of them in the gun.
@export var harpoon_start_count: int
## How fast a harpoon flies, and how far.
@export var harpoon_speed_m_s: float
@export var harpoon_range_m: float
## How strongly water slows a harpoon, like water_drag, and at which speed it has stopped.
@export var harpoon_water_drag: float
@export var harpoon_stops_at_m_s: float
## After a misfire, and after the gun has been taken out, she can shoot after this time.
@export var misfire_pause_s: float
@export var gun_draw_s: float
## The gun comes back when both hands have been free for so long.
@export var gun_return_s: float
## How far the wrench reaches, how far beside the middle of the view, how long a blow takes,
## and how long after its beginning it falls.
@export var wrench_reach_m: float
@export var wrench_side_m: float
@export var wrench_swing_s: float
@export var wrench_windup_s: float
## A harpoon that passes the middle of a lamp's glass within half of this breaks it.
@export var lamp_glass_m: float

@export_group("Hits and air")
@export var player_max_hits: int
@export var guard_hits_to_retreat: int
@export var feeler_hits_to_die: int
## How many hits a falling load is for an enemy under it. For the player it is one.
@export var load_hits: int
## Whoever is nearer than this to the middle of the falling load is struck.
@export var load_strikes_within_m: float
## How strongly water slows the load, like water_drag.
@export var load_water_drag: float
@export var air_s: float
## For this long after a hit another one does not count.
@export var hit_pause_s: float
## Her air is full again after this time above the water.
@export var air_recovery_s: float

@export_group("Enemies")
@export var enemy_sense_hz: float
@export var enemy_search_s: float
@export var enemy_lose_s: float
## A searching enemy goes to places this far around the last known one, and stops at each for a
## time between these two.
@export var enemy_search_around_m: float
@export var enemy_look_min_s: float
@export var enemy_look_max_s: float
## An enemy that has noticed something attacks after this time at the earliest.
@export var enemy_notice_s: float
## From the raised arm to the blow, and from the blow to the next step.
@export var enemy_windup_s: float
@export var enemy_recover_s: float
## Speeds of a guard: on the route, searching, and attacking or fleeing.
@export var guard_walk_m_s: float
@export var guard_search_m_s: float
@export var guard_run_m_s: float
## How far the blow of a guard reaches, and how high above or below him. He begins it this much
## nearer than it reaches, so that not every small move saves her.
@export var guard_reach_m: float
@export var guard_reach_up_m: float
@export var guard_spare_reach_m: float
## How wide a guard sees, and how far: a lit lamp, somebody who walks, who moves crouched, and who keeps still.
@export var guard_view_deg: float
## How far up and down he sees from the level.
@export var guard_view_up_down_deg: float
@export var guard_sees_lamp_m: float
@export var guard_sees_walking_m: float
@export var guard_sees_crouching_m: float
@export var guard_sees_still_m: float
## The most that he sees of her in the darkness of a lamp that she has shot out.
@export var guard_sees_in_dark_m: float
## So much light has to be missing from the lamps that she has shot out before a place counts as dark.
## A white lamp of energy 1 gives 1 at a distance of 1 metre.
@export var dark_missing_light: float
## Whoever is slower than this keeps still.
@export var guard_still_m_s: float
## While he searches and attacks he turns his head this far to both sides, once to and fro in
## this time. Where he can go no farther he turns round at this speed as well.
@export var guard_look_deg: float
@export var guard_look_s: float
@export var guard_turn_deg_s: float
## The least distance between the middle of his body and hers, or that of another guard who
## hunts. More than both bodies need.
@export var guard_apart_m: float
## Speeds of a feeler: on the route, searching, and attacking or fleeing.
@export var feeler_swim_m_s: float
@export var feeler_search_m_s: float
@export var feeler_chase_m_s: float
## How far a feeler strikes out of the water, and how high above it somebody is still in reach.
@export var feeler_reach_m: float
@export var feeler_reach_up_m: float
## The least depth of water that it swims in.
@export var feeler_depth_m: float
## Two feelers that hunt keep this far from each other.
@export var feeler_apart_m: float
## So long it stays away after a hit that did not kill it.
@export var feeler_flee_s: float
## No more of them than this hunt her at the same time, in the passage and in the sluice hall, and
## so many live in the level at most.
@export var feelers_hunt_in_passage: int
@export var feelers_hunt_in_sluice: int
@export var feelers_in_level: int
## After a blow in the water a feeler clings to her for so long, and then it bites.
@export var feeler_hold_s: float
## A feeler hears every noise this much farther than its radius, except crouched steps.
@export var feeler_hears_share: float
## How far it throws its body at her in a blow, and how long that takes.
@export var feeler_leap_m: float
@export var feeler_leap_s: float
## It begins the blow this much nearer than leap and reach together, so that a step back saves her.
@export var feeler_spare_reach_m: float
## How far beside the line of its leap somebody is still struck. It holds that line from so long
## before the leap on.
@export var feeler_blow_side_m: float
@export var feeler_aim_ends_s: float
## The same as feeler_reach_up_m in a surge, so that it reaches over the edge of the platform.
@export var feeler_surge_reach_up_m: float
## Between the beginnings of the blows of two feelers there is at least this time.
@export var feeler_strikes_apart_s: float
## When one is hurt, those who hear it keep away from her for so long. They hear it from this far.
@export var feeler_careful_s: float
@export var feeler_careful_m: float
## How far a hit throws it back.
@export var feeler_thrown_back_m: float
## How fast it throws itself out of its water, for how long, and how fast it crawls then.
@export var feeler_burst_m_s: float
@export var feeler_burst_s: float
@export var feeler_crawl_m_s: float
## It turns back after this time, and so far from the place where it left the water.
@export var feeler_crawl_s: float
@export var feeler_crawl_m: float
## The highest ground above the water that it crawls on.
@export var feeler_crawl_up_m: float
## So long it stays in the water before it comes out again.
@export var feeler_rest_s: float
## The one in the drain rears up when she is this near. At first it only shows itself, for so long,
## and hears nothing at the beginning of that. Until then the others hear no farther than this.
@export var feeler_ambush_m: float
@export var feeler_ambush_s: float
@export var feeler_ambush_deaf_s: float

@export_group("Crowd")
@export var crowd_cycle_s: float
## Residents walk at a speed between these two, and in an alarm at the third.
@export var resident_slowest_m_s: float
@export var resident_fastest_m_s: float
@export var resident_hurry_m_s: float
## On a ladder, and on one in an alarm.
@export var resident_climb_m_s: float
@export var resident_hurry_climb_m_s: float
## On steep stairs as a share of the walking speed, and never faster than the second.
@export var resident_stair_share: float
@export var resident_fastest_stair_m_s: float
## Two people who climb one behind the other keep this far apart, and in an alarm this far.
@export var resident_climb_apart_m: float
@export var resident_hurry_climb_apart_m: float
## Whoever sees a weapon or hears the bell turns to it within this time.
@export var crowd_notices_within_s: float
## Within this distance people see bricks fall out of a wall, and they look up there for so long.
@export var fall_seen_m: float
@export var fall_watched_s: float
## Whoever is this near to a drawn weapon falls silent, and backs away until it is this far.
@export var hush_radius_m: float
@export var hush_keeps_m: float
## Everybody who can makes at least this way back.
@export var hush_steps_back_m: float
## So long after the weapon is gone people go back to what they did.
@export var hush_lasts_s: float
## So many people help somebody who falls behind in an alarm.
@export var alarm_helpers: int

@export_group("Talk")
## A rumour is told by somebody this near to the player, and the next one comes after a pause.
@export var rumour_radius_m: float
@export var rumour_shortest_pause_s: float
@export var rumour_longest_pause_s: float
## When the water begins to fall in stage 3 the residents go to a rail that is this near.
@export var water_draws_from_m: float
## The first whisper comes so long after the beginning of the fall, from somebody this near to the
## player.
@export var whisper_first_s: float
@export var whisper_radius_m: float
## The pause after the first whispers and before the last ones. In the middle the next one begins so
## long before the end of the one before.
@export var whisper_pause_s: float
@export var whisper_overlap_s: float
## What is said of water that runs is still said for so long after it has come to a stand.
@export var whisper_holds_s: float
## A conversation ends when the player is farther away than this.
@export var talk_ends_at_m: float
## How far a conversation can be heard, and how far a rumour. The subtitles reach as far.
@export var voice_heard_m: float
@export var rumour_heard_m: float
## The guard of the footbridge speaks first when she is this near. After a wrong answer he asks
## again when her eyes have been this near to the water marks.
@export var guard_greets_at_m: float
@export var water_marks_seen_at_m: float

## Sych calls her when she comes this near for the first time. If she does not come to him, he calls
## once more so long after that, as long as she is not farther away than the last distance.
@export var sych_calls_at_m: float
@export var sych_calls_again_after_s: float
@export var sych_calls_again_at_m: float

@export_group("Signs")
## In another language than Ukrainian the screen tells what a sign of the station means. She reads it from so many
## heights of its letters away, from so far to the side of the straight view, and when she looks past it by no more
## than this.
@export var sign_read_at_letters: float
@export var sign_read_aside_deg: float
@export var sign_looked_at_deg: float
## So much light has to fall on it from the lamps. A white lamp of energy 1 gives 1 to a wall that is 1 metre in
## front of it.
@export var sign_read_light: float

@export_group("Trade")
## What she brings along at the beginning of a new game.
@export var matches_at_start: int
@export var matches_in_tube: int
## A map from the crate of Sych. The ones that Yurchyk hands out cost nothing.
@export var map_price_matches: int
@export var rag_price_matches: int

@export_group("Story")
## On arrival the bell is heard first after this time, and then in this rhythm, until she has
## passed the guard.
@export var arrival_bell_first_s: float
@export var arrival_bell_every_s: float
## In stage 2 the bell rings by itself when she has been in its room for so long.
@export var bell_alone_after_s: float
## A floor of the main hall, or the bell room, counts as visited when she has stood or walked on it for
## so long in all.
@export var floor_counts_after_s: float
## The drought begins so long after she has both heard Hnat's offer and visited all of these floors.
@export var drought_after_floors_s: float
## Counted from the offer alone it begins never earlier than the first time, and at the latest after
## the second one, whatever she has visited. Without the offer it never begins.
@export var drought_earliest_s: float
@export var drought_latest_s: float
## Until she has heard it a resident sends her to him, for the first time so long after the beginning
## of stage 2, and again after every such time.
@export var summons_first_s: float
@export var summons_again_s: float
## Ostap has sent her out to look at the dam. On the gangway it cracks once she has looked toward it for so
## long, and at the latest so long after she has come there, wherever she has gone since. On the gallery above
## his hut the same counts while she is there.
@export var dam_cracks_seen_s: float
@export var dam_cracks_out_there_s: float
## If she goes to neither of them it cracks so long after she has heard of it, as soon as nobody has talked for the
## second time.
@export var dam_cracks_latest_s: float
@export var dam_cracks_after_s: float
## From the crack on she has so long to ring the bell or to open the old sluice.
@export var choice_time_s: float
## So long she holds the key at the wheel of the old sluice until its leaf is up, in three jerks.
## Whoever has begun in time can finish.
@export var old_wheel_turn_s: float
## When she reminds herself for the first and for the second time, counted from the crack.
@export var hurry_first_s: float
@export var hurry_second_s: float
## How often the bell rings, one ring after another, when she has pulled the cable. The cable goes with the hut
## before there could be another one.
@export var truth_rings: int
## Between them it is quiet for so long, so that people can be understood.
@export var truth_ring_pause_s: float
## So long after the truth Ostap leaves his room if he has not said anything, and how fast he
## walks: more slowly than she does, so that she can pass him.
@export var ostap_leaves_after_s: float
@export var ostap_leaves_m_s: float
## The lowest tier breaks away so long after the surge has reached its height.
@export var tier_breaks_after_s: float
## After the silence Ostap calls for help from the flood: so long after the last word, and so much louder than
## people speak.
@export var ostap_calls_pause_s: float
@export var ostap_calls_louder_db: float
## So long after his last call she gives him up.
@export var ostap_given_up_after_s: float
## After the silence Hnat takes her out of the water when she is so near to the place before him. He calls
## her in the meantime, so long after the last word and so much louder than people speak, and calls her back
## when she is so much farther from him than she has been.
@export var rescue_reach_m: float
@export var rescue_call_pause_s: float
@export var rescue_call_louder_db: float
@export var rescue_astray_m: float
## If she has not come to him so long after she has come into the hall, or if she comes no nearer to him for
## so long on the middle tier or higher, she stands beside him after a short dark. After the truth he meets her
## behind the door, and whoever is in the hall and not there stands before him after the second of these times.
@export var rescue_latest_s: float
@export var rescue_from_above_s: float
## He has said everything, and she says nothing for so long. Then the level ends, after either choice.
@export var rescue_silence_s: float

@export_group("Asides")
## The shortest pause before a remark that Myroslava makes to herself, and between two short shouts.
@export var aside_pause_s: float
@export var aside_shout_pause_s: float
## What happens again and again she has a word for only every so many times.
@export var aside_turns_every: int
## She has done nothing for so long.
@export var aside_idle_after_s: float
## The charge of the lamp at which she begins to scold it.
@export var aside_lamp_below_s: float
## The bell has rung so often that she has had enough of it.
@export var aside_bell_rings: int
## The quarrel at the fish cages: how near to one she stands, for how long, and how far she has to
## go away to end it.
@export var quarrel_at_fish_m: float
@export var quarrel_after_s: float
@export var quarrel_ends_at_m: float
