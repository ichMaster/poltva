class_name Figure
extends Node3D
## One resident as it is seen: a detailed body near the camera and a dark silhouette beyond
## SILHOUETTE_DISTANCE_M. WalkingCrowd moves it and says how fast it walks.

enum Detail { NEAR, SILHOUETTE }

const SILHOUETTE_DISTANCE_M: float = 20.0
## A silhouette gets its detail back this much nearer, so the switch does not flicker. The
## same holds for the shadow.
const SILHOUETTE_RETURN_M: float = 0.5
## Only people this near cast a shadow. Whoever moves near a lamp makes the engine draw the
## shadow map of that lamp again, with everything around it, in every frame.
const SHADOW_DISTANCE_M: float = 4.5
const POSE: StringName = &"pose"
const PERSON: StringName = &"person"
## Render layer 2, "figures".
const RENDER_LAYER: int = 2

## The detail level shown now.
var detail: Detail = Detail.NEAR:
	set = set_detail

## Whether the body casts a shadow now.
var casts_shadow: bool = false:
	set = set_casts_shadow

var _near: MeshInstance3D
var _silhouette: MeshInstance3D
var _idle: FigureModel.Clip
var _stroll: FigureModel.Clip
var _walk: FigureModel.Clip
var _stroll_speed: float = 0.0
var _walk_speed: float = 0.0
var _height: float = 1.0
var _step_phase: float = 0.0
var _idle_phase: float = 0.0


## Builds the body. person holds the colour of the clothes and, in alpha, a random number.
func dress(model: FigureModel, build: String, height: float, person: Color, phase: float) -> void:
	_height = height
	_near = model.add_near(self, build)
	_silhouette = model.add_silhouette(self, build)
	_near.layers = RENDER_LAYER
	_silhouette.layers = RENDER_LAYER
	_near.set_instance_shader_parameter(PERSON, person)
	_idle = model.clips[&"idle"]
	_stroll = model.clips[&"stroll"]
	_walk = model.clips[&"walk"]
	_stroll_speed = _stroll.speed() * height
	_walk_speed = _walk.speed() * height
	_step_phase = phase
	_idle_phase = phase
	set_detail(detail)


## Puts the feet at a point of a deck, looking along -z turned by heading around y.
func place(point: Vector3, heading: float) -> void:
	var c: float = cos(heading) * _height
	var s: float = sin(heading) * _height
	transform = Transform3D(Vector3(c, 0.0, -s), Vector3(0.0, _height, 0.0), Vector3(s, 0.0, c), point)


func set_detail(value: Detail) -> void:
	detail = value
	if _near != null:
		_near.visible = detail == Detail.NEAR
		_show_silhouette()


func set_casts_shadow(value: bool) -> void:
	casts_shadow = value
	if _silhouette != null:
		_show_silhouette()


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
	if casts_shadow and distance > SHADOW_DISTANCE_M:
		set_casts_shadow(false)
	elif not casts_shadow and distance < SHADOW_DISTANCE_M - SILHOUETTE_RETURN_M:
		set_casts_shadow(true)


## Moves the legs on for a step of delta seconds at the given speed over the deck. Idle,
## stroll and walk are blended by speed, and the cadence keeps the standing foot in place.
func animate(speed: float, delta: float) -> void:
	_idle_phase = fposmod(_idle_phase + delta / _idle.length_s, 1.0)
	var pose: Vector4 = Vector4.ZERO
	if speed < _stroll_speed:
		_step_phase = fposmod(_step_phase + delta / _stroll.length_s, 1.0)
		pose = Vector4(_idle.row(_idle_phase), _stroll.row(_step_phase), speed / _stroll_speed, 0.0)
	else:
		var share: float = minf((speed - _stroll_speed) / (_walk_speed - _stroll_speed), 1.0)
		var stride: float = lerpf(_stroll.stride_m, _walk.stride_m, share) * _height
		_step_phase = fposmod(_step_phase + speed * delta / stride, 1.0)
		pose = Vector4(_stroll.row(_step_phase), _walk.row(_step_phase), share, 0.0)
	_silhouette.set_instance_shader_parameter(POSE, pose)
	if detail == Detail.NEAR:
		_near.set_instance_shader_parameter(POSE, pose)
