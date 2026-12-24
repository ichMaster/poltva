extends SceneTree
## Makes every tiling texture of the surface shaders, always the same from fixed seeds:
##   godot --headless --path . -s res://tools/textures/make_textures.gd
##   godot --headless --path . --import
## Add "-- brick" (or slab, tones, wood, cloth, noise, relief) to make only one of them.
## Lengths are in millimetres. Row 0 of a picture is the bottom of the pattern.

const FOLDER: String = "res://materials/textures/"
const TONE_BRICKS: int = 64


## Noise that repeats exactly over the tile. The edges of the tile are cross-faded with
## the noise beyond the opposite edge.
class TiledNoise:
	const BAND: float = 0.18

	var _noise: FastNoiseLite = FastNoiseLite.new()
	var _size: Vector2
	var _stretch: Vector2

	func _init(noise_seed: int, feature: float, tile: Vector2, octaves: int = 1, stretch: Vector2 = Vector2.ONE) -> void:
		_noise.seed = noise_seed
		_noise.noise_type = FastNoiseLite.TYPE_PERLIN
		_noise.frequency = 1.0 / feature
		_noise.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
		_noise.fractal_octaves = octaves
		_stretch = Vector2.ONE / stretch
		_size = tile * _stretch

	## About -1 to 1, mean 0.
	func at(x: float, y: float) -> float:
		x = fposmod(x * _stretch.x, _size.x)
		y = fposmod(y * _stretch.y, _size.y)
		var across: float = minf(x / (_size.x * BAND), 1.0)
		if across >= 1.0:
			return _column(x, y)
		return (_column(x, y) * across + _column(x + _size.x, y) * (1.0 - across)) \
				/ sqrt(across * across + (1.0 - across) * (1.0 - across))

	func _column(x: float, y: float) -> float:
		var up: float = minf(y / (_size.y * BAND), 1.0)
		if up >= 1.0:
			return _noise.get_noise_2d(x, y) * 1.6
		return (_noise.get_noise_2d(x, y) * up + _noise.get_noise_2d(x, y + _size.y) * (1.0 - up)) * 1.6 \
				/ sqrt(up * up + (1.0 - up) * (1.0 - up))


## One laid pattern: running bond of worn blocks with joints between them.
class Masonry:
	var pixels: Vector2i
	var tile: Vector2
	var block: Vector2
	var joint: float
	var size_spread: Vector2
	var turn: float
	var corner: float
	var edge_width: float
	var edge_depth: float
	var depth_spread: float
	var tilt: Vector2
	var chip: float
	var chip_feature: float
	var roughness: float
	var eroded_share: float
	var eroded_depth: float
	var joint_depth: float
	var lost_joint_depth: float
	var cavity_depth: float


func _initialize() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var makers: Dictionary[String, Callable] = {
		"brick": _make_brick, "slab": _make_slab, "tones": _make_tones, "wood": _make_wood,
		"cloth": _make_cloth, "noise": _make_noise, "relief": _make_relief,
	}
	for key: String in makers:
		if only.is_empty() or only.has(key):
			var start_ms: int = Time.get_ticks_msec()
			makers[key].call()
			print("[poltva] made %s in %d ms" % [key, Time.get_ticks_msec() - start_ms])
	quit()


func _make_brick() -> void:
	var spec: Masonry = Masonry.new()
	spec.pixels = Vector2i(2048, 2048)
	spec.tile = Vector2(2080, 2100)
	spec.block = Vector2(260, 75)
	spec.joint = 10.0
	spec.size_spread = Vector2(8.0, 4.0)
	spec.turn = 0.014
	spec.corner = 9.0
	spec.edge_width = 11.0
	spec.edge_depth = 6.5
	spec.depth_spread = 3.0
	spec.tilt = Vector2(0.022, 0.075)
	spec.chip = 26.0
	spec.chip_feature = 38.0
	spec.roughness = 1.0
	spec.eroded_share = 0.1
	spec.eroded_depth = 5.2
	spec.joint_depth = 6.0
	spec.lost_joint_depth = 15.0
	spec.cavity_depth = 11.0
	_make_masonry("brick", spec, 11)


