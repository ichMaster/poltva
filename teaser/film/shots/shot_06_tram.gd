extends TeaserShot
## Shot 06: an old tram stands in a tunnel, and people live in it. She walks past, seen from behind, and
## somebody who faces the camera nods to her.

const NODS_AT: float = 2.7

var _her: TeaserFigure
var _friend: TeaserFigure


func build() -> void:
	add_set("06_tram")
	add_camera(48.0)
	_her = add_person(&"myroslava", 1)
	_her.set_light(0.25)
	_her.walk_along(way("Walk"), &"walk", 0.6, 1.12)
	# On the step of the tram, turned to her and to the camera, with some of the light of the windows.
	_friend = add_person_at(&"resident_3", 5, "Places/Steps", &"idle")
	_friend.look_at(Vector3(-1.9, _friend.global_position.y, 0.0))
	add_light(Vector3(-0.95, 2.15, -5.7), Color(1.0, 0.66, 0.36), 0.9, 3.2, false, 0.0)
	add_person_at(&"resident_7", 7, "Places/TableLeft", &"eat", 0.4)
	add_person_at(&"old_woman", 8, "Places/TableBack", &"huddle_talk", 2.0)
	add_person_at(&"resident_5", 11, "Places/TableRight", &"sit", 1.3)
	add_person_at(&"resident_4", 12, "Places/Window", &"talk", 0.8)
	add_person_at(&"resident_9", 13, "Places/InsideFar", &"work_table", 0.0)
	add_person_at(&"resident_6", 14, "Places/Tub", &"work_low", 0.7)
	add_person_at(&"child_2", 15, "Places/FarStand", &"idle", 0.7)


func show_at(time_s: float, _step_s: float) -> void:
	between_marks(ease_between(-1.0, length_s + 1.0, time_s))
	hold_by_hand(time_s, 0.15, 0.4)
	# He looks at her as she comes, and bows his head for a moment.
	var hers: Vector3 = _her.global_position + Vector3.UP * 1.5
	var nod: float = ease_between(NODS_AT, NODS_AT + 0.28, time_s) * (1.0 - ease_between(NODS_AT + 0.42, NODS_AT + 0.95, time_s))
	_friend.look_at_point(hers + Vector3.DOWN * 1.1 * nod, ease_between(0.4, 1.4, time_s) * 0.95)
