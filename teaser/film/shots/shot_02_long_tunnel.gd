extends TeaserShot
## Shot 02: a tunnel without an end. She wades away, small, with the light ahead of her.

var _her: TeaserFigure


func build() -> void:
	add_set("02_long_tunnel")
	add_camera(38.0)
	_her = add_person(&"myroslava", 1, &"lamp")
	_her.walk_along(way("Walk"), &"walk", 3.5, 1.2)


func show_at(time_s: float, _step_s: float) -> void:
	between_marks(ease_between(-1.5, length_s + 1.5, time_s))
	hold_by_hand(time_s, 0.12, 0.4)
