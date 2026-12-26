extends SceneTree
## Makes every tiling texture of the surface shaders, always the same from fixed seeds:
##   tools/make_textures.sh          all of them, and those of the water
##   tools/make_textures.sh brick    only one: brick, slab, wood, cloth, noise, relief, trickle,
##                                   stains, runs or water
## Lengths are in millimetres. Row 0 of a picture is the bottom of the pattern.

const FOLDER: String = "res://materials/textures/"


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


## One laid pattern: running bond of worn blocks with joints between them. The shader takes
## every block of a wall from a block of the pattern that it picks by chance, so nothing may
## go on from one block into the next one, and rows are picked in pairs, even with even.
class Masonry:
	var pixels: Vector2i
	var tile: Vector2
	var block: Vector2
	## From this course on every block is cut into two headers, bricks that show their short side.
	var headers_from: int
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
	var grain: float
	## How pitted the blocks are, from 0 to 1. Every block has its own share of it.
	var pitted: float
	## Shares of the blocks whose face has come off, that have lost a corner, that stand out of
	## the wall, that mortar covers in part, and that are cracked.
	var spalled: float
	var broken: float
	var proud: float
	var smeared: float
	var cracked: float
	var spall_depth: float
	var proud_height: float
	var joint_depth: float
	var lost_joint_depth: float
	var cavity_depth: float


## Heights in millimetres that the blue channel of a masonry relief can hold, for joints from 0
## to 0.4 and for blocks from 0.5 to 1. surface_masonry.gdshader reads them back.
const JOINT_LOWEST: float = -18.0
const JOINT_HIGHEST: float = -3.0
const BLOCK_LOWEST: float = -10.0
const BLOCK_HIGHEST: float = 14.0
## The alpha channel holds the shade of a place up to this value; 1 is a clean, even face.
const BRIGHTEST_SHADE: float = 1.6
## Where a brick is missing. In the texture it is 0, which nothing else is.
const HOLE_HEIGHT: float = -60.0


var _has_failed: bool = false


func _initialize() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var makers: Dictionary[String, Callable] = {
		"brick": _make_brick, "slab": _make_slab, "wood": _make_wood, "cloth": _make_cloth,
		"noise": _make_noise, "relief": _make_relief,
		"trickle": _make_trickle, "stains": _make_stains, "runs": _make_runs,
	}
	for key: String in only:
		if not makers.has(key):
			printerr("make_textures.gd: there is no texture ", key)
			quit(1)
			return
	for key: String in makers:
		if only.is_empty() or only.has(key):
			var start_ms: int = Time.get_ticks_msec()
			makers[key].call()
			print("[poltva] made %s in %d ms" % [key, Time.get_ticks_msec() - start_ms])
	quit(1 if _has_failed else 0)


func _make_brick() -> void:
	var spec: Masonry = Masonry.new()
	spec.pixels = Vector2i(2048, 2048)
	spec.tile = Vector2(2080, 2100)
	spec.block = Vector2(260, 75)
	spec.headers_from = 24
	spec.joint = 11.0
	spec.size_spread = Vector2(9.0, 4.5)
	spec.turn = 0.016
	spec.corner = 8.0
	spec.edge_width = 9.0
	spec.edge_depth = 5.0
	spec.depth_spread = 2.6
	spec.tilt = Vector2(0.02, 0.06)
	spec.chip = 24.0
	spec.chip_feature = 34.0
	spec.roughness = 1.0
	spec.grain = 0.34
	spec.pitted = 0.75
	spec.spalled = 0.13
	spec.broken = 0.12
	spec.proud = 0.07
	spec.smeared = 0.18
	spec.cracked = 0.07
	spec.spall_depth = 5.0
	spec.proud_height = 9.0
	spec.joint_depth = 8.5
	spec.lost_joint_depth = 16.0
	spec.cavity_depth = 12.0
	_make_masonry("brick", spec, 11)


