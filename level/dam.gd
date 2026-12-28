class_name Dam
extends Node3D
## The dam of the Masons at the end of the sluice hall. When stage 5 begins it cracks: the stones
## at the top move and fall into the channel before it, and the water comes through in a wide jet.
## The stones and the jet are in the coordinates of the level.
##
## The pressure behind the dam goes down while the level before it rises. Once that stands, only a thin
## stream runs over the lower edge of the hole, about as much as leaves through the overflow. After the
## choice the hole tears further open, and the jet is stronger than before, until the flood of the hall
## has covered it.
##
## After a failure before the choice the dam is whole again, and stage_changed cracks it once
## more. With a choice in a loaded game it is torn open at once.

## The hole tears further open: right after the bell, or some seconds after the old sluice has been opened.
signal tore_open

## What moves, by its name: when it begins, how long it takes, how far it goes and how far it turns
## around the way across the channel, in degrees. Two stones only shift. The others and two
## fragments fall onto the bed, well before the gangway. They hit the water of the drought when the
## sound dam_crack lets them: after 1.12, 1.55, 2.02 and 2.38 s.
const MOVES: Dictionary[String, Array] = {
	"Stone4": [0.2, 0.5, Vector3(0.0, -0.05, 0.25), 4.0],
	"Stone5": [0.6, 0.5, Vector3(0.0, -0.08, 0.3), 6.0],
	"Stone6": [0.24, 1.0, Vector3(0.0, -4.95, 2.6), 100.0],
	"Stone7": [0.7, 1.04, Vector3(0.0, -5.3, 2.7), 90.0],
	"Fragment1": [1.21, 0.95, Vector3(0.0, -4.25, 3.0), 170.0],
	"Fragment2": [1.58, 0.94, Vector3(0.0, -4.05, 2.9), 140.0],
}
## The same for the two stones that have only shifted before, once the hole tears further open, from
## where they lie then.
const TEARS: Dictionary[String, Array] = {
	"Stone4": [0.0, 1.1, Vector3(-0.25, -1.3, 0.85), 34.0],
	"Stone5": [0.25, 1.1, Vector3(0.3, -1.2, 0.75), 28.0],
}
const TEAR_S: float = 1.4
## The jet begins with the first stone that falls, and has its full size so much later.
const JET_BEGINS_S: float = 0.5
const JET_GROWS_S: float = 1.4
const CRACK_S: float = 2.6
const CRACK_SOUND: StringName = &"dam_crack"
const BALANCE: Balance = preload("res://data/balance.tres")
const PARTS: PackedScene = preload("res://models/sluice_works_dam.glb")
## The torn brickwork behind the stones, which the model keeps apart from them.
const HOLE: String = "Hole"
## Some stones have brickwork of their own in the model, under their name with this ending.
const BRICKS: String = "Bricks"

@export_group("Jet")
## The hole that the stones at the top leave: its middle, half its width and its height. The
## torn brickwork around it lies there from the crack on, behind the stones that still move.
@export var hole: Vector3 = Vector3(0.0, 3.55, -101.4)
@export var hole_half_width_m: float = 2.3
@export var hole_height_m: float = 1.2
## How fast the water leaves the hole, and down to which height the jet is made: the bed.
@export var jet_m_s: float = 4.0
@export var jet_ends_y: float = -2.6
## How fast the streaks of the jet and of the foam run.
@export var streaks_m_s: float = 5.5
@export var foam_m_s: float = 1.3
## Half the width and the depth of the foam, and how high it boils up.
@export var foam_half: Vector2 = Vector2(2.75, 1.25)
@export var foam_ridge_m: float = 0.32
@export_group("Rest of the jet")
## Compared with the whole jet: how wide it is. How fast it leaves the hole, how large the foam is, and
## how much less of the noise is heard.
@export var rest_width: float = 0.72
@export var rest_m_s: float = 1.3
@export var rest_foam: float = 0.42
@export var rest_quieter_db: float = 11.0
@export_group("Torn open")
## The jet of the wider hole, compared with the first one, and how far below that its middle lies.
@export var torn_jet: Vector3 = Vector3(1.16, 1.5, 1.22)
@export var torn_lower_m: float = 0.28
@export var torn_foam: float = 1.2
@export var torn_louder_db: float = 2.0
## The sound of the crack is deeper this time.
@export var tear_pitch: float = 0.82
## The surface is at rest again once the water stands so far above the middle of the hole, and so much
## less is heard then.
@export var calm_above_m: float = 1.5
@export var covered_quieter_db: float = 13.0

