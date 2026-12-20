class_name MiningAudioDirector
extends Node
## Tiny procedural audio palette. Streams are generated once at startup so
## this project has useful feedback without downloaded or licensed sound files.

const SAMPLE_RATE: int = 22050
const PLAYER_POOL_SIZE: int = 10

var players: Array[AudioStreamPlayer] = []
var cues: Dictionary = {}
var base_volume_db: float = -8.0

func _ready() -> void:
	for player_index: int in range(PLAYER_POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "CuePlayer%d" % player_index
		player.volume_db = -8.0
		add_child(player)
		players.append(player)
	build_cues()

func _exit_tree() -> void:
	# Explicitly release generated streams. This matters for rapid scene changes
	# and keeps automated/headless runs from retaining active WAV playbacks.
	for player: AudioStreamPlayer in players:
		player.stop()
		player.stream = null
	players.clear()
	cues.clear()

func build_cues() -> void:
	cues["windup"] = make_tone(PackedFloat32Array([260.0, 220.0]), 0.12, 0.35, 0.01)
	cues["launch"] = make_tone(PackedFloat32Array([310.0, 480.0]), 0.16, 0.44, 0.02)
	cues["catch"] = make_tone(PackedFloat32Array([620.0, 920.0]), 0.12, 0.42, 0.01)
	cues["catch_gold"] = make_tone(PackedFloat32Array([520.0, 760.0, 1040.0]), 0.16, 0.40, 0.01)
	cues["catch_gem"] = make_tone(PackedFloat32Array([980.0, 1480.0, 1860.0]), 0.20, 0.35, 0.01)
	cues["catch_rock"] = make_tone(PackedFloat32Array([120.0, 82.0]), 0.19, 0.48, 0.005)
	cues["catch_creature"] = make_tone(PackedFloat32Array([420.0, 620.0, 510.0]), 0.18, 0.34, 0.01)
	cues["miss"] = make_tone(PackedFloat32Array([260.0, 170.0]), 0.25, 0.34, 0.01)
	cues["coin"] = make_tone(PackedFloat32Array([720.0, 980.0, 1320.0]), 0.34, 0.43, 0.01)
	cues["gem"] = make_tone(PackedFloat32Array([880.0, 1320.0, 1760.0]), 0.42, 0.39, 0.01)
	cues["combo"] = make_tone(PackedFloat32Array([520.0, 780.0, 1040.0, 1560.0]), 0.54, 0.42, 0.01)
	cues["event"] = make_tone(PackedFloat32Array([392.0, 523.0, 659.0, 784.0]), 0.72, 0.36, 0.02)
	cues["clear"] = make_tone(PackedFloat32Array([440.0, 554.0, 659.0, 880.0]), 0.88, 0.42, 0.02)
	cues["dynamite_throw"] = make_tone(PackedFloat32Array([230.0, 315.0, 430.0, 590.0]), 0.44, 0.28, 0.01)
	cues["dynamite"] = make_noise_burst(0.38, 0.55)

func play(cue_name: String, volume_db: float = 0.0) -> void:
	var stream: AudioStreamWAV = cues.get(cue_name) as AudioStreamWAV
	if stream == null:
		return
	var player: AudioStreamPlayer = next_player()
	player.stream = stream
	player.volume_db = base_volume_db + volume_db
	player.pitch_scale = 1.0
	player.play()

func set_volume_linear(volume: float) -> void:
	var safe_volume: float = clampf(volume, 0.0, 1.0)
	base_volume_db = -80.0 if safe_volume <= 0.001 else linear_to_db(safe_volume) - 6.0

func play_delivery(kind: String, combo_count: int) -> void:
	if combo_count >= 2:
		play("combo", 1.0)
	elif kind == "gem":
		play("gem", 0.5)
	else:
		play("coin", 0.0)

func play_catch(kind: String) -> void:
	match kind:
		"gem": play("catch_gem", -0.5)
		"rock": play("catch_rock", 0.5)
		"mole", "diamond_pig", "bag": play("catch_creature", -1.0)
		_: play("catch_gold", -1.0)

func next_player() -> AudioStreamPlayer:
	for player: AudioStreamPlayer in players:
		if not player.playing:
			return player
	return players[0]

func make_tone(frequencies: PackedFloat32Array, duration: float, amplitude: float, attack: float) -> AudioStreamWAV:
	var frame_count: int = maxi(1, int(duration * float(SAMPLE_RATE)))
	var data: PackedByteArray = PackedByteArray()
	data.resize(frame_count * 2)
	var segment_count: int = maxi(frequencies.size(), 1)
	for frame_index: int in range(frame_count):
		var seconds: float = float(frame_index) / float(SAMPLE_RATE)
		var progress: float = float(frame_index) / float(frame_count)
		var segment: int = mini(int(progress * float(segment_count)), segment_count - 1)
		var frequency: float = frequencies[segment]
		var attack_envelope: float = clampf(seconds / maxf(attack, 0.001), 0.0, 1.0)
		var release_envelope: float = pow(1.0 - progress, 1.7)
		var harmonic: float = sin(TAU * frequency * seconds) + sin(TAU * frequency * 2.0 * seconds) * 0.18
		var sample: float = clampf(harmonic * amplitude * attack_envelope * release_envelope, -1.0, 1.0)
		data.encode_s16(frame_index * 2, int(sample * 32767.0))
	return make_stream(data)

func make_noise_burst(duration: float, amplitude: float) -> AudioStreamWAV:
	var frame_count: int = maxi(1, int(duration * float(SAMPLE_RATE)))
	var data: PackedByteArray = PackedByteArray()
	data.resize(frame_count * 2)
	var noise_seed: int = 7331
	for frame_index: int in range(frame_count):
		noise_seed = int((noise_seed * 1103515245 + 12345) & 0x7fffffff)
		var noise: float = float(noise_seed % 20001) / 10000.0 - 1.0
		var progress: float = float(frame_index) / float(frame_count)
		var rumble: float = sin(TAU * 74.0 * float(frame_index) / float(SAMPLE_RATE)) * 0.52
		var envelope: float = pow(1.0 - progress, 2.2)
		var sample: float = clampf((noise * 0.68 + rumble) * amplitude * envelope, -1.0, 1.0)
		data.encode_s16(frame_index * 2, int(sample * 32767.0))
	return make_stream(data)

func make_stream(data: PackedByteArray) -> AudioStreamWAV:
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	return stream
