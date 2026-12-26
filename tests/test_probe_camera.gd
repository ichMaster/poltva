extends GutTest
## The camera and the capture tool of the probe scene. Pictures cannot be drawn without a
## window, so the capture tool gets blank ones here; tools/capture.sh takes real ones.

const CAMERA: PackedScene = preload("res://level/probe_camera.tscn")
const CAPTURE_TOOL: PackedScene = preload("res://tools/probe/capture_tool.tscn")
## The number keeps two copies of the project that are tested at the same time apart.
static var _folder: String = ScratchFiles.path_of("probe_camera")
const HELD_KEYS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_SHIFT]

var _camera: ProbeCamera


## Notes what is on the screen at the moment of each picture.
class BlankCaptureTool:
	extends CaptureTool

	var size: Vector2i = PICTURE_SIZE
	var on_picture: Callable

	func _set_picture_size() -> void:
		pass

	func _take_picture() -> Image:
		on_picture.call()
		return Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)


func before_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_camera = CAMERA.instantiate()
	add_child_autofree(_camera)
	# The tests move time themselves.
	_camera.set_process(false)


func after_each() -> void:
	for key: Key in HELD_KEYS:
		_send_key(key, false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func after_all() -> void:
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func test_starts_as_the_current_camera_at_the_first_viewpoint() -> void:
	assert_true(_camera.is_current())
	assert_almost_eq(_camera.fov, 75.0, 0.001)
	_assert_at_viewpoint(0)


func test_number_keys_reach_every_viewpoint_exactly() -> void:
	assert_eq(HallLayout.viewpoints().size(), 5)
	for index: int in [4, 2, 0, 3, 1]:
		_send_key(KEY_1 + index)
		_assert_at_viewpoint(index)


func test_viewpoints_are_inside_the_hall() -> void:
	for viewpoint: Dictionary in HallLayout.viewpoints():
		var point: Vector3 = HallLayout.vector(viewpoint["position"])
		assert_eq(_camera.clamp_to_hall(point), point, str(viewpoint["name"]))


func test_any_point_is_brought_inside_the_hall() -> void:
	for x: float in [-50.0, -8.9, -3.1, 0.0, 2.9, 6.0, 50.0]:
		for y: float in [-20.0, -1.0, 0.2, 5.0, 12.0, 40.0]:
			for z: float in [-90.0, 0.0, 90.0]:
				_assert_inside(_camera.clamp_to_hall(Vector3(x, y, z)))


func test_flight_in_any_direction_ends_inside_the_hall() -> void:
	for viewpoint: int in 5:
		for key: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E]:
			_camera.go_to_viewpoint(viewpoint)
			_hold([key, KEY_SHIFT], 10.0, 0.05)
			_assert_inside(_camera.position)


func test_the_canal_edge_stops_the_camera_instead_of_lifting_it() -> void:
	_camera.look_at_from_position(Vector3(0.0, -1.0, 0.0), Vector3(1.0, -1.0, 0.0))
	_hold([KEY_W], 5.0, 1.0 / 60.0)
	assert_almost_eq(_camera.position.y, -1.0, 0.001)
	assert_between(_camera.position.x, 2.0, 3.0)


func test_letters_fly_along_the_view() -> void:
	var start: Vector3 = Vector3(0.0, 4.0, 0.0)
	var expected: Dictionary[Key, Vector3] = {
		KEY_W: Vector3.RIGHT, KEY_S: Vector3.LEFT, KEY_A: Vector3.FORWARD,
		KEY_D: Vector3.BACK, KEY_E: Vector3.UP, KEY_Q: Vector3.DOWN,
	}
	for key: Key in expected:
		_camera.look_at_from_position(start, start + Vector3.RIGHT)
		_hold([key], 0.5, 0.1)
		var moved: Vector3 = _camera.position - start
		assert_almost_eq(
			moved.normalized(), expected[key], Vector3.ONE * 0.001, OS.get_keycode_string(key)
		)
		assert_almost_eq(moved.length(), _camera.speed_m_s * 0.5, 0.001)


func test_speed_does_not_depend_on_the_frame_rate() -> void:
	var ends: Array[Vector3] = []
	for step: float in [1.0 / 144.0, 1.0 / 60.0, 0.25]:
		_camera.go_to_viewpoint(0)
		_hold([KEY_W, KEY_D, KEY_E], 1.0, step)
		ends.append(_camera.position)
	assert_almost_eq(ends[1], ends[0], Vector3.ONE * 0.001)
	assert_almost_eq(ends[2], ends[0], Vector3.ONE * 0.001)


