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

## How long a leaf in the sluice hall moves, and how long the door of the upper walkway opens.
@export var gate_move_s: float
@export var door_open_s: float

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
## Zero until phase 2 settles the value.
@export var crank_recharge_rate: float

## How long the station lamps burn bright once the water stands at the surge level.
@export var surge_bright_s: float
## The time over which they then go out, one after another.
@export var surge_failing_s: float

@export_group("Noise")
@export var crank_noise_radius_m: float
@export var step_noise_radius_m: float
@export var run_noise_radius_m: float
@export var wade_noise_radius_m: float

@export_group("Bell")
@export var bell_mask_s: float
@export var bell_interval_s: float

@export_group("Weapons")
@export var damp_misfire_chance: float
@export var harpoon_capacity: int
@export var harpoon_reload_s: float

@export_group("Hits and air")
@export var player_max_hits: int
@export var guard_hits_to_retreat: int
@export var feeler_hits_to_die: int
@export var air_s: float

@export_group("Enemies")
@export var enemy_sense_hz: float
@export var enemy_search_s: float
@export var enemy_lose_s: float

@export_group("Crowd")
@export var crowd_cycle_s: float