## Seconds since the crack, or less than zero while the dam is whole.
var _since_crack_s: float = -1.0
## Seconds since the choice, or less than zero before it, and since the hole has torn further open.
var _since_choice_s: float = -1.0
var _since_tear_s: float = -1.0
## How much of the pressure behind the dam is gone, from 0 to 1.
var _spent: float = 0.0
## Seconds that the jet has been drawn, and how far its water and that of the foam have run.
var _runs_s: float = 0.0
var _streaks_m: float = 0.0
var _foam_m: float = 0.0
## Where everything that moves lies in the whole dam.
var _whole: Dictionary[String, Transform3D] = {}
var _torn: MeshInstance3D

@onready var _jet: MeshInstance3D = $Jet
## The white water where the jet meets the surface, with the drops and the mist over it.
@onready var _foam: MeshInstance3D = $Foam
@onready var _drops: MultiMeshInstance3D = $Foam/Drops
@onready var _mist: MultiMeshInstance3D = $Foam/Mist
@onready var _streaks: ShaderMaterial = _jet.material_override
@onready var _boiling: ShaderMaterial = _foam.material_override
@onready var _drop_material: ShaderMaterial = _drops.material_override
@onready var _mist_material: ShaderMaterial = _mist.material_override
@onready var _crack_sound: AudioStreamPlayer3D = $CrackSound
@onready var _flood_sound: AudioStreamPlayer3D = $FloodSound
@onready var _flood_db: float = _flood_sound.volume_db
@onready var _mist_strength: float = _mist_material.get_shader_parameter(&"strength")


func _ready() -> void:
	_add_parts()
	for part: String in MOVES:
		_whole[part] = (get_node(part) as Node3D).transform
	_jet.position = hole
	var rest: DamWater.Rest = DamWater.Rest.new(rest_width, BALANCE.dam_jet_left, rest_m_s)
	_jet.mesh = DamWater.make_jet(hole, Vector2(hole_half_width_m, hole_height_m * 0.5), jet_m_s, jet_ends_y, rest)
	_foam.mesh = DamWater.make_foam(foam_half, foam_ridge_m)
	DamWater.scatter_drops(_drops.multimesh, foam_half)
	DamWater.scatter_mist(_mist.multimesh, foam_half)
	_flood_sound.stream = Sounds.of(&"dam_flood")
	Sounds.load_early([CRACK_SOUND])
	WaterSystem.sluice_level_changed.connect(_on_sluice_level_changed)
	QuestState.stage_changed.connect(_on_stage_changed)
	QuestState.choice_made.connect(_on_choice_made)
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _settle())
	QuestState.level_ended.connect(func(_choice: StringName) -> void: _flood_sound.stop())
	_settle()


func is_broken() -> bool:
	return _since_crack_s >= 0.0


## How much of the jet runs: 1 is all that the crack lets through, 0 only the rest of it.
func get_strength() -> float:
	return maxf(1.0 - smoothstep(0.0, 1.0, _spent), _torn_open())


func is_torn_open() -> bool:
	return _since_tear_s >= 0.0


## The stones move. Runs only for the first seconds after the crack, and from the choice until the hole
## has torn further open.
func _physics_process(delta: float) -> void:
	_since_crack_s = minf(_since_crack_s + delta, CRACK_S)
	if _since_choice_s >= 0.0 and not is_torn_open():
		_since_choice_s += delta
		if _since_choice_s >= _tears_after_s():
			_tear_open()
	elif is_torn_open():
		_since_tear_s = minf(_since_tear_s + delta, TEAR_S)
	_place_parts()
	if not _flood_sound.playing and _since_crack_s >= JET_BEGINS_S and _flood_sound.stream != null:
		_flood_sound.play()
	var waits: bool = _since_choice_s >= 0.0 and not is_torn_open()
	if _since_crack_s >= CRACK_S and not waits and (not is_torn_open() or _since_tear_s >= TEAR_S):
		set_physics_process(false)


