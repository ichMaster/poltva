class_name HallStage
extends GutTest
## The base of the tests of what moves in the hall. The physics and the water are real, but the
## simulation runs faster than the clock, in steps of the usual length. Simple meshes stand in
## for the models of the hall, under the same names.

const BALANCE: Balance = preload("res://data/balance.tres")
const HASTE: int = 40
const STEPS_PER_S: int = 60

var hall: Node3D

var _usual_ticks: int
var _usual_most_steps: int


func before_each() -> void:
	_usual_ticks = Engine.physics_ticks_per_second
	_usual_most_steps = Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = STEPS_PER_S * HASTE
	Engine.max_physics_steps_per_frame = _usual_most_steps * HASTE
	Engine.time_scale = HASTE
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	hall = add_child_autofree(Node3D.new())


func after_each() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = _usual_ticks
	Engine.max_physics_steps_per_frame = _usual_most_steps
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


## A box with a name of the models. The box is given in the coordinates of the mesh.
func add_model(parent: Node, model_name: String, origin: Vector3, box: AABB) -> MeshInstance3D:
	var cube: BoxMesh = BoxMesh.new()
	cube.size = box.size
	# A box mesh lies around its origin, so its corners are moved in a mesh of their own.
	var tool: SurfaceTool = SurfaceTool.new()
	tool.append_from(cube, 0, Transform3D(Basis.IDENTITY, box.get_center()))
	var model: MeshInstance3D = MeshInstance3D.new()
	model.name = model_name
	model.mesh = tool.commit()
	model.position = origin
	model.set_surface_override_material(0, load("res://materials/wood.tres") as Material)
	parent.add_child(model)
	return model


func add_walker(place: Vector3) -> Walker:
	var walker: Walker = Walker.new()
	walker.position = place
	hall.add_child(walker)
	return walker


func run_for(seconds: float) -> void:
	for step: int in roundi(seconds * STEPS_PER_S):
		await get_tree().physics_frame


## A person of the size of the player who only walks and falls.
class Walker extends CharacterBody3D:
	var wish: Vector3 = Vector3.ZERO

	func _init() -> void:
		collision_layer = 1 << 2
		collision_mask = 3
		var capsule: CapsuleShape3D = CapsuleShape3D.new()
		capsule.radius = 0.3
		capsule.height = BALANCE.stand_height_m
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = capsule
		shape.position.y = BALANCE.stand_height_m * 0.5
		add_child(shape)

	func _physics_process(delta: float) -> void:
		velocity = Vector3(wish.x, 0.0 if is_on_floor() else velocity.y - 9.8 * delta, wish.z)
		move_and_slide()