func test_shift_and_a_number_go_to_a_zone_and_the_number_alone_returns_to_the_hall() -> void:
	var zone: Zone = _add_zone(5, Vector3(0.0, -1.45, -27.8), Vector3(0.0, -1.55, -51.5))
	_send_key(KEY_5, true, true)
	var eyes: Vector3 = zone.get_entry(WaterSystem.State.WORKING) + Vector3.UP * _camera.eye_height_m
	assert_almost_eq(_camera.global_position, eyes, Vector3.ONE * 0.001)
	assert_almost_eq(-_camera.global_basis.z, Vector3.FORWARD, Vector3.ONE * 0.001, "along the zone")
	_hold([KEY_W], 5.0, 0.1)
	assert_almost_eq(_camera.position.z, eyes.z - 5.0 * _camera.speed_m_s, 0.01, "the hall does not hold it")
	_send_key(KEY_2)
	_assert_at_viewpoint(1)
	_hold([KEY_W, KEY_SHIFT], 10.0, 0.05)
	_assert_inside(_camera.position)


func test_the_camera_does_not_leave_the_level() -> void:
	_add_zone(6, Vector3(0.0, -1.45, -78.0), Vector3(0.0, -1.55, -89.0))
	for key: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E]:
		_send_key(KEY_6, true, true)
		_hold([key, KEY_SHIFT], 30.0, 0.05)
		assert_true(_camera.level_bounds.grow(0.01).has_point(_camera.position), str(_camera.position))


func test_two_keys_are_not_faster_than_one_and_shift_is() -> void:
	var start: Vector3 = _camera.position
	_hold([KEY_W, KEY_E], 0.5, 0.1)
	assert_almost_eq(start.distance_to(_camera.position), _camera.speed_m_s * 0.5, 0.001)
	_camera.go_to_viewpoint(0)
	_hold([KEY_W, KEY_SHIFT], 0.5, 0.1)
	assert_gt(start.distance_to(_camera.position), _camera.speed_m_s * 0.5 * 1.5)


func test_keys_work_with_a_ukrainian_layout() -> void:
	var start: Vector3 = _camera.position
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = KEY_W
	event.keycode = "Ц".unicode_at(0) as Key
	event.pressed = true
	_send(event)
	_camera._process(0.5)
	assert_gt(start.distance_to(_camera.position), 1.0)


func test_function_keys_ask_for_a_slow_change_of_the_water() -> void:
	var states: Dictionary[Key, WaterSystem.State] = {
		KEY_F1: WaterSystem.State.DROUGHT,
		KEY_F3: WaterSystem.State.SURGE,
		KEY_F2: WaterSystem.State.WORKING,
	}
	for key: Key in states:
		var height: float = WaterSystem.get_height()
		_send_key(key)
		assert_eq(WaterSystem.get_state(), states[key])
		assert_true(WaterSystem.is_moving(), "the water takes its time")
		assert_almost_eq(WaterSystem.get_height(), height, 0.01, "no jump")


func test_function_keys_with_shift_change_the_water_at_once() -> void:
	var states: Dictionary[Key, WaterSystem.State] = {
		KEY_F1: WaterSystem.State.DROUGHT,
		KEY_F3: WaterSystem.State.SURGE,
		KEY_F2: WaterSystem.State.WORKING,
	}
	for key: Key in states:
		_send_key(key, true, true)
		assert_eq(WaterSystem.get_state(), states[key])
		assert_false(WaterSystem.is_moving())
		assert_almost_eq(
			WaterSystem.get_height(), WaterSystem.level_of(states[key]), 0.001
		)


func test_mouse_looks_only_after_a_click_and_escape_releases_it_then_quits() -> void:
	_camera.quit_requested.disconnect(get_tree().quit)
	watch_signals(_camera)
	var before: Basis = _camera.basis
	_move_mouse(Vector2(200.0, 0.0))
	assert_eq(_camera.basis, before, "a free mouse does not turn the camera")

	_click()
	_move_mouse(Vector2(200.0, 0.0))
	assert_gt((-_camera.basis.z).dot(before.x), 0.1, "the camera turned to the right")
	_send_key(KEY_ESCAPE)
	assert_false(_camera.is_looking())
	assert_signal_not_emitted(_camera, "quit_requested")
	_send_key(KEY_ESCAPE)
	assert_signal_emitted(_camera, "quit_requested")


