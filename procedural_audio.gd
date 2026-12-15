extends Node
class_name ProceduralAudio

# Процедурный генератор звуков на AudioStreamWAV (работает без внешних файлов)
static var player_node: AudioStreamPlayer

static func _get_player(parent: Node) -> AudioStreamPlayer:
	if is_instance_valid(player_node):
		return player_node
	player_node = AudioStreamPlayer.new()
	player_node.name = "QuestAudioPlayer"
	parent.add_child(player_node)
	return player_node

static func play_sound(parent: Node, sound_type: String) -> void:
	var p = _get_player(parent)
	var stream: AudioStreamWAV
	
	match sound_type:
		"pickup":
			stream = _gen_pickup_chime()
		"gate_open":
			stream = _gen_gate_rumble()
		"switch_click":
			stream = _gen_switch_click()
		"switch_error":
			stream = _gen_error_buzz()
		"lockpick":
			stream = _gen_lockpick_click()
		"key_unlock":
			stream = _gen_unlock_sound()
		"puzzle_success":
			stream = _gen_puzzle_success()
		"victory":
			stream = _gen_victory_fanfare()
		"objective_siren":
			stream = _gen_objective_siren()
		"flashlight_click":
			stream = _gen_switch_click()
		"flashlight_crank":
			stream = _gen_flashlight_crank()
		"heavy_breath":
			stream = _gen_heavy_breath()
		"caught_sting":
			stream = _gen_caught_sting()
		"bass_drop":
			stream = _gen_bass_drop()
		"catch_scream":
			stream = _gen_catch_scream()
		_:
			stream = _gen_switch_click()
			
	if stream:
		p.stream = stream
		p.play()

static func _gen_pickup_chime() -> AudioStreamWAV:
	var sample_rate = 22050
	var duration = 0.28
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		# Двухтоновый звонкий перелив (880 Гц -> 1320 Гц)
		var freq = 880.0 if t < 0.12 else 1320.0
		var envelope = clamp(1.0 - (t / duration), 0.0, 1.0)
		var sample_val = sin(t * freq * TAU) * 0.45 * envelope
		var val_16 = int(clamp(sample_val, -1.0, 1.0) * 32767)
		bytes.encode_s16(i * 2, val_16)
		
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_gate_rumble() -> AudioStreamWAV:
	var sample_rate = 22050
	var duration = 1.2
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var envelope = sin((t / duration) * PI)
		# Тяжелый низкочастотный металлический гул (75 Гц + 110 Гц)
		var s1 = sin(t * 75.0 * TAU) * 0.4
		var s2 = sin(t * 115.0 * TAU) * 0.3
		var noise = (randf() * 2.0 - 1.0) * 0.15
		var sample_val = (s1 + s2 + noise) * envelope
		var val_16 = int(clamp(sample_val, -1.0, 1.0) * 32767)
		bytes.encode_s16(i * 2, val_16)
		
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_switch_click() -> AudioStreamWAV:
	var sample_rate = 22050
	var duration = 0.15
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var envelope = exp(-t * 24.0)
		var s = sin(t * 520.0 * TAU) * 0.6 * envelope
		var val_16 = int(clamp(s, -1.0, 1.0) * 32767)
		bytes.encode_s16(i * 2, val_16)
		
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_error_buzz() -> AudioStreamWAV:
	var sample_rate = 22050
	var duration = 0.35
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var envelope = clamp(1.0 - (t / duration), 0.0, 1.0)
		# Низкий зуммер (140 Гц пилообразный)
		var s = (fmod(t * 140.0, 1.0) * 2.0 - 1.0) * 0.5 * envelope
		var val_16 = int(clamp(s, -1.0, 1.0) * 32767)
		bytes.encode_s16(i * 2, val_16)
		
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_lockpick_click() -> AudioStreamWAV:
	var sample_rate = 22050
	var duration = 0.35
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var envelope = exp(-fmod(t, 0.12) * 30.0)
		var s = sin(t * 1800.0 * TAU) * 0.4 * envelope
		var val_16 = int(clamp(s, -1.0, 1.0) * 32767)
		bytes.encode_s16(i * 2, val_16)
		
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_unlock_sound() -> AudioStreamWAV:
	var sample_rate = 22050
	var duration = 0.45
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var envelope = exp(-t * 8.0)
		var s1 = sin(t * 440.0 * TAU) * 0.3
		var s2 = sin(t * 880.0 * TAU) * 0.3
		var sample_val = (s1 + s2) * envelope
		var val_16 = int(clamp(sample_val, -1.0, 1.0) * 32767)
		bytes.encode_s16(i * 2, val_16)
		
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_puzzle_success() -> AudioStreamWAV:
	var sample_rate = 22050
	var duration = 0.5
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var freq = 523.25 if t < 0.16 else (659.25 if t < 0.32 else 783.99) # До-Ми-Соль
		var envelope = clamp(1.0 - (t / duration), 0.0, 1.0)
		var s = sin(t * freq * TAU) * 0.45 * envelope
		var val_16 = int(clamp(s, -1.0, 1.0) * 32767)
		bytes.encode_s16(i * 2, val_16)
		
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_victory_fanfare() -> AudioStreamWAV:
	var sample_rate = 22050
	var duration = 1.6
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var freq: float
		if t < 0.25: freq = 523.25 # C5
		elif t < 0.50: freq = 659.25 # E5
		elif t < 0.75: freq = 783.99 # G5
		elif t < 1.10: freq = 1046.50 # C6
		else: freq = 1046.50
		var envelope = 1.0 if t < 1.10 else clamp(1.0 - ((t - 1.10) / 0.5), 0.0, 1.0)
		var s1 = sin(t * freq * TAU) * 0.4
		var s2 = sin(t * freq * 0.5 * TAU) * 0.2
		var sample_val = (s1 + s2) * envelope
		var val_16 = int(clamp(sample_val, -1.0, 1.0) * 32767)
		bytes.encode_s16(i * 2, val_16)
		
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

