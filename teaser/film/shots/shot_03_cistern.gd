extends TeaserShot
## Shot 03: a flooded cistern as large as a church. She crosses it on planks, far away.

var _her: TeaserFigure


func build() -> void:
	add_set("03_cistern")
	add_camera(44.0)
	_her = add_person(&"myroslava", 1, &"lamp")
	_her.walk_along(way("Planks"), &"walk", 9.0, 1.1)


func show_at(time_s: float, _step_s: float) -> void:
	between_marks(ease_between(-1.5, length_s + 1.5, time_s))
