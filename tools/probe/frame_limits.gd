class_name FrameLimits
extends RefCounted
## The limits that decide whether the game is fast enough, and the verdicts on them.
## The numbers come from "How frame time is measured", criteria 0.2, 0.3, 0.5 and 5.4 in
## specification/Roadmap.md and "Performance budget" in specification/Architecture.md.

## How many of the pictures of a viewpoint may stay on the screen for longer than 1/60 s, as
## FrameShown counts them, with vertical sync on.
const LATE_PICTURES_PERCENT: float = 1.0
## GPU time by chip, from the start of a frame's first command buffer to the end of its last,
## as the average over the viewpoints of the hall, or of each zone. A run on a chip that is not listed does not count, and is
## compared with the limit of the target.
const GRAPHICS_MS: Dictionary[String, float] = {
	"Apple M1": 9.0,
	"Apple M1 Pro": 4.5,
}
const GRAPHICS_TARGET_MS: float = 9.0
const CROWD_MS: float = 2.5
const PHYSICS_NAVIGATION_MS: float = 1.5
const OTHER_LOGIC_MS: float = 0.6
const MEMORY_MB: float = 2048.0
## macOS lowers the clock of a GPU that has pauses, and the same work then takes longer. If
## the GPU was busy for less than this share of the time, its times say little about the cost.
const GPU_BUSY_SHARE: float = 0.9
const LOAD_S: float = 10.0
## If no picture reaches the screen for this long, the run shows nothing about frame times.
const UNSEEN_MS: float = 1000.0
## What the Roadmap calls a measurement.
const FULL_SECONDS: float = 60.0
const FULL_WARMUP_SECONDS: float = 5.0
const FULL_WATER: String = "working"
const FULL_RESIDENTS: int = 30
## How long a viewpoint is measured at least in the measurement of all zones (criterion 5.4). At
## 60 pictures per second 1 % of them is then 6 pictures, so a single one decides nothing.
const FULL_SECONDS_IN_ZONES: float = 10.0
## If other programs use more of the GPU than this during a run, the report says so.
const OTHERS_ON_GPU_SHARE: float = 0.25

const EXIT_PASSED: int = 0
const EXIT_ERROR: int = 1
const EXIT_MISSED: int = 2


static func knows_chip(chip: String) -> bool:
	return GRAPHICS_MS.has(chip)


static func graphics_ms(chip: String) -> float:
	return GRAPHICS_MS.get(chip, GRAPHICS_TARGET_MS)


## One entry of the result. A value that is not a number, or is below zero, was not
## measured: "pass" is then null, never true.
static func verdict(
	criterion: String, limit: float, unit: String, value: float, missing_reason: String = ""
) -> Dictionary:
	var measured: bool = is_finite(value) and value >= 0.0
	var entry: Dictionary = {
		"criterion": criterion,
		"limit": limit,
		"unit": unit,
		"value": snappedf(value, 0.0001) if measured else null,
		"pass": value <= limit if measured else null,
	}
	if not measured:
		entry["reason"] = missing_reason if not missing_reason.is_empty() else "not measured"
	return entry


## True only if there are verdicts and every one of them was measured and passes.
static func all_pass(verdicts: Dictionary) -> bool:
	return not verdicts.is_empty() and exit_code(verdicts) == EXIT_PASSED


## The code for the verdicts alone; FrameReport.exit_code() is the one of a whole result.
## A missed limit counts more than a missing value, and a missing value is not a pass.
static func exit_code(verdicts: Dictionary) -> int:
	var code: int = EXIT_PASSED if not verdicts.is_empty() else EXIT_ERROR
	for key: String in verdicts:
		var passed: Variant = verdicts[key]["pass"]
		if passed == null:
			code = EXIT_ERROR
		elif not passed:
			return EXIT_MISSED
	return code
