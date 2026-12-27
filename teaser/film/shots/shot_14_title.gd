extends TeaserShot
## Shot 14: the poster of the owner, as high as the screen and without black bars. At its left it passes into an
## old sluice at the end of a tunnel, with the title in cast letters. The picture stands still, as the owner wants
## it. In the end the lamps flicker and go out.

## Where the poster begins, as a share of the width of the screen: before the right edge of the sluice.
const POSTER_FROM: float = 0.485
## The current gets weak at these times, and is gone at the last one. film.plan has the sounds for them.
const FAINT_S: Array[float] = [5.95, 6.5]
const OUT_S: float = 7.05

var darkness: float = 0.0
var _poster: TextureRect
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
	poster.visible = true
	# It stands on the lower edge at the right side.
	poster.position = Vector2(size.x * POSTER_FROM, 0.0)
	poster.size = Vector2(size.x - poster.position.x, size.y)
	var own: float = size.y * poster.texture.get_width() / poster.texture.get_height()
	(poster.material as ShaderMaterial).set_shader_parameter(&"wider", 1.0 - own / poster.size.x)


func show_at(time_s: float, _step_s: float) -> void:
	# The film turns the camera a little for every exposure, so it has to be put back each time.
	camera.global_transform = mark("Cameras/From").global_transform
	var left: float = 1.0 - smoothstep(OUT_S - 0.10, OUT_S + 0.12, time_s)
	for faint_s: float in FAINT_S:
		left *= 1.0 - 0.6 * exp(-pow((time_s - faint_s) * 8.0, 2.0))
	for i: int in _lights.size():
		_lights[i].light_energy = _full[i] * left
	for look: ShaderMaterial in _glowing:
		look.set_shader_parameter(&"strength", _glowing[look] * left)
	(_poster.material as ShaderMaterial).set_shader_parameter(&"light", 0.03 + 0.97 * left)
	darkness = maxf(1.0 - ease_between(0.0, 0.7, time_s), ease_between(OUT_S + 0.15, length_s - 0.1, time_s))
