class_name Dam
extends Node3D
## The dam of the Masons at the end of the sluice hall. When stage 5 begins it cracks: the stones
## at the top move and fall into the channel before it, and the water comes through in a wide jet.
## The stones and the jet are in the coordinates of the level.
##
## After a failure before the choice the dam is whole again, and stage_changed cracks it once
## more. With a choice in a loaded game it is broken at once.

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
## The jet begins with the first stone that falls, and has its full size so much later.
const JET_BEGINS_S: float = 0.5
const JET_GROWS_S: float = 1.4
const CRACK_S: float = 2.6
const CRACK_SOUND: StringName = &"dam_crack"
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

## Seconds since the crack, or less than zero while the dam is whole.
var _since_crack_s: float = -1.0
## Seconds that the jet has been drawn.
var _runs_s: float = 0.0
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


func _ready() -> void:
	_add_parts()
	for part: String in MOVES:
		_whole[part] = (get_node(part) as Node3D).transform
	_jet.position = hole
	_jet.mesh = DamWater.make_jet(hole, Vector2(hole_half_width_m, hole_height_m * 0.5), jet_m_s, jet_ends_y)
	_foam.mesh = DamWater.make_foam(foam_half, foam_ridge_m)
	DamWater.scatter_drops(_drops.multimesh, foam_half)
	DamWater.scatter_mist(_mist.multimesh, foam_half)
	_flood_sound.stream = Sounds.of(&"dam_flood")
	Sounds.load_early([CRACK_SOUND])
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	QuestState.stage_changed.connect(_on_stage_changed)
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _settle())
	QuestState.level_ended.connect(func(_choice: StringName) -> void: _flood_sound.stop())
	_settle()


func is_broken() -> bool:
	return _since_crack_s >= 0.0


## The stones move. Runs only for the first seconds after the crack.
func _physics_process(delta: float) -> void:
	_since_crack_s = minf(_since_crack_s + delta, CRACK_S)
	_place_parts()
	if not _flood_sound.playing and _since_crack_s >= JET_BEGINS_S and _flood_sound.stream != null:
		_flood_sound.play()
	if _since_crack_s >= CRACK_S:
		set_physics_process(false)


## The water runs down the jet. Runs only while there is one.
func _process(delta: float) -> void:
	_runs_s += delta
	_streaks.set_shader_parameter(&"flow", _runs_s * streaks_m_s)
	_boiling.set_shader_parameter(&"flow", _runs_s * foam_m_s)
	_drop_material.set_shader_parameter(&"passed_s", _runs_s)
	_mist_material.set_shader_parameter(&"passed_s", _runs_s)


func _on_stage_changed(stage: int) -> void:
	if stage != QuestState.LAST_STAGE or not QuestState.get_choice().is_empty():
		return
	_since_crack_s = 0.0
	_place_parts()
	_flood_sound.stop()
	Sounds.play_at(_crack_sound, CRACK_SOUND)
	set_process(true)
	set_physics_process(true)


## Whole, or as the crack has left it, without a movement.
func _settle() -> void:
	_since_crack_s = -1.0 if QuestState.get_choice().is_empty() else CRACK_S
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
		var move: Array = MOVES[part]
		var share: float = clampf((_since_crack_s - float(move[0])) / float(move[1]), 0.0, 1.0)
		var way: Vector3 = move[2]
		var from: Transform3D = _whole[part]
		var turned: Basis = Basis(Vector3.RIGHT, deg_to_rad(float(move[3])) * share)
		# It falls as things fall: slowly at first.
		var place: Vector3 = from.origin + Vector3(way.x * share, way.y * share * share, way.z * share)
		var body: Node3D = get_node(part)
		body.transform = Transform3D(turned * from.basis, place)
		# The fragments lie inside the stones before.
		if body is MeshInstance3D:
			body.visible = share > 0.0
	var strength: float = smoothstep(0.0, 1.0, clampf((_since_crack_s - JET_BEGINS_S) / JET_GROWS_S, 0.0, 1.0))
	_torn.visible = is_broken()
	_jet.visible = strength > 0.0
	_foam.visible = strength > 0.9
	# It grows out of the hole.
	_jet.scale = Vector3.ONE * maxf(strength, 0.01)
	_place_foam()


## Where the middle of the jet meets the surface.
func _place_foam() -> void:
	var fall_m: float = maxf(hole.y - WaterSystem.get_height(), 0.0)
	_foam.position = Vector3(hole.x, WaterSystem.get_height(), hole.z + jet_m_s * sqrt(2.0 * fall_m / DamWater.GRAVITY_M_S2))


func _on_water_level_changed(_height: float) -> void:
	if is_inside_tree() and is_broken():
		_place_foam()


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
