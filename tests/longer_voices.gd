class_name LongerVoices
extends RefCounted
## Lets everybody speak English with recordings that are longer than the Ukrainian ones: for each line silence of that
## length stands for the voice. So what waits for words can be tried without the English recordings, and with longer
## ones than they may ever be, see LONGER in test_lines.gd.

const LONGER: float = 1.4
## Few samples a second are enough for silence.
const RATE: int = 1000
const FOLDER: String = "res://tests/longer_voices/"
const NO_TEXT: String = "This is what somebody says here, in a few more English words than before."

var _usual_texts: Dictionary[StringName, String] = {}
var _usual_audios: Dictionary[StringName, String] = {}
## The engine finds them by their paths as long as somebody holds them.
var _streams: Dictionary[StringName, AudioStreamWAV] = {}


## From now on until end().
func begin(ids: Array[StringName], longer: float = LONGER) -> void:
	for id: StringName in ids:
		var line: Lines.Line = Lines.find(id)
		if _streams.has(id):
			continue
		var stream: AudioStreamWAV = AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_8_BITS
		stream.mix_rate = RATE
		var silence: PackedByteArray = []
		silence.resize(ceili((load(line.audios["uk"]) as AudioStream).get_length() * longer * RATE))
		stream.data = silence
		stream.take_over_path("%s%s.wav" % [FOLDER, id])
		_streams[id] = stream
		_usual_texts[id] = line.texts["en"]
		_usual_audios[id] = line.audios["en"]
		line.audios["en"] = stream.resource_path
		if line.texts["en"].is_empty():
			line.texts["en"] = NO_TEXT
	Settings.language = "en"
	Settings.apply()


func end() -> void:
	Settings.language = "uk"
	Settings.apply()
	for id: StringName in _streams:
		Lines.find(id).texts["en"] = _usual_texts[id]
		Lines.find(id).audios["en"] = _usual_audios[id]
	_streams.clear()


## How long the voice says a line, the breath after it included.
func get_length(id: StringName) -> float:
	return _streams[id].get_length() + VoicePlayer.PAUSE_S