func _make_slab() -> void:
	var spec: Masonry = Masonry.new()
	spec.pixels = Vector2i(1024, 1024)
	spec.tile = Vector2(3600, 3600)
	spec.block = Vector2(900, 600)
	spec.joint = 11.0
	spec.size_spread = Vector2(8.0, 8.0)
	spec.turn = 0.004
	spec.corner = 16.0
	spec.edge_width = 34.0
	spec.edge_depth = 9.0
	spec.depth_spread = 3.0
	spec.tilt = Vector2(0.006, 0.01)
	spec.chip = 60.0
	spec.chip_feature = 120.0
	spec.roughness = 2.6
	spec.eroded_share = 0.12
	spec.eroded_depth = 1.5
	spec.joint_depth = 12.0
	spec.lost_joint_depth = 22.0
	spec.cavity_depth = 22.0
	_make_masonry("slab", spec, 211)


## <name>_relief.png: normal in RG, cavity in B, 1 on a block and 0 in a joint in A.
## <name>_detail.png: grain in R, places where salts and dirt settle in G, height in B.
func _make_masonry(name: String, spec: Masonry, first_seed: int) -> void:
	var columns: int = roundi(spec.tile.x / spec.block.x)
	var courses: int = roundi(spec.tile.y / spec.block.y)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = first_seed
	var traits: PackedFloat32Array = PackedFloat32Array()
	const TRAITS: int = 10
	for block: int in columns * courses:
		for value: int in TRAITS:
			traits.append(random.randf())
	var warp_x: TiledNoise = TiledNoise.new(first_seed + 1, spec.edge_width * 3.0, spec.tile, 3)
	var warp_y: TiledNoise = TiledNoise.new(first_seed + 2, spec.edge_width * 3.0, spec.tile, 3)
	var chips: TiledNoise = TiledNoise.new(first_seed + 3, spec.chip_feature, spec.tile, 2)
	var face: TiledNoise = TiledNoise.new(first_seed + 4, spec.edge_width * 3.5, spec.tile, 4)
	var creases: TiledNoise = TiledNoise.new(first_seed + 5, spec.edge_width * 1.6, spec.tile, 2, Vector2(5.0, 1.0))
	var pores: TiledNoise = TiledNoise.new(first_seed + 6, spec.edge_width * 0.55, spec.tile, 2)
	var lost: TiledNoise = TiledNoise.new(first_seed + 7, spec.block.x * 0.7, spec.tile, 2)
	var mortar: TiledNoise = TiledNoise.new(first_seed + 8, spec.edge_width * 1.8, spec.tile, 3)
	var cracks: TiledNoise = TiledNoise.new(first_seed + 10, spec.block.y * 1.3, spec.tile, 4)
	var stain: TiledNoise = TiledNoise.new(first_seed + 9, spec.block.x * 0.33, spec.tile, 4)
	var heights: Array[PackedFloat32Array] = _rows(spec.pixels)
	var faces: Array[PackedFloat32Array] = _rows(spec.pixels)
	var grains: Array[PackedFloat32Array] = _rows(spec.pixels)
	var deposits: Array[PackedFloat32Array] = _rows(spec.pixels)
	var step: Vector2 = spec.tile / Vector2(spec.pixels)
	var line: Callable = func(row: int) -> void:
		var height_line: PackedFloat32Array = _line(spec.pixels.x)
		var face_line: PackedFloat32Array = _line(spec.pixels.x)
		var grain_line: PackedFloat32Array = _line(spec.pixels.x)
		var deposit_line: PackedFloat32Array = _line(spec.pixels.x)
		var y: float = (row + 0.5) * step.y
		var course: int = int(y / spec.block.y)
		var shift: float = spec.block.x * 0.5 if course % 2 == 1 else 0.0
		var local_y: float = y - (course + 0.5) * spec.block.y
		for pixel: int in spec.pixels.x:
			var x: float = (pixel + 0.5) * step.x
			var column: int = int((x + shift) / spec.block.x)
			var local_x: float = x + shift - (column + 0.5) * spec.block.x
			var base: int = (course * columns + column % columns) * TRAITS
			var eroded: float = 1.0 if traits[base + 6] < spec.eroded_share else 0.0
			# Outline of the block: moved, turned, frayed and chipped.
			var angle: float = (traits[base] - 0.5) * 2.0 * spec.turn
			var px: float = local_x + local_y * angle + (traits[base + 1] - 0.5) * spec.size_spread.x
			var py: float = local_y - local_x * angle + (traits[base + 2] - 0.5) * spec.size_spread.y * 0.6
			px += warp_x.at(x, y) * spec.edge_width * 0.32
			py += warp_y.at(x, y) * spec.edge_width * 0.28
			var half_x: float = (spec.block.x - spec.joint - traits[base + 3] * spec.size_spread.x) * 0.5
			var half_y: float = (spec.block.y - spec.joint - traits[base + 4] * spec.size_spread.y) * 0.5
			var qx: float = absf(px) - half_x + spec.corner
			var qy: float = absf(py) - half_y + spec.corner
			var outside: float = sqrt(maxf(qx, 0.0) ** 2 + maxf(qy, 0.0) ** 2) + minf(maxf(qx, qy), 0.0) - spec.corner
			outside += maxf(chips.at(x, y) - 0.36, 0.0) * spec.chip * (1.0 + eroded)
			# Height of the block's face, rounded toward its edge.
			var inward: float = clampf(-outside / spec.edge_width, 0.0, 1.0)
			var round_off: float = 1.0 - sqrt(maxf(1.0 - (1.0 - inward) * (1.0 - inward), 0.0))
			var loss: float = lost.at(x, y)
			var fine: float = pores.at(x, y)
			var pore: float = maxf(fine - 0.45 + loss * 0.25, 0.0)
			var crack: float = 1.0 - smoothstep(0.0, spec.edge_width * 0.0045, absf(cracks.at(x, y) + (traits[base + 9] - 0.5)))
			crack *= float(traits[base + 6] > 0.72)
			var rough: float = face.at(x, y)
			var crease: float = creases.at(x, y)
			var block_height: float = (traits[base + 5] - 0.6) * 2.0 * spec.depth_spread \
					+ px * (traits[base + 7] - 0.5) * 2.0 * spec.tilt.x + py * (traits[base + 8] - 0.5) * 2.0 * spec.tilt.y \
					+ (rough * (0.9 + 2.2 * eroded) + crease * 0.6 - pore * 2.2 - crack * 2.0) * spec.roughness \
					- eroded * spec.eroded_depth \
					- round_off * spec.edge_depth - maxf(outside, 0.0) * 2.5
			# Height of the joint: rough mortar, washed out in places, smeared in others.
			var bed: float = mortar.at(x, y)
			var joint_height: float = -spec.joint_depth + bed * spec.joint_depth * 0.4 - pore * 2.0 \
					+ maxf(-loss - 0.35, 0.0) * spec.joint_depth * 1.6
			joint_height = lerpf(joint_height, -spec.lost_joint_depth + bed * 3.0, smoothstep(0.3, 0.45, loss))
			var above: float = block_height - joint_height
			height_line[pixel] = maxf(block_height, joint_height)
			var on_block: float = smoothstep(-0.8, 1.6, above)
			face_line[pixel] = on_block
			grain_line[pixel] = 0.5 + 0.2 * rough + 0.14 * crease + 0.2 * fine - pore * 0.6 - crack * 0.35
			var settle: float = stain.at(x, y) * 0.7 + 0.45 * (1.0 - inward) * on_block + 0.3 * (1.0 - on_block)
			deposit_line[pixel] = clampf(settle + 0.25 + fine * 0.35, 0.0, 1.0)
		heights[row] = height_line
		faces[row] = face_line
		grains[row] = grain_line
		deposits[row] = deposit_line
	_each_row(spec.pixels.y, line)
	var coarse: Array[PackedFloat32Array] = _shrink(heights, maxi(roundi(spec.edge_width * 1.6 / step.x), 2))
	var relief: Callable = func(row: int, pixel: int) -> Color:
		var slope: Vector3 = _normal(heights, row, pixel, step)
		var level: float = heights[row][pixel]
		var around: float = _smooth_at(coarse, float(pixel) / spec.pixels.x, float(row) / spec.pixels.y)
		var cavity: float = clampf(1.0 + (level - around) / spec.cavity_depth, 0.0, 1.0)
		return Color(slope.x * 0.5 + 0.5, slope.y * 0.5 + 0.5, cavity, faces[row][pixel])
	_save(name + "_relief", spec.pixels, Image.FORMAT_RGBA8, relief)
	var range_mm: float = spec.lost_joint_depth + spec.depth_spread
	var detail: Callable = func(row: int, pixel: int) -> Color:
		return Color(grains[row][pixel], deposits[row][pixel], (heights[row][pixel] + spec.lost_joint_depth) / range_mm)
	_save(name + "_detail", spec.pixels, Image.FORMAT_RGB8, detail, spec.pixels / 2)


