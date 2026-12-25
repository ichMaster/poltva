extends GutTest
## The bodies of the people, measured on the real meshes as the shader poses them: what the clips
## look like in numbers, how one passes into the next, and what is shown from near and from afar.

const STEP_S: float = 1.0 / 60.0
const ASKED_FOR: Array[StringName] = [
	&"idle", &"stroll", &"walk", &"sit", &"eat", &"work_table", &"work_low", &"trade", &"talk", &"look",
	&"back_away", &"hurry", &"climb", &"help",
]
const NAMED: Array[String] = ["Teofila", "Hnat", "Yurchyk", "Ostap", "Guard"]
## The body in an apron is a woman, the porter a man, the greatcoat belongs to an old man and the
## cloak to a young woman.
const VOICE_OF_BUILD: Dictionary[String, StringName] = {
	"Apron": &"resident_1", "Porter": &"resident_2", "Greatcoat": &"resident_3", "Cloak": &"resident_4",
}
## Points of the resting model.
const LEFT_BALL: Vector3 = Vector3(-0.09, 0.0, -0.12)
const RIGHT_PALM: Vector3 = Vector3(0.232, 0.80, -0.035)
const LEFT_PALM: Vector3 = Vector3(-0.232, 0.80, -0.035)
const EYES: Vector3 = Vector3(0.0, 1.60, -0.10)
const MOUTH: Vector3 = Vector3(0.0, 1.5235, -0.11)
## A person at 15 m is seen in about this many metres per point of a picture.
const POINT_M: float = 0.025

var _model: FigureModel


func before_all() -> void:
	_model = FigureModel.shared()


func after_all() -> void:
	_model = null


func _dressed(build: String, phase: float = 0.0, height: float = 1.0) -> Figure:
	var figure: Figure = Figure.new()
	add_child_autofree(figure)
	if build in FigureModel.named:
		figure.dress_as(_model, build, phase)
	else:
		figure.dress(_model, build, height, Color(0.3, 0.3, 0.3, 0.5), phase)
	figure.place(Vector3.ZERO, 0.0)
	figure.animate(0.0, 0.0)
	return figure


# What is on the screen


func _mesh(figure: Figure, detail: Figure.Detail) -> MeshInstance3D:
	return figure.get_child(0 if detail == Figure.Detail.NEAR else 1)


## The matrix of a bone as shaders/figure_pose.gdshaderinc works it out from what the figure has
## given to the mesh that is seen now.
func _shown_bone(figure: Figure, bone: int) -> Transform3D:
	var mesh: MeshInstance3D = _mesh(figure, figure.detail)
	var pose: Vector4 = mesh.get_instance_shader_parameter(&"pose")
	var result: Transform3D = _blended(bone, pose)
	if pose.w > 0.0:
		var before: Vector4 = mesh.get_instance_shader_parameter(&"pose_before")
		result = _mixed(result, _blended(bone, before), pose.w)
	return result


func _blended(bone: int, frames: Vector4) -> Transform3D:
	var result: Transform3D = _row(bone, frames.x)
	return _mixed(result, _row(bone, frames.y), frames.z) if frames.z > 0.0 else result


func _row(bone: int, frame: float) -> Transform3D:
	var bones: int = _model._bone_names.size()
	var low: int = floori(frame)
	var high: int = mini(low + 1, _model._poses.size() / bones - 1)
	return _mixed(_model._poses[low * bones + bone], _model._poses[high * bones + bone], frame - low)


## The shader blends the matrices number by number.
func _mixed(a: Transform3D, b: Transform3D, share: float) -> Transform3D:
	return Transform3D(
			a.basis.x.lerp(b.basis.x, share), a.basis.y.lerp(b.basis.y, share),
			a.basis.z.lerp(b.basis.z, share), a.origin.lerp(b.origin, share))


## Where a point of the resting body is now, in the world.
func _seen(figure: Figure, bone: String, point: Vector3) -> Vector3:
	return figure.global_transform * (_shown_bone(figure, _model._bone_names.find(bone)) * point)


