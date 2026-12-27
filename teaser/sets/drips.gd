class_name TeaserDrips
extends MultiMeshInstance3D
## Drops that fall from the ceiling at places of their own again and again.

const SHADER: Shader = preload("res://teaser/materials/film_drips.gdshader")

@export var count: int = 60
## Width, height of the fall and length of the space, around the middle of its ceiling.
@export var space: Vector3 = Vector3(4.0, 4.0, 40.0)
@export var seconds_between: Vector2 = Vector2(1.2, 5.0)
@export var seed_number: int = 1


func _ready() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_number
	var drops: MultiMesh = MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.use_custom_data = true
	drops.mesh = QuadMesh.new()
	drops.instance_count = count
	for i: int in count:
		var place: Vector3 = Vector3(random.randf_range(-0.5, 0.5) * space.x, 0.0, random.randf_range(-0.5, 0.5) * space.z)
		drops.set_instance_transform(i, Transform3D(Basis.IDENTITY, place))
		drops.set_instance_custom_data(i, Color(space.y, random.randf_range(seconds_between.x, seconds_between.y),
				random.randf(), random.randf_range(0.6, 1.3)))
	multimesh = drops
	custom_aabb = AABB(Vector3(-space.x * 0.5, -space.y, -space.z * 0.5), space)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = SHADER
	material_override = look
