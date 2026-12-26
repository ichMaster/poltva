@tool
class_name Block
extends StaticBody3D
## One simple block of the grey box: a box or a ramp that can be seen and stood on.
## The position is the middle of the block.

## A blow with the wrench has landed on it.
signal struck

enum Kind { STONE, BRICK, FRESH_BRICK, WOOD, METAL, SOFT, HIDDEN }
enum Form {
	BOX,
	## The top rises along -z from the bottom of the box to its full height.
	RAMP,
}

const COLORS: Dictionary[Kind, Color] = {
	Kind.STONE: Color(0.42, 0.42, 0.40),
	Kind.BRICK: Color(0.34, 0.25, 0.21),
	Kind.FRESH_BRICK: Color(0.62, 0.36, 0.25),
	Kind.WOOD: Color(0.45, 0.35, 0.24),
	Kind.METAL: Color(0.24, 0.27, 0.29),
	Kind.SOFT: Color(0.33, 0.37, 0.28),
}
## The node groups by which a body says what steps on it sound like. Any body can be in one of
## them, also one that is no Block. Whoever walks looks for the group and not for the body.
const SURFACES: Dictionary[Kind, StringName] = {
	Kind.STONE: &"surface_stone",
	Kind.BRICK: &"surface_stone",
	Kind.FRESH_BRICK: &"surface_stone",
	Kind.WOOD: &"surface_wood",
	Kind.METAL: &"surface_metal",
	Kind.SOFT: &"surface_soft",
	Kind.HIDDEN: &"surface_stone",
}
const SHADER: Shader = preload("res://level/blocks/block.gdshader")

static var _materials: Dictionary[Kind, ShaderMaterial] = {}

@export var size: Vector3 = Vector3.ONE:
	set(value):
		size = value
		_rebuild()
@export var form: Form = Form.BOX:
	set(value):
		form = value
		_rebuild()
## HIDDEN blocks are solid but not seen, for places that have a model of their own.
@export var kind: Kind = Kind.STONE:
	set(value):
		kind = value
		_rebuild()
## What steps on it sound like. HIDDEN stands for the kind that is seen. A block that is not
## seen itself says here what its model is made of; without that it sounds like stone.
@export var heard_as: Kind = Kind.HIDDEN:
	set(value):
		heard_as = value
		_join_surface()

var _shape: CollisionShape3D
var _view: MeshInstance3D


func _ready() -> void:
	_rebuild()


## The space that the block takes, in global coordinates.
func bounds() -> AABB:
	return global_transform * AABB(-size * 0.5, size)


static func material_of(of_kind: Kind) -> ShaderMaterial:
	if not _materials.has(of_kind):
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"color", COLORS[of_kind])
		_materials[of_kind] = material
	return _materials[of_kind]


func _join_surface() -> void:
	var surface: StringName = SURFACES[kind if heard_as == Kind.HIDDEN else heard_as]
	for other: StringName in SURFACES.values():
		if other != surface and is_in_group(other):
			remove_from_group(other)
	add_to_group(surface)


func _rebuild() -> void:
	if not is_node_ready():
		return
	_join_surface()
	if _shape == null:
		_shape = CollisionShape3D.new()
		add_child(_shape, false, Node.INTERNAL_MODE_BACK)
	if form == Form.RAMP:
		var wedge: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		var half: Vector3 = size * 0.5
		wedge.points = PackedVector3Array([
			Vector3(-half.x, -half.y, -half.z), Vector3(half.x, -half.y, -half.z),
			Vector3(-half.x, half.y, -half.z), Vector3(half.x, half.y, -half.z),
			Vector3(-half.x, -half.y, half.z), Vector3(half.x, -half.y, half.z),
		])
		_shape.shape = wedge
	else:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size
		_shape.shape = box
	if kind == Kind.HIDDEN:
		if _view != null:
			_view.queue_free()
			_view = null
		return
	if _view == null:
		_view = MeshInstance3D.new()
		add_child(_view, false, Node.INTERNAL_MODE_BACK)
	if form == Form.RAMP:
		var prism: PrismMesh = PrismMesh.new()
		# A prism has its edge along z and leans along x, so the ramp is a turned prism.
		prism.left_to_right = 1.0
		prism.size = Vector3(size.z, size.y, size.x)
		_view.mesh = prism
		_view.rotation = Vector3(0.0, PI * 0.5, 0.0)
	else:
		var cube: BoxMesh = BoxMesh.new()
		cube.size = size
		_view.mesh = cube
		_view.rotation = Vector3.ZERO
	_view.material_override = material_of(kind)
