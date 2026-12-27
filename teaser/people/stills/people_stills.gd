extends SceneTree
## Takes pictures of the people for whoever works on them:
##   godot --path . --rendering-method forward_plus --script res://teaser/people/stills/people_stills.gd -- <plan.json>
## The plan holds the size, the place of the pictures and a list of shots, see teaser/people/README.md.

var _plan: Dictionary = {}
var _view: SubViewport


func _initialize() -> void:
	_plan = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	_run.call_deferred()


func _vector(from: Variant, usual: Vector3 = Vector3.ZERO) -> Vector3:
	if from == null:
		return usual
	var list: Array = from
	return Vector3(float(list[0]), float(list[1]), float(list[2]))


func _run() -> void:
	var size: Array = _plan.get("size", [480, 640])
	for shot: Dictionary in _plan["shots"] as Array:
		var frames: Array = shot.get("times", [0.0])
		var strip: Image = null
		var started: int = Time.get_ticks_msec()
		_view = SubViewport.new()
		_view.size = Vector2i(int(size[0]), int(size[1]))
		if shot.has("size"):
			_view.size = Vector2i(int(shot["size"][0]), int(shot["size"][1]))
		_view.own_world_3d = true
		_view.msaa_3d = Viewport.MSAA_4X
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(_view)
		_build_stage(shot)
		var people: Array[TeaserFigure] = []
		var way: Path3D = null
		if shot.has("way"):
			way = Path3D.new()
			way.curve = Curve3D.new()
			for point: Variant in shot["way"] as Array:
				way.curve.add_point(_vector(point))
			_view.add_child(way)
		for person: Dictionary in shot["people"] as Array:
			var figure: TeaserFigure = (load("res://teaser/people/figure.tscn") as PackedScene).instantiate()
			figure.who = StringName(str(person["who"]))
			figure.number = int(person.get("number", -1))
			_view.add_child(figure)
			figure.set_process(false)
			figure.position = _vector(person.get("at"))
			figure.rotation.y = deg_to_rad(float(person.get("turn", 0.0)))
			figure.has_gun = bool(person.get("gun", true))
			figure.carry(StringName(str(person.get("carry", "none"))))
			figure.set_light(float(person.get("light", 1.0)))
			if person.has("speed"):
				figure.aside_m = float(person.get("aside", 0.0))
				figure.walk_along(way, StringName(str(person["clip"])), float(person.get("from", 0.0)), float(person["speed"]))
			else:
				figure.play(StringName(str(person.get("clip", "idle"))), 1.0, float(person.get("from", 0.0)))
			if person.has("look"):
				figure.look_at_point(_vector(person["look"]), float(person.get("weight", 1.0)))
			if person.has("touch"):
				figure.touch(_vector(person["touch"]), _vector(person["touch_normal"]), 1.0)
			figure.open_mouth(float(person.get("mouth", 0.0)))
			people.append(figure)
		if shot.has("crowd"):
			_add_crowd(shot["crowd"] as Dictionary, people)
		for index: int in (shot["people"] as Array).size():
			var person: Dictionary = shot["people"][index]
			if person.has("holds"):
				people[index].hold_hand_of(people[int(person["holds"])])
		var camera: Camera3D = _view.get_node("Camera")
		var passed: float = 0.0
		var spent_usec: int = 0
		var steps: int = 0
		for number: int in frames.size():
			var until: float = float(frames[number])
			while passed < until - 0.0001:
				var step: float = minf(1.0 / 60.0, until - passed)
				passed += step
				var before: int = Time.get_ticks_usec()
				for figure: TeaserFigure in people:
					figure.advance(step)
				spent_usec += Time.get_ticks_usec() - before
				steps += 1
			for figure: TeaserFigure in people:
				figure.show_pose()
			if bool(shot.get("follow", false)):
				camera.position = _vector(shot["eye"]) + people[0].global_position
			for wait: int in int(shot.get("settle", 4)):
				await process_frame
			var picture: Image = _view.get_texture().get_image()
			picture.convert(Image.FORMAT_RGB8)
			var columns: int = int(shot.get("columns", frames.size()))
			if strip == null:
				strip = Image.create(picture.get_width() * columns, picture.get_height() * ceili(float(frames.size()) / columns), false, Image.FORMAT_RGB8)
			strip.blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), Vector2i(number % columns * picture.get_width(), number / columns * picture.get_height()))
		strip.save_jpg("%s/%s.jpg" % [_plan["folder"], shot["name"]], 0.92)
		print("[stills] %s, %d ms, %d people take %.2f ms in a picture" % [shot["name"], Time.get_ticks_msec() - started, people.size(), spent_usec / 1000.0 / maxf(steps, 1.0)])
		_view.free()
	quit()