## One value set per block, two pixels wide so that odd courses can shift by half a block.
## Tone in R, hue in G, how burnt the block is in B, how smooth it is in A.
func _make_tones() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	var image: Image = Image.create_empty(TONE_BRICKS * 2, TONE_BRICKS, false, Image.FORMAT_RGBA8)
	for course: int in TONE_BRICKS:
		for column: int in TONE_BRICKS:
			var burnt: float = random.randf_range(0.55, 1.0) if random.randf() < 0.16 else random.randf() * 0.25
			var tone: Color = Color(clampf(random.randfn(0.5, 0.2), 0.0, 1.0), random.randf(), burnt, random.randf())
			var left: int = column * 2 - course % 2
			image.set_pixel(posmod(left, TONE_BRICKS * 2), course, tone)
			image.set_pixel(posmod(left + 1, TONE_BRICKS * 2), course, tone)
	_write(image, "brick_tones")


## Grain runs along X. Normal in RG, tone in B, 1 on sound wood and 0 in a crack in A.
func _make_wood() -> void:
	var pixels: Vector2i = Vector2i(1024, 512)
	var tile: Vector2 = Vector2(2400, 600)
	var fibre: TiledNoise = TiledNoise.new(401, 5.0, tile, 3, Vector2(60.0, 1.0))
	var band: TiledNoise = TiledNoise.new(402, 34.0, tile, 2, Vector2(16.0, 1.0))
	var bend: TiledNoise = TiledNoise.new(403, 150.0, tile, 2, Vector2(4.0, 1.0))
	var crack: TiledNoise = TiledNoise.new(404, 9.0, tile, 2, Vector2(45.0, 1.0))
	var where: TiledNoise = TiledNoise.new(405, 170.0, tile, 1, Vector2(2.0, 1.0))
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 40
	var knots: Array[Vector3] = []
	for index: int in 9:
		knots.append(Vector3(random.randf() * tile.x, (index + random.randf()) / 9.0 * tile.y, random.randf_range(7.0, 15.0)))
	var heights: Array[PackedFloat32Array] = _rows(pixels)
	var tones: Array[PackedFloat32Array] = _rows(pixels)
	var sound: Array[PackedFloat32Array] = _rows(pixels)
	var step: Vector2 = tile / Vector2(pixels)
	var line: Callable = func(row: int) -> void:
		for pixel: int in pixels.x:
			var x: float = (pixel + 0.5) * step.x
			var y: float = (row + 0.5) * step.y
			var knot_dark: float = 0.0
			var bent: float = y + bend.at(x, y) * 22.0
			for knot: Vector3 in knots:
				var dx: float = wrapf(x - knot.x, -tile.x * 0.5, tile.x * 0.5) / 2.2
				var dy: float = wrapf(y - knot.y, -tile.y * 0.5, tile.y * 0.5)
				var near: float = sqrt(dx * dx + dy * dy) / knot.z
				if near < 5.0:
					bent -= signf(dy) * knot.z * 1.1 * exp(-near * 0.9)
					knot_dark = maxf(knot_dark, 1.0 - smoothstep(0.7, 1.15, near))
			var ring: float = 0.5 + 0.5 * sin(bent * TAU / 21.0 + band.at(x, bent) * 3.0)
			ring = ring * ring
			var thread: float = fibre.at(x, bent)
			var split: float = smoothstep(0.55, 0.72, crack.at(x, bent) + where.at(x, y) * 0.22)
			heights[row][pixel] = thread * 0.55 - ring * 0.8 - split * 3.5 + knot_dark * 0.8
			tones[row][pixel] = clampf(0.62 + thread * 0.22 - ring * 0.26 - knot_dark * 0.35, 0.0, 1.0)
			sound[row][pixel] = 1.0 - split
	_each_row(pixels.y, line)
	var paint: Callable = func(row: int, pixel: int) -> Color:
		var slope: Vector3 = _normal(heights, row, pixel, step)
		return Color(slope.x * 0.5 + 0.5, slope.y * 0.5 + 0.5, tones[row][pixel], sound[row][pixel])
	_save("wood_grain", pixels, Image.FORMAT_RGBA8, paint)