## All corners of all triangles of the near or the far mesh as they are seen now, in the world. With
## the name of a bone, only those that follow this bone more than others.
func _corners(figure: Figure, detail: Figure.Detail, bone: String = "") -> PackedVector3Array:
	var result: PackedVector3Array = []
	var bones: Array[Transform3D] = []
	for index: int in _model._bone_names.size():
		bones.append(_shown_bone(figure, index))
	var wanted: int = _model._bone_names.find(bone)
	var mesh: ArrayMesh = _mesh(figure, detail).mesh
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for corner: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			if wanted >= 0 and joints[corner * 4] != wanted:
				continue
			var place: Vector3 = Vector3.ZERO
			for influence: int in 4:
				var weight: float = weights[corner * 4 + influence]
				if weight > 0.0:
					place += bones[joints[corner * 4 + influence]] * points[corner] * weight
			result.append(figure.global_transform * place)
	return result


func _lowest(corners: PackedVector3Array) -> float:
	var lowest: float = INF
	for corner: Vector3 in corners:
		lowest = minf(lowest, corner.y)
	return lowest


## Calls "look" at sixteen moments of one round of a clip on the spot.
func _through(figure: Figure, clip: StringName, look: Callable) -> void:
	for step: int in 16:
		figure.act(clip, _model.clips[clip].length_s / 16.0)
		look.call()


# The clips


func test_all_clips_of_the_plan_are_there() -> void:
	for clip: StringName in ASKED_FOR:
		assert_true(_model.clips.has(clip), clip)
	for clip: StringName in Figure.STANDING:
		assert_true(_model.clips[clip].has_steps(), "%s has steps" % clip)
		assert_false(_model.clips[Figure.STANDING[clip]].has_steps(), "%s has none" % Figure.STANDING[clip])


func test_an_unknown_clip_is_an_error_and_shows_idle() -> void:
	var figure: Figure = _dressed("Apron")
	for step: int in 5:
		figure.act(&"dance", STEP_S)
	assert_push_error("no clip dance")
	assert_eq(figure.get_clip(), &"idle")


func test_no_clip_jumps_where_it_begins_again() -> void:
	for clip_name: StringName in _model.clips:
		var clip: FigureModel.Clip = _model.clips[clip_name]
		var usual: float = 0.0
		var at_the_seam: float = 0.0
		for point: Array in [["forearm_r", RIGHT_PALM], ["forearm_l", LEFT_PALM], ["head", EYES], ["foot_l", LEFT_BALL]]:
			for frame: int in clip.frames:
				var here: Vector3 = _model.posed_point(point[0], clip_name, frame, point[1])
				var way: float = here.distance_to(_model.posed_point(point[0], clip_name, frame + 1, point[1]))
				if frame == clip.frames - 1:
					at_the_seam = maxf(at_the_seam, way)
				else:
					usual = maxf(usual, way)
		assert_lte(at_the_seam, usual * 1.05, "%s, metres in one frame" % clip_name)


func test_whoever_sits_has_a_seat_under_them_behind_their_feet() -> void:
	for clip: StringName in [&"sit", &"eat"] as Array[StringName]:
		for build: String in _model.builds:
			var figure: Figure = _dressed(build)
			_through(figure, clip, func() -> void:
				var hips: Vector3 = _seen(figure, "pelvis", Vector3(0.0, 0.90, 0.0))
				assert_almost_eq(hips.z, Figure.SEAT_BEHIND_M, 0.04, "%s %s: hips behind the feet" % [build, clip])
				# The legs lie on a seat of 0.42 m.
				var thighs: PackedVector3Array = _corners(figure, Figure.Detail.NEAR, "thigh_l")
				if not thighs.is_empty():
					assert_almost_eq(_lowest(thighs), 0.42, 0.05, "%s %s: thighs" % [build, clip])
				assert_almost_eq(_lowest(_corners(figure, Figure.Detail.NEAR, "foot_l")), 0.0, 0.02, "%s %s: feet" % [build, clip]))


func test_whoever_eats_brings_the_bread_to_the_mouth_and_holds_a_bowl() -> void:
	var figure: Figure = _dressed("Porter")
	var nearest: Array[float] = [INF]
	var farthest: Array[float] = [0.0]
	_through(figure, &"eat", func() -> void:
		var way: float = _seen(figure, "ware", Vector3(0.178, 0.80, -0.035)).distance_to(_seen(figure, "head", MOUTH))
		nearest[0] = minf(nearest[0], way)
		farthest[0] = maxf(farthest[0], way)
		assert_gt(_size_of(figure, "ware"), 0.05, "bread")
		assert_gt(_size_of(figure, "bowl"), 0.10, "bowl"))
	assert_lt(nearest[0], 0.12)
	assert_gt(farthest[0], 0.22)