func _make_slab() -> void:
	var spec: Masonry = Masonry.new()
	spec.pixels = Vector2i(2048, 2048)
	spec.tile = Vector2(3600, 3600)
	spec.block = Vector2(900, 600)
	spec.headers_from = 6
	spec.joint = 12.0
	spec.size_spread = Vector2(10.0, 10.0)
	spec.turn = 0.004
	spec.corner = 14.0
	spec.edge_width = 26.0
	spec.edge_depth = 6.0
	spec.depth_spread = 2.0
	spec.tilt = Vector2(0.004, 0.006)
	spec.chip = 55.0
	spec.chip_feature = 110.0
	spec.roughness = 2.0
	spec.grain = 0.4
	spec.pitted = 0.15
	spec.spalled = 0.0
	spec.broken = 0.2
	spec.proud = 0.0
	spec.smeared = 0.0
	spec.cracked = 0.12
	spec.spall_depth = 2.0
	spec.proud_height = 0.0
	spec.joint_depth = 9.0
	spec.lost_joint_depth = 16.0
	spec.cavity_depth = 15.0
	_make_masonry("slab", spec, 211)


## <name>_relief.png: normal in RG, height in B, with joints below 0.45 and blocks above it,
## shade of grain and hollows in A.
func _make_masonry(name: String, spec: Masonry, first_seed: int) -> void:
	var columns: int = roundi(spec.tile.x / spec.block.x)
	var courses: int = roundi(spec.tile.y / spec.block.y)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = first_seed
	var traits: PackedFloat32Array = PackedFloat32Array()
	const TRAITS: int = 12
	# The missing brick is the first one of the last pair of courses that is not cut into headers.
	var gap_course: int = spec.headers_from - 2 if spec.headers_from < courses else -1
	for block: int in columns * 2 * courses:
		for value: int in TRAITS:
			traits.append(random.randf())
	var warp_x: TiledNoise = TiledNoise.new(first_seed + 1, spec.edge_width * 3.0, spec.tile, 3)
	var warp_y: TiledNoise = TiledNoise.new(first_seed + 2, spec.edge_width * 3.0, spec.tile, 3)
	var chips: TiledNoise = TiledNoise.new(first_seed + 3, spec.chip_feature, spec.tile, 3)
	var face: TiledNoise = TiledNoise.new(first_seed + 4, spec.edge_width * 4.0, spec.tile, 5)
	var creases: TiledNoise = TiledNoise.new(first_seed + 5, spec.edge_width * 1.3, spec.tile, 3, Vector2(6.0, 1.0))
	var sand: TiledNoise = TiledNoise.new(first_seed + 6, spec.tile.x / spec.pixels.x * 3.4, spec.tile, 2)
	var pits: TiledNoise = TiledNoise.new(first_seed + 7, spec.edge_width * 1.1, spec.tile, 2)
	var lost: TiledNoise = TiledNoise.new(first_seed + 8, spec.block.x * 0.45, spec.tile, 2)
	var mortar: TiledNoise = TiledNoise.new(first_seed + 9, spec.edge_width * 1.6, spec.tile, 4)
	var cracks: TiledNoise = TiledNoise.new(first_seed + 10, spec.block.y * 1.5, spec.tile, 5)
	var stain: TiledNoise = TiledNoise.new(first_seed + 11, spec.block.x * 0.4, spec.tile, 4)
	var heights: Array[PackedFloat32Array] = _rows(spec.pixels)
	var faces: Array[PackedFloat32Array] = _rows(spec.pixels)
	var grains: Array[PackedFloat32Array] = _rows(spec.pixels)
	var step: Vector2 = spec.tile / Vector2(spec.pixels)
	var line: Callable = func(row: int) -> void:
		var height_line: PackedFloat32Array = _line(spec.pixels.x)
		var face_line: PackedFloat32Array = _line(spec.pixels.x)
		var grain_line: PackedFloat32Array = _line(spec.pixels.x)
		var y: float = (row + 0.5) * step.y
		var course: int = int(y / spec.block.y)
		var shift: float = spec.block.x * 0.5 if course % 2 == 1 else 0.0
		var length: float = spec.block.x * (0.5 if course >= spec.headers_from else 1.0)
		var in_course: int = roundi(spec.tile.x / length)
		var local_y: float = y - (course + 0.5) * spec.block.y
		for pixel: int in spec.pixels.x:
			var x: float = (pixel + 0.5) * step.x
			var column: int = int((x + shift) / length)
			var local_x: float = x + shift - (column + 0.5) * length
			var base: int = (course * columns * 2 + column % in_course) * TRAITS
			var kind: float = traits[base + 6]
			var is_spalled: bool = kind < spec.spalled
			kind -= spec.spalled
			var is_broken: bool = kind >= 0.0 and kind < spec.broken
			kind -= spec.broken
			var is_proud: bool = kind >= 0.0 and kind < spec.proud
			kind -= spec.proud
			var is_smeared: bool = kind >= 0.0 and kind < spec.smeared
			kind -= spec.smeared
			var is_cracked: bool = kind >= 0.0 and kind < spec.cracked
			# Outline of the block: moved, turned, frayed and chipped.
			var angle: float = (traits[base] - 0.5) * 2.0 * spec.turn
			var px: float = local_x + local_y * angle + (traits[base + 1] - 0.5) * spec.size_spread.x
			var py: float = local_y - local_x * angle + (traits[base + 2] - 0.5) * spec.size_spread.y * 0.6
			px += warp_x.at(x, y) * spec.edge_width * 0.34
			py += warp_y.at(x, y) * spec.edge_width * 0.3
			var half_x: float = (length - spec.joint - traits[base + 3] * spec.size_spread.x) * 0.5
			var half_y: float = (spec.block.y - spec.joint - traits[base + 4] * spec.size_spread.y) * 0.5
			var qx: float = absf(px) - half_x + spec.corner
			var qy: float = absf(py) - half_y + spec.corner
			var outside: float = sqrt(maxf(qx, 0.0) ** 2 + maxf(qy, 0.0) ** 2) + minf(maxf(qx, qy), 0.0) - spec.corner
			var chipped: float = chips.at(x, y)
			outside += maxf(chipped - 0.34, 0.0) * spec.chip * (1.6 if is_spalled else 1.0)
			# Height of the block's face, rounded toward its edge.
			var inward: float = clampf(-outside / (spec.edge_width * (0.6 + 1.3 * traits[base + 11] ** 2)), 0.0, 1.0)
			var round_off: float = 1.0 - sqrt(maxf(1.0 - (1.0 - inward) * (1.0 - inward), 0.0))
			var rough: float = face.at(x, y)
			var crease: float = creases.at(x, y)
			var grit: float = sand.at(x, y)
			var loss: float = lost.at(x, y)
			# Most blocks have a few pits, some are full of them.
			var pit_from: float = 1.0 - spec.pitted * (0.25 + 0.4 * traits[base + 8] ** 3) + rough * 0.2
			var pit: float = smoothstep(pit_from, pit_from + 0.3, pits.at(x, y) + grit * 0.12)
			var block_height: float = (traits[base + 5] - 0.55) * 2.0 * spec.depth_spread \
					+ px * (traits[base + 7] - 0.5) * 2.0 * spec.tilt.x + py * (traits[base + 8] - 0.5) * 2.0 * spec.tilt.y \
					+ (rough * 0.9 + crease * 0.45 - pit * 1.7) * spec.roughness + grit * spec.grain \
					- round_off * spec.edge_depth - maxf(outside, 0.0) * 2.5
			var worn: float = 0.0
			if is_spalled:
				# The face has flaked off in layers and left an edge standing here and there.
				var left: float = smoothstep(0.12, 0.2, rough * 0.6 + chipped * 0.5 - inward * 0.25 + 0.1)
				worn = 1.0 - left
				block_height -= worn * (spec.spall_depth + absf(crease) * 2.4 * spec.roughness - rough * 2.6 * spec.roughness)
			elif is_broken:
				# A corner has gone along an uneven line.
				var side: float = signf(traits[base + 10] - 0.5)
				var up: float = signf(traits[base + 11] - 0.5)
				var beyond: float = px * side / half_x + py * up / half_y - (1.05 + 0.3 * traits[base + 9]) + rough * 0.35
				worn = smoothstep(0.0, 0.05, beyond)
				block_height -= worn * (4.0 + 5.0 * clampf(beyond, 0.0, 1.0)) + worn * absf(crease) * 1.5
			elif is_proud:
				block_height += spec.proud_height * (0.75 + 0.5 * traits[base + 9])
			if is_cracked:
				var gap: float = 1.0 - smoothstep(0.0, 0.035, absf(cracks.at(x, y) + (px / half_x) * 0.55 * signf(traits[base + 10] - 0.5) + (traits[base + 9] - 0.5) * 0.6))
				block_height -= gap * 4.0
				worn = maxf(worn, gap)
			# Whatever its shape, no block reaches the next one: the shader may put any other there.
			var to_next: float = minf(length * 0.5 - absf(local_x), spec.block.y * 0.5 - absf(local_y))
			block_height -= smoothstep(3.0, 1.0, to_next) * 40.0
			# Height of the joint: coarse mortar, washed out in places.
			var bed: float = mortar.at(x, y)
			var joint_height: float = -spec.joint_depth + bed * spec.joint_depth * 0.3 + grit * spec.grain * 1.6
			joint_height = lerpf(joint_height, -spec.lost_joint_depth + bed * 2.0, smoothstep(0.2, 0.42, loss))
			if is_smeared:
				# Mortar wiped over the block at a repair. It ends before the next block.
				var inner: float = smoothstep(0.0, 0.3, minf(0.5 - absf(local_x) / length, 0.5 - absf(local_y) / spec.block.y) * 4.0)
				var cover: float = smoothstep(-0.05, 0.12, loss + rough * 0.35 + 0.16) * inner
				joint_height = lerpf(joint_height, 1.0 + bed * 2.2 + grit * spec.grain, cover)
			var above: float = block_height - joint_height
			height_line[pixel] = maxf(block_height, joint_height)
			var on_block: float = smoothstep(-0.8, 1.4, above)
			face_line[pixel] = on_block
			if course == gap_course and column % in_course == 0 and on_block > 0.5:
				height_line[pixel] = HOLE_HEIGHT
				face_line[pixel] = 0.0
			var soiled: float = stain.at(x, y)
			var on_face: float = 0.5 + 0.16 * rough + 0.1 * crease + 0.15 * grit - 0.3 * pit + 0.14 * soiled - 0.2 * worn * (1.0 - absf(rough))
			var in_joint: float = 0.5 + 0.17 * bed + 0.24 * grit + 0.1 * soiled
			grain_line[pixel] = lerpf(in_joint, on_face, on_block)
		heights[row] = height_line
		faces[row] = face_line
		grains[row] = grain_line
	_each_row(spec.pixels.y, line)
	var coarse: Array[PackedFloat32Array] = _shrink(heights, maxi(roundi(spec.edge_width * 1.8 / step.x), 2))
	var relief: Callable = func(row: int, pixel: int) -> Color:
		var level: float = heights[row][pixel]
		if level <= HOLE_HEIGHT:
			return Color(0.5, 0.5, 0.0, 0.05)
		var slope: Vector3 = _normal(heights, row, pixel, step)
		var around: float = _smooth_at(coarse, float(pixel) / spec.pixels.x, float(row) / spec.pixels.y)
		var open: float = clampf(1.0 + (level - around) / spec.cavity_depth, 0.0, 1.08)
		var shade: float = open * open * (0.4 + 1.2 * grains[row][pixel])
		var in_joint: float = 0.4 * clampf(inverse_lerp(JOINT_LOWEST, JOINT_HIGHEST, level), 0.15, 1.0)
		var on_block: float = 0.5 + 0.5 * clampf(inverse_lerp(BLOCK_LOWEST, BLOCK_HIGHEST, level), 0.0, 1.0)
		return Color(slope.x * 0.5 + 0.5, slope.y * 0.5 + 0.5, lerpf(in_joint, on_block, faces[row][pixel]), shade / BRIGHTEST_SHADE)
	_save(name + "_relief", spec.pixels, Image.FORMAT_RGBA8, relief)


