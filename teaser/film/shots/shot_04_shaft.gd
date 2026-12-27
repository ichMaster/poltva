extends TeaserShot
## Shot 04: straight down a shaft. Her light goes round and down, and it is the brightest thing in the picture.

var _her: TeaserFigure
var _glow: OmniLight3D


func build() -> void:
	add_set("04_shaft")
	add_camera(54.0)
	for number: int in 5:
		light("Way%d" % (number + 1)).light_energy *= 0.4
	for lift: String in ["Lift1", "Lift2", "Lift3", "Lift4", "Foot"]:
		light(lift).light_energy *= 0.45
	air.volumetric_fog_density *= 0.6
	_her = add_person(&"myroslava", 1, &"lamp")
	_her.walk_along(way("Stairs"), &"walk", 17.5, 1.35)
	_glow = add_light(Vector3.ZERO, Color(1.0, 0.72, 0.42), 5.0, 7.0, true, 4.0)


func show_at(time_s: float, _step_s: float) -> void:
	_glow.global_position = _her.get_lamp().global_position + Vector3.UP * 0.25
	between_marks(ease_between(-0.8, length_s + 0.8, time_s))
