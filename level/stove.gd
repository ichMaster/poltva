class_name Stove
extends Node3D
## The fire in a stove, its sound, and the use with E that dries the harpoon gun. The stove
## itself is a model or a block of its zone. The origin is on the floor below its middle, and
## the opening with the fire looks to +z.
##
## The fire is out as soon as the water reaches it. Once the water has gone, the people who live
## there light it again after a while. What is below the node Fire is seen only while it burns:
## embers, flames, their light on the floor and lamps flicker together. The node itself stands at
## the lower edge of the opening.
##
## If the water takes away the room in which the stove stands, the scene of the level joins the signal of
## that room to set_lost().

const BALANCE: Balance = preload("res://data/balance.tres")

@export_group("Look")
## How bright the embers and the flames are, compared with the colours in the model.
@export var glow_energy: float = 1.6
## By which share the fire gets brighter and darker.
@export_range(0.0, 1.0) var flicker_share: float = 0.22
## How long a fire that has just been lit grows.
@export var grow_s: float = 4.0

var _burns: bool = false
var _is_lost: bool = false
var _cold_left_s: float = 0.0
var _strength: float = 1.0
var _flicker_time_s: float = 0.0
## Each stove has its own, because each fire has its own strength.
var _embers: Array[StandardMaterial3D] = []
var _flames: Array[ShaderMaterial] = []
var _lights: Dictionary[Light3D, Color] = {}

@onready var _fire: Node3D = $Fire
@onready var _interactable: Interactable = $Interactable
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	for part: Node in _fire.find_children("*", "MeshInstance3D"):
		_own_materials(part as MeshInstance3D)
	for light: Node in _fire.find_children("*", "Light3D"):
		_lights[light as Light3D] = (light as Light3D).light_color
	_sound.stream = Sounds.of(&"stove")
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	WaterSystem.sluice_level_changed.connect(_on_water_level_changed)
	_settle()


func _process(delta: float) -> void:
	_flicker_time_s += delta
	_strength = move_toward(_strength, 1.0, delta / grow_s)
	# Two waves that never meet in the same way again.
	var wave: float = 0.6 * sin(_flicker_time_s * 2.3) + 0.4 * sin(_flicker_time_s * 5.9)
	_show_strength(_strength * (1.0 + flicker_share * wave))


## Runs only while the stove is cold and the water has gone.
func _physics_process(delta: float) -> void:
	_cold_left_s -= delta
	if _cold_left_s <= 0.0:
		_strength = 0.0
		_set_burning(true)


func is_burning() -> bool:
	return _burns


## A lost stove is not there: it does not burn, is not seen and cannot be used. In a loaded game this comes
## before the stove is ready.
func set_lost(is_lost: bool) -> void:
	_is_lost = is_lost
	visible = not is_lost
	if is_node_ready():
		_settle()


func _own_materials(part: MeshInstance3D) -> void:
	for surface: int in part.get_surface_override_material_count():
		var material: Material = part.get_active_material(surface).duplicate() as Material
		part.set_surface_override_material(surface, material)
		if material is ShaderMaterial:
			_flames.append(material as ShaderMaterial)
		elif material is StandardMaterial3D:
			_embers.append(material as StandardMaterial3D)


## The water goes on for some ticks after the level has left the tree, before it is freed.
func _on_water_state_changed(_state: WaterSystem.State) -> void:
	if not is_inside_tree():
		return
	# The water was put there at once, so the fire burns or is out at once too.
	if not WaterSystem.is_moving():
		_settle()


## Also sent for the sluice hall, which can stand higher than the rest of the level.
func _on_water_level_changed(_height: float) -> void:
	if not is_inside_tree() or _is_lost:
		return
	if _reaches_fire():
		_set_burning(false)
	elif not _burns and not is_physics_processing():
		_cold_left_s = BALANCE.stove_relight_s
		set_physics_process(true)


func _settle() -> void:
	_strength = 1.0
	_set_burning(not _is_lost and not _reaches_fire())


func _reaches_fire() -> bool:
	return WaterSystem.get_height_at(_fire.global_position) >= _fire.global_position.y


func _set_burning(burns: bool) -> void:
	_burns = burns
	_fire.visible = burns
	_interactable.enabled = burns
	set_process(burns)
	set_physics_process(false)
	if not burns:
		_sound.stop()
	elif not _sound.playing:
		_sound.play()
	_show_strength(_strength)


## A light gets darker by its colour and keeps its energy. The renderer takes only the
## strongest lights for a mesh, and a changing energy would push others on and off.
func _show_strength(strength: float) -> void:
	var bright: float = glow_energy * strength
	for material: StandardMaterial3D in _embers:
		material.albedo_color = Color(bright, bright, bright)
	for material: ShaderMaterial in _flames:
		material.set_shader_parameter(&"strength", strength)
	for light: Light3D in _lights:
		light.light_color = _lights[light] * strength
