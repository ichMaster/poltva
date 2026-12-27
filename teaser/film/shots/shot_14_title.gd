extends TeaserShot
## Shot 14: the poster of the owner, as high as the screen and without black bars. Its left side passes into a
## tunnel that ends at an old sluice with the title in cast letters. Then the lamps flicker and go out.

## How much nearer the poster comes in the shot.
const POSTER_NEARER: float = 0.035
## The current gets weak at these times, and is gone at the last one. film.plan has the sounds for them.
const FAINT_S: Array[float] = [4.45, 5.0]
const OUT_S: float = 5.55

var darkness: float = 0.0
var _poster: TextureRect
var _size: Vector2
var _lights: Array[Light3D] = []
var _full: PackedFloat32Array = []
## The flame and the glass of the lantern, which give light themselves, and how strong they are.
var _glowing: Dictionary[ShaderMaterial, float] = {}


func build() -> void:
	shape = 16.0 / 9.0
	add_set("14_title")
	add_camera(40.0)
	for lamp: Light3D in [light("Poster"), light("Fill"), light("Far"), stage.get_node("Lanterns/Lantern/Light") as Light3D]:
		_lights.append(lamp)
		_full.append(lamp.light_energy)
	for node: Node in stage.get_node("Lanterns/Lantern").find_children("*", "MeshInstance3D", true, false):
		_take_glow(node as MeshInstance3D)


## A copy of each material that glows, so that the shot can put it out.
func _take_glow(mesh: MeshInstance3D) -> void:
	for surface: int in mesh.get_surface_override_material_count():
		var look: ShaderMaterial = mesh.get_surface_override_material(surface) as ShaderMaterial
		if look == null or look.get_shader_parameter(&"strength") == null:
			continue
		look = look.duplicate()
		mesh.set_surface_override_material(surface, look)
		_glowing[look] = look.get_shader_parameter(&"strength")


func lay_over(poster: TextureRect, size: Vector2) -> void:
	_poster = poster
	_size = size
	poster.visible = true


func show_at(time_s: float, _step_s: float) -> void:
	var left: float = 1.0 - smoothstep(OUT_S - 0.10, OUT_S + 0.12, time_s)
	for faint_s: float in FAINT_S:
		left *= 1.0 - 0.6 * exp(-pow((time_s - faint_s) * 8.0, 2.0))
	left = clampf(left * flicker(time_s, 3.0, 0.07), 0.0, 1.0)
	for i: int in _lights.size():
		_lights[i].light_energy = _full[i] * left
	for look: ShaderMaterial in _glowing:
		look.set_shader_parameter(&"strength", _glowing[look] * left)
	between_marks(ease_between(-1.0, length_s + 1.0, time_s))
	_lay(clampf(time_s / length_s, 0.0, 1.0), left)
	darkness = maxf(1.0 - ease_between(0.0, 1.1, time_s), ease_between(OUT_S + 0.15, length_s - 0.1, time_s))


## The poster stands on the lower edge at the right side.
func _lay(gone: float, left: float) -> void:
	var high: float = _size.y * (1.0 + POSTER_NEARER * gone)
	_poster.size = Vector2(high * _poster.texture.get_width() / _poster.texture.get_height(), high)
	_poster.position = Vector2(_size.x - _poster.size.x + 0.4 * (high - _size.y), 0.45 * (_size.y - high))
	(_poster.material as ShaderMaterial).set_shader_parameter(&"light", 0.03 + 0.97 * left)