## Plain weave, one unit per thread. Normal in RG, tone in B, how much light passes in A.
func _make_cloth() -> void:
	const THREADS: int = 192
	var pixels: Vector2i = Vector2i(1024, 1024)
	var tile: Vector2 = Vector2(THREADS, THREADS)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 60
	var warps: PackedFloat32Array = PackedFloat32Array()
	var wefts: PackedFloat32Array = PackedFloat32Array()
	for thread: int in THREADS:
		warps.append(random.randf())
		wefts.append(random.randf())
	var wander_x: TiledNoise = TiledNoise.new(601, 9.0, tile, 2)
	var wander_y: TiledNoise = TiledNoise.new(602, 9.0, tile, 2)
	var slub: TiledNoise = TiledNoise.new(603, 6.0, tile, 2)
	var wear: TiledNoise = TiledNoise.new(604, 48.0, tile, 3)
	var heights: Array[PackedFloat32Array] = _rows(pixels)
	var tones: Array[PackedFloat32Array] = _rows(pixels)
	var light: Array[PackedFloat32Array] = _rows(pixels)
	var step: Vector2 = tile / Vector2(pixels)
	var line: Callable = func(row: int) -> void:
		for pixel: int in pixels.x:
			var x: float = fposmod((pixel + 0.5) * step.x + wander_x.at(pixel * step.x, row * step.y) * 0.5, THREADS)
			var y: float = fposmod((row + 0.5) * step.y + wander_y.at(pixel * step.x, row * step.y) * 0.5, THREADS)
			var warp: int = int(x) % THREADS
			var weft: int = int(y) % THREADS
			var over: float = 1.0 if (warp + weft) % 2 == 0 else -1.0
			var fx: float = (x - floorf(x) - 0.5) * 2.0
			var fy: float = (y - floorf(y) - 0.5) * 2.0
			var thick: float = slub.at(x, y) * 0.18
			var warp_wide: float = 0.72 + warps[warp] * 0.3 + thick
			var weft_wide: float = 0.72 + wefts[weft] * 0.3 + thick
			var warp_height: float = sqrt(maxf(1.0 - (fx / warp_wide) ** 2, 0.0)) + over * cos(fy * PI * 0.5) * 0.5
			var weft_height: float = sqrt(maxf(1.0 - (fy / weft_wide) ** 2, 0.0)) - over * cos(fx * PI * 0.5) * 0.5
			var covered: float = maxf(float(absf(fx) < warp_wide), float(absf(fy) < weft_wide))
			heights[row][pixel] = maxf(warp_height, weft_height) * 0.3
			var tone: float = warps[warp] if warp_height > weft_height else wefts[weft]
			tones[row][pixel] = clampf(0.34 + tone * 0.34 + maxf(warp_height, weft_height) * 0.13 + wear.at(x, y) * 0.16, 0.0, 1.0)
			var density: float = (warp_wide + weft_wide) * 0.5
			light[row][pixel] = clampf(0.5 + (0.86 - density) * 1.3 + (1.0 - covered) * 0.5 + wear.at(x, y) * 0.22, 0.0, 1.0)
	_each_row(pixels.y, line)
	var paint: Callable = func(row: int, pixel: int) -> Color:
		var slope: Vector3 = _normal(heights, row, pixel, step)
		return Color(slope.x * 0.5 + 0.5, slope.y * 0.5 + 0.5, tones[row][pixel], light[row][pixel])
	_save("cloth_weave", pixels, Image.FORMAT_RGBA8, paint)


