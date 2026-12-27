class_name Overflow
extends Node3D
## An opening in a wall of the sluice hall through which the water leaves when a surge stands above its
## lip. The origin is the middle of the lip on the face of the wall, and the water runs along -Z. The
## walls and the bars are in the model, whose script reads from the scene where the lips are.
##
## Below the lip it is dry: nothing is drawn, nothing is heard and nothing is worked out. How much runs
## follows from the height that WaterSystem reports, so it is right after a failure and in a loaded game
## without being told.

const BALANCE: Balance = preload("res://data/balance.tres")
const RUN_SOUND: StringName = &"overflow"
## Less than this is not heard.
const SILENT: float = 0.02

## Half the width of the opening, and how deep the lip is.
@export var half_width_m: float = 1.3
@export var lip_m: float = 0.5
## Down a drain behind the wall. Otherwise the water goes on at the same height beyond it.
@export var falls: bool = true
## How high above the lip the opening ends. Where the water stands far above that, its surface shows
## nothing of what leaves below. Zero: it is never so high.
@export var top_m: float = 0.0
## How much of the water that an overflow can take comes here.
@export_range(0.0, 1.0) var share: float = 1.0
@export_group("Look")
## How fast the water runs over the lip when all of it comes here.
@export var runs_m_s: float = 1.6
## The streaks on the surface before the opening reach so much farther to both sides for each metre away
## from it. Less where walls stand close beside it.
@export var fan_widens: float = 0.8
## The bars of the model: how far apart, and how far behind the face of the wall.
@export var bar_gap_m: float = 0.2167
@export var bars_at_m: float = 0.13
## The water has to stand so far above the top of the opening until nothing is seen or heard of it.
@export var hides_in_m: float = 1.4

## 0 when dry, 1 when as much runs as the overflow can take.
var _amount: float = 0.0
## How far a leaf before the opening is up, 0 to 1. Without a leaf it is always open.
var _opening: float = 1.0
var _flow_m: float = 0.0
var _loudness_db: float = 0.0

@onready var _sheet: MeshInstance3D = $Sheet
@onready var _mist: MultiMeshInstance3D = $Mist
@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _water: ShaderMaterial = _sheet.material_override
@onready var _mist_water: ShaderMaterial = _mist.material_override
@onready var _mist_strength: float = _mist_water.get_shader_parameter(&"strength")


func _ready() -> void:
	_sheet.mesh = OverflowWater.make_sheet(half_width_m, lip_m, falls, fan_widens)
	_water.set_shader_parameter(&"bar_gap_m", bar_gap_m)
	_water.set_shader_parameter(&"bars_at_m", bars_at_m)
	_loudness_db = _sound.volume_db
	if falls:
		OverflowWater.scatter_mist(_mist.multimesh, half_width_m, lip_m)
		_sound.stream = Sounds.of(RUN_SOUND)
	WaterSystem.sluice_level_changed.connect(func(_height: float) -> void: _follow())
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _follow())
	QuestState.level_ended.connect(func(_choice: StringName) -> void: _sound.stop())
	_follow()


## How much water runs here, from 0 to 1.
func get_amount() -> float:
	return _amount


func is_running() -> bool:
	return _amount > 0.0


## A leaf before the opening lets so much of the water through, from 0 to 1.
func set_opening(opening: float) -> void:
	_opening = opening
	if is_node_ready():
		_follow()


## Runs only while water does.
func _process(delta: float) -> void:
	_flow_m += runs_m_s * lerpf(0.35, 1.0, _amount) * delta
	_water.set_shader_parameter(&"flow", _flow_m)
	_mist_water.set_shader_parameter(&"passed_s", _flow_m / runs_m_s)


func _follow() -> void:
	if not is_inside_tree():
		return
	var above_m: float = WaterSystem.get_height_at(global_position) - global_position.y
	var most_m: float = WaterSystem.level_of(WaterSystem.State.SURGE) - global_position.y
	var was_running: bool = is_running()
	_amount = share * _opening * clampf(above_m / most_m, 0.0, 1.0)
	if top_m > 0.0:
		_amount *= clampf(1.0 - (above_m - top_m) / hides_in_m, 0.0, 1.0)
	if is_running() != was_running or visible != is_running():
		visible = is_running()
		set_process(is_running())
	if not is_running():
		_sound.stop()
		return
	_sheet.position.y = above_m
	_water.set_shader_parameter(&"amount", _amount)
	_mist.visible = falls and _amount > 0.3
	_mist_water.set_shader_parameter(&"strength", _mist_strength * _amount)
	_sound_like(_amount)


func _sound_like(loudness: float) -> void:
	_sound.volume_db = _loudness_db + linear_to_db(maxf(loudness, SILENT))
	if not _sound.playing and _sound.stream != null and loudness > SILENT and not QuestState.is_ended():
		_sound.play()
