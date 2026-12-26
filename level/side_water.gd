class_name SideWater
extends MeshInstance3D
## The water of rooms that lie beside the plane of WaterSurface: a second plane with the same material,
## which WaterSystem raises and lowers as it does the first. The water itself is one and the same.
##
## Walls stand between these rooms and all others, so the plane is drawn only while the camera is in them
## or near the opening that leads there.

const SURFACE_GROUP: StringName = &"water_surface"
const GROUP: StringName = &"side_waters"

## Where the camera sees this water from, in the coordinates of the level.
@export var seen_from: AABB = AABB()
## The rooms themselves, up to the wall before the others. WaterSurface shows no lamp through this wall.
@export var rooms: AABB = AABB()


func _ready() -> void:
	add_to_group(GROUP)
	# The surface may be ready later than the zones are.
	_take_material.call_deferred()
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	WaterSystem.sluice_level_changed.connect(_on_sluice_level_changed)
	_on_water_level_changed(WaterSystem.get_height())
	_on_sluice_level_changed(WaterSystem.get_sluice_height())


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	visible = material_override != null and camera != null and seen_from.has_point(camera.global_position)


func _take_material() -> void:
	for node: Node in get_tree().get_nodes_in_group(SURFACE_GROUP) if is_inside_tree() else [] as Array[Node]:
		var surface: MeshInstance3D = node as MeshInstance3D
		# The other node of the group is the picture under water.
		if surface.mesh is PlaneMesh:
			material_override = surface.material_override
			return


func _on_water_level_changed(height: float) -> void:
	if is_inside_tree():
		global_position.y = height


## The shader lifts the plane in a flood of the sluice hall, and the box around it does not know that.
func _on_sluice_level_changed(height: float) -> void:
	extra_cull_margin = maxf(height - WaterSystem.get_height(), 0.0)