## The longest side of what follows a bone.
func _size_of(figure: Figure, bone: String) -> float:
	var box: AABB = AABB()
	var is_first: bool = true
	for corner: Vector3 in _corners(figure, Figure.Detail.NEAR, bone):
		box = AABB(corner, Vector3.ZERO) if is_first else box.expand(corner)
		is_first = false
	return box.get_longest_axis_size()


func test_only_traders_and_eaters_hold_something() -> void:
	var figure: Figure = _dressed("Cloak")
	figure.act(&"trade", 1.0)
	assert_gt(_size_of(figure, "ware"), 0.10, "goods")
	assert_lt(_size_of(figure, "bowl"), 0.001, "no bowl")
	for clip: StringName in [&"sit", &"work_table", &"talk", &"look"] as Array[StringName]:
		figure.act(clip, 1.0)
		figure.act(clip, 1.0)
		assert_lt(_size_of(figure, "ware"), 0.001, "%s: no goods" % clip)
		assert_lt(_size_of(figure, "bowl"), 0.001, "%s: no bowl" % clip)


func test_hands_work_at_the_height_of_the_work() -> void:
	# Clip, lowest and highest palm.
	for work: Array in [[&"work_table", 0.82, 1.08], [&"work_low", 0.05, 0.42], [&"look", 0.90, 1.10], [&"trade", 0.80, 1.35]]:
		var figure: Figure = _dressed("Greatcoat")
		_through(figure, work[0], func() -> void:
			for hand: Array in [["forearm_l", LEFT_PALM], ["forearm_r", RIGHT_PALM]]:
				var palm: Vector3 = _seen(figure, hand[0], hand[1])
				assert_between(palm.y, work[1], work[2], "%s, %s" % [work[0], hand[0]])
				assert_lt(palm.z, -0.1, "%s, %s in front" % [work[0], hand[0]]))


func test_whoever_looks_at_the_water_looks_down_and_stays_behind_the_rail() -> void:
	for build: String in _model.builds:
		var figure: Figure = _dressed(build)
		_through(figure, &"look", func() -> void:
			var nose: Vector3 = _seen(figure, "head", Vector3(0.0, 1.56, -0.14))
			var nape: Vector3 = _seen(figure, "head", Vector3(0.0, 1.56, 0.08))
			var down: float = rad_to_deg(atan2(nape.y - nose.y, Vector2(nose.x - nape.x, nose.z - nape.z).length()))
			assert_between(down, 30.0, 60.0, "%s: degrees below the horizon" % build)
			# A rail of 1 m a third of a metre ahead: nothing but the hands is beyond it.
			for corner: Vector3 in _corners(figure, Figure.Detail.NEAR, "chest") + _corners(figure, Figure.Detail.NEAR, "skirt_front_l"):
				assert_gt(corner.z, -0.37, "%s: the body" % build)
				if corner.z <= -0.37:
					return)


func test_raised_hands_are_seen_beside_the_shoulders() -> void:
	var figure: Figure = _dressed("Apron")
	for speed: float in [0.0, 0.8]:
		for step: int in 60:
			figure.animate_as(&"back_away", speed, STEP_S)
			if step < 30:
				continue
			for hand: Array in [["forearm_l", LEFT_PALM], ["forearm_r", RIGHT_PALM]]:
				assert_gt(_seen(figure, hand[0], hand[1]).y, 1.25, "%s at %.1f m/s" % [hand[0], speed])
	figure.act(&"back_away", STEP_S)
	assert_eq(figure.get_clip(), &"back_away")


func test_the_helping_arm_reaches_somebody_ahead() -> void:
	var figure: Figure = _dressed("Porter")
	for speed: float in [0.0, 0.9]:
		for step: int in 40:
			figure.animate_as(&"help", speed, STEP_S)
		var palm: Vector3 = _seen(figure, "forearm_r", RIGHT_PALM)
		assert_lt(palm.z, -0.45, "%.1f m/s: ahead" % speed)
		assert_between(palm.y, 0.95, 1.4, "%.1f m/s: at the back of a person" % speed)


# Steps


