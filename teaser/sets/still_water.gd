class_name TeaserWater
extends Node3D
## Still dark water that mirrors its set. The metadata "size" gives its extent in metres, the place
## of the node its middle and height. A second camera takes the mirrored picture.
##
## Things below the surface would stand in the way of that camera: the models end just below it.

const SHADER: Shader = preload("res://teaser/materials/film_water.gdshader")
const WAVES: Texture2D = preload("res://materials/textures/water_trickle.png")
const NOISE: Texture2D = preload("res://materials/textures/surface_noise.png")
## The mirrored picture leaves out what is on this layer, above all the water itself.
const NOT_MIRRORED_LAYER: int = 20
const MOST_RINGS: int = 32

## Steepness of the small waves and their distance in metres.
@export var ripples: float = 0.02
@export var ripple_size_m: float = 1.6
@export var stream: Vector2 = Vector2.ZERO
@export var blur: float = 0.012
## Rings of falling drops for each square metre and second.
@export var drops: float = 0.0
@export var body_color: Color = Color(0.07, 0.075, 0.05)
## Black hides the bottom.
@export var clear_after_1m: Color = Color(0.0, 0.0, 0.0)
@export var mirror_strength: float = 1.0
@export var mirror_least: float = 0.03
## Size of the mirrored picture as a share of the whole one. 0 turns it off.
@export var mirror_scale: float = 0.6
## Whether the mirrored picture has the light in the mist. It costs time.
@export var mirror_mist: bool = true
@export var is_round: bool = false

var _material: ShaderMaterial = ShaderMaterial.new()
var _view: SubViewport
var _eye: Camera3D
var _clock: float = 0.0
var _rings: PackedVector4Array = PackedVector4Array()


func _ready() -> void:
	var size: Vector2 = get_meta(&"size", Vector2(20.0, 20.0))
	var surface: MeshInstance3D = MeshInstance3D.new()
	surface.name = "Surface"
	if is_round:
		var disc: CylinderMesh = CylinderMesh.new()
		disc.top_radius = size.x * 0.5
		disc.bottom_radius = size.x * 0.5
		disc.height = 0.01
		disc.radial_segments = 96
		disc.cap_bottom = false
		surface.mesh = disc
	else:
		var plane: PlaneMesh = PlaneMesh.new()
		plane.size = size
		surface.mesh = plane
	surface.layers = 1 << (NOT_MIRRORED_LAYER - 1)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = SHADER
	surface.material_override = _material
	_material.set_shader_parameter(&"wave_map", WAVES)
	_material.set_shader_parameter(&"noise_map", NOISE)
	add_child(surface)
	if mirror_scale > 0.0:
		_add_mirror()
	RenderingServer.frame_pre_draw.connect(_follow)


func _process(delta: float) -> void:
	_clock += delta


## A ring that starts at a place now, or later, and runs outward.
func ring(at: Vector3, strength: float = 0.12, delay: float = 0.0) -> void:
	if _rings.size() == MOST_RINGS:
		_rings.remove_at(0)
	_rings.append(Vector4(at.x, at.z, _clock + delay, strength))


func _add_mirror() -> void:
	_view = SubViewport.new()
	_view.name = "Mirror"
	_view.use_hdr_2d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.positional_shadow_atlas_size = 4096
	_view.mesh_lod_threshold = 2.0
	_view.msaa_3d = Viewport.MSAA_2X
	add_child(_view)
	_eye = Camera3D.new()
	_eye.cull_mask = 0xFFFFF & ~(1 << (NOT_MIRRORED_LAYER - 1))
	_view.add_child(_eye)
	_material.set_shader_parameter(&"mirror", _view.get_texture())


## Right before a picture is drawn, when the camera of the film has its place.
func _follow() -> void:
	if not is_inside_tree():
		return
	for entry: StringName in [&"ripples", &"ripple_size_m", &"stream", &"blur", &"drops", &"body_color",
			&"clear_after_1m", &"mirror_strength", &"mirror_least"]:
		_material.set_shader_parameter(entry, get(entry))
	_material.set_shader_parameter(&"clock", _clock)
	var filled: PackedVector4Array = _rings.duplicate()
	filled.resize(MOST_RINGS)
	_material.set_shader_parameter(&"rings", filled)
	_material.set_shader_parameter(&"ring_count", _rings.size())
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _eye == null or camera == null:
		return
	var wanted: Vector2i = Vector2i(get_viewport().get_visible_rect().size * mirror_scale)
	if _view.size != wanted:
		_view.size = wanted
	if _eye.environment == null:
		_eye.environment = _plain_environment()
	var from: Transform3D = camera.global_transform
	var height: float = global_position.y
	var flip: Vector3 = Vector3(1.0, -1.0, 1.0)
	# The mirrored right side points left, so that the picture is no mirror writing; the shader turns it back.
	_eye.global_transform = Transform3D(
			Basis(-from.basis.x * flip, from.basis.y * flip, from.basis.z * flip),
			Vector3(from.origin.x, 2.0 * height - from.origin.y, from.origin.z))
	_eye.keep_aspect = camera.keep_aspect
	_eye.fov = camera.fov
	_eye.near = camera.near
	_eye.far = camera.far
	_material.set_shader_parameter(&"mirror_strength", mirror_strength if camera.global_position.y > height else 0.0)


## The light of the set without what the whole picture gets later: tone mapping, glow, contrast.
func _plain_environment() -> Environment:
	var found: Environment = get_world_3d().environment
	if found == null:
		return Environment.new()
	var plain: Environment = found.duplicate() as Environment
	plain.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	plain.tonemap_exposure = 1.0
	plain.glow_enabled = false
	plain.adjustment_enabled = false
	plain.ssao_enabled = false
	plain.ssil_enabled = false
	plain.ssr_enabled = false
	plain.volumetric_fog_enabled = found.volumetric_fog_enabled and mirror_mist
	return plain
