class_name TeaserTexts
extends Node
## Writes the texts of the teaser, texts.plan, as a film with a transparent ground, which tools/make_teaser.sh lays
## over the finished shots. So a text can be changed without rendering a shot again:
##   godot --path . --fixed-fps 60 res://teaser/film/texts.tscn -- --size 1920x1080 --rate 30 --length 68.4 --out file.mkv
##       --at 1.5,11.0 --out folder    only the pictures at these times, as PNG
## "large" and "small" are the two sizes of a text, "|" is where an upright picture breaks a line. With the "place"
## "title" a text belongs to the title on the sluice, and with "middle" it stands alone in the dark, as the names of
## the authors do: then the small line comes first. In the wide film all texts begin at one line near the left edge,
## the same at which the title on the sluice begins; in the upright one they stand in the middle.

const PLAN: String = "res://teaser/film/texts.plan"
## Futura comes with macOS. The film shows it, and the repository does not hold it.
const FACE: String = "Futura"
const FACE_WEIGHT: int = 500
## Ivory for the large line and the brass of the lamps for the small one.
const LARGE_COLOR: Color = Color(0.949, 0.910, 0.831)
const SMALL_COLOR: Color = Color(0.890, 0.655, 0.337)
const SHADE: Color = Color(0.0, 0.0, 0.0, 0.62)
const SHADOW: Color = Color(0.0, 0.0, 0.0, 0.55)
## Space between the letters and height of a line, as a share of the size of the letters.
const SPACED: float = 0.15
const LINE: float = 1.28

## A text comes and goes in this time. The small line comes a little later, and the ground under both gets dark
## before and stays dark longer, so that it does not blink between two texts.
const FADE_S: float = 0.45
const SMALL_LATER_S: float = 0.3
const SHADE_AHEAD_S: float = 0.35
const SHADE_FADE_S: float = 0.7
## While it stands it grows by this share. Those in the last shot do not, because nothing moves there.
const GROWS: float = 0.022

## For a wide picture and for an upright one, in pixels of a picture 1920 or 1080 wide: the sizes, the left edge or
## the middle of a text and its lower edge, the same for the one beside the title and for the one in the dark, and
## from where to where the ground is dark.
## The wide film has black bars, and TikTok and Instagram lay their own signs over the lower 450 pixels.
class Layout:
	var large: float
	var small: float
	var foot: Vector2
	var title_foot: Vector2
	var dark_foot: Vector2
	var shade: Vector2

	func _init(new_large: float, new_small: float, new_foot: Vector2, new_title_foot: Vector2, new_dark_foot: Vector2,
			new_shade: Vector2) -> void:
		large = new_large
		small = new_small
		foot = new_foot
		title_foot = new_title_foot
		dark_foot = new_dark_foot
		shade = new_shade


## Where the title on the sluice begins in the wide film.
const LEFT_EDGE: float = 170.0

static var WIDE: Layout = Layout.new(54.0, 31.0, Vector2(LEFT_EDGE, 912.0), Vector2(LEFT_EDGE, 930.0), Vector2(LEFT_EDGE, 930.0),
		Vector2(640.0, 946.0))
static var UPRIGHT: Layout = Layout.new(66.0, 39.0, Vector2(540.0, 1450.0), Vector2(270.0, 1090.0), Vector2(540.0, 1078.0),
		Vector2(1010.0, 1720.0))

var _size: Vector2i = Vector2i(1920, 1080)
var _rate: float = 30.0
var _length_s: float = 0.0
var _at: PackedFloat64Array = []
var _out: String = ""
var _texts: Array[Dictionary] = []
var _shade: TextureRect
var _picture: int = -1
var _pipe: FileAccess
var _encoder: int = 0

@onready var _view: SubViewport = $View


func _ready() -> void:
	_read_arguments()
	_view.size = _size
	var layout: Layout = UPRIGHT if _is_upright() else WIDE
	_view.canvas_transform = Transform2D().scaled(Vector2.ONE * float(_size.x) / (1080.0 if _is_upright() else 1920.0))
	_shade = _make_shade(layout)
	_view.add_child(_shade)
	for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(PLAN))["texts"]:
		_texts.append(_make_text(entry, layout))
	if _at.is_empty():
		_open_pipe()


func _read_arguments() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in words.size():
		var value: String = words[i + 1] if i + 1 < words.size() else ""
		match words[i]:
			"--size": _size = Vector2i(int(value.get_slice("x", 0)), int(value.get_slice("x", 1)))
			"--rate": _rate = float(value)
			"--length": _length_s = float(value)
			"--at": _at = value.split_floats(",")
			"--out": _out = value


func _is_upright() -> bool:
	return _size.y > _size.x


func _process(_delta: float) -> void:
	if _picture >= 0:
		_keep()
	_picture += 1
	if _picture >= (roundi(_length_s * _rate) if _at.is_empty() else _at.size()):
		_end()
		return
	_show(_time())


func _time() -> float:
	return float(_picture) / _rate if _at.is_empty() else _at[_picture]


# --- The texts ---

func _make_text(entry: Dictionary, layout: Layout) -> Dictionary:
	var place: String = entry.get("place", "")
	var is_alone: bool = place == "middle"
	var large: Node2D = _make_block(entry["large"], layout.large, LARGE_COLOR)
	var small: Node2D = _make_block(entry.get("small", ""), layout.small, SMALL_COLOR)
	var large_height: float = large.get_meta(&"height")
	var small_height: float = small.get_meta(&"height")
	var gap: float = layout.small * (0.4 if is_alone else 0.12)
	var height: float = large_height + small_height + gap
	var foot: Vector2 = layout.foot
	if is_alone:
		foot = layout.dark_foot
	elif place == "title":
		foot = layout.title_foot
	# All of it grows from one point: the middle of the text, or that of its left edge.
	var body: Node2D = Node2D.new()
	body.position = foot - Vector2(0.0, height * 0.5)
	_view.add_child(body)
	body.add_child(large)
	body.add_child(small)
	large.position.y = -height * 0.5 + (small_height + gap if is_alone else 0.0)
	small.position.y = -height * 0.5 + (0.0 if is_alone else large_height + gap)
	return {"from": float(entry["from"]), "to": float(entry["to"]), "body": body, "large": large, "small": small,
			"is_alone": is_alone, "has_shade": place == "", "grows": GROWS if place == "" else 0.0}