## Large soft patches in R and G, streaks that run down in B, fine grain in A.
func _make_noise() -> void:
	var pixels: Vector2i = Vector2i(512, 512)
	var tile: Vector2 = Vector2(512, 512)
	var first: TiledNoise = TiledNoise.new(701, 130.0, tile, 6)
	var second: TiledNoise = TiledNoise.new(702, 90.0, tile, 6)
	var grain: TiledNoise = TiledNoise.new(703, 18.0, tile, 4)
	var runs: TiledNoise = TiledNoise.new(704, 13.0, tile, 3, Vector2(1.0, 26.0))
	var reach: TiledNoise = TiledNoise.new(705, 60.0, tile, 2, Vector2(1.0, 2.4))
	var paint: Callable = func(row: int, pixel: int) -> Color:
		var x: float = pixel + 0.5
		var y: float = row + 0.5
		var drip: float = smoothstep(0.02, 0.62, runs.at(x + grain.at(x, y) * 1.6, y)) * smoothstep(-0.15, 0.45, reach.at(x, y))
		return Color(0.5 + first.at(x, y) * 0.62, 0.5 + second.at(x, y) * 0.62, drip, 0.5 + grain.at(x, y) * 0.6)
	_save("surface_noise", pixels, Image.FORMAT_RGBA8, paint)


