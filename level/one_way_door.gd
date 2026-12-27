class_name OneWayDoor
extends Node3D
## A sliding door that can be opened only from the -z side of this node. Once open, it stays
## open and lets everybody pass both ways, also in a loaded game. The level has one such door.
## The origin is the middle of the threshold.
##
## On the +z side the leaf hangs before the wall, and old boards are nailed all over it, which reach
## beyond the doorway on every side. They slide away with it. There is no handle and no light there.
## Whoever comes near and looks at the boards only reads that it is barred from the inside; nothing that
## the player has opens it from there. What is solid around the boards stops a look between the wall and
## them, which would find what opens the door: the boards that stay beside them, the stone frame of
## the doorway, the beam over it all, the timbers below the boards on both sides of the landing, and
## the batten on the back of the boards at their right edge.
##
## The model of the leaf slides with it. Its bolt and its bar are drawn back while it starts to
## move. Light of the hall comes in where a chink of the leaf crosses a joint between the boards, and
## falls on the threshold: as bright as the lamp behind the door is just then.

## The leaf is out of the way.
signal opened

const BALANCE: Balance = preload("res://data/balance.tres")
## The lamps on the current of the water wheel, without the lantern of Hnat, which is nearer after the silence.
const LAMP_GROUP: StringName = &"wheel_lamps"

## How far the leaf slides along +x: so far that nothing of its boards stays in the way.
@export var slide_m: float = 1.7
## How long the bolt and the bar take, how far the bolt goes and how far the bar turns up.
@export var unlock_s: float = 0.22
@export var bolt_m: float = 0.13
@export var bar_degrees: float = 26.0
## Strength of the glow for a lamp whose light has the brightness 1. An ordinary lamp in the
## working state has about a quarter of that.
@export var glow_per_light: float = 4.0

var slide_s: float = BALANCE.door_open_s

var _sliding: bool = false
var _open: bool = false
var _lamp: OmniLight3D
## Drawn on the chinks and on the threshold. Nothing else uses it, so its strength is set here.
var _glow: StandardMaterial3D = preload("res://materials/zone_7_glow.tres")

@onready var _leaf: Block = $Leaf
@onready var _way: RouteLink = $Way
@onready var _inside: Interactable = $Leaf/OpenFromInside
@onready var _outside: Interactable = $Leaf/ShutFromOutside
@onready var _bolt: Node3D = $Leaf/Model/Door/Bolt
@onready var _bar: Node3D = $Leaf/Model/Door/Bar


func _ready() -> void:
	_inside.used.connect(func(_user: Node3D) -> void: open())
	QuestState.saving.connect(_on_saving)
	QuestState.loaded.connect(_on_loaded)
	for mesh: Node in $Leaf/Model.find_children("*", "MeshInstance3D", true, false):
		MaterialLibrary.let_move(mesh as MeshInstance3D)


func _process(_delta: float) -> void:
	if _lamp == null:
		_lamp = _find_lamp()
	if _lamp != null:
		var strength: float = _lamp.light_color.srgb_to_linear().get_luminance() * glow_per_light if _lamp.visible else 0.0
		_glow.albedo_color = Color(strength, strength, strength).linear_to_srgb()


func open() -> void:
	if _sliding or _open:
		return
	_begin_to_open()
	var slide: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	slide.set_trans(Tween.TRANS_SINE)
	slide.tween_property(_leaf, "position:x", _leaf.position.x + slide_m, slide_s)
	slide.tween_callback(_finish)
	var unlock: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	unlock.tween_property(_bolt, "position:x", _bolt.position.x + bolt_m, unlock_s)
	unlock.tween_property(_bar, "rotation:z", -deg_to_rad(bar_degrees), unlock_s)


## True once the leaf is out of the way.
func is_open() -> bool:
	return _open


func _begin_to_open() -> void:
	_sliding = true
	_inside.enabled = false
	_outside.enabled = false


func _finish() -> void:
	_sliding = false
	_open = true
	_way.one_way = false
	opened.emit()


## The lamp of the hall that is nearest to the door. LightGrid makes the lamps when the level starts.
func _find_lamp() -> OmniLight3D:
	var nearest: OmniLight3D = null
	for node: Node in get_tree().get_nodes_in_group(LAMP_GROUP):
		var lamp: OmniLight3D = node as OmniLight3D
		if lamp != null and to_local(lamp.global_position).z > 0.0 and (nearest == null or
				global_position.distance_squared_to(lamp.global_position) < global_position.distance_squared_to(nearest.global_position)):
			nearest = lamp
	return nearest


## A door that has begun to open cannot be stopped any more.
func _on_saving(save: SaveGame) -> void:
	save.door_is_open = _sliding or _open


func _on_loaded(save: SaveGame) -> void:
	if not save.door_is_open or _sliding or _open:
		return
	_begin_to_open()
	_leaf.position.x += slide_m
	_leaf.reset_physics_interpolation()
	_bolt.position.x += bolt_m
	_bar.rotation.z = -deg_to_rad(bar_degrees)
	_finish()
