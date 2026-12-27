extends Node3D
## A storm lantern of the people: a flame behind glass in a frame of tin. The origin is the grip from which it hangs.

const ENERGY: float = 1.5

@export var flickers: bool = true

var _share: float = 1.0
var _time: float = 0.0

@onready var _light: OmniLight3D = $Light
@onready var _shape: TeaserThing = $Shape


func _ready() -> void:
	_time = fposmod(float(absi(hash(String(get_path())))) * 0.013, 50.0)
	_burn()


func _process(delta: float) -> void:
	_time += delta
	_burn()


func set_light(share: float) -> void:
	_share = share
	if is_node_ready():
		_burn()


func _burn() -> void:
	var waver: float = 1.0 + (0.07 * sin(_time * 11.0) + 0.05 * sin(_time * 17.3 + 1.0) + 0.04 * sin(_time * 5.1) if flickers else 0.0)
	_light.visible = _share > 0.0
	_light.light_energy = ENERGY * _share * waver
	_shape.set_instance_shader_parameter(&"burning", _share * waver * 0.55)