## Moves a figure along a way for some steps and returns how far the ball of its left foot slides
## at most while it stands, in metres. On the floor the foot stands as long as it touches it. On
## rungs it stands while it goes back against the way as fast as the figure goes ahead.
func _slide(figure: Figure, clip: StringName, speed: float, way: Vector3) -> float:
	var point: Vector3 = Vector3.ZERO
	var farthest: float = 0.0
	var stood: int = 0
	var began: Vector3 = Vector3.INF
	var ball_before: Vector3 = Vector3.INF
	for step: int in 300:
		point += way * speed * STEP_S
		figure.place(point, 0.0)
		if clip == &"":
			figure.animate(speed, STEP_S)
		else:
			figure.animate_as(clip, speed, STEP_S)
		if step < 60:
			continue
		var ball: Vector3 = _seen(figure, "foot_l", LEFT_BALL)
		var stands: bool = ball.y < 0.004 if way.y == 0.0 else (ball - ball_before).dot(way) < speed * STEP_S * 0.2 and (ball - ball_before).dot(way) > -speed * STEP_S * 0.2
		ball_before = ball
		if not stands:
			began = Vector3.INF
		elif began == Vector3.INF:
			began = ball
		else:
			farthest = maxf(farthest, began.distance_to(ball))
			stood += 1
	assert_gt(stood, 80, "%s at %.1f m/s: steps in which the foot has stood" % [clip, speed])
	return farthest


func test_feet_stand_still_at_every_speed() -> void:
	for height: float in [0.91, 1.08]:
		for case: Array in [[&"", 0.5, 1.0], [&"", 1.2, 1.0], [&"hurry", 1.2, 1.0], [&"hurry", 2.2, 1.0], [&"hurry", 2.6, 1.0],
				[&"back_away", 0.4, -1.0], [&"back_away", 0.8, -1.0], [&"help", 0.5, 1.0], [&"help", 1.2, 1.0]]:
			var figure: Figure = _dressed("Porter", 0.3, height)
			var way: Vector3 = Vector3.FORWARD * float(case[2])
			assert_lt(_slide(figure, case[0], case[1], way), 0.02, "%s at %.1f m/s, height %.2f" % [case[0], case[1], height])


func test_feet_and_hands_stay_on_the_rungs() -> void:
	# The steep stairs of the hall, its ladders at the quay and its upright ones.
	for ahead: float in [0.32, 0.0]:
		var way: Vector3 = Vector3(0.0, 1.0, -ahead).normalized()
		for direction: float in [1.0, -1.0]:
			var figure: Figure = _dressed("Greatcoat", 0.3)
			var before: float = 0.0
			assert_lt(_slide(figure, &"climb", 0.6, way * direction), 0.02, "%.2f ahead per metre, %d" % [ahead, direction])
			# Both hands and feet are near the line of the rungs, which is 0.42 m ahead.
			for step: int in 60:
				var point: Vector3 = figure.position + way * direction * 0.6 * STEP_S
				figure.place(point, 0.0)
				figure.animate_as(&"climb", 0.6, STEP_S)
				for part: Array in [["foot_l", LEFT_BALL], ["forearm_l", LEFT_PALM], ["forearm_r", RIGHT_PALM]]:
					var from_figure: Vector3 = _seen(figure, part[0], part[1]) - point
					before = maxf(before, absf(from_figure.z + 0.42 + ahead * from_figure.y))
			assert_lt(before, 0.20, "%.2f ahead per metre: metres from the rungs" % ahead)


func test_the_same_steps_lead_down_a_ladder_in_the_other_order() -> void:
	var figure: Figure = _dressed("Porter")
	var up: PackedVector3Array = []
	var down: PackedVector3Array = []
	for step: int in 100:
		var direction: float = 1.0 if step < 70 else -1.0
		figure.place(figure.position + Vector3(0.0, direction * 0.01, 0.0), 0.0)
		figure.animate_as(&"climb", 0.6, STEP_S)
		(up if direction > 0.0 else down).append(_seen(figure, "foot_l", LEFT_BALL) - figure.position)
	for step: int in down.size():
		assert_almost_eq(down[step], up[up.size() - 2 - step], Vector3.ONE * 0.001, "step %d" % step)


