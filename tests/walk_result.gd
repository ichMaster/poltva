class_name WalkResult
extends RefCounted
## What the ScriptedWalker saw on a route. All times are simulated seconds.

## Why the walk ended early. Empty: she did every step.
var problem: String = ""
## The step she could not do, counted from 0, or -1.
var failed_step: int = -1
var failed_step_name: String = ""
## Where her feet were at the end, how she moved, and what she was heading for.
var position: Vector3
var motion: Player.Motion
var target: Vector3
var seconds: float = 0.0
## How long each step took, the failed one included.
var step_seconds: PackedFloat32Array = PackedFloat32Array()
## The numbers of the zones in the order in which she entered them, the first one included.
var zones: Array[int] = []
## How she moved, in the order of the changes, the motion at the start included.
var motions: Array[Player.Motion] = []
## How long her eyes were under water.
var under_water_s: float = 0.0
## The places where her feet were lowest and highest.
var lowest: Vector3
var highest: Vector3


func is_ok() -> bool:
	return problem == ""


## One line for the message of an assertion.
func describe() -> String:
	var seen: String = "zones %s, feet from y %.2f to %.2f, %.1f s under water" % [
		zones, lowest.y, highest.y, under_water_s]
	if is_ok():
		return "arrived at %.2v after %.1f s; %s" % [position, seconds, seen]
	return "step %d (%s) failed after %.1f s, at %.1f s of the walk: %s. She was at %.2v, motion %s, target %.2v; %s" % [
		failed_step, failed_step_name, step_seconds[-1], seconds, problem, position,
		Player.Motion.keys()[motion], target, seen]