# --- ХОРРОР-ЗВУКИ (ЭМБИЕНТ, СЕРДЦЕБИЕНИЕ, ШАГИ, СИРЕНА, ДЫХАНИЕ) ---

static func gen_horror_ambient() -> AudioStreamWAV:
	var sample_rate = 11025
	var duration = 4.0
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	var lp: float = 0.0
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var wind_mod = 0.65 + 0.35 * sin(t * TAU / duration)
		var raw = (randf() * 2.0 - 1.0) * 0.28
		lp = lp * 0.94 + raw * 0.06
		var drone = sin(t * 48.0 * TAU) * 0.14 + sin(t * 72.5 * TAU) * 0.07
		var s = (lp * 2.2 * wind_mod + drone) * 0.6
		bytes.encode_s16(i * 2, int(clamp(s, -1.0, 1.0) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = num_samples
	stream.data = bytes
	return stream

static func gen_heartbeat() -> AudioStreamWAV:
	var sample_rate = 11025
	var duration = 0.42
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		# Двойной удар сердца "тук-тук"
		var b1 = exp(-pow((t - 0.06) / 0.032, 2.0)) * sin(t * 58.0 * TAU) * 0.9
		var b2 = exp(-pow((t - 0.21) / 0.038, 2.0)) * sin(t * 48.0 * TAU) * 0.65
		var s = b1 + b2
		bytes.encode_s16(i * 2, int(clamp(s, -1.0, 1.0) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func gen_player_step() -> AudioStreamWAV:
	var sample_rate = 11025
	var duration = 0.14
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	var lp: float = 0.0
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var env = exp(-t * 28.0)
		var raw = randf() * 2.0 - 1.0
		lp = lp * 0.8 + raw * 0.2
		var thud = sin(t * 110.0 * TAU) * 0.35 + lp * 0.65
		bytes.encode_s16(i * 2, int(clamp(thud * env * 0.55, -1.0, 1.0) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func gen_monster_step() -> AudioStreamWAV:
	var sample_rate = 11025
	var duration = 0.24
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	var lp: float = 0.0
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var env = exp(-t * 16.0)
		var raw = randf() * 2.0 - 1.0
		lp = lp * 0.88 + raw * 0.12
		var thud = sin(t * 62.0 * TAU) * 0.75 + lp * 0.5
		bytes.encode_s16(i * 2, int(clamp(thud * env * 0.85, -1.0, 1.0) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func gen_monster_alert() -> AudioStreamWAV:
	var sample_rate = 11025
	var duration = 0.85
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var env = sin((t / duration) * PI)
		var freq = lerpf(190.0, 95.0, t / duration) + sin(t * 28.0 * TAU) * 18.0
		var s = (sin(t * freq * TAU) * 0.45 + (fmod(t * freq * 0.5, 1.0) * 2.0 - 1.0) * 0.25) * env
		bytes.encode_s16(i * 2, int(clamp(s, -1.0, 1.0) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_objective_siren() -> AudioStreamWAV:
	var sample_rate = 16000
	var duration = 1.15
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var env = clamp(1.0 - t / duration, 0.0, 1.0)
		var clang = sin(t * 310.0 * TAU) * 0.35 + sin(t * 465.0 * TAU) * 0.25
		var hum = sin(t * lerpf(240.0, 140.0, t / duration) * TAU) * 0.35
		bytes.encode_s16(i * 2, int(clamp((clang + hum) * env * 0.75, -1.0, 1.0) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_flashlight_crank() -> AudioStreamWAV:
	var sample_rate = 16000
	var duration = 0.55
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var click_env = exp(-fmod(t, 0.075) * 45.0)
		var s = (sin(t * 720.0 * TAU) * 0.4 + (randf() * 2.0 - 1.0) * 0.35) * click_env
		bytes.encode_s16(i * 2, int(clamp(s * 0.7, -1.0, 1.0) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_heavy_breath() -> AudioStreamWAV:
	var sample_rate = 11025
	var duration = 0.65
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	var lp: float = 0.0
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var env = sin((t / duration) * PI)
		var raw = randf() * 2.0 - 1.0
		lp = lp * 0.72 + raw * 0.28
		bytes.encode_s16(i * 2, int(clamp(lp * env * 0.55, -1.0, 1.0) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_caught_sting() -> AudioStreamWAV:
	var sample_rate = 16000
	var duration = 1.1
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var env = exp(-t * 2.2)
		var s = sin(t * 52.0 * TAU) * 0.55 + sin(t * 74.0 * TAU) * 0.35 + sin(t * 111.0 * TAU) * 0.25
		bytes.encode_s16(i * 2, int(clamp(s * env, -1.0, 1.0) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_bass_drop() -> AudioStreamWAV:
	# Резкий низкочастотный удар (bass drop) при обнаружении игрока
	var sample_rate = 16000
	var duration = 1.15
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	var phase: float = 0.0
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var freq = lerpf(130.0, 28.0, clamp(t / 0.55, 0.0, 1.0))
		phase += freq * TAU / float(sample_rate)
		var env = exp(-t * 2.4)
		var punch = sin(phase) * 0.85 + clamp(sin(phase * 2.0) * 1.4, -0.5, 0.5) * 0.35
		var sub_noise = (randf() * 2.0 - 1.0) * exp(-t * 18.0) * 0.4
		bytes.encode_s16(i * 2, int(clamp((punch + sub_noise) * env, -1.0, 1.0) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func gen_stalker_rasp() -> AudioStreamWAV:
	# Искажённое хриплое дыхание / рык при погоне (3D)
	var sample_rate = 11025
	var duration = 0.9
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	var lp: float = 0.0
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var env = sin((t / duration) * PI)
		var raw = randf() * 2.0 - 1.0
		lp = lp * 0.62 + raw * 0.38
		var rasp = sin(t * (78.0 + sin(t * 24.0 * TAU) * 14.0) * TAU)
		var s = (lp * 0.7 + rasp * 0.45) * env * 0.85
		bytes.encode_s16(i * 2, int(clamp(s, -1.0, 1.0) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

static func _gen_catch_scream() -> AudioStreamWAV:
	# Резкий искажённый хоррор-крик при поимке
	var sample_rate = 16000
	var duration = 1.55
	var num_samples = int(sample_rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(num_samples * 2)
	for i in range(num_samples):
		var t = float(i) / float(sample_rate)
		var env = clamp(1.0 - (t / duration) * 0.85, 0.0, 1.0)
		var f1 = 420.0 + sin(t * 37.0 * TAU) * 140.0
		var f2 = 690.0 + sin(t * 53.0 * TAU) * 190.0
		var raw_mix = sin(t * f1 * TAU) * 0.55 + sin(t * f2 * TAU) * 0.45 + (randf() * 2.0 - 1.0) * 0.5 + sin(t * 55.0 * TAU) * 0.6
		# Жёсткий дисторшн (clipping)
		var distorted = clamp(raw_mix * 2.4, -0.95, 0.95) * env
		bytes.encode_s16(i * 2, int(distorted * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream
