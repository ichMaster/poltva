extends GutTest
## Criterion 5.5 in the level itself, with the LightGrid as level/dry_ford.tscn sets it: every lamp
## on the current of the water wheel barely glows in a drought, burns bright in a surge and then
## fails, its light and the glass that is seen around it. No other light can be there unnoticed.
##
## How the lamps get from one state to another is tested in test_light_grid and test_zone_lamps with
## the grid alone. Here the level is loaded once and measured in each state by hand, and the tests
## compare what was measured.

enum Look { WORKING, DROUGHT, SURGE, FAILED, WORKING_AGAIN }

const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const TICK_S: float = 1.0 / 30.0
## Every look is the middle of so much flicker. It is shorter than the bright phase of a surge.
const LOOK_S: float = 4.0
## The hall, and the zones with lamps on the wheel.
const HALL: int = 3
const ZONES_WITH_LAMPS: Array[int] = [2, 3, 4, 5, 6, 7]

## Shares of what a lamp gives in the working state.
const DROUGHT_SHARE: Vector2 = Vector2(0.01, 0.2)
const SURGE_SHARE: float = 1.3
const SURVIVOR_SHARE: Vector2 = Vector2(0.1, 0.5)
const AGAIN_SHARE: float = 0.7
## An oil flame sways by so much, and light from the street by nothing.
const FLAME_SHARE: float = 0.15
## Less is dark. Of the glass a rest may stay that nobody sees.
const DARK_SHARE: float = 0.005

## The lights that do not know the water, each with the reason. All others hang on the wheel.
const FROM_THE_STREET: Dictionary[String, String] = {
	"EntranceTunnel/Lights/GrateLight": "daylight through the grate over the entrance",
	"EntranceTunnel/Lights/MiddleLight": "daylight through the slot in the middle of the tunnel",
	"EntranceTunnel/Lights/GaugeLight": "daylight through the slot over the water marks, which must be read in every state",
}
const OF_OIL: Dictionary[String, String] = {
	"GuardFootbridge/Lights/Lantern": "the oil lantern of the guard at the footbridge, always the same (Design.md, Light)",
	"SluiceHall/Lights/LampWheel": "the lantern at the wheel of the old sluice: one finds the wheel in every water",
	"SluiceHall/Lights/LampSluice": "the lantern beside the sluice, by which its name can be read from the wheel",
	"SluiceHall/Lights/LampBellPull": "the lantern beside the handle of the bell, for the same reason",
	"SluiceHall/Lights/LampWayUp": "the lantern over the ladder out of the channel: whoever comes out of the passage finds the only way up",
	"SluiceHall/Lights/LampStairs": "the lantern beside the first step of the stairs, for the same reason",
	"SluiceHall/Lights/LampBack": "the lantern of the guards in the back passage of the platform",
	"SluiceHall/Lights/LampKeeper": "the lantern of Ostap in his hut; it goes out when the water takes the hut",
	"SluiceHall/Lights/LampDam": "the lantern that Ostap keeps over the dam: one sees from the gallery how it cracks",
	"SluiceHall/Lights/LampKeepers": "the lantern that Ostap keeps in the room of the first keepers",
	"WayBack/Lights/LampNearTower": "the lantern at the beginning of the long tunnel, the only light on the way back: its end is dark",
}
const CARRIED_OR_ON_FIRE: Dictionary[String, String] = {
	"Stoves/Hideout/Fire/Light": "the fire in the stove of the hideout; it goes out when the water reaches it",
	"SluiceHall/Props/KeeperHut/OverRoof": "what comes out of the roof of Ostap's hut of the light of his lantern; it goes out with that",
	"Characters/FootbridgeGuard/Figure/Lantern": "the light of the lantern that the guard holds; its glass belongs to his figure",
	"Characters/Hnat/Figure/Lantern/Light": "the lantern at Hnat's belt, the sign of his office",
	"Characters/Hnat/Beam": "the cone from that lantern with which he looks for her in the water after the silence",
	"Characters/Hnat/OnMarks": "what the same lantern sheds on the wall with the water marks beside him then",
	"Characters/Ostap/Figure/Lantern/Light": "the lantern that Ostap lights when he stays behind; the flood puts it out",
	"Enemies/GuardPassage/Body/Trunk/LanternArm/Lantern/Light": "the lantern that a guard of the Masons carries",
	"Enemies/GuardChannel/Body/Trunk/LanternArm/Lantern/Light": "the lantern that a guard of the Masons carries",
	"Enemies/GuardPlatform/Body/Trunk/LanternArm/Lantern/Light": "the lantern that a guard of the Masons carries",
	"HangingLoads/PassagePool/Lamp": "the small lantern on the rope of a hanging load; it goes out with the load and under water",
	"HangingLoads/SluicePool/Lamp": "the small lantern on the rope of a hanging load; it goes out with the load and under water",
	"HangingLoads/SluiceGates/Lamp": "the small lantern on the rope of a hanging load; it goes out with the load and under water",
	"Ending/Camera/Light": "the weak light at the camera of the final shots, dark until then",
	"Ending/LeftBehind/Glow": "the light on the hat of Ostap in the final shot after the silence, hidden until then",
}

