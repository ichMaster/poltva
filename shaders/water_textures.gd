extends SceneTree
## Bakes the two tileable textures of the water shader. The result is the same every time.
##   godot --headless --path . -s res://shaders/water_textures.gd
##
## water_ripples.png  RG: slope of the ripples, B: squared slope, A: height.
##   The squared slope survives in the mipmaps, so the shader can turn the ripples that are
##   too small to see from far away into roughness.
## water_scum.png     R: drifting film, G: foam bubbles, B: broad patches.

const SIZE: int = 512
const WAVES: int = 110
## Waves per tile, from the longest to the shortest.
const FREQUENCY_MIN: float = 2.0
const FREQUENCY_MAX: float = 46.0
## Slopes are stored in units of their own standard deviation, up to this many of them.
const SLOPE_RANGE: float = 4.0
const SQUARED_RANGE: float = 8.0
const SEED: int = 1941

var _waves: Array[Vector4] = []
var _rows: Array[PackedFloat32Array] = []


func _initialize() -> void:
	_bake_ripples().save_png("res://shaders/water_ripples.png")
	_bake_scum().save_png("res://shaders/water_scum.png")
	print("[water] baked water_ripples.png and water_scum.png")
	quit()


## A sum of waves with whole numbers of periods per tile, equally steep in every octave.
func _bake_ripples() -> Image:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SEED
	while _waves.size() < WAVES:
		var frequency: float = FREQUENCY_MIN * pow(FREQUENCY_MAX / FREQUENCY_MIN, random.randf())
		# Crests lie across the current more often than along it.
		var angle: float = PI * 0.5 + random.randfn(0.0, 0.95)
		var wave: Vector2 = (Vector2.from_angle(angle) * frequency).round()
		if wave != Vector2.ZERO:
			_waves.append(Vector4(wave.x, wave.y, random.randf() * TAU, 1.0 / wave.length()))
	_rows.resize(SIZE)
	var task: int = WorkerThreadPool.add_group_task(_compute_row, SIZE)
	WorkerThreadPool.wait_for_group_task_completion(task)

	var slope_square_sum: float = 0.0
	var height_max: float = 0.0
	for row: PackedFloat32Array in _rows:
		for x: int in SIZE:
			slope_square_sum += row[x * 3] ** 2 + row[x * 3 + 1] ** 2
			height_max = maxf(height_max, absf(row[x * 3 + 2]))
	var deviation: float = sqrt(slope_square_sum / (2.0 * SIZE * SIZE))

	var image: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y: int in SIZE:
		for x: int in SIZE:
			var slope: Vector2 = Vector2(_rows[y][x * 3], _rows[y][x * 3 + 1]) / deviation
			var stored: Vector2 = slope / SLOPE_RANGE * 0.5 + Vector2(0.5, 0.5)
			image.set_pixel(x, y, Color(stored.x, stored.y,
					slope.length_squared() / SQUARED_RANGE,
					_rows[y][x * 3 + 2] / height_max * 0.5 + 0.5))
	return image


func _compute_row(y: int) -> void:
	var row: PackedFloat32Array = PackedFloat32Array()
	row.resize(SIZE * 3)
	for wave: Vector4 in _waves:
		var step: float = TAU * wave.x / SIZE
		var start: float = TAU * wave.y * y / SIZE + wave.z
		for x: int in SIZE:
			var phase: float = start + step * x
			var slope: float = cos(phase) * wave.w
			row[x * 3] += slope * wave.x
			row[x * 3 + 1] += slope * wave.y
			row[x * 3 + 2] += sin(phase) * wave.w
	_rows[y] = row


func _bake_scum() -> Image:
	var film: FastNoiseLite = _noise(1, 0.008, FastNoiseLite.TYPE_SIMPLEX_SMOOTH)
	film.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	film.fractal_octaves = 4
	film.domain_warp_enabled = true
	film.domain_warp_amplitude = 42.0
	film.domain_warp_frequency = 0.011
	var foam: FastNoiseLite = _noise(2, 0.055, FastNoiseLite.TYPE_CELLULAR)
	foam.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	foam.fractal_type = FastNoiseLite.FRACTAL_FBM
	foam.fractal_octaves = 2
	var patches: FastNoiseLite = _noise(3, 0.007, FastNoiseLite.TYPE_SIMPLEX_SMOOTH)
	patches.fractal_octaves = 3
	var film_image: Image = film.get_seamless_image(SIZE, SIZE)
	var foam_image: Image = foam.get_seamless_image(SIZE, SIZE)
	var patches_image: Image = patches.get_seamless_image(SIZE, SIZE)
	var image: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y: int in SIZE:
		for x: int in SIZE:
			image.set_pixel(x, y, Color(film_image.get_pixel(x, y).r,
					1.0 - foam_image.get_pixel(x, y).r, patches_image.get_pixel(x, y).r))
	return image


func _noise(offset: int, frequency: float, type: FastNoiseLite.NoiseType) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = SEED + offset
	noise.frequency = frequency
	noise.noise_type = type
	return noise
