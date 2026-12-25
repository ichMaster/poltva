class_name MousePointer
extends RefCounted
## The game holds the mouse while it is played and gives it back in every menu. Without a window
## Input.mouse_mode always reads "visible", so this script remembers what it was last set to.

static var _is_caught: bool = false


## Caught: unseen and kept in the window, so that the mouse turns her head. Otherwise it is free.
static func set_caught(is_caught_now: bool) -> void:
	_is_caught = is_caught_now
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if is_caught_now else Input.MOUSE_MODE_VISIBLE


## What was wanted last, also without a window.
static func is_caught() -> bool:
	return _is_caught
