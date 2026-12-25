class_name WalkingCrowd
extends Node3D
## Thirty residents who walk along the three tiers. Those on the lowest tier rise with it in a
## surge. One script moves and poses all of them, and reports its own time to the performance
## monitor MONITOR. Phase 3 replaces it with CrowdDirector; Figure and FigureModel stay.

const MONITOR: StringName = &"poltva/crowd_usec"
const FIGURE_GROUP: StringName = &"figures"
## The body of the lowest tier. Its height is how far the tier is lifted.
const LOWEST_TIER_GROUP: StringName = &"lowest_tier_body"
const FIGURES_PER_GALLERY: int = 5
## People on the lowest tier keep this far from the line of the lamps under the middle tier:
## on the lifted deck the tallest heads are as high as the lamps.
const LAMP_SPACE_M: float = 0.4
## A long frame moves nobody further than this.
const LONGEST_STEP_S: float = 0.1
## Every resident looks for others in the way once in this many frames.
const LOOK_EVERY_FRAMES: int = 6
## A silhouette changes its pose once in this many frames.
const SILHOUETTE_EVERY_FRAMES: int = 3

@export var random_seed: int = 1893
@export_group("Walking")
@export var slowest_walk: float = 0.7
@export var fastest_walk: float = 1.4
## The share of walks that end with standing at the rail, and how long people stand.
@export_range(0.0, 1.0) var pause_share: float = 0.3
@export var pause_s: Vector2 = Vector2(2.5, 7.0)
## The share of walks that lead over a bridge.
@export_range(0.0, 1.0) var cross_share: float = 0.35
@export_group("Look")
@export var shortest_m: float = 1.55
@export var tallest_m: float = 1.85
@export var cloth_colors: PackedColorArray = [
	Color(0.27, 0.22, 0.17), Color(0.20, 0.21, 0.22), Color(0.31, 0.26, 0.19), Color(0.19, 0.22, 0.25),
	Color(0.29, 0.18, 0.14), Color(0.23, 0.24, 0.17), Color(0.35, 0.31, 0.25), Color(0.17, 0.15, 0.14),
]

## Height of the resting model.
const MODEL_HEIGHT_M: float = 1.71

var _figures: Array[Figure] = []
var _walkers: Array[CrowdWalker] = []
## The people on the same tier, for each walker.
var _tiers: Array[Array] = []
var _deck_y: PackedFloat64Array = []
var _frame: int = 0
var _used_usec: int = 0
var _has_monitor: bool = false


func _ready() -> void:
	_populate()


func _enter_tree() -> void:
	if not Performance.has_custom_monitor(MONITOR):
		Performance.add_custom_monitor(MONITOR, get_used_usec)
		_has_monitor = true


func _exit_tree() -> void:
	if _has_monitor:
		Performance.remove_custom_monitor(MONITOR)
		_has_monitor = false


func _process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	advance(minf(delta, LONGEST_STEP_S))
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		var from: Vector3 = camera.global_position
		for figure: Figure in _figures:
			figure.look_from(from)
	_used_usec = Time.get_ticks_usec() - started


## Microseconds the scripts of the crowd used in the last frame.
func get_used_usec() -> int:
	return _used_usec


## Moves everybody by delta seconds. Called every frame; tests call it directly.
func advance(delta: float) -> void:
	_frame += 1
	var lift: float = _lowest_tier_lift()
	for index: int in _walkers.size():
		var walker: CrowdWalker = _walkers[index]
		if (index + _frame) % LOOK_EVERY_FRAMES == 0:
			walker.look_around(_tiers[index])
		walker.advance(delta, _tiers[index])
		var figure: Figure = _figures[index]
		# The people of the lowest tier come first.
		var floor_y: float = _deck_y[index] + (lift if index < 2 * FIGURES_PER_GALLERY else 0.0)
		figure.place(Vector3(walker.position.x, floor_y, walker.position.y), walker.heading)
		# Turning on the spot takes small steps too.
		var pace: float = maxf(walker.speed, absf(walker.turn_speed) * 0.2)
		if figure.detail == Figure.Detail.NEAR:
			figure.animate(pace, delta)
		elif (index + _frame) % SILHOUETTE_EVERY_FRAMES == 0:
			figure.animate(pace, delta * SILHOUETTE_EVERY_FRAMES)


func _lowest_tier_lift() -> float:
	var body: Node3D = get_tree().get_first_node_in_group(LOWEST_TIER_GROUP) as Node3D
	return body.global_position.y if body != null else 0.0


func _populate() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = random_seed
	var model: FigureModel = FigureModel.new()
	var lamp_x: float = absf(HallLayout.section("lamps")["under_tier_2"][0][0])
	for deck_y: float in HallLayout.section("tiers")["deck_y"]:
		var plan: DeckPlan = DeckPlan.new()
		if _walkers.is_empty():
			plan.outer_x = minf(plan.outer_x, lamp_x - LAMP_SPACE_M)
		var tier: Array[CrowdWalker] = []
		for side: float in [1.0, -1.0]:
			for place: int in FIGURES_PER_GALLERY:
				var walker: CrowdWalker = CrowdWalker.new(plan, random, pause_share, cross_share, pause_s)
				var step: float = 2.0 * plan.end_z / FIGURES_PER_GALLERY
				var z: float = -plan.end_z + step * (place + 0.5) + random.randf_range(-0.25, 0.25) * step
				var direction: float = 1.0 if random.randf() < 0.5 else -1.0
				if plan.end_z - direction * z < CrowdWalker.SHORTEST_WALK_M + 1.0:
					direction = -direction
				walker.start(side, z, direction, random.randf_range(slowest_walk, fastest_walk))
				tier.append(walker)
				_walkers.append(walker)
				_tiers.append(tier)
				_deck_y.append(deck_y)
				_add_figure(model, random, _walkers.size() - 1)


func _add_figure(model: FigureModel, random: RandomNumberGenerator, index: int) -> void:
	var build: String = model.builds[(index + index / model.builds.size()) % model.builds.size()]
	var tint: Color = cloth_colors[random.randi_range(0, cloth_colors.size() - 1)]
	tint.a = random.randf()
	var figure: Figure = Figure.new()
	figure.name = "Figure%02d" % (index + 1)
	add_child(figure)
	figure.dress(model, build, random.randf_range(shortest_m, tallest_m) / MODEL_HEIGHT_M, tint, random.randf())
	figure.add_to_group(FIGURE_GROUP)
	figure.place(Vector3(_walkers[index].position.x, _deck_y[index], _walkers[index].position.y), _walkers[index].heading)
	_figures.append(figure)
