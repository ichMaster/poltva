class_name StationLamp
extends Node3D
## One lamp of the station: the hanging model, its glowing glass and its light. It only
## shows what LightGrid asks for. Brightness 1 is the normal light of the working state.

enum Mount {
	## A hook in the boards or bricks right above the lamp.
	DECK,
	## An arm that reaches out from a wall.
	WALL,
	## Without its shade on a rope from the vault of the hall.
	VAULT,
	## On a rope of any length.
	ROPE,
	## Without its shade on a hook close to a wall, where the way is narrow.
	NAIL,
}

## Energy of an ordinary lamp at brightness 1.
const ENERGY: float = 4.0
## The light is so far below the hanger.
const LIGHT_DROP_M: float = 0.43

## Below this brightness the light is switched off and costs nothing.
const DARK: float = 0.004
const GLASS_MATERIAL: String = "lamp_glass"
## Brightness at which the colour of the light is at its full value. See set_brightness().
const PEAK: float = 2.2
## Shader parameter for a lamp_glass material made with a shader (instance uniform).
const GLOW_PARAMETER: StringName = &"glow"

## Emission of the glass at brightness 1, if its material has no emission of its own.
@export var glass_energy: float = 6.0
@export var ember_color: Color = Color(1.0, 0.5, 0.16)
@export var working_color: Color = Color(1.0, 0.7, 0.38)
@export var peak_color: Color = Color(1.0, 0.76, 0.5)

var _brightness: float = -1.0
var _glass: MeshInstance3D
var _glass_material: StandardMaterial3D
var _glass_full_energy: float = 0.0

@onready var light: OmniLight3D = $Light
@onready var _model: Node3D = $Model


func _ready() -> void:
	prepare(light)
	strengthen(1.0)
	MaterialLibrary.apply(_model)
	_prepare_glass()
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		# The light sits inside the lamp, so the lamp itself must not block it.
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## How the light of every lamp falls off and casts its shadow.
static func prepare(of_lamp: OmniLight3D) -> void:
	of_lamp.omni_attenuation = 1.4
	of_lamp.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	of_lamp.shadow_bias = 0.06
	of_lamp.shadow_normal_bias = 1.2
	of_lamp.shadow_blur = 1.2


## Shows the parts that belong to the place where the lamp hangs. A lamp at a wall has the
## wall behind it, along its own -Z.
func set_mount(mount: Mount, rope_m: float = 1.0) -> void:
	_part("LampHook").visible = mount == Mount.DECK
	_part("LampBracket").visible = mount == Mount.WALL
	_part("LampSuspension").visible = mount == Mount.VAULT
	_part("LampNail").visible = mount == Mount.NAIL
	for part: String in ["LampEye", "LampRope", "LampRose"]:
		_part(part).visible = mount == Mount.ROPE
	_part("LampRope").scale.y = rope_m
	_part("LampRose").position.y = rope_m
	_part("LampShade").visible = mount not in [Mount.VAULT, Mount.NAIL]


## A lamp whose glass is broken has only its holder left.
func show_glass(is_whole: bool) -> void:
	_glass.visible = is_whole


## Hangs the lamp around a light that a zone has already.
func hang_around(zone_lamp: ZoneLamp) -> void:
	light.free()
	light = zone_lamp
	global_position = zone_lamp.global_position + zone_lamp.hanger
	rotation.y = zone_lamp.turn
	set_mount(zone_lamp.mount, zone_lamp.rope_m)


## Makes the light stronger than an ordinary one at the same brightness. The lamps under
## the vault hang higher, have no shade and must also reach the brickwork.
func strengthen(factor: float) -> void:
	light.light_energy = energy_of(factor)


## The energy that a light has all the time. Its colour does the rest, see set_brightness().
static func energy_of(strength: float) -> float:
	return ENERGY * PEAK * strength


## Changes the colour of the light and leaves its energy alone. The Mobile renderer chooses
## the 8 lamps of a mesh by their energy, so a lamp that flickers would otherwise push other
## lamps on and off, and the Blender scripts could not know which lamps a mesh gets.
func set_brightness(value: float) -> void:
	if absf(value - _brightness) < 0.002:
		return
	_brightness = value
	light.visible = value > DARK
	var color: Color = _color_at(value)
	light.light_color = dimmed(color, value)
	if _glass_material != null:
		_glass_material.emission_energy_multiplier = _glass_full_energy * value
		_glass_material.emission = color
	else:
		_glass.set_instance_shader_parameter(GLOW_PARAMETER, value)


## The colour of a light with the energy of energy_of() that shines with this brightness.
static func dimmed(color: Color, brightness: float) -> Color:
	var linear: Color = color.srgb_to_linear() * (brightness / PEAK)
	linear.a = 1.0
	return linear.linear_to_srgb()


func get_brightness() -> float:
	return maxf(_brightness, 0.0)


func _color_at(value: float) -> Color:
	if value < 1.0:
		return ember_color.lerp(working_color, sqrt(maxf(value, 0.0)))
	return working_color.lerp(peak_color, minf(value - 1.0, 1.0))


## Gives this lamp its own copy of the glass material, because every lamp glows differently.
func _prepare_glass() -> void:
	_glass = _part("LampGlass")
	var source: Material = _glass.get_active_material(0)
	if source is ShaderMaterial:
		return
	_glass_material = source.duplicate() as StandardMaterial3D
	if not _glass_material.emission_enabled:
		_glass_material.emission_enabled = true
		_glass_material.emission_energy_multiplier = glass_energy
	_glass_full_energy = _glass_material.emission_energy_multiplier
	_glass.set_surface_override_material(0, _glass_material)


func _part(part_name: String) -> MeshInstance3D:
	return _model.find_child(part_name, true, false) as MeshInstance3D
