class_name FrameMachine
extends RefCounted
## Facts about this Mac and about this process, from the engine and from small system
## programs. They block for some milliseconds, so they never run while frames are recorded.

## Other processes together may use this much of one processor core before a warning.
const BUSY_CORES: float = 1.0
## The same for the load average of one minute, as a share of all cores.
const BUSY_LOAD_SHARE: float = 0.5


static func describe() -> Dictionary:
	return {
		"chip": chip(),
		"model": _run("/usr/sbin/sysctl", ["-n", "hw.model"]),
		"cores": OS.get_processor_count(),
		"memory_gb": _run("/usr/sbin/sysctl", ["-n", "hw.memsize"]).to_float() / pow(1024.0, 3.0),
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
		"gpu": RenderingServer.get_video_adapter_name(),
		"low_power_mode": is_low_power_mode(_run("/usr/bin/pmset", ["-g"])),
	}


static func engine() -> Dictionary:
	return {
		"godot": Engine.get_version_info()["string"],
		"build": "debug" if OS.is_debug_build() else "release",
		"renderer": RenderingServer.get_current_rendering_method(),
		"project_renderer": ProjectSettings.get_setting_with_override(
			&"rendering/renderer/rendering_method"
		),
		"driver": RenderingServer.get_current_rendering_driver_name(),
	}


static func chip() -> String:
	return _run("/usr/sbin/sysctl", ["-n", "machdep.cpu.brand_string"])


## Load averages of 1, 5 and 15 minutes and the processor time that others use now.
static func load_now() -> Dictionary:
	return {
		"load_averages": parse_load_averages(_run("/usr/sbin/sysctl", ["-n", "vm.loadavg"])),
		"other_processes_cores": parse_other_cores(
			_run("/bin/ps", ["-A", "-o", "pid=,%cpu=,comm="]), OS.get_process_id()
		),
	}


static func is_busy(state: Dictionary, cores: int) -> bool:
	var averages: PackedFloat64Array = state["load_averages"]
	var others: float = state["other_processes_cores"]
	if averages.is_empty() or not is_finite(others):
		return true
	return averages[0] > cores * BUSY_LOAD_SHARE or others > BUSY_CORES


## Peak memory of this process in MB as macOS counts it, with memory of the GPU.
static func peak_footprint_mb() -> float:
	return parse_peak_footprint_mb(
		_run("/usr/bin/footprint", ["-f", "bytes", "-p", str(OS.get_process_id())])
	)


## Reads "{ 8.81 12.05 11.18 }". Some languages write a comma as the decimal sign.
static func parse_load_averages(text: String) -> PackedFloat64Array:
	var result: PackedFloat64Array = []
	for word: String in text.replace(",", ".").split(" ", false):
		if word.is_valid_float():
			result.append(word.to_float())
	return result


## Sums the processor use of all processes but this one. WindowServer is left out too: it
## is busy because this app shows its window.
static func parse_other_cores(text: String, own_pid: int) -> float:
	if text.is_empty():
		return NAN
	var percent: float = 0.0
	for line: String in text.split("\n", false):
		var words: PackedStringArray = line.split(" ", false, 2)
		if words.size() < 3 or words[0].to_int() == own_pid or words[2].ends_with("/WindowServer"):
			continue
		percent += words[1].replace(",", ".").to_float()
	return percent / 100.0


static func parse_peak_footprint_mb(text: String) -> float:
	for line: String in text.split("\n", false):
		if line.strip_edges().begins_with("phys_footprint_peak:"):
			return line.get_slice(":", 1).strip_edges().get_slice(" ", 0).to_float() / 1048576.0
	return NAN


## The largest of the samples that tools/measure.sh writes, in KB, one per line.
static func parse_peak_resident_mb(text: String) -> float:
	var peak: float = NAN
	for line: String in text.split("\n", false):
		var kilobytes: String = line.strip_edges()
		if kilobytes.is_valid_int() and not kilobytes.to_float() / 1024.0 <= peak:
			peak = kilobytes.to_float() / 1024.0
	return peak


static func is_low_power_mode(text: String) -> bool:
	for line: String in text.split("\n", false):
		if line.strip_edges().begins_with("lowpowermode"):
			return line.strip_edges().ends_with("1")
	return false


static func _run(program: String, arguments: PackedStringArray) -> String:
	var output: Array[String] = []
	if OS.execute(program, arguments, output) != 0 or output.is_empty():
		return ""
	return output[0].strip_edges()
