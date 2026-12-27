extends SceneTree
## Takes pictures of a set:
##   godot --path . --rendering-method forward_plus --resolution 1920x1080 -s res://teaser/sets/still.gd -- \
##       set=02_long_tunnel out=/folder at=0,0.5,1 [cameras=From,To] [walker=Way:0.4,Way2:0.1] [frames=24] [swing=10] [raw=1]
## at gives places between the two cameras. walker puts a stand-in with a lamp at a share of a way.

var _wish: Dictionary[String, String] = {}


func _initialize() -> void:
	for word: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = word.split("=", true, 1)
		if parts.size() == 2:
			_wish[parts[0]] = parts[1]
	_take.call_deferred()


func _take() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var shot: String = _wish.get("set", "")
	var place: TeaserSet = (load("res://teaser/sets/%s.tscn" % shot) as PackedScene).instantiate() as TeaserSet
	root.add_child(place)
	place.swing = float(_wish.get("swing", "0"))
	var names: PackedStringArray = _wish.get("cameras", "From,To").split(",")
	var from: Transform3D = (place.get_node("Cameras/" + names[0]) as Node3D).global_transform
	var to: Transform3D = (place.get_node("Cameras/" + names[1]) as Node3D).global_transform
	var camera: Camera3D = Camera3D.new()
	camera.fov = float(_wish.get("fov", "50"))
	camera.near = 0.05
	camera.far = 400.0
	root.add_child(camera)
	camera.make_current()
	for word: String in _wish.get("walker", "").split(",", false):
		var parts: PackedStringArray = word.split(":")
		_put_walker(place, place.get_node("Ways/" + parts[0]) as Path3D, float(parts[1]), parts.size() < 3)
	if _wish.has("ring"):
		(place.get_node("Water") as TeaserWater).ring(_vector(_wish["ring"]), 0.15)
	# env.<property>=<value> tries another setting of the environment.
	var air: WorldEnvironment = place.get_node("Environment") as WorldEnvironment
	# The same change of the air as in teaser/film/teaser_shot.gd, so that a picture shows what the film gets. raw=1 leaves it out.
	if not _wish.has("raw"):
		air.environment.tonemap_exposure *= 1.45
		air.environment.ambient_light_color = Color(0.34, 0.52, 0.62)
		air.environment.ambient_light_energy *= 2.2
	for key: String in _wish:
		if key.begins_with("env."):
			air.environment.set(key.trim_prefix("env."), str_to_var(_wish[key]))
	root.scaling_3d_scale = float(_wish.get("scale", "1"))
	var frames: int = int(_wish.get("frames", "24"))
	for text: String in _wish.get("at", "0").split(","):
		camera.global_transform = from.interpolate_with(to, float(text))
		if _wish.has("pos"):
			camera.global_position = _vector(_wish["pos"])
			camera.look_at(_vector(_wish["target"]))
		for i: int in frames:
			await process_frame
		var started: int = Time.get_ticks_usec()
		for i: int in 6:
			await RenderingServer.frame_post_draw
		var each: float = (Time.get_ticks_usec() - started) / 6000.0
		var file: String = "%s/%s_%s%s.jpg" % [_wish.get("out", "/tmp"), shot, _wish.get("name", ""), text]
		root.get_texture().get_image().save_jpg(file, 0.93)
		print("[still] %s  %.0f ms for each picture, %d objects, %d triangles" % [file, each,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()


func _vector(text: String) -> Vector3:
	var numbers: PackedFloat64Array = text.split_floats(",")
	return Vector3(numbers[0], numbers[1], numbers[2])


## Somebody 1.7 m tall with a lamp that shines ahead, only to judge the picture.
func _put_walker(place: Node3D, way: Path3D, share: float, lamp: bool) -> void:
	var length: float = way.curve.get_baked_length()
	var at: Transform3D = way.global_transform * way.curve.sample_baked_with_rotation(length * share)
	var ahead: Vector3 = -at.basis.z
	ahead = Vector3(ahead.x, 0.0, ahead.z).normalized()
	var walker: Node3D = Node3D.new()
	place.add_child(walker)
	walker.global_transform = Transform3D(Basis.looking_at(ahead), at.origin)
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.albedo_color = Color(0.09, 0.085, 0.07)
	coat.roughness = 0.85
	var skin: StandardMaterial3D = StandardMaterial3D.new()
	skin.albedo_color = Color(0.35, 0.22, 0.16)
	for part: Array in [[0.17, 0.72, Vector3(0.0, 1.15, 0.0), coat], [0.085, 0.86, Vector3(-0.1, 0.43, 0.06), coat],
			[0.085, 0.86, Vector3(0.1, 0.43, -0.08), coat], [0.055, 0.62, Vector3(-0.23, 1.12, 0.0), coat],
			[0.055, 0.62, Vector3(0.24, 1.12, -0.05), coat], [0.105, 0.25, Vector3(0.0, 1.6, -0.02), skin]]:
		var shape: CapsuleMesh = CapsuleMesh.new()
		shape.radius = part[0]
		shape.height = maxf(part[1], part[0] * 2.0)
		var piece: MeshInstance3D = MeshInstance3D.new()
		piece.mesh = shape
		piece.material_override = part[3]
		piece.position = part[2]
		walker.add_child(piece)
	if not lamp:
		return
	var beam: SpotLight3D = SpotLight3D.new()
	beam.position = Vector3(0.3, 0.95, -0.35)
	beam.rotation_degrees.x = 4.0
	beam.light_color = Color(1.0, 0.78, 0.5)
	beam.light_energy = float(_wish.get("beam", "9"))
	beam.spot_range = 38.0
	beam.spot_angle = 42.0
	beam.spot_attenuation = 0.8
	beam.spot_angle_attenuation = 0.7
	beam.shadow_enabled = true
	beam.light_volumetric_fog_energy = 1.0
	walker.add_child(beam)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.position = Vector3(0.3, 0.95, -0.35)
	glow.light_color = Color(1.0, 0.72, 0.42)
	glow.light_energy = float(_wish.get("glow", "1.2"))
	glow.omni_range = 7.0
	glow.shadow_enabled = true
	walker.add_child(glow)