func test_over_the_edge_and_on_real_stairs_people_walk() -> void:
	var figure: Figure = _dressed("Porter")
	for way: Vector3 in [Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.57, -0.82)]:
		for step: int in 60:
			figure.place(figure.position + way * 0.6 * STEP_S, 0.0)
			figure.animate_as(&"climb", 0.6, STEP_S)
		assert_eq(figure.get_clip(), &"climb")
		assert_lt(_seen(figure, "forearm_r", RIGHT_PALM).y - figure.position.y, 1.1, "hands off the rungs")


# From one movement to the next


## The farthest that the palms, the head or a foot move in one step of 1/60 s while the figure
## goes through the clips, and how long each is asked for.
func _largest_jump(figure: Figure, clips: Array[StringName], for_s: float) -> float:
	var jump: float = 0.0
	var before: PackedVector3Array = []
	for clip: StringName in clips:
		for step: int in roundi(for_s / STEP_S):
			figure.act(clip, STEP_S)
			var now: PackedVector3Array = [
				_seen(figure, "forearm_l", LEFT_PALM), _seen(figure, "forearm_r", RIGHT_PALM),
				_seen(figure, "head", EYES), _seen(figure, "foot_l", LEFT_BALL)]
			for index: int in before.size():
				jump = maxf(jump, before[index].distance_to(now[index]))
			before = now
	return jump


func test_one_clip_passes_into_the_next_without_a_jump() -> void:
	var clips: Array[StringName] = [&"idle", &"sit", &"talk", &"work_low", &"back_away", &"eat", &"look", &"idle", &"trade"]
	for for_s: float in [1.0, 0.15, 0.05]:
		var jump: float = _largest_jump(_dressed("Apron"), clips, for_s)
		# From sitting to kneeling a hand moves by more than half a metre in 0.3 s.
		assert_lt(jump, 0.09, "metres in one step, a new clip every %.2f s" % for_s)


func test_a_new_clip_has_taken_over_after_a_moment() -> void:
	var figure: Figure = _dressed("Apron")
	figure.act(&"idle", STEP_S)
	var steps: int = 0
	figure.act(&"sit", STEP_S)
	while _is_changing(figure):
		steps += 1
		figure.act(&"sit", STEP_S)
	assert_between(steps * STEP_S, 0.2, 0.35, "seconds")
	# A clip that comes in the middle of a change waits for its end, so it takes two at most.
	figure.act(&"talk", STEP_S)
	figure.act(&"talk", STEP_S)
	for step: int in roundi(2.0 * Figure.BLEND_S / STEP_S) + 1:
		figure.act(&"look", STEP_S)
	assert_false(_is_changing(figure))
	assert_true(_shows(figure, &"look"))
	assert_eq(figure.get_clip(), &"look")


func _is_changing(figure: Figure) -> bool:
	return (_mesh(figure, figure.detail).get_instance_shader_parameter(&"pose") as Vector4).w > 0.0


## Whether the frame that is shown belongs to a clip.
func _shows(figure: Figure, clip_name: StringName) -> bool:
	var pose: Vector4 = _mesh(figure, figure.detail).get_instance_shader_parameter(&"pose")
	var clip: FigureModel.Clip = _model.clips[clip_name]
	return pose.x >= clip.first_row and pose.x <= clip.first_row + clip.frames


func test_people_who_begin_together_do_not_move_together() -> void:
	for clip: StringName in [&"look", &"talk", &"trade", &"idle"] as Array[StringName]:
		var figures: Array[Figure] = [_dressed("Apron", 0.1), _dressed("Apron", 0.45), _dressed("Apron", 0.8)]
		for seconds: int in [1, 9]:
			var palms: PackedVector3Array = []
			for figure: Figure in figures:
				figure.act(clip, float(seconds))
				figure.act(clip, 1.0)
				palms.append(_seen(figure, "forearm_r", RIGHT_PALM) + _seen(figure, "head", EYES))
			assert_gt(palms[0].distance_to(palms[1]) + palms[1].distance_to(palms[2]), 0.01, "%s after %d s" % [clip, seconds])


# Near and far


