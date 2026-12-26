class_name Bell
extends Node3D
## The bell in zone 4: its sound, which is heard through the whole level and grows louder on the
## way to it, and its swing. The beam it hangs from and the solid blocks are parts of the zone.
##
## The loudness is set in the scene. It falls by 6 dB with each doubling of the distance beyond
## unit_size, and max_distance is 0, which means that the sound has no limit.
##
## The ring drowns out other noises only for a while. The sound is gone at that moment too,
## although a bell would ring on: the player has to hear when a step can be heard again. The
## bell itself then swings a little longer without a blow.

const SILENT_DB: float = -60.0
## The seconds of the sound at which the clapper hits, as in tools/sounds/README.md.
const BLOWS_S: Array[float] = [0.0, 1.50, 3.04, 4.62]

## So long before the end of the ring the sound begins to die away.
@export var fade_s: float = 1.0

var _left_s: float = 0.0
var _swing: Swing = Swing.new()
## Held here until the meshes are gone. A material that goes before a mesh that has just moved
## is an error of the engine.
var _materials: Array[Material] = []

@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _volume_db: float = _sound.volume_db
@onready var _body: MeshInstance3D = $Model/Bell/BronzeBell
@onready var _clapper: MeshInstance3D = $Model/Bell/BronzeBell/Clapper
@onready var _cable: MeshInstance3D = $Model/Bell/PullCable
## Where the cable is made fast to the bell, and where it comes out of the wall.
@onready var _cable_pin: Node3D = $Model/Bell/BronzeBell/CablePin
@onready var _cable_hole: Node3D = $Model/Bell/CableHole
## The model shows the moment of a blow.
@onready var _clapper_at_wall: float = _clapper.rotation.x


func _ready() -> void:
	for part: MeshInstance3D in [_body, _clapper, _cable] as Array[MeshInstance3D]:
		MaterialLibrary.let_move(part)
		for surface: int in part.get_surface_override_material_count():
			_materials.append(part.get_surface_override_material(surface))
	_pose()
	_sound.stream = Sounds.of(&"bell")
	QuestState.bell_rang.connect(_on_bell_rang)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _left_s > 0.0:
		_left_s -= delta
		_sound.volume_db = lerpf(SILENT_DB, _volume_db, clampf(_left_s / fade_s, 0.0, 1.0))
		if _left_s <= 0.0:
			_sound.stop()
	_swing.advance(delta)
	_pose()
	if _left_s <= 0.0 and _swing.is_over():
		set_physics_process(false)


## A ring before the last one has died away does not cut it off: the player has two voices.
func _on_bell_rang(duration: float) -> void:
	if not is_inside_tree():
		return
	_left_s = maxf(_left_s, duration)
	_sound.volume_db = _volume_db
	_swing.begin(_left_s - fade_s)
	_pose()
	set_physics_process(true)
	if _sound.stream != null:
		_sound.play()


## The cable pulls the head of the bell toward the door, so the lip swings away from it.
func _pose() -> void:
	_body.rotation.x = -_swing.angle()
	_clapper.rotation.x = _clapper_at_wall - _swing.gap()
	_cable.look_at_from_position(_cable_pin.global_position, _cable_hole.global_position)


