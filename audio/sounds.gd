class_name Sounds
extends RefCounted
## Finds the sounds of audio/effects by name. A sound with variants has files that end in _1,
## _2 and so on; the engine takes another one each time and changes its pitch and loudness a
## little. tools/make_sounds.sh generates all files; the names are listed in tools/sounds/README.md.

const FOLDER: String = "res://audio/effects/"
const MOST_VARIANTS: int = 8
## So many steps follow each other that five files alone would be recognised.
const VARIANT_PITCH: float = 1.04
const VARIANT_VOLUME_DB: float = 1.0

static var _streams: Dictionary[StringName, AudioStream] = {}


## The sound, or null if there is no such file.
static func of(name: StringName) -> AudioStream:
	if not _streams.has(name):
		_streams[name] = _find(name)
	return _streams[name]


## Reads the files of these sounds now, so that the picture does not wait for the disk when one is
## played for the first time.
static func load_early(names: Array[StringName]) -> void:
	for name: StringName in names:
		of(name)


## Plays a sound with this player, or nothing if there is no such file.
static func play(player: AudioStreamPlayer, name: StringName) -> void:
	player.stream = of(name)
	if player.stream != null:
		player.play()


## The same for a sound that comes from a place in the level.
static func play_at(player: AudioStreamPlayer3D, name: StringName) -> void:
	player.stream = of(name)
	if player.stream != null:
		player.play()


## The build holds only the imported files. ResourceLoader finds them by the path of the WAV,
## FileAccess would not.
static func _find(name: StringName) -> AudioStream:
	var single: String = FOLDER + name + ".wav"
	if ResourceLoader.exists(single):
		return load(single) as AudioStream
	var variants: AudioStreamRandomizer = AudioStreamRandomizer.new()
	variants.random_pitch = VARIANT_PITCH
	variants.random_volume_offset_db = VARIANT_VOLUME_DB
	for number: int in range(1, MOST_VARIANTS + 1):
		var path: String = "%s%s_%d.wav" % [FOLDER, name, number]
		if not ResourceLoader.exists(path):
			break
		variants.add_stream(-1, load(path) as AudioStream)
	return variants if variants.streams_count > 0 else null