func test_every_clip_is_a_silhouette_beyond_20_m_and_has_detail_at_19_m() -> void:
	var away: Vector3 = Vector3(0.6, 0.0, 0.8)
	for build: String in [_model.builds[0], "Teofila", "Guard"] as Array[String]:
		var figure: Figure = _dressed(build)
		figure.act(&"idle", STEP_S)
		for clip: StringName in [&"sit", &"hurry", &"talk", &"climb", &"work_low"] as Array[StringName]:
			figure.look_from(figure.global_position + away * 21.0)
			assert_eq(_is_seen(figure), [false, true], "%s, %s at 21 m" % [build, clip])
			figure.animate_as(clip, 0.6, STEP_S)
			# The simplified animation changes at once, and never blends more than two frames.
			assert_true(_shows(figure, clip) or clip == &"hurry", "%s, %s from afar" % [build, clip])
			assert_false(_is_changing(figure))
			figure.look_from(figure.global_position + away * 19.0)
			assert_eq(_is_seen(figure), [true, false], "%s, %s at 19 m" % [build, clip])
			figure.animate_as(clip, 0.6, STEP_S)
			assert_false(_is_changing(figure), "the detail begins with the same clip")


## Whether the near mesh and the silhouette are drawn.
func _is_seen(figure: Figure) -> Array:
	return [Figure.Detail.NEAR, Figure.Detail.SILHOUETTE].map(func(detail: Figure.Detail) -> bool:
		var mesh: MeshInstance3D = _mesh(figure, detail)
		return mesh.visible and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


func test_the_silhouette_has_the_outline_of_the_body_in_every_clip() -> void:
	for build: String in _model.builds + FigureModel.named:
		var figure: Figure = _dressed(build)
		for clip: StringName in [&"idle", &"sit", &"work_low", &"talk"] as Array[StringName]:
			figure.act(clip, 1.0)
			figure.act(clip, 1.0)
			var near: Dictionary[Vector2i, bool] = _outline(_corners(figure, Figure.Detail.NEAR), false)
			figure.detail = Figure.Detail.SILHOUETTE
			var far: Dictionary[Vector2i, bool] = _outline(_corners(figure, Figure.Detail.SILHOUETTE), false)
			figure.detail = Figure.Detail.NEAR
			assert_lt(_difference(near, far), 0.25, "%s, %s" % [build, clip])


func test_the_shadow_moves_as_the_body() -> void:
	var figure: Figure = _dressed("Porter")
	figure.look_from(figure.global_position + Vector3(0.0, 1.0, 2.0))
	for clip: StringName in [&"idle", &"sit", &"talk"] as Array[StringName]:
		for step: int in 26:
			figure.act(clip, STEP_S)
			# Somebody comes near in the middle of a change.
			if clip == &"talk" and step == 4:
				figure.look_from(figure.global_position + Vector3(0.0, 1.0, 9.0))
			if clip == &"talk" and step == 9:
				figure.look_from(figure.global_position + Vector3(0.0, 1.0, 2.0))
			if _mesh(figure, Figure.Detail.SILHOUETTE).visible:
				for parameter: StringName in [&"pose", &"pose_before"] as Array[StringName]:
					assert_eq(_mesh(figure, Figure.Detail.SILHOUETTE).get_instance_shader_parameter(parameter),
							_mesh(figure, Figure.Detail.NEAR).get_instance_shader_parameter(parameter), "%s, %s" % [clip, parameter])
	assert_true(_mesh(figure, Figure.Detail.SILHOUETTE).visible)


# Who they are


## A subtitle calls them a woman, a man, an old man and a young woman, and so they must look.
func test_four_builds_with_the_four_voices() -> void:
	assert_eq(_model.builds.size(), VOICE_OF_BUILD.size())
	for build: String in _model.builds:
		assert_eq(FigureModel.voice_of(build), VOICE_OF_BUILD.get(build, &""), build)
		assert_false(build in FigureModel.named)


func test_named_characters_have_their_height() -> void:
	assert_eq(Array(FigureModel.named), NAMED)
	# To the top of the head, without a hat.
	for character: Array in [["Teofila", 1.50], ["Hnat", 1.76], ["Yurchyk", 1.40], ["Ostap", 1.83], ["Guard", 1.80]]:
		var figure: Figure = _dressed(character[0])
		var crown: float = 0.0
		var mesh: ArrayMesh = _mesh(figure, Figure.Detail.NEAR).mesh
		for surface: int in mesh.get_surface_count():
			if mesh.surface_get_material(surface).resource_name == "skin":
				for point: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
					crown = maxf(crown, point.y * figure.scale.y)
		assert_almost_eq(crown, float(character[1]), 0.03, "height of %s" % character[0])


func test_bodies_cost_no_more_than_planned() -> void:
	var dearest: Array[int] = [0, 0]
	for build: String in _model.builds + FigureModel.named:
		var figure: Figure = _dressed(build)
		assert_eq(figure.find_children("*", "Skeleton3D", true, false).size(), 0, "no bones on the processor")
		assert_eq(figure.find_children("*", "MeshInstance3D", true, false).size(), 2, "%s: one body and one silhouette" % build)
		assert_lte(_mesh(figure, Figure.Detail.NEAR).mesh.get_surface_count(), 4, "%s: draw calls" % build)
		assert_eq(_mesh(figure, Figure.Detail.SILHOUETTE).mesh.get_surface_count(), 1, "%s: draw calls from afar" % build)
		for detail: Figure.Detail in [Figure.Detail.NEAR, Figure.Detail.SILHOUETTE] as Array[Figure.Detail]:
			var triangles: int = _corners(figure, detail).size() / 3
			if build in FigureModel.named:
				assert_lte(triangles, 2 * dearest[detail], "%s: twice a resident at most" % build)
			else:
				dearest[detail] = maxi(dearest[detail], triangles)
	assert_lt(dearest[0], 2500, "near")
	assert_lt(dearest[1], 500, "silhouette")


func test_equal_bodies_can_be_drawn_together() -> void:
	var one: MeshInstance3D = _mesh(_dressed("Apron", 0.1), Figure.Detail.NEAR)
	var other: MeshInstance3D = _mesh(_dressed("Apron", 0.7), Figure.Detail.NEAR)
	assert_same(one.mesh, other.mesh)
	for surface: int in one.mesh.get_surface_count():
		assert_same(one.get_surface_override_material(surface), other.get_surface_override_material(surface))


## The points of a picture that the triangles cover, seen from the front or from the side.
func _outline(corners: PackedVector3Array, from_the_side: bool) -> Dictionary[Vector2i, bool]:
	var result: Dictionary[Vector2i, bool] = {}
	for index: int in range(0, corners.size(), 3):
		var flat: PackedVector2Array = []
		for corner: int in 3:
			var place: Vector3 = corners[index + corner]
			flat.append(Vector2(place.z if from_the_side else place.x, place.y) / POINT_M)
		var low: Vector2i = Vector2i(flat[0].min(flat[1]).min(flat[2]).floor())
		var high: Vector2i = Vector2i(flat[0].max(flat[1]).max(flat[2]).ceil())
		for x: int in range(low.x, high.x):
			for y: int in range(low.y, high.y):
				if Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), flat[0], flat[1], flat[2]):
					result[Vector2i(x, y)] = true
	return result


