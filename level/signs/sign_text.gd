class_name SignText
extends Node3D
## An inscription of the station whose meaning the screen tells in another language: its text, and where it is.
## The node stands in the middle of what is painted or cast, arrow included, with +X to the right of the reader,
## +Y up and +Z out of the wall. It draws nothing and has no body. Paint and iron belong to the models, so
## whoever moves one of them moves this too; tests/test_signs.gd compares the places.

## A key of texts/, with the quotation marks in the text.
@export var text: String = ""
@export var size: Vector2 = Vector2.ONE
## The height of its letters. It says from how far away the sign is read.
@export_range(0.05, 1.0, 0.001, "suffix:m") var letters_m: float = 0.2


## The place on the sign that is nearest to the middle of the view.
func nearest_to_view(eyes: Vector3, view: Vector3) -> Vector3:
	var from: Vector3 = to_local(eyes)
	var way: Vector3 = view * global_basis
	var met: Vector3 = from
	if from.z > 0.0 and way.z < 0.0:
		met += way * (from.z / -way.z)
	var half: Vector2 = size * 0.5
	return to_global(Vector3(clampf(met.x, -half.x, half.x), clampf(met.y, -half.y, half.y), 0.0))


## Out of the wall, toward whoever reads it.
func get_front() -> Vector3:
	return global_basis.z
