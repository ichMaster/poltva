extends TeaserShot
## Shot 01: black, drops, the ratchet of the crank. The filament glows up between her gloves. On the second
## half bar the camera is behind her: she lifts the lamp and goes into the dark. Her face is never seen.

const HALF_BAR_S: float = 3.34
const GLOWS_AT: float = 1.0
const FULL_AT: float = 3.0
const GOES_AT: float = 4.75
## She turns from the wall to the tunnel before she goes.
const TURNS_FROM_S: float = 3.75
const TURNS_PER_S: float = 2.0

const LAMP_LAYER: int = 1 << 9
const FILAMENT: Array[Vector3] = [Vector3(0.0010, 0.0020, -0.0788), Vector3(0.0030, 0.0125, -0.0771), Vector3(0.0051, 0.0085, -0.0779), Vector3(0.0071, 0.0125, -0.0766),
		Vector3(0.0092, 0.0085, -0.0773), Vector3(0.0112, 0.0125, -0.0757), Vector3(0.0133, 0.0085, -0.0761), Vector3(0.0153, 0.0125, -0.0746),
		Vector3(0.0174, 0.0085, -0.0748), Vector3(0.0194, 0.0125, -0.0728), Vector3(0.0215, 0.0085, -0.0728), Vector3(0.0235, 0.0020, -0.0724)]

var _her: TeaserFigure
var _edge: OmniLight3D
var _filament: StandardMaterial3D
## The lights of the tunnel beyond. They come only with her lamp: before that nothing else is lit.
var _others: Array[Light3D] = []
var _full: Array[float] = []
var _lifted: bool = false
var _gone: bool = false


func build() -> void:
	cuts = [HALF_BAR_S]
	add_set("01_crank")
	add_camera(18.5)
	air.volumetric_fog_density *= 0.4
	_others = [light("Far"), light("Rim")]
	_her = add_person(&"myroslava", 1, &"lamp")
	_her.has_gun = false
	_her.global_transform = mark("Places/Stand").global_transform
	_her.play(&"crank_lamp", 1.0, 0.0)
	# What comes back from the bricks before her lights the backs of her hands.
	_edge = add_light(_her.global_transform * Vector3(-0.15, 1.35, -0.95), Color(1.0, 0.68, 0.38), 0.0, 3.0, true, 0.2)
	_edge.light_specular = 0.0


## Seen from so near the glass would only be a white spot. One should see the filament in it, and the crank.
func _dim_glass(light: float) -> void:
	var lamp: Node3D = _her.get_lamp()
	if _filament == null:
		_filament = _make_filament(lamp.get_node("Shape") as Node3D)
	_filament.emission_energy_multiplier = 26.0 * light
	var near: OmniLight3D = lamp.get_node("Shape/Near") as OmniLight3D
	# It hangs a hand's breadth before the glass: it is meant for the hands, not for the lamp itself.
	near.light_energy *= 0.4
	(lamp.get_node("Shape/Spot") as SpotLight3D).light_specular = 0.0
	near.light_cull_mask = near.light_cull_mask & ~LAMP_LAYER
	for mesh: Node in lamp.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).layers = LAMP_LAYER
		(mesh as MeshInstance3D).set_instance_shader_parameter(&"burning", light * 0.17)


## A short zigzag of wire, where the camera sees the middle of the glass.
func _make_filament(shape: Node3D) -> StandardMaterial3D:
	var matter: StandardMaterial3D = StandardMaterial3D.new()
	matter.albedo_color = Color.BLACK
	matter.emission_enabled = true
	matter.emission = Color(1.0, 0.66, 0.32)
	for i: int in FILAMENT.size() - 1:
		var from: Vector3 = FILAMENT[i]
		var to: Vector3 = FILAMENT[i + 1]
		var wire: MeshInstance3D = MeshInstance3D.new()
		var mesh: CapsuleMesh = CapsuleMesh.new()
		mesh.radius = 0.0004
		mesh.height = from.distance_to(to) + 0.001
		wire.mesh = mesh
		wire.material_override = matter
		wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wire.transform = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5)
		shape.add_child(wire)
	return matter


func show_at(time_s: float, _step_s: float) -> void:
	if time_s >= HALF_BAR_S and not _lifted:
		_lifted = true
		_her.play(&"lift_lamp", 1.1, 0.12)
	if not _gone:
		var stand: Transform3D = mark("Places/Stand").global_transform
		var curve: Curve3D = way("Walk").curve
		var ahead: Vector3 = way("Walk").global_transform.basis * (curve.sample_baked(0.25) - curve.sample_baked(0.0))
		var turned: Basis = Basis.looking_at(Vector3(ahead.x, 0.0, ahead.z))
		_her.global_transform = Transform3D(stand.basis.orthonormalized().slerp(turned, ease_between(TURNS_FROM_S, GOES_AT, time_s)), stand.origin)
	if time_s >= HALF_BAR_S:
		# Away from the camera, so that one does not see her cheek when she turns.
		var head: Vector3 = _her.place_of("head").origin
		_her.look_at_point(head + (head - camera.global_position) * 3.0, 0.75 * ease_between(HALF_BAR_S, TURNS_FROM_S + 0.4, time_s))
	if time_s >= GOES_AT and not _gone:
		_gone = true
		_her.walk_along(way("Walk"), &"stroll", 0.0, 0.95)
	# Every half turn of the crank gives a push of current, and the filament keeps a little more of it.
	var charge: float = pow(ease_between(GLOWS_AT - 0.2, FULL_AT, time_s), 1.3)
	var push: float = pow(0.5 + 0.5 * sin(TAU * TURNS_PER_S * 2.0 * time_s - 1.2), 2.0)
	var light: float = charge * lerpf(0.25 + 0.75 * push, 1.0, smoothstep(2.2, FULL_AT + 0.6, time_s))
	_her.set_light(light)
	if time_s < HALF_BAR_S:
		_dim_glass(light)
	_edge.light_energy = 0.55 * light
	if _full.is_empty():
		for other: Light3D in _others:
			_full.append(other.light_energy)
	for i: int in _others.size():
		_others[i].light_energy = _full[i] * 0.5 * ease_between(GOES_AT, length_s + 0.6, time_s)
	var hers: Transform3D = mark("Places/Stand").global_transform
	if time_s < HALF_BAR_S:
		var share: float = time_s / HALF_BAR_S
		# Not nearer than 0.9 m: her bare fingers are made for that.
		var lamp: Vector3 = Vector3(-0.03, 1.135, -0.34)
		aim(hers * (lamp + Vector3(0.63, 0.065 + 0.03 * share, -0.28 + 0.10 * share) * 1.45), hers * lamp)
		camera.fov = 18.5
		hold_by_hand(time_s, 0.12, 0.5)
		focus(0.95, 0.10, 0.6)
	else:
		var share: float = ease_between(HALF_BAR_S - 1.5, length_s + 1.0, time_s)
		between_marks(share)
		camera.fov = 44.0
		hold_by_hand(time_s, 0.15, 0.5)
		focus(3.0, 0.03, 0.2)
