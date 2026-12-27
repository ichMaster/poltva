extends TeaserTown
## Shot 07: the town around the round reservoir at its work. She stands above it, seen from behind; the
## camera passes her and goes out over the water.

## Places of the camera and their times.
const WAY: Array[Vector4] = [Vector4(-1.07, 12.25, 29.8, -0.8), Vector4(-1.08, 12.2, 29.2, 0.4), Vector4(-1.1, 12.1, 28.2, 1.4), Vector4(-1.14, 11.95, 26.6, 2.3), Vector4(-1.0, 11.4, 23.7, 3.4), Vector4(-0.6, 10.3, 19.4, 4.7), Vector4(0.1, 8.8, 14.0, 6.0), Vector4(0.7, 7.4, 9.0, 7.1), Vector4(1.0, 6.5, 5.0, 8.0)]

var _her: TeaserFigure


func build() -> void:
	add_town()
	add_camera(50.0)
	fill_places("Work", WORKS)
	fill_places("Stand", STANDS)
	fill_places("Market", [&"trade", &"talk"])
	fill_places("InBoat", [&"sit"])
	for i: int in 9:
		var things: StringName = [&"none", &"bundle", &"lantern"][i % 3]
		add_walker("Walk%d" % (i + 1), &"walk" if i % 2 else &"stroll", 1.0 + 1.3 * i, 1.0 + 0.05 * i, things, 0.15)
	for i: int in 4:
		for k: int in 3:
			var clip: StringName = &"walk" if k != 1 else &"stroll"
			add_walker("Bridge%d" % (i + 1), clip, 3.0 + 7.0 * k + 2.0 * i, 1.15 + 0.07 * k, [&"lantern", &"none", &"bundle"][(i + k) % 3], 0.2 - 0.2 * k)
	remove_house(at(28.7, 182.3, 10.6))
	dim_lights_near(Vector3(-1.2, 12.0, 28.0), 5.5, 0.22)
	_her = add_person(&"myroslava", 1, &"none")
	_her.set_light(0.0)
	_her.position = Vector3(-1.72, 10.62, 27.05)
	_her.look_at_from_position(_her.position, Vector3(-3.0, 10.62, 0.0))
	_her.play(&"idle", 0.8, 1.0)


func show_at(time_s: float, _step_s: float) -> void:
	# Past her on her right side, where the frame has lost her before one could see more than her back.
	var from: Vector3 = on_way(WAY, time_s)
	aim(from, Vector3(-0.6, 9.4, 0.0).lerp(Vector3(0.2, 3.0, -14.0), ease_between(-0.5, length_s + 1.0, time_s)))
	hold_by_hand(time_s, 0.12, 0.4)
	_her.look_at_point(Vector3(-21.0, 6.0, 4.0), 1.0)
