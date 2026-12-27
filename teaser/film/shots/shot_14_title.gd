extends TeaserShot
## Shot 14: the poster of the owner, as high as the screen and without black bars. At its left it passes into an
## old sluice at the end of a tunnel, with the title in cast letters. The picture stands still, as the owner wants
## it. In the end the lamps flicker and go out.

## Where the poster begins, as a share of the width of the screen: before the right edge of the sluice.
const POSTER_FROM: float = 0.485
## In an upright picture the sluice is over the poster. Then this is where the poster begins, as a share of the
## height, and by how much it is drawn out there, as a share of its own height.
const UPRIGHT_FROM: float = 0.2083
const UPRIGHT_WIDER: float = 0.0577
## The camera stands farther away, and its picture is shifted down by this share of half its height.
const UPRIGHT_AT: Vector3 = Vector3(0.0, 1.25, 9.05)
const UPRIGHT_SHIFT: float = 0.565
## The lantern hangs lower, so that one sees it.
const UPRIGHT_LANTERN_M: float = -0.32
## The current gets weak at these times, and is gone at the last one. film.plan has the sounds for them.
const FAINT_S: Array[float] = [5.15, 5.7]
const OUT_S: float = 6.25
## Soon after that nothing is left of the picture. The names of the authors stand in the dark, see texts.plan.
const BLACK_AFTER_S: float = 0.8

var darkness: float = 0.0
var _poster: TextureRect
var _is_upright: bool = false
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
	_is_upright = size.y > size.x
	if _is_upright:
		_lay_under(poster.material as ShaderMaterial, size)
		return
	# It stands on the lower edge at the right side.
	poster.position = Vector2(size.x * POSTER_FROM, 0.0)
	poster.size = Vector2(size.x - poster.position.x, size.y)
	var own: float = size.y * poster.texture.get_width() / poster.texture.get_height()
	(poster.material as ShaderMaterial).set_shader_parameter(&"wider", 1.0 - own / poster.size.x)


## The poster is as wide as an upright picture and stands under the sluice.
func _lay_under(look: ShaderMaterial, size: Vector2) -> void:
	_poster.position = Vector2(0.0, size.y * UPRIGHT_FROM)
	_poster.size = Vector2(size.x, size.x * _poster.texture.get_height() / _poster.texture.get_width() / (1.0 - UPRIGHT_WIDER))
	look.set_shader_parameter(&"from_above", true)
	look.set_shader_parameter(&"wider", UPRIGHT_WIDER)
	look.set_shader_parameter(&"drawn_out_until", 0.122)
	look.set_shader_parameter(&"gone_at", 0.128)
	look.set_shader_parameter(&"full_at", 0.135)
	(stage.get_node("Lanterns/Lantern") as Node3D).position.y += UPRIGHT_LANTERN_M
	# The lens is shifted, not the camera turned, so the letters stay upright.
	var high: float = 2.0 * camera.near * tan(deg_to_rad(camera.fov) * 0.5)
	camera.set_frustum(high, Vector2(0.0, -UPRIGHT_SHIFT * high * 0.5), camera.near, camera.far)


func show_at(time_s: float, _step_s: float) -> void:
	# The film turns the camera a little for every exposure, so it has to be put back each time.
	camera.global_transform = Transform3D(Basis.IDENTITY, UPRIGHT_AT) if _is_upright else mark("Cameras/From").global_transform
	var left: float = 1.0 - smoothstep(OUT_S - 0.10, OUT_S + 0.12, time_s)
	for faint_s: float in FAINT_S:
		left *= 1.0 - 0.6 * exp(-pow((time_s - faint_s) * 8.0, 2.0))
	for i: int in _lights.size():
		_lights[i].light_energy = _full[i] * left
	for look: ShaderMaterial in _glowing:
		look.set_shader_parameter(&"strength", _glowing[look] * left)
	(_poster.material as ShaderMaterial).set_shader_parameter(&"light", 0.03 + 0.97 * left)
	darkness = maxf(1.0 - ease_between(0.0, 0.7, time_s), ease_between(OUT_S + 0.1, OUT_S + BLACK_AFTER_S, time_s))