func test_the_view_never_turns_over() -> void:
	_click()
	for pull: float in [-100000.0, 100000.0]:
		_move_mouse(Vector2(30.0, pull))
		assert_gt(_camera.basis.y.y, 0.0)
		assert_almost_eq(_camera.basis.x.y, 0.0, 0.001, "the horizon is level")


func test_h_hides_and_shows_the_interface() -> void:
	assert_true(_interface().visible)
	_send_key(KEY_H)
	assert_false(_interface().visible)
	_send_key(KEY_H)
	assert_true(_interface().visible)


func test_status_shows_the_state_and_the_height_of_the_water() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	_camera._process(1.0)
	var status: String = (_camera.get_node("%Status") as Label).text
	assert_string_contains(status, "посуха")
	assert_string_contains(status, "−1,50 м")


func test_disabled_controls_leave_the_camera_alone() -> void:
	_camera.set_controls_enabled(false)
	var before: Transform3D = _camera.transform
	_click()
	_move_mouse(Vector2(50.0, 50.0))
	_send_key(KEY_3)
	_send_key(KEY_F3)
	_send_key(KEY_H)
	_hold([KEY_W], 1.0, 0.1)
	assert_eq(_camera.transform, before)
	assert_eq(WaterSystem.get_state(), WaterSystem.State.WORKING)
	assert_true(_interface().visible)


func test_arguments_without_a_capture_mean_nothing_to_do() -> void:
	for arguments: PackedStringArray in [
		PackedStringArray(), PackedStringArray(["--measure=60", "--capture-states=surge"]),
	]:
		assert_null(CaptureTool.parse_arguments(arguments))


func test_arguments_are_read() -> void:
	var request: CaptureTool.Request = CaptureTool.parse_arguments(["--capture=/a b/c=d"])
	assert_eq(request.error, "")
	assert_eq(request.folder, "/a b/c=d")
	assert_eq(request.pictures().keys(), ["working"])
	assert_eq(request.pictures()["working"].size(), HallLayout.viewpoints().size())

	request = CaptureTool.parse_arguments(
		["--unknown", "--capture-states=surge,drought", "--capture=/a"]
	)
	assert_eq(request.error, "")
	assert_eq(request.states, PackedStringArray(["surge", "drought"]))


func test_wrong_arguments_are_refused() -> void:
	for arguments: PackedStringArray in [
		PackedStringArray(["--capture="]),
		PackedStringArray(["--capture=pictures"]),
		PackedStringArray(["--capture=/a", "--capture-states="]),
		PackedStringArray(["--capture=/a", "--capture-states=working,flood"]),
	]:
		assert_ne(CaptureTool.parse_arguments(arguments).error, "", str(arguments))


func test_the_tool_does_nothing_without_arguments() -> void:
	var tool: CaptureTool = CAPTURE_TOOL.instantiate()
	add_child_autofree(tool)
	var before: Transform3D = _camera.transform
	await wait_process_frames(5)
	assert_false(tool.is_capturing())
	assert_true(_interface().visible)
	assert_eq(_camera.transform, before)
	_send_key(KEY_2)
	_assert_at_viewpoint(1)


func test_capture_saves_every_viewpoint_and_state_without_the_interface() -> void:
	var tool: BlankCaptureTool = _capture_tool()
	var seen: Array[Dictionary] = []
	tool.on_picture = func() -> void:
		_send_key(KEY_H)
		_send_key(KEY_1)
		seen.append({
			"interface": _interface().visible,
			"state": WaterSystem.get_state(),
			"moving": WaterSystem.is_moving(),
			"position": _camera.position,
		})
	var code: int = await tool.capture(_request(["working", "drought"]))
	assert_eq(code, 0)
	assert_eq(seen.size(), 10)
	for index: int in seen.size():
		var viewpoint: Dictionary = HallLayout.viewpoints()[index % 5]
		var state: WaterSystem.State = (
			WaterSystem.State.WORKING if index < 5 else WaterSystem.State.DROUGHT
		)
		assert_false(seen[index]["interface"], "the interface is hidden")
		assert_eq(seen[index]["state"], state)
		assert_false(seen[index]["moving"])
		assert_eq(seen[index]["position"], HallLayout.vector(viewpoint["position"]))
		var path: String = _folder.path_join(
			"%s_%s.png" % ["working" if index < 5 else "drought", viewpoint["name"]]
		)
		assert_eq(Image.load_from_file(path).get_size(), Vector2i(1920, 1080), path)


