class_name Balance
extends Resource
## Every gameplay number of the game. The values are in data/balance.tres and are
## described in specification/Design.md, section "Balance values".

@export_group("Water")
@export var water_level_drought_m: float
@export var water_level_working_m: float
@export var water_level_surge_m: float
@export var water_transition_s: float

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
