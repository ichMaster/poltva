extends Node3D
## Her dynamo lamp: a tin body with a brass rim, a handle below and a crank on the right side, as in the game. The light goes
## to -Z. The crank and the strength of the light are set from outside, see TeaserFigure.

## On her belt, seen from between her feet: behind her right hip, beside the gun, with the glass down and back.
const ON_BELT: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.155, 0.905, 0.120))
const SPOT_ENERGY: float = 9.0
const NEAR_ENERGY: float = 0.35
## The length of the arm of the crank, see tools/blender/player/lamp.py.
const CRANK_M: float = 0.046
const LEFT_ELBOW: Vector3 = Vector3(-0.55, -1.0, 0.35)
const RIGHT_ELBOW: Vector3 = Vector3(0.75, -0.9, 0.35)

var _in_hand: bool = false
var _share: float = 1.0

@onready var _shape: Node3D = $Shape
@onready var _crank: Node3D = $Shape/Crank
@onready var _spot: SpotLight3D = $Shape/Spot
@onready var _near: OmniLight3D = $Shape/Near


func _ready() -> void:
	set_in_hand(_in_hand)
	set_light(_share)


func set_in_hand(is_so: bool) -> void:
	_in_hand = is_so
	if is_node_ready():
		_shape.transform = Transform3D.IDENTITY if is_so else ON_BELT * Transform3D(Basis.from_euler(Vector3(deg_to_rad(-78.0), deg_to_rad(150.0), 0.0)), Vector3.ZERO)


func set_light(share: float) -> void:
	_share = share
	if not is_node_ready():
		return
	_spot.light_energy = SPOT_ENERGY * share
	_near.light_energy = NEAR_ENERGY * share
	_spot.visible = share > 0.0
	_near.visible = share > 0.0
	for mesh: Node in _shape.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).set_instance_shader_parameter(&"burning", share)


func set_crank(angle: float) -> void:
	_crank.rotation.x = angle


## The left hand on the handle, and the right one on the knob of the crank as far as cranks says.
func put_hands(body: TeaserBody, cranks: float) -> void:
	body.hold("l", &"lamp", transform, LEFT_ELBOW)
	if cranks > 0.0:
		# The knob turns in the hand, so the hand does not turn with the crank.
		var knob: Vector3 = _crank.transform * Vector3(0.0, CRANK_M, 0.0)
		body.hold("r", &"crank", transform * Transform3D(Basis.IDENTITY, knob), RIGHT_ELBOW, cranks)