## What the damp leaves on a wall in large patches, 8.8 m to a tile. How high the damp rises
## from the water in R, places where it seeps through in G, the salts around them in B, and in A
## where the film of water is thick enough to shine.
func _make_stains() -> void:
	var pixels: Vector2i = Vector2i(1024, 1024)
	var tile: Vector2 = Vector2(8800, 8800)
	var broad: TiledNoise = TiledNoise.new(1001, 2300.0, tile, 6)
	var leaks: TiledNoise = TiledNoise.new(1002, 1500.0, tile, 7)
	var fine: TiledNoise = TiledNoise.new(1003, 230.0, tile, 5)
	var crystals: TiledNoise = TiledNoise.new(1004, 60.0, tile, 3)
	var step: Vector2 = tile / Vector2(pixels)
	var paint: Callable = func(row: int, pixel: int) -> Color:
		var x: float = (pixel + 0.5) * step.x
		var y: float = (row + 0.5) * step.y
		var level: float = broad.at(x, y)
		var leak: float = leaks.at(x, y)
		var grain: float = fine.at(x, y)
		var seep: float = smoothstep(0.02, 0.36, leak + grain * 0.07)
		# Thick where the patch ends, thin and spotted further out.
		var rim: float = exp(-(((leak + grain * 0.1 + 0.03) / 0.085) ** 2))
		var spots: float = smoothstep(0.1, 0.6, grain * 0.7 + crystals.at(x, y) * 0.7 + rim * 0.55 - 0.12)
		var salt: float = clampf(rim * 0.75 + smoothstep(-0.3, 0.0, leak) * 0.35, 0.0, 1.0) * spots * smoothstep(-0.25, 0.3, level)
		var shine: float = 0.85 * smoothstep(-0.3, 0.42, grain * 0.55 + leak * 0.45 + crystals.at(y, x) * 0.2)
		return Color(0.5 + level * 0.62, seep, salt, shine)
	_save("wall_stains", pixels, Image.FORMAT_RGBA8, paint)


