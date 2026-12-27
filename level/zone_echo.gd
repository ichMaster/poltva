class_name ZoneEcho
extends Node
## Gives all sounds around the player the echo of the zone in which she is. While she walks from
## one zone to the next the echo changes little by little, and what still echoes is not cut off.
##
## Each zone has a bus of its own in default_bus_layout.tres, and the reverb of that bus is the
## echo of the zone. Voices go through the bus of the zone in which the speaker stands, so
## VoicePlayer asks here for its name. All other sounds share one reverb, that of the bus World.
## This node gives it the values of the zone in which the camera is. So at most three reverbs run:
## this one, that of a voice, and that of the voice before it while it dies away. The engine does
## not mix a bus on which there has been silence for two seconds.
##
## tools/measure_echo.sh measures the echo of each zone.

const WORLD_BUS: StringName = &"World"
## The reverb among the effects of the bus World and of the buses of the zones.
const REVERB_EFFECT: int = 0
## By the number of the zone. The first one is for places outside of all zones, the last one for the
## way back, see WayBack.
const BUSES: Array[StringName] = [
	&"EchoSmall", &"EchoTunnel", &"EchoSmall", &"EchoHall", &"EchoBellRoom", &"EchoPassage", &"EchoSluice", &"EchoWalkway",
	&"EchoWayBack",
]

## So often it looks in which zone she is.
const CHECK_S: float = 0.25
## Two or three steps through a doorway.
const CHANGE_S: float = 1.5

## The zone whose echo is heard, or that it changes to. 0 before the first look.
var _zone: int = 0
var _until_check_s: float = 0.0
## How far it has changed, from 0 to 1.
var _share: float = 1.0
## The values from which it changes. Nothing sounds through this one.
var _before: AudioEffectReverb = AudioEffectReverb.new()

@onready var _around: AudioEffectReverb = reverb_of(WORLD_BUS)


func _process(delta: float) -> void:
	_until_check_s -= delta
	if _until_check_s <= 0.0:
		_until_check_s = CHECK_S
		_look_where_she_is()
	if _share < 1.0:
		_share = minf(_share + delta / CHANGE_S, 1.0)
		blend(_around, _before, reverb_of(BUSES[_zone]), _share)


## The bus for a voice that comes from this place.
static func bus_at(tree: SceneTree, place: Vector3) -> StringName:
	return BUSES[WayBack.number_at(tree, place)]


static func reverb_of(bus: StringName) -> AudioEffectReverb:
	return AudioServer.get_bus_effect(AudioServer.get_bus_index(bus), REVERB_EFFECT) as AudioEffectReverb


## Sets the values of a reverb that sounds to those between two others. The reverb repeats what
## comes in after the time predelay_msec, as the far end of a tunnel does. If this time slid or
## jumped while the repeat is heard, there would be a click. So the repeat dies away first, and
## the new one comes after it.
static func blend(reverb: AudioEffectReverb, from: AudioEffectReverb, to: AudioEffectReverb, share: float) -> void:
	reverb.room_size = lerpf(from.room_size, to.room_size, share)
	reverb.damping = lerpf(from.damping, to.damping, share)
	reverb.hipass = lerpf(from.hipass, to.hipass, share)
	reverb.wet = lerpf(from.wet, to.wet, share)
	if share < 0.5:
		reverb.predelay_msec = from.predelay_msec
		reverb.predelay_feedback = from.predelay_feedback * (1.0 - 2.0 * share)
	else:
		reverb.predelay_msec = to.predelay_msec
		reverb.predelay_feedback = to.predelay_feedback * (2.0 * share - 1.0)


## Outside of all zones the last echo stays.
func _look_where_she_is() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var zone: int = WayBack.number_at(get_tree(), camera.global_position) if camera != null else 0
	if zone == 0 or zone == _zone:
		return
	var is_first: bool = _zone == 0
	_zone = zone
	# A copy of the values of this moment, also in the middle of a change.
	blend(_before, _around, _around, 1.0)
	_share = 1.0 if is_first else 0.0
	if is_first:
		blend(_around, _before, reverb_of(BUSES[zone]), 1.0)
