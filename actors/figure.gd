class_name Figure
extends Node3D
## One person as they are seen: a body near the camera, which has more detail right before it, and a
## dark silhouette beyond SILHOUETTE_DISTANCE_M. Somebody else moves it, says in every step what it
## does with animate(), act() or animate_as(), and where the camera is with look_from(). Whoever has
## a name can also look at somebody with watch() and move the mouth with speak().

enum Detail { NEAR, SILHOUETTE }

const SILHOUETTE_DISTANCE_M: float = 20.0
## Up to here a body has eyes, fingers and folds: residents, and the named characters, whom the
## player looks in the face.
const CLOSE_DISTANCE_M: float = 5.5
const CLOSE_DISTANCE_NAMED_M: float = 9.0
## A silhouette gets its detail back this much nearer, so the switch does not flicker. The
## same holds for the shadow and for the body right before the camera.
const SILHOUETTE_RETURN_M: float = 0.5
## Only people this near cast a shadow. Whoever moves near a lamp makes the engine draw the
## shadow map of that lamp again, with everything around it, in every frame.
const SHADOW_DISTANCE_M: float = 4.5
const POSE: StringName = &"pose"
const POSE_BEFORE: StringName = &"pose_before"
const PERSON: StringName = &"person"
const FACE: StringName = &"face"
## Render layer 2, "figures".
const RENDER_LAYER: int = 2
## One movement passes into the next in this time. A silhouette changes at once.
const BLEND_S: float = 0.3
## The clips &"sit" and &"eat": the feet stay where the person stood, and the seat is this far
## behind them, toward +z of the figure.
const SEAT_BEHIND_M: float = 0.42
## Metres ahead for every metre up. &"climb" fits the steep stairs of the hall, &"climb_upright"
## an upright ladder, and on ways flatter than the last number people walk.
const STEEP: float = 0.33
const FLAT: float = 0.9
## What people do instead of a clip with steps while they stand still.
const STANDING: Dictionary[StringName, StringName] = {
	&"back_away": &"hold_off", &"hurry": &"idle", &"help": &"reach_out", &"stroll": &"idle", &"walk": &"idle",
}
## Below this share of the speed of a clip the steps get shorter instead of slower.
const SHORT_STEPS: float = 0.6
## Nobody moves at the same pace as others on the spot: the slowest and the fastest.
const PACES: Vector2 = Vector2(0.9, 1.1)
## Between the eyes, in the model at rest.
const EYES: Vector3 = Vector3(0.0, 1.605, -0.08)
## How far a head turns aside, down and up, in radians, and how fast: a share of the way each second.
const HEAD_ASIDE: float = 0.80
const HEAD_DOWN: float = 0.55
const HEAD_UP: float = 0.45
const HEAD_EASE: float = 4.0
## Whoever is further aside of the body than the first is not looked at, and whoever is looked at is
## not lost before the second.
const SEES_ASIDE: float = 1.9
const LOSES_ASIDE: float = 2.2
## A voice comes and goes in this time.
const MOUTH_S: float = 0.12

## The detail level shown now.
var detail: Detail = Detail.NEAR:
	set = set_detail

## Whether the near body is the one with the most detail now.
var is_close: bool = false:
	set = set_close

## Whether the body casts a shadow now.
var casts_shadow: bool = false:
	set = set_casts_shadow

var _near: MeshInstance3D
var _silhouette: MeshInstance3D
var _close: MeshInstance3D
var _close_m: float = CLOSE_DISTANCE_M
var _model: FigureModel
var _idle: FigureModel.Clip
var _stroll: FigureModel.Clip
var _walk: FigureModel.Clip
var _stroll_speed: float = 0.0
var _walk_speed: float = 0.0
var _height: float = 1.0
var _step_phase: float = 0.0
var _idle_phase: float = 0.0
## Where a clip on the spot begins, so that people who start together do not move together.
var _first_phase: float = 0.0
var _act_phase: float = 0.0
var _pace: float = 1.0
## What was asked for last.
var _clip: StringName = &"idle"
## The movement that is shown, or that the body is passing into: a clip, or &"" for walking.
var _movement: StringName = &""
var _is_new: bool = true
## The last step that place() made, for the steepness of the way.
var _last_step: Vector3 = Vector3.ZERO
var _pose: Vector4 = Vector4.ZERO
var _pose_before: Vector4 = Vector4.ZERO
var _fade: float = 0.0
var _unknown: StringName = &""
var _head: int = 0
var _sees: bool = false
## The turn of the head to the left and up, how loudly they speak, and how closely the eyes follow.
var _face: Vector4 = Vector4.ZERO
var _face_given: Vector4 = Vector4.ZERO


