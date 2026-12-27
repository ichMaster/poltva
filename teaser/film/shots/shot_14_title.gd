extends TeaserShot
## Shot 14: the poster of the owner, as high as the screen and without black bars, and the title beside it in
## rusty iron over still black water. Then the lamps flicker and go out.

## How wide the title is against the picture, and where its middle is.
const TITLE_WIDE: float = 0.60
const TITLE_AT: Vector2 = Vector2(0.33, 0.45)
## How much nearer the poster comes in the shot, and the title, which is before it.
const POSTER_NEARER: float = 0.035
const TITLE_NEARER: float = 0.06
## The current gets weak at these times, and is gone at the last one. film.plan has the sounds for them.
const FAINT_S: Array[float] = [4.35, 4.95]
const OUT_S: float = 5.55

var darkness: float = 0.0
var _poster: TextureRect
var _title: TextureRect
var _size: Vector2
var _glow: OmniLight3D
var _full: float = 1.0


func build() -> void:
	shape = 16.0 / 9.0
	add_set("14_title")
	air.volumetric_fog_density *= 0.05
	add_camera(36.0)
	_glow = stage.find_child("LampLight", true, false) as OmniLight3D
	_glow.omni_range = 22.0
	_glow.light_volumetric_fog_energy = 0.4
	_full = _glow.light_energy * 9.0


func lay_over(poster: TextureRect, title: TextureRect, size: Vector2) -> void:
	_poster = poster
	_title = title
	_size = size
	poster.visible = true
	title.visible = true


func show_at(time_s: float, _step_s: float) -> void:
	var left: float = 1.0 - smoothstep(OUT_S - 0.10, OUT_S + 0.12, time_s)
	for faint_s: float in FAINT_S:
		left *= 1.0 - 0.6 * exp(-pow((time_s - faint_s) * 8.0, 2.0))
	left = clampf(left * flicker(time_s, 3.0, 0.07), 0.0, 1.0)
	# The lamp of the poster lights the tunnel beside it.
	_glow.light_energy = _full * left
	_glow.global_position = Vector3(3.4, 2.6, -8.0)
	between_marks(ease_between(-1.0, length_s + 1.0, time_s))
	camera.rotate_object_local(Vector3.RIGHT, 0.03)
	camera.rotate_y(-0.19)
	_lay(time_s, left)
	darkness = maxf(1.0 - ease_between(0.0, 1.3, time_s), ease_between(OUT_S + 0.15, length_s - 0.1, time_s))


func _lay(time_s: float, left: float) -> void:
	var gone: float = clampf(time_s / length_s, 0.0, 1.0)
	# It stands on the lower edge at the right side.
	var high: float = _size.y * (1.0 + POSTER_NEARER * gone)
	_poster.size = Vector2(high * _poster.texture.get_width() / _poster.texture.get_height(), high)
	_poster.position = Vector2(_size.x - _poster.size.x + 0.4 * (high - _size.y), 0.45 * (_size.y - high))
	var poster: ShaderMaterial = _poster.material
	poster.set_shader_parameter(&"light", 0.03 + 0.97 * left)
	var wide: float = _size.x * TITLE_WIDE * (1.0 + TITLE_NEARER * gone)
	_title.size = Vector2(wide, wide * _title.texture.get_height() / _title.texture.get_width())
	_title.position = _size * TITLE_AT - 0.5 * _title.size
	var title: ShaderMaterial = _title.material
	title.set_shader_parameter(&"shown", ease_between(0.7, 1.7, time_s))
	title.set_shader_parameter(&"lamp_light", left)
	# The light wanders a little, so one sees that the letters are of iron.
	title.set_shader_parameter(&"lamp", Vector3(0.62 - 0.30 * gone, -0.22 + 0.03 * sin(time_s * 1.7), 0.30))