## The lines of one size, one under the other, with their middle or their left edge at x 0 and their top at y 0.
func _make_block(text: String, size: float, color: Color) -> Node2D:
	var block: Node2D = Node2D.new()
	block.modulate.a = 0.0
	if text == "":
		block.set_meta(&"height", 0.0)
		return block
	if not _is_upright():
		text = text.replace("|", " ")
	var font: Font = _make_font(size)
	var lines: PackedStringArray = text.to_upper().split("|")
	for i: int in lines.size():
		var label: Label = Label.new()
		label.text = lines[i]
		label.add_theme_font_override(&"font", font)
		label.add_theme_font_size_override(&"font_size", roundi(size))
		label.add_theme_color_override(&"font_color", color)
		label.add_theme_color_override(&"font_shadow_color", SHADOW)
		label.add_theme_constant_override(&"shadow_offset_x", 0)
		label.add_theme_constant_override(&"shadow_offset_y", 2)
		label.add_theme_constant_override(&"shadow_outline_size", 10)
		label.size = Vector2(1900.0, size * LINE)
		label.position.y = size * LINE * float(i)
		if _is_upright():
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			# The space behind the last letter does not count.
			label.position.x = -950.0 + SPACED * size * 0.5
		block.add_child(label)
	block.set_meta(&"height", size * LINE * float(lines.size()))
	return block


func _make_font(size: float) -> Font:
	var face: SystemFont = SystemFont.new()
	face.font_names = [FACE]
	face.font_weight = FACE_WEIGHT
	face.allow_system_fallback = false
	# The letters stay sharp while they grow.
	face.multichannel_signed_distance_field = true
	face.msdf_size = 96
	face.msdf_pixel_range = 24
	var font: FontVariation = FontVariation.new()
	font.base_font = face
	font.spacing_glyph = roundi(SPACED * size)
	return font


func _make_shade(layout: Layout) -> TextureRect:
	var ramp: Gradient = Gradient.new()
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	ramp.offsets = [0.0, 0.5, 1.0]
	# In the wide film the black bar begins below it.
	ramp.colors = [Color(SHADE, 0.0), SHADE, Color(SHADE, 0.0 if _is_upright() else SHADE.a)]
	var fill: GradientTexture2D = GradientTexture2D.new()
	fill.gradient = ramp
	fill.width = 4
	fill.height = 512
	fill.fill_to = Vector2(0.0, 1.0)
	var shade: TextureRect = TextureRect.new()
	shade.texture = fill
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.position = Vector2(0.0, layout.shade.x)
	shade.size = Vector2(1080.0 if _is_upright() else 1920.0, layout.shade.y - layout.shade.x)
	return shade


func _show(time_s: float) -> void:
	var dark: float = 0.0
	for text: Dictionary in _texts:
		var from_s: float = text["from"]
		var to_s: float = text["to"]
		(text["large"] as Node2D).modulate.a = _open(time_s, from_s, to_s, FADE_S)
		(text["small"] as Node2D).modulate.a = _open(time_s, from_s + (0.0 if text["is_alone"] else SMALL_LATER_S), to_s, FADE_S)
		(text["body"] as Node2D).scale = Vector2.ONE * (1.0 + float(text["grows"]) * clampf(inverse_lerp(from_s, to_s, time_s), 0.0, 1.0))
		(text["body"] as Node2D).visible = time_s >= from_s and time_s <= to_s
		if text["has_shade"]:
			dark = maxf(dark, _open(time_s, from_s - SHADE_AHEAD_S, to_s + SHADE_AHEAD_S, SHADE_FADE_S))
	_shade.modulate.a = dark


## 0 outside, 1 inside, with a soft step of this length at both ends.
func _open(time_s: float, from_s: float, to_s: float, fade_s: float) -> float:
	return minf(smoothstep(from_s, from_s + fade_s, time_s), 1.0 - smoothstep(to_s - fade_s, to_s, time_s))


# --- The finished pictures ---

## The colours are already multiplied by how much of them covers the ground.
func _keep() -> void:
	var picture: Image = _view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	if not _at.is_empty():
		picture.save_png(_out.path_join("text_%05.2f.png" % _time()))
	elif not _pipe.store_buffer(picture.get_data()):
		push_error("ffmpeg takes no more pictures")
		get_tree().quit(1)


func _open_pipe() -> void:
	var process: Dictionary = OS.execute_with_pipe("ffmpeg", ["-hide_banner", "-loglevel", "error", "-y",
			"-f", "rawvideo", "-pix_fmt", "rgba", "-s", "%dx%d" % [_size.x, _size.y], "-r", str(_rate), "-i", "-",
			"-c:v", "ffv1", "-level", "3", "-g", "1", "-slices", "8", _out])
	assert(not process.is_empty(), "ffmpeg cannot be started")
	_pipe = process["stdio"]
	_encoder = process["pid"]


func _end() -> void:
	set_process(false)
	if _pipe != null:
		_pipe.close()
		_pipe = null
		while OS.is_process_running(_encoder):
			OS.delay_msec(50)
	print("teaser: %d pictures of the texts" % _picture)
	get_tree().quit()
