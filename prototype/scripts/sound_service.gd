extends Node

var cache: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var cursor := 0
const PROFILES := {"relay": [840.0, 0.25], "alarm": [385.0, 0.23], "impact": [105.0, 0.09], "clear": [1320.0, 0.6], "jump": [550.0, 0.05], "dash": [180.0, 0.09], "saber": [900.0, 0.07], "buster": [1200.0, 0.04], "hurt": [120.0, 0.12], "pickup": [1500.0, 0.12], "death": [90.0, 0.25]}

func _ready() -> void:
	for i in 8:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		voices.append(voice)

func play(kind: String) -> void:
	if DisplayServer.get_name() == "headless" or not PROFILES.has(kind):
		return
	if not cache.has(kind):
		var profile: Array = PROFILES[kind]
		var rate := 22050
		var count := int(float(profile[1]) * rate)
		var data := PackedByteArray()
		data.resize(count * 2)
		for i in count:
			var progress := float(i) / count
			var wave := sin(TAU * float(profile[0]) * (1.0 - progress * 0.35) * i / rate)
			data.encode_s16(i * 2, int(wave * (1.0 - progress) * 5500))
		var stream := AudioStreamWAV.new()
		stream.mix_rate = rate
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.data = data
		cache[kind] = stream
	var voice := voices[cursor]
	cursor = (cursor + 1) % voices.size()
	voice.stream = cache[kind]
	voice.play()
