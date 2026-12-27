extends TeaserTown
## Shot 08: an old woman and a child at the edge of the water. Something heavy is under way: rings run
## over the water, dust falls, the lanterns begin to swing, and all look at the large tunnel.

const BEGINS_AT: float = 0.55
const RINGS_AT: Array[Vector2] = [Vector2(19.6, 153.0), Vector2(18.2, 141.0), Vector2(16.0, 158.0), Vector2(19.9, 134.0), Vector2(13.5, 146.0), Vector2(10.5, 128.0)]

var _old: TeaserFigure
var _child: TeaserFigure
var _dust: TeaserDust = TeaserDust.new()
var _water: TeaserWater
var _has_rung: bool = false


func build() -> void:
	add_town()
	add_camera(46.0)
	fill_places("Work", WORKS)
	fill_places("Stand", [&"talk", &"idle", &"look"])
	fill_places("Market", [&"trade", &"talk"])
	fill_places("InBoat", [&"sit"])
	_old = add_person_at(&"old_woman", 8, "Places/OldWoman", &"huddle_talk", 1.0)
	_child = add_person_at(&"child_1", 3, "Places/Child", &"idle", 0.4)
	_water = stage.find_child("Water", true, false) as TeaserWater
	add_child(_dust)
	dim_lights_near(at(23.5, 163.0, 3.0), 3.0, 0.4)
	var from: PackedVector3Array = []
	var starts: PackedFloat32Array = []
	for i: int in 16:
		from.append(at(9.0 + fposmod(i * 4.7, 12.0), 95.0 + fposmod(i * 23.7, 80.0), 15.0 - fposmod(i * 1.9, 4.0)))
		starts.append(0.35 + fposmod(i * 0.41, 1.5))
	_dust.pour(from, starts, 260, 0.13, 15.0)


func show_at(time_s: float, _step_s: float) -> void:
	aim(at(23.1, 163.4, 2.05).lerp(at(22.9, 162.4, 1.95), ease_between(-0.6, length_s + 1.5, time_s)), Vector3(18.5, 2.0, -6.0))
	# The ground shakes a little, in thrusts.
	var shakes: float = ease_between(BEGINS_AT, length_s, time_s)
	hold_by_hand(time_s, 0.2 + 1.1 * shakes, 2.0)
	(stage as TeaserSet).swing = 13.0 * ease_between(BEGINS_AT, BEGINS_AT + 2.2, time_s)
	_water.ripples = 0.012 + 0.05 * shakes
	if not _has_rung:
		_has_rung = true
		for wave: int in 4:
			for i: int in RINGS_AT.size():
				_water.ring(at(RINGS_AT[i].x, RINGS_AT[i].y, 0.0), 0.10 + 0.05 * wave, BEGINS_AT + 0.62 * wave + 0.07 * i)
	_dust.show_at(time_s)
	var turns: float = ease_between(1.35, 1.95, time_s)
	_child.look_at_point(MOUTH, turns)
	_old.look_at_point(MOUTH, ease_between(1.6, 2.4, time_s))
	for i: int in crowd.size():
		var late_s: float = 1.3 + fposmod(i * 0.618, 1.0) * 0.7
		crowd[i].look_at_point(MOUTH, ease_between(late_s, late_s + 0.5, time_s))
