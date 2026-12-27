class_name TeaserShot
extends Node3D
## One shot of the teaser. The film tells it the time with show_at(), and a shot shows for the same time
## always the same picture: nothing in it depends on the clock of the machine or on chance.

## The film is a little brighter than the sets, and what no lamp reaches is cold.
const BRIGHTER: float = 1.45
const SHADOWS: Color = Color(0.34, 0.52, 0.62)
const SETS: String = "res://teaser/sets/%s.tscn"
const FIGURE: PackedScene = preload("res://teaser/people/figure.tscn")

## Of the shot, in seconds.
var length_s: float = 3.0
var camera: Camera3D
var stage: Node3D
var air: Environment
## Times at which the camera is somewhere else at once. The fog of the renderer settles there anew.
var cuts: PackedFloat64Array = []
## Width to height of the picture between the black bars.
var shape: float = 2.39
var _shake_seed: int = 0
## Nodes that would follow the clock of the engine. The film lets time pass for them itself.
var _clocks: Array[Node] = []


## The set and everything that stays. Called once, before the first show_at().
func build() -> void:
	pass


## What lies flat over the picture: the poster and the title. Only the last shot shows them.
func lay_over(poster: TextureRect, title: TextureRect, _size: Vector2) -> void:
	poster.visible = false
	title.visible = false


## Finds everything below that moves by itself and stops it. Called after build().
func take_clocks() -> void:
	for node: Node in find_children("*", "", true, false):
		if node.is_processing() and node.has_method(&"_process"):
			node.set_process(false)
			_clocks.append(node)
	# The hand of a child follows the one who leads it.
	_clocks.sort_custom(func(a: Node, b: Node) -> bool: return a.process_priority < b.process_priority)


func let_pass(step_s: float) -> void:
	for node: Node in _clocks:
		if is_instance_valid(node):
			node.call(&"_process", step_s)


## The place of a shot, from teaser/sets/. Its own lights, air and water come with it.
func add_set(set_name: String) -> Node3D:
	stage = (load(SETS % set_name) as PackedScene).instantiate()
	add_child(stage)
	for node: Node in stage.find_children("*", "WorldEnvironment", true, false):
		air = (node as WorldEnvironment).environment
	air.tonemap_exposure *= BRIGHTER
	air.ambient_light_color = SHADOWS
	air.ambient_light_energy *= 2.2
	return stage


func mark(path: String) -> Marker3D:
	return stage.get_node(path) as Marker3D


func way(way_name: String) -> Path3D:
	return stage.get_node("Ways/" + way_name) as Path3D


## A way of the film's own, for sets that have none here.
func add_way(points: Array[Vector3]) -> Path3D:
	var path: Path3D = Path3D.new()
	path.curve = Curve3D.new()
	for i: int in points.size():
		var ahead: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		path.curve.add_point(points[i], -ahead, ahead)
	add_child(path)
	return path


## The lights of the set by their names, so that a shot can turn them down and put them out.
func light(light_name: String) -> Light3D:
	return stage.find_child(light_name, true, false) as Light3D


func no_shadow_of(root: Node) -> void:
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Somebody who faces a mark of the set and does something there.
func add_person_at(who: StringName, number: int, place: String, clip: StringName, from_s: float = 0.0, things: StringName = &"none") -> TeaserFigure:
	var person: TeaserFigure = add_person(who, number, things)
	person.global_transform = mark(place).global_transform
	person.play(clip, 0.92 + 0.16 * fposmod(float(number) * 0.618, 1.0), from_s)
	return person


func add_person(who: StringName, number: int, things: StringName = &"none") -> TeaserFigure:
	var person: TeaserFigure = FIGURE.instantiate()
	person.who = who
	person.number = number
	add_child(person)
	person.carry(things)
	return person


## The camera between two places of the set, From and To, as far as share says.
func between_marks(share: float, from: String = "Cameras/From", to: String = "Cameras/To") -> void:
	camera.global_transform = mark(from).global_transform.interpolate_with(mark(to).global_transform, share)


## time_s runs from 0 to length_s, step_s is what has gone by since the last call.
func show_at(_time_s: float, _step_s: float) -> void:
	pass


func add_camera(field_of_view: float) -> Camera3D:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = field_of_view
	camera.near = 0.04
	camera.far = 400.0
	add_child(camera)
	return camera