## What has run down a wall, 3.7 x 8.6 m to a tile. Grime in R, lime in G, water in B, a fine
## grain in A.
func _make_runs() -> void:
	var pixels: Vector2i = Vector2i(512, 1024)
	var tile: Vector2 = Vector2(3700, 8600)
	var sheets: TiledNoise = TiledNoise.new(1101, 700.0, tile, 6, Vector2(1.0, 2.2))
	var threads: TiledNoise = TiledNoise.new(1102, 95.0, tile, 4, Vector2(1.0, 24.0))
	var white: TiledNoise = TiledNoise.new(1103, 120.0, tile, 4, Vector2(1.0, 20.0))
	var reach: TiledNoise = TiledNoise.new(1104, 420.0, tile, 3, Vector2(1.0, 2.6))
	var limy: TiledNoise = TiledNoise.new(1105, 900.0, tile, 3, Vector2(1.0, 1.5))
	var fine: TiledNoise = TiledNoise.new(1106, 110.0, tile, 5)
	var step: Vector2 = tile / Vector2(pixels)
	var paint: Callable = func(row: int, pixel: int) -> Color:
		var x: float = (pixel + 0.5) * step.x
		var y: float = (row + 0.5) * step.y
		var grain: float = fine.at(x, y)
		var across: float = x + grain * 14.0
		var thread: float = threads.at(across, y)
		var length: float = reach.at(x, y)
		var grime: float = clampf(0.5 + sheets.at(x, y) * 0.95 + thread * 0.3 + grain * 0.2, 0.0, 1.0)
		var lime: float = smoothstep(0.2, 0.75, white.at(across, y) + grain * 0.3) * smoothstep(0.12, 0.5, limy.at(x, y)) * smoothstep(-0.2, 0.3, length)
		var water: float = smoothstep(0.02, 0.62, thread) * smoothstep(-0.15, 0.45, length)
		return Color(grime, lime * 0.8, water, 0.5 + grain * 0.6)
	_save("wall_runs", pixels, Image.FORMAT_RGBA8, paint)


