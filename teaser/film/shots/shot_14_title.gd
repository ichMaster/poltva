extends TeaserShot
## Shot 14: still black water. Her lamp floats on it. The title stands over it, then the light of the lamp
## gets weaker by itself and goes out.

const LAMP: PackedScene = preload("res://teaser/people/lamp.tscn")

var title: float = 0.0
var darkness: float = 0.0
var _lamp: Node3D
var _glow: OmniLight3D
var _full: float = 1.0


func build() -> void:
	add_set("14_title")
	air.volumetric_fog_density *= 0.05
	add_camera(36.0)
	_lamp = LAMP.instantiate()
	add_child(_lamp)
	_lamp.call(&"set_in_hand", true)
	_glow = stage.find_child("LampLight", true, false) as OmniLight3D
	_full = _glow.light_energy


func show_at(time_s: float, _step_s: float) -> void:
	var swell: float = sin(time_s * 1.3) * 0.012
	var place: Transform3D = mark("Places/Lamp").global_transform
	_lamp.global_transform = Transform3D(place.basis * Basis.from_euler(Vector3(0.5 + 0.05 * sin(time_s * 1.1), 0.12 * time_s, 0.35 + 0.06 * sin(time_s * 0.9 + 1.0))), place.origin + Vector3(0.05 * time_s, swell, 0.0))
	# The current gets less, comes back once, and ends.
	var left: float = 1.0 - ease_between(2.4, 5.6, time_s)
	left *= 1.0 - 0.6 * exp(-pow((time_s - 3.55) * 9.0, 2.0)) - 0.5 * exp(-pow((time_s - 4.4) * 7.0, 2.0))
	left = clampf(left * flicker(time_s, 3.0, 0.10), 0.0, 1.0)
	_lamp.call(&"set_light", left)
	_glow.light_energy = _full * left
	_glow.global_position = _lamp.global_position + Vector3.UP * 0.16
	between_marks(ease_between(-1.0, length_s + 1.0, time_s))
	# The lamp and what it mirrors stand below the title.
	camera.rotate_object_local(Vector3.RIGHT, 0.045)
	title = ease_between(0.0, 0.25, time_s) * (1.0 - ease_between(4.9, 6.0, time_s))
	darkness = ease_between(length_s - 0.6, length_s - 0.1, time_s)