## Many people who flee side by side on ways of their own.
func _add_crowd(crowd: Dictionary, people: Array[TeaserFigure]) -> void:
	var who: Array = crowd["who"]
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = 7
	for index: int in int(crowd["count"]):
		var way: Path3D = Path3D.new()
		way.curve = Curve3D.new()
		var x: float = chance.randf_range(-1.0, 1.0) * float(crowd.get("wide", 4.0))
		var bend: float = chance.randf_range(-0.6, 0.6)
		var z: float = float(crowd.get("start", -14.0))
		for point: Vector3 in [Vector3(x, 0, z), Vector3(x + bend, 0, z * 0.5), Vector3(x, 0, 0), Vector3(x - bend, 0, 20)]:
			way.curve.add_point(point)
		_view.add_child(way)
		var figure: TeaserFigure = (load("res://teaser/people/figure.tscn") as PackedScene).instantiate()
		figure.who = StringName(str(who[index % who.size()]))
		figure.number = -1 if index < who.size() else index
		_view.add_child(figure)
		figure.set_process(false)
		if index % 5 == 0:
			figure.carry(&"lantern")
		elif index % 5 == 2:
			figure.carry(&"bundle")
		figure.walk_along(way, &"run_scared", chance.randf_range(0.0, 11.0), chance.randf_range(0.9, 1.1) * figure.speed_of(&"run_scared"))
		people.append(figure)


func _build_stage(shot: Dictionary) -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	var air: Environment = Environment.new()
	air.background_mode = Environment.BG_COLOR
	var back: Array = shot.get("back", [0.02, 0.018, 0.016])
	air.background_color = Color(float(back[0]), float(back[1]), float(back[2]))
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.62, 0.72, 0.80)
	air.ambient_light_energy = float(shot.get("ambient", 0.12))
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	air.tonemap_exposure = float(shot.get("exposure", 1.0))
	air.ssao_enabled = true
	air.ssao_radius = 0.25
	air.ssao_intensity = 1.5
	air.glow_enabled = true
	air.glow_intensity = 0.4
	world.environment = air
	_view.add_child(world)
	var floor_mesh: PlaneMesh = PlaneMesh.new()
	floor_mesh.size = Vector2(30.0, 30.0)
	var stone: StandardMaterial3D = StandardMaterial3D.new()
	stone.albedo_color = Color(0.16, 0.13, 0.11)
	stone.roughness = 0.75
	var lines: Image = Image.create(64, 64, false, Image.FORMAT_RGB8)
	lines.fill(Color(1, 1, 1))
	for i: int in 64:
		lines.set_pixel(i, 0, Color(0.4, 0.4, 0.4))
		lines.set_pixel(0, i, Color(0.4, 0.4, 0.4))
	stone.albedo_texture = ImageTexture.create_from_image(lines)
	stone.uv1_scale = Vector3(60.0, 60.0, 1.0)
	floor_mesh.material = stone
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = floor_mesh
	ground.visible = bool(shot.get("floor", true))
	_view.add_child(ground)
	if shot.has("wall"):
		var wall: MeshInstance3D = MeshInstance3D.new()
		wall.mesh = floor_mesh
		wall.rotation.x = PI * 0.5
		wall.position = _vector(shot["wall"])
		_view.add_child(wall)
	var lamps: Array = shot.get("lamps", [{"at": [1.6, 2.4, -1.8], "energy": 5.0}, {"at": [-2.2, 1.8, 1.6], "energy": 2.0}])
	for lamp: Dictionary in lamps:
		var light: OmniLight3D = OmniLight3D.new()
		light.position = _vector(lamp["at"])
		light.light_energy = float(lamp["energy"])
		var color: Array = lamp.get("color", [1.0, 0.72, 0.44])
		light.light_color = Color(float(color[0]), float(color[1]), float(color[2]))
		light.omni_range = 9.0
		light.light_size = 0.06
		light.shadow_enabled = true
		light.shadow_bias = 0.03
		light.shadow_normal_bias = 0.8
		_view.add_child(light)
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera"
	camera.fov = float(shot.get("fov", 35.0))
	camera.near = 0.02
	_view.add_child(camera)
	camera.look_at_from_position(_vector(shot.get("eye"), Vector3(0.0, 1.2, -4.0)), _vector(shot.get("to"), Vector3(0.0, 0.9, 0.0)))
	camera.current = true