## The water runs down the jet. Runs only while there is one.
func _process(delta: float) -> void:
	_go_on_emptying(delta)
	var strength: float = get_strength()
	_runs_s += delta * lerpf(0.6, 1.0, strength)
	_streaks_m += delta * streaks_m_s * lerpf(0.45, 1.0, strength)
	_foam_m += delta * foam_m_s * lerpf(0.5, 1.0, strength)
	_streaks.set_shader_parameter(&"flow", _streaks_m)
	_boiling.set_shader_parameter(&"flow", _foam_m)
	_drop_material.set_shader_parameter(&"passed_s", _runs_s)
	_mist_material.set_shader_parameter(&"passed_s", _runs_s)


## The level before the dam rises, and the pressure behind it goes down as much. Once it is gone it does
## not come back, whatever the water does then.
func _go_on_emptying(delta: float) -> void:
	if _spent >= 1.0:
		return
	if WaterSystem.get_state() != WaterSystem.State.SURGE:
		_spent += delta / BALANCE.water_transition_s
	elif WaterSystem.is_moving():
		_spent = maxf(_spent, 1.0 - WaterSystem.get_time_left() / BALANCE.water_transition_s)
	else:
		_spent = 1.0
	_spent = minf(_spent, 1.0)
	_show_strength()


func _torn_open() -> float:
	return smoothstep(0.0, 1.0, _since_tear_s / TEAR_S) if is_torn_open() else 0.0


func _tears_after_s() -> float:
	if QuestState.get_choice() == QuestState.TRUTH:
		return BALANCE.dam_tears_after_truth_s
	return BALANCE.dam_tears_after_silence_s


func _tear_open() -> void:
	_since_tear_s = 0.0
	Sounds.play_at(_crack_sound, CRACK_SOUND)
	_crack_sound.pitch_scale = tear_pitch
	tore_open.emit()


func _on_choice_made(_choice: StringName) -> void:
	_since_choice_s = 0.0
	set_physics_process(true)


func _on_stage_changed(stage: int) -> void:
	if stage != QuestState.LAST_STAGE or not QuestState.get_choice().is_empty():
		return
	_since_crack_s = 0.0
	_spent = 0.0
	_place_parts()
	_flood_sound.stop()
	Sounds.play_at(_crack_sound, CRACK_SOUND)
	_crack_sound.pitch_scale = 1.0
	set_process(true)
	set_physics_process(true)


## Whole, or torn open as the choice has left it, without a movement.
func _settle() -> void:
	var has_chosen: bool = not QuestState.get_choice().is_empty()
	_since_crack_s = CRACK_S if has_chosen else -1.0
	_since_choice_s = -1.0
	_since_tear_s = TEAR_S if has_chosen else -1.0
	_spent = 0.0
	_place_parts()
	_crack_sound.stop()
	if not is_broken():
		_flood_sound.stop()
	elif not _flood_sound.playing and _flood_sound.stream != null:
		_flood_sound.play()
	set_process(is_broken())
	set_physics_process(false)


func _place_parts() -> void:
	for part: String in MOVES:
		var from: Transform3D = _moved(_whole[part], MOVES[part], _since_crack_s)
		if TEARS.has(part) and is_torn_open():
			from = _moved(from, TEARS[part], _since_tear_s)
		var body: Node3D = get_node(part)
		body.transform = from
		# The fragments lie inside the stones before.
		if body is MeshInstance3D:
			body.visible = _since_crack_s > float(MOVES[part][0])
	_torn.visible = is_broken()
	_show_strength()


