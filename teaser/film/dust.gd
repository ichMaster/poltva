class_name TeaserDust
extends MultiMeshInstance3D
## Dust and crumbs that fall from a roof. All of it is a function of the time.

const SHADER: Shader = preload("res://teaser/film/dust.gdshader")

var _look: ShaderMaterial = ShaderMaterial.new()


## Streams that begin at places, each at its own moment, and grains between them.
func pour(places: PackedVector3Array, starts_s: PackedFloat32Array, grains: int, spread_m: float, falls_m: float) -> void:
	_look.shader = SHADER
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = places.size() * grains
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = 41
	var bounds: AABB = AABB(places[0], Vector3.ZERO)
	for i: int in places.size():
		bounds = bounds.expand(places[i])
		for k: int in grains:
			var share: float = chance.randf()
			var aside: Vector3 = Vector3(chance.randfn(), 0.0, chance.randfn()) * spread_m
			many.set_instance_transform(i * grains + k, Transform3D(Basis.IDENTITY, places[i] + aside))
			# When it begins, how fast it falls, its size, its lot.
			many.set_instance_custom_data(i * grains + k, Color(starts_s[i] + 1.6 * share * share, chance.randf_range(1.6, 5.5), chance.randf(), chance.randf()))
	bounds = bounds.grow(spread_m * 4.0)
	bounds.position.y -= falls_m
	bounds.size.y += falls_m
	many.custom_aabb = bounds
	_look.set_shader_parameter(&"falls_m", falls_m)
	multimesh = many


func show_at(time_s: float) -> void:
	_look.set_shader_parameter(&"time_s", time_s)