## Builds the body. height is the share of the height of the model; person holds the colour of
## the clothes and, in alpha, a random number. phase makes the movements of people differ.
func dress(model: FigureModel, build: String, height: float, person: Color, phase: float) -> void:
	_model = model
	_height = height
	_near = model.add_near(self, build)
	_silhouette = model.add_silhouette(self, build)
	_close = model.add_close(self, build)
	for body: MeshInstance3D in [_near, _silhouette, _close] as Array[MeshInstance3D]:
		body.layers = RENDER_LAYER
		body.set_instance_shader_parameter(PERSON, person)
	_close_m = CLOSE_DISTANCE_NAMED_M if build in FigureModel.named else CLOSE_DISTANCE_M
	_head = model.find_bone("head")
	_idle = model.clips[&"idle"]
	_stroll = model.clips[&"stroll"]
	_walk = model.clips[&"walk"]
	_stroll_speed = _stroll.speed() * height
	_walk_speed = _walk.speed() * height
	_step_phase = phase
	_idle_phase = phase
	_first_phase = phase
	_pace = lerpf(PACES.x, PACES.y, fposmod(phase * 7.0, 1.0))
	set_detail(detail)


## Builds the body of a named character, one of FigureModel.named.
func dress_as(model: FigureModel, character: String, phase: float = 0.0) -> void:
	dress(model, character, FigureModel.height_of(character), FigureModel.clothes_of(character), phase)


## Puts the feet at a point of a deck, looking along -z turned by heading around y.
func place(point: Vector3, heading: float) -> void:
	var c: float = cos(heading) * _height
	var s: float = sin(heading) * _height
	if point != position:
		_last_step = point - position
	transform = Transform3D(Vector3(c, 0.0, -s), Vector3(0.0, _height, 0.0), Vector3(s, 0.0, c), point)


func set_detail(value: Detail) -> void:
	detail = value
	if _near != null:
		if detail == Detail.SILHOUETTE:
			_fade = 0.0
			_pose.w = 0.0
		_show_body()
		_show_silhouette()
		_give_pose()


func set_close(value: bool) -> void:
	is_close = value
	if _near != null:
		_show_body()
		_give_pose()


func _show_body() -> void:
	_near.visible = detail == Detail.NEAR and not is_close
	_close.visible = detail == Detail.NEAR and is_close


func set_casts_shadow(value: bool) -> void:
	casts_shadow = value
	if _silhouette != null:
		_show_silhouette()
		_give_pose()


## Near the camera the silhouette mesh stays only as the shadow of the body.
func _show_silhouette() -> void:
	_silhouette.visible = detail == Detail.SILHOUETTE or casts_shadow
	_silhouette.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if detail == Detail.NEAR
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


## Picks the detail level and the shadow for a camera at the given place.
func look_from(camera_position: Vector3) -> void:
	var distance: float = global_position.distance_to(camera_position)
	if detail == Detail.NEAR and distance > SILHOUETTE_DISTANCE_M:
		set_detail(Detail.SILHOUETTE)
	elif detail == Detail.SILHOUETTE and distance < SILHOUETTE_DISTANCE_M - SILHOUETTE_RETURN_M:
		set_detail(Detail.NEAR)
	if is_close and distance > _close_m:
		set_close(false)
	elif not is_close and distance < _close_m - SILHOUETTE_RETURN_M:
		set_close(true)
	if casts_shadow and distance > SHADOW_DISTANCE_M:
		set_casts_shadow(false)
	elif not casts_shadow and distance < SHADOW_DISTANCE_M - SILHOUETTE_RETURN_M:
		set_casts_shadow(true)


## Turns the head to a point in the world, for example to the eyes of somebody, as far as a neck
## goes. The eyes then follow the camera. Call it in every step after the movement was shown;
## with is_wanted false the head goes back to where the movement holds it.
func watch(point: Vector3, delta: float, is_wanted: bool = true) -> void:
	var turn: Vector2 = Vector2.ZERO
	if is_wanted:
		# As it is seen from the head in the pose of the moment. The shader turns the head before it
		# poses it, so what the movement does with it stays.
		var from_eyes: Vector3 = _model.pose_in_row(_head, _pose.x).affine_inverse() * to_local(point) - EYES
		turn = Vector2(atan2(-from_eyes.x, -from_eyes.z), atan2(from_eyes.y, Vector2(from_eyes.x, from_eyes.z).length()))
		# The head sways in most movements, so the body decides.
		var there: Vector3 = to_local(point)
		_sees = absf(atan2(-there.x, -there.z)) < (LOSES_ASIDE if _sees else SEES_ASIDE)
		turn = Vector2(clampf(turn.x, -HEAD_ASIDE, HEAD_ASIDE), clampf(turn.y, -HEAD_DOWN, HEAD_UP)) if _sees else Vector2.ZERO
	else:
		_sees = false
	var share: float = 1.0 - exp(-HEAD_EASE * delta)
	_face.x = lerpf(_face.x, turn.x, share)
	_face.y = lerpf(_face.y, turn.y, share)
	_face.w = move_toward(_face.w, 1.0 if _sees else 0.0, delta * HEAD_EASE)
	_give_face()