## Pitted, lumpy surface. Normal in RG, height in B, flakes and pits in A.
func _make_relief() -> void:
	var pixels: Vector2i = Vector2i(512, 512)
	var tile: Vector2 = Vector2(512, 512)
	var lumps: TiledNoise = TiledNoise.new(801, 60.0, tile, 6)
	var pits: TiledNoise = TiledNoise.new(802, 22.0, tile, 3)
	var heights: Array[PackedFloat32Array] = _rows(pixels)
	var flakes: Array[PackedFloat32Array] = _rows(pixels)
	var line: Callable = func(row: int) -> void:
		for pixel: int in pixels.x:
			var pit: float = smoothstep(0.1, 0.75, pits.at(pixel, row))
			flakes[row][pixel] = pit
			heights[row][pixel] = lumps.at(pixel, row) - pit * 0.35
	_each_row(pixels.y, line)
	var paint: Callable = func(row: int, pixel: int) -> Color:
		var slope: Vector3 = _normal(heights, row, pixel, Vector2(0.14, 0.14))
		return Color(slope.x * 0.5 + 0.5, slope.y * 0.5 + 0.5, 0.55 + heights[row][pixel] * 0.45, flakes[row][pixel])
	_save("surface_relief", pixels, Image.FORMAT_RGBA8, paint)


func _rows(pixels: Vector2i) -> Array[PackedFloat32Array]:
	var rows: Array[PackedFloat32Array] = []
	for row: int in pixels.y:
		rows.append(_line(pixels.x))
	return rows


func _line(size: int) -> PackedFloat32Array:
	var line: PackedFloat32Array = PackedFloat32Array()
	line.resize(size)
	return line


func _each_row(count: int, line: Callable) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(line, count, -1, true))


## Averages square blocks of pixels.
func _shrink(rows: Array[PackedFloat32Array], block: int) -> Array[PackedFloat32Array]:
	var width: int = rows[0].size() / block
	var small: Array[PackedFloat32Array] = _rows(Vector2i(width, rows.size() / block))
	var line: Callable = func(row: int) -> void:
		for pixel: int in width:
			var sum: float = 0.0
			for y: int in block:
				for x: int in block:
					sum += rows[row * block + y][pixel * block + x]
			small[row][pixel] = sum / (block * block)
	_each_row(small.size(), line)
	return small


## Reads a repeating grid between its points, at 0 to 1 across the tile.
func _smooth_at(rows: Array[PackedFloat32Array], u: float, v: float) -> float:
	var x: float = u * rows[0].size() - 0.5
	var y: float = v * rows.size() - 0.5
	var x0: int = floori(x)
	var y0: int = floori(y)
	var low: PackedFloat32Array = rows[posmod(y0, rows.size())]
	var high: PackedFloat32Array = rows[posmod(y0 + 1, rows.size())]
	var left: int = posmod(x0, low.size())
	var right: int = posmod(x0 + 1, low.size())
	return lerpf(lerpf(low[left], low[right], x - x0), lerpf(high[left], high[right], x - x0), y - y0)


func _normal(heights: Array[PackedFloat32Array], row: int, pixel: int, step: Vector2) -> Vector3:
	var line: PackedFloat32Array = heights[row]
	var right: float = line[(pixel + 1) % line.size()] - line[pixel - 1]
	var up: float = heights[(row + 1) % heights.size()][pixel] - heights[row - 1][pixel]
	return Vector3(-right / (2.0 * step.x), -up / (2.0 * step.y), 1.0).normalized()


func _save(name: String, pixels: Vector2i, format: Image.Format, paint: Callable, saved_size: Vector2i = pixels) -> void:
	var channels: int = 4 if format == Image.FORMAT_RGBA8 else 3
	var rows: Array[PackedByteArray] = []
	rows.resize(pixels.y)
	var line: Callable = func(row: int) -> void:
		var bytes: PackedByteArray = PackedByteArray()
		bytes.resize(pixels.x * channels)
		for pixel: int in pixels.x:
			var color: Color = paint.call(row, pixel)
			for channel: int in channels:
				bytes[pixel * channels + channel] = clampi(roundi(color[channel] * 255.0), 0, 255)
		rows[row] = bytes
	_each_row(pixels.y, line)
	var data: PackedByteArray = PackedByteArray()
	for bytes: PackedByteArray in rows:
		data.append_array(bytes)
	var image: Image = Image.create_from_data(pixels.x, pixels.y, false, format, data)
	if saved_size != pixels:
		image.resize(saved_size.x, saved_size.y, Image.INTERPOLATE_BILINEAR)
	_write(image, name)


func _write(image: Image, name: String) -> void:
	var error: Error = image.save_png(FOLDER + name + ".png")
	assert(error == OK, "Cannot write " + name)
