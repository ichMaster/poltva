class_name ZoneLamp
extends OmniLight3D
## A light in the node Lights of a zone other than the hall. LightGrid finds it there, hangs the
## model of its lamp, drives it by the water and lets it cast a shadow while the camera is near.
##
## In the scene light_energy is how strong it is compared with an ordinary lamp of the hall, like
## lamp_strength in level/hall_layout.json; the Blender scripts read it there to divide their
## meshes. LightGrid turns it into the energy of the light. The node must not be turned, because
## the engine compares the box around its range with the boxes of the meshes.

enum Source {
	## The current of the water wheel, like the lamps of the hall.
	WHEEL,
	## An oil flame. The water does not change it.
	OIL,
	## What falls in from the street above.
	STREET,
}

## The render layer of the walls and the vault of the hall, on which no lamp of another zone shines: most
## of them have no shadow, so their light would go through the end walls, and each would take one of the
## 8 places that a mesh has for its lamps, see "Light" in specification/Architecture.md.
const HALL_SHELL_LAYER: int = 1 << 3

@export var source: Source = Source.WHEEL

@export_group("Lamp")
@export var mount: StationLamp.Mount = StationLamp.Mount.DECK
## The place of the hanger, seen from the light; of an oil lantern, the middle of its panes. A lamp
## close to a wall has its light a little in front of it, or it would burn a white spot into the
## wall.
@export var hanger: Vector3 = Vector3(0.0, StationLamp.LIGHT_DROP_M, 0.0)
## How the lamp is turned. A wall that carries it is on its side of -Z.
@export_range(-180.0, 180.0, 1.0, "radians_as_degrees") var turn: float = 0.0
## Length of the rope from the hanger to the ceiling, for the mount ROPE.
@export_range(0.05, 8.0, 0.01, "suffix:m") var rope_m: float = 1.0
## Keeps glowing weakly after the lamps have failed in a surge, so that the way can be found.
@export var survives: bool = false

@export_group("Air")
## How far the lit air around it reaches. Less in a narrow place, or it would show beyond a wall.
@export_range(0.0, 6.0, 0.05, "suffix:m") var halo_m: float = 2.2
## Not zero for a lamp close to a wall with a room behind it: the direction away from this wall.
## From behind the wall the lit air is not drawn.
@export var halo_seen_from: Vector3 = Vector3.ZERO

## What light_energy is in the scene.
var strength: float = 0.0

var _own_color: Color


## The falloff and the shadow are those of every lamp of the station.
func _init() -> void:
	StationLamp.prepare(self)
	light_cull_mask &= ~HALL_SHELL_LAYER


func _ready() -> void:
	strength = light_energy
	_own_color = light_color


## Where one sees it burn: the glass of its lamp or the panes of its lantern.
func get_flame() -> Vector3:
	match source:
		Source.WHEEL:
			return global_position + hanger + Vector3.DOWN * StationLamp.LIGHT_DROP_M
		Source.OIL:
			return global_position + hanger
	return global_position


## For a light without a StationLamp. Like it, it dims through its colour and never its energy.
func set_brightness(value: float) -> void:
	light_color = StationLamp.dimmed(_own_color, value)
	visible = value > StationLamp.DARK


## The zone lights of the level, zone by zone.
static func all(tree: SceneTree) -> Array[ZoneLamp]:
	var found: Array[ZoneLamp] = []
	for zone: Node in tree.get_nodes_in_group(Zone.GROUP):
		found.append_array(of(zone as Zone))
	return found


static func of(zone: Zone) -> Array[ZoneLamp]:
	var found: Array[ZoneLamp] = []
	var lights: Node = zone.get_node_or_null("Lights")
	if lights != null:
		found.assign(lights.get_children().filter(func(node: Node) -> bool: return node is ZoneLamp))
	return found