## Moves the mouth while a voice is heard. Call it in every step.
func speak(is_speaking: bool, delta: float) -> void:
	_face.z = move_toward(_face.z, 1.0 if is_speaking else 0.0, delta / MOUTH_S)
	_give_face()


## The time of the shaders runs on while the game is paused, and a mouth would move without a voice.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _face.z > 0.0:
		_face.z = 0.0
		_give_face()


## Where the head is turned beyond its movement, to the left and up, and how far the mouth moves.
func get_face() -> Vector4:
	return _face


## Every call takes time, and further away nobody sees it. The silhouette casts the shadow, which
## falls on the face too.
func _give_face() -> void:
	if is_close and not _face.is_equal_approx(_face_given):
		_face_given = _face
		_close.set_instance_shader_parameter(FACE, _face)
		_silhouette.set_instance_shader_parameter(FACE, _face)


## The movement of a bone from its place at rest, as the shader shows it, for a thing that hangs on
## the body.
func get_bone_pose(bone: int) -> Transform3D:
	var shown: Transform3D = _blended(bone, _pose)
	return shown if _pose.w <= 0.0 else FigureModel.mixed(shown, _blended(bone, _pose_before), _pose.w)


func _blended(bone: int, pose: Vector4) -> Transform3D:
	var first: Transform3D = _model.pose_in_row(bone, pose.x)
	return first if pose.z <= 0.0 else FigureModel.mixed(first, _model.pose_in_row(bone, pose.y), pose.z)


## The clip that was asked for last. While somebody walks it is the nearest of &"idle",
## &"stroll" and &"walk".
func get_clip() -> StringName:
	return _clip


## Moves the legs on for a step of delta seconds at the given speed over the deck. Idle,
## stroll and walk are blended by speed, and the cadence keeps the standing foot in place.
func animate(speed: float, delta: float) -> void:
	_walk_on(speed, delta, 1.0)


## direction is -1 for steps backwards.
func _walk_on(speed: float, delta: float, direction: float) -> void:
	_idle_phase = fposmod(_idle_phase + delta / _idle.length_s, 1.0)
	if speed < _stroll_speed:
		var share: float = speed / _stroll_speed
		_step_phase = fposmod(_step_phase + direction * delta / _stroll.length_s, 1.0)
		_clip = &"stroll" if share > 0.5 else &"idle"
		_show(&"", _idle.row(_idle_phase), _stroll.row(_step_phase), share, delta)
	else:
		var share: float = minf((speed - _stroll_speed) / (_walk_speed - _stroll_speed), 1.0)
		var stride: float = lerpf(_stroll.stride_m, _walk.stride_m, share) * _height
		_step_phase = fposmod(_step_phase + direction * speed * delta / stride, 1.0)
		_clip = &"walk" if share > 0.5 else &"stroll"
		_show(&"", _stroll.row(_step_phase), _walk.row(_step_phase), share, delta)


## Shows a clip on the spot, such as &"eat". A clip with steps shows the person standing.
func act(clip: StringName, delta: float) -> void:
	if clip == &"idle":
		animate(0.0, delta)
		return
	var shown: FigureModel.Clip = _find(clip)
	if shown == null:
		animate(0.0, delta)
	elif shown.has_steps():
		animate_as(clip, 0.0, delta)
	else:
		_begin(clip)
		_act_phase = fposmod(_act_phase + delta * _pace / shown.length_s, 1.0)
		_show(clip, shown.row(_act_phase), 0.0, 0.0, delta)


## Shows a clip on the spot at this phase of it, from 0 to 1, for a movement that happens once and has to
## fit to something else, such as &"pull_out".
func act_at(clip: StringName, phase: float, delta: float) -> void:
	var shown: FigureModel.Clip = _find(clip)
	if shown == null:
		animate(0.0, delta)
		return
	_begin(clip)
	_act_phase = clampf(phase, 0.0, 1.0)
	_show(clip, shown.row(_act_phase), 0.0, 0.0, delta)