## How the bell and its clapper move. The cable is pulled once for every blow, each time when
## the bell hangs straight and moves away from the door: its wall then runs into the clapper. A
## short chain keeps the clapper near this wall, so the first pull is a blow at once.
class Swing:
	## How far the bell swings after each pull, in degrees.
	const WIDTHS_DEG: Array[float] = [8.0, 11.0, 13.0, 14.0]
	## One swing to and fro after the last pull, and the time in which it falls to a third.
	const FREE_SWING_S: float = 1.62
	const DYING_S: float = 3.0
	## While it is pulled, it loses this little until the next pull.
	const LOSS_S: float = 12.0
	## The bell hangs still so long after the last blow. The last seconds end the movement.
	const REST_AFTER_S: float = 13.0
	const SETTLING_S: float = 4.0
	## What is left of the last ring when a new one begins dies in this time.
	const OLD_SWING_S: float = 0.5
	## The clapper at rest, and how much further its chain lets it go, in degrees.
	const REST_GAP_DEG: float = 5.0
	const THROWN_DEG: float = 3.5
	## How fast it falls back to its chain after the last blow, in seconds.
	const CLAPPER_DYING_S: float = 1.6

	## INF: it has not rung, or it hangs still again.
	var _time_s: float = INF
	var _blows: int = 0
	var _old_angle: float = 0.0
	var _old_speed: float = 0.0

	## Rings anew from however the bell moves now. Blows later than the loud part of the sound
	## are not heard, so there are none.
	func begin(loud_s: float) -> void:
		var step: float = 0.001
		var now: float = angle()
		_old_speed = 0.0
		if not is_over():
			_time_s += step
			_old_speed = (angle() - now) / step
		_old_angle = now
		# The pull adds to the movement, but the bell never swings wider than in a full ring.
		var fastest: float = deg_to_rad(WIDTHS_DEG[-1]) * TAU / FREE_SWING_S
		_old_speed = clampf(_old_speed, -fastest, fastest * (1.0 - WIDTHS_DEG[0] / WIDTHS_DEG[-1]))
		_blows = 1
		while _blows < BLOWS_S.size() and BLOWS_S[_blows] <= loud_s:
			_blows += 1
		_time_s = 0.0

	func advance(delta: float) -> void:
		_time_s += delta
		if is_over():
			_old_angle = 0.0
			_old_speed = 0.0

	func is_over() -> bool:
		return _blows == 0 or _time_s >= BLOWS_S[_blows - 1] + REST_AFTER_S

	## How far the bell leans, in radians. Above 0 its lip is on the side away from the door.
	func angle() -> float:
		if is_over():
			return 0.0
		var blow: int = _last_blow()
		var since: float = _time_s - BLOWS_S[blow]
		var pulled_again: bool = blow + 1 < _blows
		var period: float = BLOWS_S[blow + 1] - BLOWS_S[blow] if pulled_again else FREE_SWING_S
		var width: float = deg_to_rad(WIDTHS_DEG[blow]) * exp(-since / (LOSS_S if pulled_again else DYING_S))
		var swing: float = width * sin(TAU * since / period)
		# A pendulum with the angle and the speed that were left of the ring before.
		var turn: float = TAU / FREE_SWING_S
		swing += exp(-_time_s / OLD_SWING_S) * (_old_angle * cos(turn * _time_s)
				+ (_old_speed + _old_angle / OLD_SWING_S) / turn * sin(turn * _time_s))
		return swing * _settling()

	## The angle between the clapper and the place that it hits, in radians.
	func gap() -> float:
		var rest: float = deg_to_rad(REST_GAP_DEG)
		if is_over():
			return rest
		var blow: int = _last_blow()
		var since: float = _time_s - BLOWS_S[blow]
		if blow + 1 < _blows:
			# Thrown off, held by the chain, and met by the wall again.
			var share: float = since / (BLOWS_S[blow + 1] - BLOWS_S[blow])
			return rest * minf(1.0, 5.0 * minf(share, 1.0 - share)) + deg_to_rad(THROWN_DEG) * sin(PI * share) ** 2
		var fading: float = exp(-since / CLAPPER_DYING_S)
		var turn: float = TAU * since / FREE_SWING_S
		return rest * (1.0 - fading * cos(turn)) + deg_to_rad(THROWN_DEG) * fading * sin(turn * 0.5) ** 2 * _settling()

	func _last_blow() -> int:
		var blow: int = 0
		while blow + 1 < _blows and _time_s >= BLOWS_S[blow + 1]:
			blow += 1
		return blow

	func _settling() -> float:
		var end: float = BLOWS_S[_blows - 1] + REST_AFTER_S
		return smoothstep(end, end - SETTLING_S, _time_s)
