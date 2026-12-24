extends MeshInstance3D
## The water of the hall: a plane that WaterSystem raises and lowers. The look is in
## shaders/water.gdshader; this script feeds it the current, the unrest and the lamps.

const LAMP_GROUP: StringName = &"station_lamps"
## The size of the lamp array in the shader.
const MAX_LAMPS: int = 32

## Speed of the current in metres per second: calm, and while the level moves.
@export var flow_speed: float = 0.22
@export var flow_speed_agitated: float = 0.9
## Seconds the surface needs to get rough and to calm down again.
@export var roughen_s: float = 2.5
@export var calm_s: float = 7.0

var _level_moves: bool = false
var _agitation: float = 0.0
var _flow_distance: float = 0.0
var _material: ShaderMaterial


func _ready() -> void:
	_material = material_override
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	_on_water_level_changed(WaterSystem.get_height())


func _process(delta: float) -> void:
	var fade_s: float = roughen_s if _level_moves else calm_s
	_agitation = move_toward(_agitation, 1.0 if _level_moves else 0.0, delta / fade_s)
	_flow_distance += lerpf(flow_speed, flow_speed_agitated, _agitation) * delta
	_material.set_shader_parameter(&"agitation", _agitation)
	_material.set_shader_parameter(&"flow_distance", _flow_distance)
	_update_lamps()


func _on_water_level_changed(height: float) -> void:
	global_position.y = height
	_level_moves = WaterSystem.is_moving()


## The shader lights the water by itself, because the lamps' own range ends above it.
func _update_lamps() -> void:
	var lamps: PackedVector4Array = PackedVector4Array()
	var color: Color = Color.BLACK
	var energy_sum: float = 0.0
	for node: Node in get_tree().get_nodes_in_group(LAMP_GROUP):
		var lamp: OmniLight3D = node as OmniLight3D
		if lamp == null or lamps.size() == MAX_LAMPS:
			continue
		# A lamp dims through its colour, so its strength is its energy times its colour.
		var light: Color = lamp.light_color.srgb_to_linear()
		var share: float = maxf(light.r, maxf(light.g, light.b))
		var energy: float = lamp.light_energy * share if lamp.is_visible_in_tree() else 0.0
		var place: Vector3 = lamp.global_position
		lamps.append(Vector4(place.x, place.y, place.z, energy))
		if energy > 0.0:
			color += (light / share) * energy
		energy_sum += energy
	_material.set_shader_parameter(&"lamp_count", lamps.size())
	if lamps.is_empty():
		return
	lamps.resize(MAX_LAMPS)
	_material.set_shader_parameter(&"lamps", lamps)
	if energy_sum > 0.0:
		_material.set_shader_parameter(&"lamp_color", (color / energy_sum).linear_to_srgb())