## Shows a clip whose steps follow the speed: &"back_away", &"hurry", &"climb" or &"help". The
## speed is the one along the way. &"climb" sees from the calls of place() whether the way goes
## up or down and how steep it is; the figure faces the ladder in both directions. A clip without
## steps is shown on the spot.
func animate_as(clip: StringName, speed: float, delta: float) -> void:
	var steps: FigureModel.Clip = _find(clip)
	if steps == null:
		animate(speed, delta)
		return
	if not steps.has_steps():
		act(clip, delta)
		return
	if clip == &"climb":
		_climb(steps, speed, delta)
		return
	_begin(clip)
	var stride: float = steps.stride_m * _height
	var stands: FigureModel.Clip = _model.clips[STANDING[clip]]
	var share: float = minf(speed / (steps.speed() * _height * SHORT_STEPS), 1.0)
	_idle_phase = fposmod(_idle_phase + delta * _pace / stands.length_s, 1.0)
	_step_phase = fposmod(_step_phase + maxf(speed, steps.speed() * _height * SHORT_STEPS) * delta / stride, 1.0)
	_show(clip, stands.row(_idle_phase), steps.row(_step_phase), share, delta)


func _climb(steps: FigureModel.Clip, speed: float, delta: float) -> void:
	var rise: float = absf(_last_step.y)
	var ahead: float = Vector2(_last_step.x, _last_step.z).length()
	if ahead > rise * FLAT:
		# Over the edge at the top, or on a real stair.
		_walk_on(absf(speed), delta, 1.0 if _last_step.dot(-basis.z) >= 0.0 else -1.0)
		_clip = &"climb"
		return
	_begin(&"climb")
	var upright: FigureModel.Clip = _model.clips[&"climb_upright"]
	var share: float = 1.0 - minf(ahead / (rise * STEEP), 1.0) if rise > 0.0 else 0.0
	var direction: float = signf(_last_step.y) if rise > 0.0 else signf(speed)
	_step_phase = fposmod(_step_phase + direction * absf(speed) * delta / (steps.stride_m * _height), 1.0)
	_show(&"climb", steps.row(_step_phase), upright.row(_step_phase), share, delta)


## Null for a wrong name, which debug builds report once. People then stand or walk as usual.
func _find(clip: StringName) -> FigureModel.Clip:
	if _model.clips.has(clip):
		return _model.clips[clip]
	if clip != _unknown and OS.is_debug_build():
		push_error("the figures have no clip %s, only %s" % [clip, ", ".join(_model.clips.keys())])
	_unknown = clip
	return null


func _begin(clip: StringName) -> void:
	if clip != _clip:
		_clip = clip
		_act_phase = _first_phase


## Shows two frames of the pose texture, blended by share. When the movement is another one than
## before, the old one stands still and fades. If that happens while still an older one fades,
## the new one waits for it: the shader keeps two movements, and nothing may jump.
func _show(movement: StringName, first: float, second: float, share: float, delta: float) -> void:
	var is_near: bool = detail == Detail.NEAR
	var begins: bool = false
	if movement != _movement or _is_new:
		if _is_new or not is_near:
			_movement = movement
			_fade = 0.0
			_is_new = false
		elif _fade <= 0.0:
			_movement = movement
			_fade = 1.0
			_pose_before = _pose
			begins = true
	if movement == _movement:
		_pose = Vector4(first, second, share, 0.0)
	if _fade > 0.0:
		_fade = maxf(_fade - delta / BLEND_S, 0.0)
		_pose.w = smoothstep(0.0, 1.0, _fade)
	if begins:
		_give_pose()
	elif is_near:
		_near.set_instance_shader_parameter(POSE, _pose)
		if is_close:
			_close.set_instance_shader_parameter(POSE, _pose)
		if casts_shadow:
			_silhouette.set_instance_shader_parameter(POSE, _pose)
	else:
		_silhouette.set_instance_shader_parameter(POSE, _pose)


## Gives the whole pose to the meshes that are seen now. In between only what changes is given,
## and only to them, because every call takes time. The near mesh always gets it while the body is
## near: few people stand right before the camera, and the two can change at any moment.
func _give_pose() -> void:
	if detail == Detail.NEAR:
		_near.set_instance_shader_parameter(POSE, _pose)
		_near.set_instance_shader_parameter(POSE_BEFORE, _pose_before)
		if is_close:
			_close.set_instance_shader_parameter(POSE, _pose)
			_close.set_instance_shader_parameter(POSE_BEFORE, _pose_before)
	if _silhouette.visible:
		_silhouette.set_instance_shader_parameter(POSE, _pose)
		_silhouette.set_instance_shader_parameter(POSE_BEFORE, _pose_before)
