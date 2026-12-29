class_name MapLetters
extends RefCounted
## The capital letters of a boy who writes with a pencil, as strokes: the Cyrillic ones that the map needs, and
## the whole Latin alphabet. Letters that look alike in both are written alike, but the Latin O is rounder, or it
## would look like a D. A test tells when one is missing.
##
## A stroke is a row of points, a letter has one or more strokes with "|" between them. Each
## point is two hexadecimal digits: x from the left, and y from the top. Capitals reach from
## y 2 to a, which is 10; accents are above, and the feet of Д and Ц below.

const STROKES: Dictionary[String, String] = {
	"А": "0a 32 6a|17 57",
	"Б": "52 02 0a 4a 59 57 46 06",
	"В": "06 36 45 43 32 02 0a 4a 59 57 46 36",
	"Г": "0a 02 52",
	"Д": "0c 0a 6a 6c|1a 22 52 5a",
	"Е": "52 02 0a 5a|06 46",
	"Є": "53 42 22 04 08 2a 4a 59|06 36",
	"Ж": "02 36 0a|62 36 6a|32 3a",
	"З": "03 12 42 53 55 46 26|46 57 59 4a 1a 09",
	"И": "02 0a 52 5a",
	"І": "12 1a",
	"Ї": "12 1a|00 01|20 21",
	"Й": "02 0a 52 5a|10 21 31 40",
	"К": "02 0a|52 06 5a",
	"Л": "0a 1a 32 52 5a",
	"М": "0a 02 37 62 6a",
	"Н": "02 0a|52 5a|06 56",
	"О": "32 12 04 08 1a 3a 58 54 32",
	"П": "0a 02 52 5a",
	"Р": "0a 02 42 53 55 46 06",
	"С": "53 42 22 04 08 2a 4a 59",
	"Т": "02 62|32 3a",
	"У": "02 37|62 37 1a 0a",
	"Ф": "32 3a|33 13 04 06 17 47 56 54 43 33",
	"Х": "02 5a|52 0a",
	"Ц": "02 0a 5a 6a 6c|52 5a",
	"Ч": "02 05 16 56|52 5a",
	"Ш": "02 0a 6a 62|32 3a",
	"Щ": "02 0a 7a 7c|32 3a|62 6a",
	"Ь": "02 0a 4a 59 57 46 06",
	"Ю": "02 0a|06 26|42 24 28 4a 6a 78 74 62 42",
	"Я": "5a 52 12 03 05 16 56|26 0a",
	"!": "12 17|19 1a",
	"?": "03 12 32 43 44 26 27|29 2a",
	"–": "06 46",
	"-": "06 36",
	",": "19 1a 0c",
	"'": "12 04",
	"’": "12 04",
	"A": "0a 32 6a|17 57",
	"B": "06 36 45 43 32 02 0a 4a 59 57 46 36",
	"C": "53 42 22 04 08 2a 4a 59",
	"D": "02 0a 3a 58 54 32 02",
	"E": "52 02 0a 5a|06 46",
	"F": "52 02 0a|06 46",
	"G": "53 42 22 04 08 2a 4a 59 56 36",
	"H": "02 0a|52 5a|06 56",
	"I": "12 1a",
	"J": "42 48 3a 1a 08",
	"K": "02 0a|52 06 5a",
	"L": "02 0a 4a",
	"M": "0a 02 37 62 6a",
	"N": "0a 02 5a 52",
	"O": "32 22 04 08 2a 3a 58 54 32",
	"P": "0a 02 42 53 55 46 06",
	"Q": "32 22 04 08 2a 3a 58 54 32|38 5b",
	"R": "0a 02 42 53 55 46 06|26 5a",
	"S": "53 42 12 03 05 16 46 57 59 4a 1a 09",
	"T": "02 62|32 3a",
	"U": "02 08 1a 4a 58 52",
	"V": "02 3a 62",
	"W": "02 1a 34 5a 62",
	"X": "02 5a|52 0a",
	"Y": "02 36 62|36 3a",
	"Z": "02 52 0a 5a",
	"0": "12 04 08 1a 3a 48 44 32 12",
	"1": "04 22 2a",
	"2": "04 12 32 44 45 0a 4a",
	"3": "02 42 25 35 47 48 3a 1a 09",
	"4": "3a 32 08 48",
	"5": "42 02 05 35 47 48 3a 1a 09",
	"6": "43 32 12 04 08 1a 3a 48 47 36 06",
	"7": "02 42 1a",
	"8": "16 05 03 12 32 43 45 36 16 07 09 1a 3a 49 47 36",
	"9": "46 16 05 03 12 32 43 48 3a 1a 09",
}
const CAPITAL_HEIGHT: float = 8.0
const LINE_TOP: float = 2.0
const GAP: float = 1.9
const SPACE: float = 3.5


## The strokes of a text that is this high, with its first letter at the origin and the top of
## the capitals at y = 0. "random" makes no letter like the other.
static func write(text: String, height: float, random: RandomNumberGenerator) -> Array[PackedVector2Array]:
	var written: Array[PackedVector2Array] = []
	var scale: float = height / CAPITAL_HEIGHT
	var pen: float = 0.0
	for letter: String in text:
		if letter == " ":
			pen += SPACE
			continue
		var width: float = 0.0
		var up: float = random.randf_range(-0.4, 0.4)
		var lean: float = random.randf_range(-0.07, 0.07)
		var size: float = random.randf_range(0.93, 1.08)
		for stroke: String in (STROKES.get(letter, "") as String).split("|", false):
			var points: PackedVector2Array = []
			for pair: String in stroke.split(" ", false):
				var point: Vector2 = Vector2(pair[0].hex_to_int(), pair[1].hex_to_int())
				width = maxf(width, point.x)
				point.y -= LINE_TOP
				point = point * size + Vector2((CAPITAL_HEIGHT - point.y) * lean, up)
				point += Vector2(random.randf_range(-0.2, 0.2), random.randf_range(-0.2, 0.2))
				points.append((point + Vector2(pen, 0.0)) * scale)
			written.append(points)
		pen += width * size + GAP
	return written


## About how long the text will be.
static func measure(text: String, height: float) -> float:
	var pen: float = 0.0
	for letter: String in text:
		if letter == " ":
			pen += SPACE
			continue
		var width: float = 0.0
		for pair: String in (STROKES.get(letter, "") as String).replace("|", " ").split(" ", false):
			width = maxf(width, pair[0].hex_to_int())
		pen += width + GAP
	return maxf(pen - GAP, 0.0) * height / CAPITAL_HEIGHT
