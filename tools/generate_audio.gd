extends SceneTree

const RATE := 22050
const TAU_F := TAU


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("/home/souta/meshy_eats/audio")
	_write_wav("/home/souta/meshy_eats/audio/title.wav", 12.0, "title")
	_write_wav("/home/souta/meshy_eats/audio/delivery.wav", (60.0 / 138.0) * 32.0, "delivery")
	_write_wav("/home/souta/meshy_eats/audio/jump.wav", 0.28, "jump")
	_write_wav("/home/souta/meshy_eats/audio/damage.wav", 0.42, "damage")
	_write_wav("/home/souta/meshy_eats/audio/click.wav", 0.11, "click")
	_write_wav("/home/souta/meshy_eats/audio/success.wav", 0.85, "success")
	_write_wav("/home/souta/meshy_eats/audio/gameover.wav", 1.35, "gameover")
	quit()


func _write_wav(path: String, duration: float, kind: String) -> void:
	var frame_count := int(duration * RATE)
	var pcm := PackedByteArray()
	pcm.resize(frame_count * 4)
	for i in frame_count:
		var t := float(i) / RATE
		var sample := clampf(_sample(kind, t, duration, i), -0.92, 0.92)
		var value := int(sample * 32767.0)
		var encoded := value & 0xffff
		var offset := i * 4
		pcm[offset] = encoded & 0xff
		pcm[offset + 1] = (encoded >> 8) & 0xff
		pcm[offset + 2] = pcm[offset]
		pcm[offset + 3] = pcm[offset + 1]

	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + pcm.size())
	file.store_buffer("WAVE".to_ascii_buffer())
	file.store_buffer("fmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(1)
	file.store_16(2)
	file.store_32(RATE)
	file.store_32(RATE * 4)
	file.store_16(4)
	file.store_16(16)
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(pcm.size())
	file.store_buffer(pcm)


func _sample(kind: String, t: float, duration: float, index: int) -> float:
	match kind:
		"title":
			return _title_music(t)
		"delivery":
			return _delivery_music(t, index)
		"jump":
			var p := t / duration
			return sin(TAU_F * (430.0 * t + 390.0 * t * p)) * pow(1.0 - p, 1.7) * 0.46
		"damage":
			var p := t / duration
			var freq := lerpf(185.0, 72.0, p)
			var square := 1.0 if sin(TAU_F * freq * t) >= 0.0 else -1.0
			return (square * 0.34 + _noise(index) * 0.18) * pow(1.0 - p, 1.3)
		"click":
			var p := t / duration
			var freq := 820.0 if p < 0.48 else 1120.0
			return sin(TAU_F * freq * t) * pow(1.0 - p, 2.4) * 0.42
		"success":
			var notes := [523.25, 659.25, 783.99, 1046.5]
			var slot := mini(3, int(t / 0.18))
			var local := fmod(t, 0.18)
			var env := minf(1.0, local / 0.015) * pow(maxf(0.0, 1.0 - local / 0.26), 1.4)
			return (sin(TAU_F * notes[slot] * t) + 0.35 * sin(TAU_F * notes[slot] * 2.0 * t)) * env * 0.30
		"gameover":
			var notes := [392.0, 329.63, 261.63, 196.0]
			var slot := mini(3, int(t / 0.30))
			var local := fmod(t, 0.30)
			var env := minf(1.0, local / 0.018) * pow(maxf(0.0, 1.0 - local / 0.42), 1.25)
			var tone: float = notes[slot]
			return (sin(TAU_F * tone * t) + 0.28 * sin(TAU_F * tone * 0.5 * t)) * env * 0.27
	return 0.0


func _title_music(t: float) -> float:
	var beat := 0.5
	var chord_roots := [60, 67, 69, 65]
	var melody := [72, 76, 79, 76, 74, 79, 83, 79, 76, 81, 84, 81, 72, 77, 81, 77]
	var chord_index := int(t / (beat * 2.0)) % chord_roots.size()
	var root: int = chord_roots[chord_index]
	var chord_phase := fmod(t, beat * 2.0)
	var chord_env := 0.55 + 0.45 * exp(-chord_phase * 4.0)
	var chord := 0.0
	for semitone in [0, 4, 7]:
		chord += sin(TAU_F * _midi(root + semitone) * t) * 0.055
	var note_index := int(t / (beat / 2.0)) % melody.size()
	var note_phase := fmod(t, beat / 2.0)
	var note_env := minf(1.0, note_phase / 0.012) * pow(maxf(0.0, 1.0 - note_phase / (beat / 2.0)), 1.7)
	var bell_freq := _midi(melody[note_index])
	var bell := (sin(TAU_F * bell_freq * t) + 0.35 * sin(TAU_F * bell_freq * 2.01 * t)) * note_env * 0.17
	var bass := sin(TAU_F * _midi(root - 24) * t) * exp(-fmod(t, beat) * 7.0) * 0.14
	return chord * chord_env + bell + bass


func _delivery_music(t: float, index: int) -> float:
	var beat := 60.0 / 138.0
	var roots := [60, 69, 65, 67]
	var melody := [72, 74, 76, 79, 81, 79, 76, 74, 72, 76, 77, 81, 79, 76, 74, 79]
	var root: int = roots[int(t / (beat * 2.0)) % roots.size()]
	var eighth := beat / 2.0
	var phase := fmod(t, eighth)
	var env := minf(1.0, phase / 0.01) * pow(maxf(0.0, 1.0 - phase / eighth), 1.3)
	var note: int = melody[int(t / eighth) % melody.size()]
	var lead_freq := _midi(note)
	var lead := (sin(TAU_F * lead_freq * t) + 0.22 * sin(TAU_F * lead_freq * 2.0 * t)) * env * 0.15
	var bass_phase := fmod(t, beat)
	var bass := sin(TAU_F * _midi(root - 24) * t) * exp(-bass_phase * 6.5) * 0.18
	var kick := sin(TAU_F * lerpf(105.0, 48.0, minf(1.0, bass_phase / 0.10)) * t) * exp(-bass_phase * 24.0) * 0.24
	var hat_phase := fmod(t, beat / 2.0)
	var hat := _noise(index) * exp(-hat_phase * 55.0) * 0.055
	var chord := 0.0
	for semitone in [0, 4, 7]:
		chord += sin(TAU_F * _midi(root + semitone) * t) * 0.035
	return lead + bass + kick + hat + chord


func _midi(note: int) -> float:
	return 440.0 * pow(2.0, (note - 69) / 12.0)


func _noise(index: int) -> float:
	var value := sin(float(index) * 12.9898) * 43758.5453
	return (value - floor(value)) * 2.0 - 1.0