## The air of all shots. What a shot wants otherwise it changes in the environment that comes back.
func add_air(fog_density: float, fog_length_m: float = 48.0) -> Environment:
	var node: WorldEnvironment = WorldEnvironment.new()
	node.name = "Air"
	air = Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color.BLACK
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.55, 0.62, 0.66)
	air.ambient_light_energy = 0.02
	air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	air.tonemap_mode = Environment.TONE_MAPPER_AGX
	air.tonemap_exposure = 1.25
	air.ssao_enabled = true
	air.ssao_radius = 1.2
	air.ssao_intensity = 2.2
	air.ssil_enabled = true
	air.ssil_radius = 4.0
	air.ssil_intensity = 0.9
	air.ssr_enabled = true
	air.ssr_max_steps = 96
	air.ssr_fade_in = 0.05
	air.ssr_fade_out = 1.5
	air.glow_enabled = true
	air.glow_intensity = 0.55
	air.glow_strength = 1.05
	air.glow_bloom = 0.02
	air.glow_hdr_threshold = 0.9
	air.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	air.volumetric_fog_enabled = fog_density > 0.0
	air.volumetric_fog_density = fog_density
	air.volumetric_fog_albedo = Color(0.86, 0.84, 0.78)
	air.volumetric_fog_length = fog_length_m
	air.volumetric_fog_detail_spread = 1.6
	air.volumetric_fog_ambient_inject = 0.0
	air.volumetric_fog_anisotropy = 0.35
	air.volumetric_fog_temporal_reprojection_enabled = true
	air.volumetric_fog_temporal_reprojection_amount = 0.85
	node.environment = air
	add_child(node)
	return air


## A flame or a filament: a light that throws shadows and hangs in the fog.
func add_light(place: Vector3, colour: Color, energy: float, reach_m: float, throws_shadows: bool = true, fog: float = 1.0, parent: Node3D = self) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = reach_m
	light.omni_attenuation = 1.3
	light.light_size = 0.03
	light.shadow_enabled = throws_shadows
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.2
	light.light_volumetric_fog_energy = fog
	parent.add_child(light)
	light.position = place
	return light


## How a flame burns: about 1, never the same, the same again for the same time.
static func flicker(time_s: float, number: float, amount: float = 0.12) -> float:
	var t: float = time_s + number * 17.31
	return 1.0 + amount * (0.5 * sin(t * 9.1 + number) + 0.3 * sin(t * 17.7 + 2.0 * number) + 0.35 * sin(t * 3.3 + number * 5.0))


## Called after the people have moved for this time.
func settle(_time_s: float) -> void:
	pass


## A share of the way between two times, slow at both ends.
static func ease_between(from_s: float, to_s: float, time_s: float) -> float:
	return smoothstep(0.0, 1.0, clampf((time_s - from_s) / (to_s - from_s), 0.0, 1.0))


## A smooth way through places given for times: Vector4(x, y, z, time). Catmull-Rom.
static func on_way(points: Array[Vector4], time_s: float) -> Vector3:
	var last: int = points.size() - 1
	if time_s <= points[0].w:
		return _xyz(points[0])
	if time_s >= points[last].w:
		return _xyz(points[last])
	var i: int = 0
	while points[i + 1].w < time_s:
		i += 1
	var share: float = (time_s - points[i].w) / (points[i + 1].w - points[i].w)
	return _xyz(points[i]).cubic_interpolate_in_time(_xyz(points[i + 1]), _xyz(points[maxi(i - 1, 0)]), _xyz(points[mini(i + 2, last)]), share,
			points[i + 1].w - points[i].w,
			points[maxi(i - 1, 0)].w - points[i].w if i > 0 else -(points[i + 1].w - points[i].w),
			points[mini(i + 2, last)].w - points[i].w if i + 2 <= last else 2.0 * (points[i + 1].w - points[i].w))


static func _xyz(v: Vector4) -> Vector3:
	return Vector3(v.x, v.y, v.z)


## A hand that holds the camera: turns it a little and moves it, more with strength.
func hold_by_hand(time_s: float, strength: float, pace: float = 1.0) -> void:
	var t: float = time_s * pace + float(_shake_seed) * 31.7
	var turn: Vector3 = Vector3(
			0.50 * sin(t * 2.1) + 0.32 * sin(t * 5.3 + 1.0) + 0.20 * sin(t * 11.9 + 2.0),
			0.55 * sin(t * 1.7 + 4.0) + 0.30 * sin(t * 4.7 + 2.6) + 0.18 * sin(t * 13.1),
			0.45 * sin(t * 1.3 + 2.0) + 0.20 * sin(t * 6.1))
	camera.rotation += turn * 0.012 * strength
	camera.position += camera.basis * Vector3(turn.y, turn.x, 0.0) * 0.02 * strength


func aim(from: Vector3, at: Vector3, roll: float = 0.0) -> void:
	camera.position = from
	camera.look_at_from_position(from, at, Vector3.UP if absf((at - from).normalized().y) < 0.99 else Vector3.FORWARD)
	if roll != 0.0:
		camera.rotate_object_local(Vector3.FORWARD, roll)


## Sharp at a distance, soft before and behind it. amount from 0 to about 0.2.
func focus(distance_m: float, amount: float, near_share: float = 0.5) -> void:
	var lens: CameraAttributesPractical = camera.attributes as CameraAttributesPractical
	if lens == null:
		lens = CameraAttributesPractical.new()
		camera.attributes = lens
	lens.dof_blur_far_enabled = amount > 0.0
	lens.dof_blur_far_distance = distance_m * 1.25
	lens.dof_blur_far_transition = distance_m * 1.6
	lens.dof_blur_near_enabled = amount > 0.0
	lens.dof_blur_near_distance = distance_m * near_share * 1.3
	lens.dof_blur_near_transition = distance_m * near_share
	lens.dof_blur_amount = amount