var _level: Node3D
var _grid: LightGrid
## The lamps on the wheel, and the zone of each.
var _lamps: Array[StationLamp] = []
var _zones: Dictionary[StationLamp, int] = {}
var _steady: Array[ZoneLamp] = []
## What each lamp, its glass and each light of a zone that does not hang on the wheel gave.
var _light: Dictionary[Look, Dictionary] = {}
var _glass: Dictionary[Look, Dictionary] = {}
var _steady_light: Dictionary[Look, Dictionary] = {}


func before_all() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_level = LEVEL.instantiate()
	add_child(_level)
	_find_lamps()
	if _grid == null:
		return
	_look(Look.WORKING)
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	_look(Look.DROUGHT)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_look(Look.SURGE)
	_run(BALANCE.surge_bright_s + BALANCE.surge_failing_s + 1.0 - LOOK_S)
	_look(Look.FAILED)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_look(Look.WORKING_AGAIN)


func after_all() -> void:
	_level.free()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


func test_the_hall_and_every_zone_have_lamps_on_the_wheel() -> void:
	assert_not_null(_grid, "the level has a LightGrid")
	var found: Array[int] = []
	for lamp: StationLamp in _lamps:
		if not _zones[lamp] in found:
			found.append(_zones[lamp])
	found.sort()
	assert_eq(found, ZONES_WITH_LAMPS)
	assert_eq(_zones.values().count(HALL), HallLayout.lamp_positions().size(), "lamps in the hall")


# --- Criterion 5.5 -------------------------------------------------------------------------


func test_every_lamp_of_the_level_follows_the_water() -> void:
	_assert_follows_the_water(_light, "light")


func test_the_glass_of_every_lamp_follows_the_water_too() -> void:
	_assert_follows_the_water(_glass, "glass")


func test_every_lamp_of_the_level_fails_in_the_surge_and_comes_back() -> void:
	_assert_fails_and_comes_back(_light, "light")


func test_the_glass_of_a_lamp_that_has_failed_is_dark() -> void:
	_assert_fails_and_comes_back(_glass, "glass")


func _assert_follows_the_water(given: Dictionary[Look, Dictionary], what: String) -> void:
	assert_gte(_lamps.size(), 38)
	var above_the_surge: int = 0
	for lamp: StationLamp in _lamps:
		var normal: float = given[Look.WORKING][lamp]
		assert_gt(normal, 0.1, "%s in the working state: %s" % [what, _name_of(lamp)])
		assert_between(given[Look.DROUGHT][lamp] / normal, DROUGHT_SHARE.x, DROUGHT_SHARE.y,
			"share of the %s that is left in a drought: %s" % [what, _name_of(lamp)])
		if _is_flooded(lamp):
			_assert_dark(given, Look.SURGE, lamp, what)
			continue
		above_the_surge += 1
		assert_gt(given[Look.SURGE][lamp] / normal, SURGE_SHARE,
			"share of the %s in a surge, before the lamps fail: %s" % [what, _name_of(lamp)])
	assert_gt(above_the_surge, 30, "lamps above the surge")


func _assert_fails_and_comes_back(given: Dictionary[Look, Dictionary], what: String) -> void:
	var survivors: int = 0
	for lamp: StationLamp in _lamps:
		var normal: float = given[Look.WORKING][lamp]
		var is_left: bool = given[Look.FAILED][lamp] > normal * DARK_SHARE
		var of_zone: ZoneLamp = lamp.light as ZoneLamp
		# In the hall the grid chooses the survivors, in the other zones each lamp says it itself.
		if of_zone != null:
			assert_eq(is_left, of_zone.survives and not _is_flooded(lamp),
				"%s after the failure: %s" % [what, _name_of(lamp)])
		elif is_left:
			survivors += 1
		if is_left:
			assert_between(given[Look.FAILED][lamp] / normal, SURVIVOR_SHARE.x, SURVIVOR_SHARE.y,
				"share of the %s of a survivor: %s" % [what, _name_of(lamp)])
		assert_gt(given[Look.WORKING_AGAIN][lamp] / normal, AGAIN_SHARE,
			"share of the %s when the water has fallen: %s" % [what, _name_of(lamp)])
	assert_eq(survivors, _grid.survivor_count, "lamps of the hall with some %s left" % what)


func _assert_dark(given: Dictionary[Look, Dictionary], look: Look, lamp: StationLamp, what: String) -> void:
	assert_lte(given[look][lamp] / given[Look.WORKING][lamp], DARK_SHARE,
		"share of the %s under water: %s" % [what, _name_of(lamp)])


# --- The other lights ----------------------------------------------------------------------


