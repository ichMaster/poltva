class_name TeaserSet
extends Node3D
## The place of one shot of the teaser. Gives the models their materials, sets the quality of the
## renderer for a film that is rendered picture by picture, and lets the lanterns swing.
##
## Everything runs with the renderer Forward+: godot --rendering-method forward_plus ...

## Taken first by the name of the material slot.
const FILM_MATERIALS: String = "res://teaser/materials/"
const SWINGS: StringName = &"swings"
## Meshes made of nothing else let the light through.
const SHADOWLESS: PackedStringArray = ["glass", "lantern_glass", "flame", "pane", "ember", "fall"]

## How far the hanging things swing, in degrees. The film may change it from picture to picture.
@export_range(0.0, 60.0) var swing: float = 0.0

var _swings: Array[Node3D] = []
var _rest: Array[Basis] = []
var _clock: float = 0.0
var _was_swinging: bool = false


func _ready() -> void:
	give_materials(self)
	raise_quality(get_viewport())
	for node: Node in find_children("*", "Node3D", true, false):
		if node.is_in_group(SWINGS):
			_swings.append(node as Node3D)
			_rest.append((node as Node3D).basis)


func _process(delta: float) -> void:
	_clock += delta
	if swing <= 0.0 and not _was_swinging:
		return
	_was_swinging = swing > 0.0
	for i: int in _swings.size():
		var place: Vector3 = _swings[i].global_position
		var phase: float = place.x * 1.7 + place.z * 2.3 + place.y
		var speed: float = 2.4 + fposmod(phase, 1.0)
		var turn: Vector3 = Vector3(sin(_clock * speed + phase), 0.0, 0.7 * sin(_clock * speed * 0.93 + phase * 1.9))
		_swings[i].basis = Basis.from_euler(turn * deg_to_rad(swing)) * _rest[i]


## Sets the materials of all meshes under the root by the names that Blender gave them.
static func give_materials(root: Node) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh == null:
			continue
		var solid: bool = false
		for surface: int in instance.mesh.get_surface_count():
			var source: Material = instance.mesh.surface_get_material(surface)
			if source == null or source.resource_name.is_empty():
				solid = true
				continue
			solid = solid or source.resource_name not in SHADOWLESS
			var path: String = FILM_MATERIALS + source.resource_name + ".tres"
			if ResourceLoader.exists(path):
				instance.set_surface_override_material(surface, load(path) as Material)
		if not solid:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func raise_quality(viewport: Viewport) -> void:
	viewport.positional_shadow_atlas_size = 8192
	viewport.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	viewport.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
	viewport.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_64
	viewport.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_64
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	viewport.use_debanding = true
	viewport.mesh_lod_threshold = 0.5
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	RenderingServer.environment_set_volumetric_fog_volume_size(160, 128)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, false, 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH, false, 0.5, 4, 50.0, 300.0)