## Water that runs down a wall in thin threads with drops on them. Normal in RG, thickness of
## the water in B, and in A the same threads without drops.
func _make_trickle() -> void:
	var pixels: Vector2i = Vector2i(512, 1024)
	var tile: Vector2 = Vector2(pixels)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 90
	const THREADS: int = 26
	const DROPS: int = 7
	var bend: TiledNoise = TiledNoise.new(901, 120.0, tile, 3, Vector2(1.0, 1.6))
	var swell: TiledNoise = TiledNoise.new(902, 26.0, tile, 3, Vector2(1.0, 3.0))
	# Place across, half width, and the place and length of every drop.
	var threads: Array[PackedFloat32Array] = []
	for thread: int in THREADS:
		var values: PackedFloat32Array = [(thread + random.randf()) / THREADS * tile.x, random.randf_range(2.2, 5.5)]
		for drop: int in DROPS:
			values.append_array([random.randf() * tile.y, random.randf_range(40.0, 190.0)])
		threads.append(values)
	var heights: Array[PackedFloat32Array] = _rows(pixels)
	var beds: Array[PackedFloat32Array] = _rows(pixels)
	var line: Callable = func(row: int) -> void:
		for pixel: int in pixels.x:
			var thick: float = 0.0
			var bed: float = 0.0
			var x: float = pixel + bend.at(pixel, row) * 9.0
			for thread: PackedFloat32Array in threads:
				var off: float = absf(wrapf(x - thread[0], -tile.x * 0.5, tile.x * 0.5))
				if off > thread[1] * 3.0:
					continue
				var drops: float = 0.0
				for drop: int in DROPS:
					# A drop is thickest at its lower end and thins out above it.
					var above: float = fposmod(row - thread[2 + drop * 2], tile.y) / thread[3 + drop * 2]
					drops = maxf(drops, smoothstep(0.0, 0.06, above) * exp(-above * 2.6))
				var width: float = thread[1] * (0.65 + 0.75 * drops)
				var across: float = sqrt(maxf(1.0 - (off / width) ** 2, 0.0))
				thick = maxf(thick, across * (0.22 + 0.78 * drops))
				bed = maxf(bed, exp(-((off / (thread[1] * 1.3)) ** 2)))
			thick *= clampf(0.85 + swell.at(pixel, row) * 0.6, 0.0, 1.0)
			heights[row][pixel] = thick * 3.2
			beds[row][pixel] = bed
	_each_row(pixels.y, line)
	var paint: Callable = func(row: int, pixel: int) -> Color:
		var slope: Vector3 = _normal(heights, row, pixel, Vector2.ONE)
		return Color(slope.x * 0.5 + 0.5, slope.y * 0.5 + 0.5, clampf(heights[row][pixel] / 3.2, 0.0, 1.0), beds[row][pixel])
	_save("water_trickle", pixels, Image.FORMAT_RGBA8, paint)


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
	if image.save_png(FOLDER + name + ".png") != OK:
		printerr("make_textures.gd: cannot write ", name)
		_has_failed = true