func test_every_light_hangs_on_the_wheel_or_stands_in_a_list() -> void:
	var on_wheel: Array[Light3D] = []
	for lamp: StationLamp in _lamps:
		on_wheel.append(lamp.light)
	var others: Array[String] = []
	for light: Light3D in _level.find_children("*", "Light3D", true, false):
		if not light in on_wheel:
			others.append(str(_level.get_path_to(light)))
	var listed: Array[String] = []
	listed.assign(FROM_THE_STREET.keys() + OF_OIL.keys() + CARRIED_OR_ON_FIRE.keys())
	for path: String in others:
		assert_true(path in listed, "%s ignores the water and stands in no list" % path)
	for path: String in listed:
		assert_true(path in others, "%s stands in a list, but is not there or hangs on the wheel" % path)


func test_only_the_listed_lights_of_the_zones_have_another_source() -> void:
	var sources: Dictionary[ZoneLamp.Source, Array] = {
		ZoneLamp.Source.STREET: FROM_THE_STREET.keys(), ZoneLamp.Source.OIL: OF_OIL.keys(),
	}
	var found: Dictionary[ZoneLamp.Source, Array] = {ZoneLamp.Source.STREET: [], ZoneLamp.Source.OIL: []}
	for light: ZoneLamp in _steady:
		found[light.source].append(str(_level.get_path_to(light)))
	for source: ZoneLamp.Source in sources:
		found[source].sort()
		sources[source].sort()
		assert_eq(found[source], sources[source], "lights with the source %s" % ZoneLamp.Source.keys()[source])


func test_the_listed_lights_of_the_zones_are_the_same_in_every_state() -> void:
	assert_eq(_steady.size(), FROM_THE_STREET.size() + OF_OIL.size(), "lights of the zones that do not hang on the wheel")
	for light: ZoneLamp in _steady:
		var normal: float = _steady_light[Look.WORKING][light]
		assert_gt(normal, 0.0, light.name)
		var share: float = FLAME_SHARE if light.source == ZoneLamp.Source.OIL else 0.0001
		for look: Look in _steady_light:
			assert_almost_eq(_steady_light[look][light] / normal, 1.0, share,
				"%s, %s" % [light.name, Look.keys()[look]])


# --- Helpers -------------------------------------------------------------------------------


func _find_lamps() -> void:
	var grids: Array[Node] = _level.find_children("*", "LightGrid", true, false)
	if grids.is_empty():
		return
	_grid = grids[0]
	_grid.set_process(false)
	_lamps.assign(_grid.find_children("*", "StationLamp", true, false))
	for lamp: StationLamp in _lamps:
		_zones[lamp] = HALL
	for zone: Zone in get_tree().get_nodes_in_group(Zone.GROUP):
		for light: ZoneLamp in ZoneLamp.of(zone):
			var driven: Array[StationLamp] = _lamps.filter(func(lamp: StationLamp) -> bool: return lamp.light == light)
			if driven.is_empty():
				_steady.append(light)
			else:
				_zones[driven[0]] = zone.number
	_steady.append_array(ZoneLamp.of(WayBack.of(get_tree())))


func _run(seconds: float) -> void:
	for step: int in roundi(seconds / TICK_S):
		WaterSystem.advance(TICK_S)
		_grid.advance(TICK_S)


## Measures everything in the middle of its flicker.
func _look(look: Look) -> void:
	var light: Dictionary[StationLamp, float] = {}
	var glass: Dictionary[StationLamp, float] = {}
	var steady: Dictionary[ZoneLamp, float] = {}
	var steps: int = roundi(LOOK_S / TICK_S)
	for step: int in steps:
		_run(TICK_S)
		for lamp: StationLamp in _lamps:
			light[lamp] = light.get(lamp, 0.0) + _light_of(lamp.light) / steps
			glass[lamp] = glass.get(lamp, 0.0) + _glow_of(lamp) / steps
		for other: ZoneLamp in _steady:
			steady[other] = steady.get(other, 0.0) + _light_of(other) / steps
	_light[look] = light
	_glass[look] = glass
	_steady_light[look] = steady


## A lamp dims through its colour, see StationLamp.set_brightness().
func _light_of(light: OmniLight3D) -> float:
	return light.light_color.srgb_to_linear().get_luminance() * light.light_energy if light.is_visible_in_tree() else 0.0


## How bright the glass is drawn by itself, whatever shines on it.
func _glow_of(lamp: StationLamp) -> float:
	var glass: MeshInstance3D = lamp.find_child("LampGlass", true, false)
	if not glass.is_visible_in_tree():
		return 0.0
	var material: BaseMaterial3D = glass.get_active_material(0) as BaseMaterial3D
	if material == null or not material.emission_enabled:
		return 0.0
	return material.emission.srgb_to_linear().get_luminance() * material.emission_energy_multiplier


func _is_flooded(lamp: StationLamp) -> bool:
	return lamp.light.global_position.y < BALANCE.water_level_surge_m


func _name_of(lamp: StationLamp) -> String:
	if _zones[lamp] == HALL:
		return "the hall at %.1v" % lamp.global_position
	return "%s in zone %d" % [lamp.light.name, _zones[lamp]]
