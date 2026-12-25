class_name PlaceAfterChoice
extends Marker3D
## Where one of the named characters is after the choice, and what they do there. Things that
## belong to the place, such as a basket beside the feet, are its children. They can be seen only
## once somebody has come to stay.

## What they do here by turns, and how far they turn aside for each, in degrees to the left.
@export var clips: Array[StringName] = [&"idle"]
@export var turns_deg: Array[float] = [0.0]
## Whoever wears a lantern at the belt has none here.
@export var without_lantern: bool = false


func _ready() -> void:
	MaterialLibrary.apply(self)
	hide()