## The share of the points that only one of two outlines covers.
func _difference(a: Dictionary[Vector2i, bool], b: Dictionary[Vector2i, bool]) -> float:
	var both: int = 0
	for point: Vector2i in a:
		both += int(b.has(point))
	var all: int = a.size() + b.size() - both
	return float(all - both) / float(all)


func test_named_characters_are_told_apart_by_their_outline() -> void:
	var outlines: Array[Array] = []
	for character: String in NAMED:
		var figure: Figure = _dressed(character)
		figure.act(&"idle", 1.0)
		var corners: PackedVector3Array = _corners(figure, Figure.Detail.NEAR)
		outlines.append([_outline(corners, false), _outline(corners, true)])
	for one: int in NAMED.size():
		for other: int in range(one + 1, NAMED.size()):
			var front: float = _difference(outlines[one][0], outlines[other][0])
			var side: float = _difference(outlines[one][1], outlines[other][1])
			gut.p("%s and %s: %.2f from the front, %.2f from the side" % [NAMED[one], NAMED[other], front, side])
			assert_gt(front, 0.2, "%s and %s from the front" % [NAMED[one], NAMED[other]])
			assert_gt(side, 0.2, "%s and %s from the side" % [NAMED[one], NAMED[other]])


func test_the_model_is_shared_and_goes_away_with_the_last_figure() -> void:
	assert_same(FigureModel.shared(), _model)
	var model: WeakRef = weakref(_model)
	var figure: Figure = Figure.new()
	figure.dress(_model, "Apron", 1.0, Color.GRAY, 0.0)
	_model = null
	assert_not_null(model.get_ref(), "a figure keeps it")
	figure.free()
	assert_null(model.get_ref())
	_model = FigureModel.shared()