## Where a stone is so long after it could begin to move, see MOVES.
static func _moved(from: Transform3D, move: Array, passed_s: float) -> Transform3D:
	var share: float = clampf((passed_s - float(move[0])) / float(move[1]), 0.0, 1.0)
	var way: Vector3 = move[2]
	var turned: Basis = Basis(Vector3.RIGHT, deg_to_rad(float(move[3])) * share)
	# It falls as things fall: slowly at first.
	return Transform3D(turned * from.basis, from.origin + Vector3(way.x * share, way.y * share * share, way.z * share))


## The jet grows out of the hole after the crack, gets thinner while the pressure goes down, and is
## larger than before once the hole has torn further open. Foam, drops, mist and noise follow it. The
## flood covers the hole at last, and then they go too.
func _show_strength() -> void:
	var grown: float = smoothstep(0.0, 1.0, clampf((_since_crack_s - JET_BEGINS_S) / JET_GROWS_S, 0.0, 1.0))
	var strength: float = get_strength()
	var torn: float = _torn_open()
	var covered: float = smoothstep(hole.y, hole.y + calm_above_m, WaterSystem.get_sluice_height())
	_jet.visible = grown > 0.0 and covered < 1.0
	_foam.visible = grown > 0.9 and covered < 1.0
	_jet.scale = Vector3.ONE.lerp(torn_jet, torn) * maxf(grown, 0.01)
	_jet.position = hole + Vector3.DOWN * torn_lower_m * torn
	_streaks.set_shader_parameter(&"full", strength)
	_foam.scale = Vector3.ONE * maxf(lerpf(lerpf(rest_foam, 1.0, strength), torn_foam, torn) * (1.0 - covered), 0.01)
	var flies: float = strength * (1.0 - covered)
	_drops.multimesh.visible_instance_count = ceili(DamWater.DROPS * flies)
	_drops.visible = flies > 0.0
	_mist_material.set_shader_parameter(&"strength", _mist_strength * flies)
	_mist.visible = flies > 0.0
	_flood_sound.volume_db = (_flood_db - rest_quieter_db * (1.0 - strength) + torn_louder_db * torn
			- covered_quieter_db * covered)
	_place_foam()


## Where the middle of the jet meets the surface.
func _place_foam() -> void:
	var water_y: float = WaterSystem.get_sluice_height()
	var strength: float = get_strength()
	var torn: float = _torn_open()
	var middle_y: float = lerpf(hole.y - hole_height_m * 0.5 * (1.0 - BALANCE.dam_jet_left), hole.y - torn_lower_m * torn, strength)
	var speed_m_s: float = lerpf(rest_m_s, jet_m_s * lerpf(1.0, torn_jet.z, torn), strength)
	var fall_m: float = maxf(middle_y - water_y, 0.0)
	_foam.position = Vector3(hole.x, water_y, hole.z + speed_m_s * sqrt(2.0 * fall_m / DamWater.GRAVITY_M_S2))


func _on_sluice_level_changed(_height: float) -> void:
	if is_inside_tree() and is_broken():
		_show_strength()


## What is seen of the stones, the hole and the fragments.
func _add_parts() -> void:
	var names: Array[String] = []
	for stone: Node in find_children("Stone*", "StaticBody3D", false):
		names.append(stone.name)
	for part: String in ["Stone4", "Stone6", "Stone7"]:
		names.append(part + BRICKS)
	var parts: Dictionary[String, MeshInstance3D] = SluiceParts.take(PARTS, names, true)
	for part: String in parts:
		# The model has the stones where they lie in the dam.
		parts[part].transform = Transform3D.IDENTITY
		get_node(part.trim_suffix(BRICKS)).add_child(parts[part])
	_torn = SluiceParts.take(PARTS, [HOLE], false)[HOLE]
	add_child(_torn)
	var fragments: Dictionary[String, MeshInstance3D] = SluiceParts.take(PARTS, ["Fragment1", "Fragment2"], true)
	for part: String in fragments:
		var fragment: MeshInstance3D = get_node(part)
		fragment.mesh = fragments[part].mesh
		for surface: int in fragment.mesh.get_surface_count():
			fragment.set_surface_override_material(surface, fragments[part].get_active_material(surface))
		fragments[part].free()