func test_every_picture_of_the_surge_starts_it_again_and_is_taken_above_the_water() -> void:
	var tool: BlankCaptureTool = _capture_tool()
	var heights: Array[float] = []
	tool.on_picture = func() -> void: heights.append(_camera.position.y)
	watch_signals(WaterSystem)
	assert_eq(await tool.capture(_request(["surge"])), 0)
	assert_signal_emit_count(WaterSystem, "water_state_changed", 9)
	assert_eq(heights.size(), 5)
	for height: float in heights:
		assert_gt(height, WaterSystem.get_height())


func test_capture_reports_what_it_could_not_save() -> void:
	var tool: BlankCaptureTool = _capture_tool()
	tool.on_picture = func() -> void: pass
	tool.size = Vector2i(3840, 2160)
	assert_eq(await tool.capture(_request(["working"])), 1, "wrong size")
	tool.size = CaptureTool.PICTURE_SIZE
	var request: CaptureTool.Request = _request(["working"])
	request.folder = "/dev/null/pictures"
	assert_eq(await tool.capture(request), 1, "a folder that cannot exist")
	assert_engine_error("Method/function failed")
	assert_false(tool.is_capturing())


func _assert_at_viewpoint(index: int) -> void:
	var viewpoint: Dictionary = HallLayout.viewpoints()[index]
	var point: Vector3 = HallLayout.vector(viewpoint["position"])
	var view: Vector3 = point.direction_to(HallLayout.vector(viewpoint["target"]))
	assert_eq(_camera.global_position, point, str(viewpoint["name"]))
	assert_almost_eq(-_camera.global_basis.z, view, Vector3.ONE * 0.0001, "looks at the target")


func _assert_inside(point: Vector3) -> void:
	var hall: Dictionary = HallLayout.section("hall")
	var spring_y: float = hall["vault_spring_y"]
	var across: float = absf(point.x) / 9.0
	var above: float = maxf(point.y - spring_y, 0.0) / (float(hall["vault_apex_y"]) - spring_y)
	assert_lt(across * across + above * above, 1.0, "under the vault %s" % point)
	assert_lt(absf(point.z), 22.5, "between the end walls %s" % point)
	var over_canal: bool = absf(point.x) < float(hall["canal_half_width"])
	var floor_y: float = hall["canal_bed_y"] if over_canal else hall["quay_y"]
	assert_gt(point.y, floor_y, "above the floor %s" % point)


func _add_zone(number: int, entry: Vector3, floor_middle: Vector3) -> Zone:
	var zone: Zone = Zone.new()
	zone.number = number
	var ground: Block = Block.new()
	ground.size = Vector3(3.0, 0.2, 20.0)
	ground.position = floor_middle
	var marker: Marker3D = Marker3D.new()
	marker.name = "Entry"
	marker.position = entry
	var parts: Dictionary[String, Node3D] = {"Floor": ground, "Markers": marker}
	for part: String in parts:
		var parent: Node3D = Node3D.new()
		parent.name = part
		parent.add_child(parts[part])
		zone.add_child(parent)
	add_child_autofree(zone)
	return zone


func _interface() -> CanvasLayer:
	return get_tree().get_first_node_in_group("probe_ui")


func _hold(keys: Array[Key], seconds: float, step: float) -> void:
	for key: Key in keys:
		_send_key(key)
	for index: int in roundi(seconds / step):
		_camera._process(step)
	for key: Key in keys:
		_send_key(key, false)


func _send_key(key: Key, pressed: bool = true, shift: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	event.shift_pressed = shift
	_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _click() -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		_send(event)


func _move_mouse(pixels: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = pixels
	event.screen_relative = pixels
	_send(event)


func _capture_tool() -> BlankCaptureTool:
	var tool: BlankCaptureTool = BlankCaptureTool.new()
	tool.settle_frames = 1
	tool.settle_frames_after_water = 1
	add_child_autofree(tool)
	return tool


func _request(states: PackedStringArray) -> CaptureTool.Request:
	var request: CaptureTool.Request = CaptureTool.Request.new()
	request.folder = _folder
	request.states = states
	return request
