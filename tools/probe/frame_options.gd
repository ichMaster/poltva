class_name FrameOptions
extends RefCounted
## The command line of the frame recorder: the user arguments after "--".
##   --measure=<absolute path>          turns the recorder on; the result goes to this file
##   --measure-seconds=60               measured time, without warm-up and settling
##   --measure-warmup=5
##   --measure-viewpoint=<1-5 | tour>
##   --measure-water=<drought | working | surge | all>   "all" goes through every change;
##                                      in "surge" the lamps are kept from failing
##   --measure-vsync=1                  as the player sees the game; for every run in a window
##   --measure-empty=1                  the camera draws nothing, to see what the display adds
##   --measure-lamp=1                   the camera carries the lit lamp of the player
## tools/measure.sh adds what the app cannot know by itself:
##   --measure-launched=<Unix time>     when the process was started
##   --measure-memory=<path>            resident memory in KB, one sample per line
##   --measure-gpu-log=<path>           what frame_gpu_hook.m writes about the GPU
##   --measure-shown-log=<path>         what it writes about the pictures on the screen
##   --measure-window=<path>            the result of the run in a window; this run adds the
##                                      graphics to it, with GODOT_MTL_OFF_SCREEN=1
##   --measure-revision=<text>          the commit that was built
##   --measure-first-start=1            the shader caches were removed before this start
##   --measure-warning=<text>           copied into the warnings of the result
##   --measure-invalid=<text>           a reason why the result does not count for the criteria

const PREFIX: String = "--measure"
const TOUR: int = 0
const WATER_ALL: String = "all"
const WATER_STATES: Dictionary[String, WaterSystem.State] = {
	"drought": WaterSystem.State.DROUGHT,
	"working": WaterSystem.State.WORKING,
	"surge": WaterSystem.State.SURGE,
}

var output_path: String = ""
var seconds: float = FrameLimits.FULL_SECONDS
var warmup_seconds: float = FrameLimits.FULL_WARMUP_SECONDS
## From 1, or TOUR.
var viewpoint: int = TOUR
## Empty: the water stays as the scene starts it.
var water: String = ""
var vsync: bool = false
var empty: bool = false
var lamp: bool = false
var launched_unix_s: float = NAN
var memory_path: String = ""
var gpu_log_path: String = ""
var shown_log_path: String = ""
var window_result_path: String = ""
var revision: String = ""
var first_start: bool = false
var warnings: PackedStringArray = []
var invalid_reasons: PackedStringArray = []
## Not empty if the arguments cannot be carried out.
var error: String = ""


## Returns null if no measurement is asked for. Skips arguments meant for other tools, but
## a mistyped --measure argument is an error: the run would not measure what was meant.
static func parse(arguments: PackedStringArray, viewpoint_count: int) -> FrameOptions:
	var options: FrameOptions = FrameOptions.new()
	var asked: bool = false
	for argument: String in arguments:
		if argument.begins_with(PREFIX + "="):
			asked = true
		if argument.begins_with(PREFIX):
			var split: int = argument.find("=")
			if split < 0:
				options._fail("%s needs a value" % argument)
			else:
				options._read(argument.left(split), argument.substr(split + 1), viewpoint_count)
	return options if asked else null


func _read(key: String, value: String, viewpoint_count: int) -> void:
	match key.trim_prefix(PREFIX):
		"":
			output_path = value
			if not value.is_absolute_path() or value.contains("://"):
				_fail("the result needs an absolute path, not \"%s\"" % value)
		"-seconds":
			seconds = _number(key, value)
			if seconds <= 0.0:
				_fail("%s must be above zero" % key)
		"-warmup":
			warmup_seconds = _number(key, value)
			if warmup_seconds < 0.0:
				_fail("%s must not be below zero" % key)
		"-viewpoint":
			viewpoint = value.to_int() if value.is_valid_int() else TOUR
			if value != "tour" and (viewpoint < 1 or viewpoint > viewpoint_count):
				_fail("%s must be tour or 1 to %d, not \"%s\"" % [key, viewpoint_count, value])
		"-water":
			water = value
			if value != WATER_ALL and not WATER_STATES.has(value):
				_fail("unknown water state \"%s\"" % value)
		"-vsync":
			vsync = _switch(key, value)
		"-empty":
			empty = _switch(key, value)
		"-lamp":
			lamp = _switch(key, value)
		"-launched":
			launched_unix_s = _number(key, value)
		"-memory":
			memory_path = value
		"-gpu-log":
			gpu_log_path = value
		"-shown-log":
			shown_log_path = value
		"-window":
			window_result_path = value
			if not value.is_absolute_path():
				_fail("%s needs an absolute path, not \"%s\"" % [key, value])
		"-revision":
			revision = value
		"-first-start":
			first_start = _switch(key, value)
		"-warning":
			warnings.append(value)
		"-invalid":
			invalid_reasons.append(value)
			if value.is_empty():
				_fail("%s needs a reason" % key)
		_:
			_fail("unknown argument %s" % key)


func _switch(key: String, value: String) -> bool:
	if value not in ["0", "1"]:
		_fail("%s must be 0 or 1" % key)
	return value == "1"


func _number(key: String, value: String) -> float:
	if value.is_valid_float() and is_finite(value.to_float()):
		return value.to_float()
	_fail("%s must be a number, not \"%s\"" % [key, value])
	return 0.0


## Keeps the first error, which is the one to correct first.
func _fail(message: String) -> void:
	if error.is_empty():
		error = message
