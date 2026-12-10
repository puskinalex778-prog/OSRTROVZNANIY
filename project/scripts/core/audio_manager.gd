extends Node
## Звук: фоновая музыка (с плавной сменой), яркие синтезированные эффекты интерфейса
## из прототипа ostrova-znaniy (tap/pick/drop/good/bad/star), озвучка английских слов
## (встроенные файлы или системный синтезатор речи) и чтение заданий вслух (системный TTS).

const MUSIC := {
	"start": "res://assets/audio/music/sector_7_anomaly.mp3",
	"menu": "res://assets/audio/music/menu.ogg",
	"map": "res://assets/audio/music/map.ogg",
	"lesson": "res://assets/audio/music/lesson.ogg",
	"break": "res://assets/audio/music/break.ogg",
	"math": "res://assets/audio/music/island_math.ogg",
	"rus": "res://assets/audio/music/island_rus.ogg",
	"world": "res://assets/audio/music/island_world.ogg",
	"eng": "res://assets/audio/music/island_eng.ogg",
	"read": "res://assets/audio/music/island_read.ogg",
}
const SFX := ["click", "correct", "wrong", "achievement", "star", "whoosh", "pop", "unlock", "chime", "step", "levelup", "tick", "sparkle"]
const SYNTH_SR := 22050

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active: AudioStreamPlayer
var _current_track = ""
var _music_fade: Tween
var _paused = false
var _music_cache = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _voice: AudioStreamPlayer
var _sfx_cache = {}
var _voice_index = {}
var _voice_index_lower = {}
var _tts_voice_en = ""
var _tts_voice_ru = ""
var _duck_level = 1.0
var _duck_hold = 0.0
var _tts_speaking_until = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_music_a = _make_player("Music")
	_music_b = _make_player("Music")
	_active = _music_a
	for i in 8:
		_sfx_players.append(_make_player("SFX"))
	_voice = _make_player("Speech")
	for s in SFX:
		var p = "res://assets/audio/sfx/%s.ogg" % s
		if ResourceLoader.exists(p):
			_sfx_cache[s] = load(p)
	_build_modern_sfx()
	var vi = "res://assets/audio/voice/index.json"
	if FileAccess.file_exists(vi):
		var d = JSON.parse_string(FileAccess.open(vi, FileAccess.READ).get_as_text())
		if typeof(d) == TYPE_DICTIONARY:
			_voice_index = d
			for k in _voice_index:
				var kl = str(k).strip_edges().to_lower()
				_voice_index_lower[kl] = _voice_index[k]
				var clean = kl.trim_suffix(".").trim_suffix("!").trim_suffix("?")
				if not _voice_index_lower.has(clean):
					_voice_index_lower[clean] = _voice_index[k]
	_pick_tts_voices()
	apply_settings()
	Settings.changed.connect(apply_settings)


func _process(delta: float) -> void:
	var speaking = _voice != null and _voice.playing
	if not speaking and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		speaking = DisplayServer.tts_is_speaking()
	if not speaking and Time.get_ticks_msec() / 1000.0 < _tts_speaking_until:
		speaking = true
	if speaking:
		_duck_hold = maxf(_duck_hold, 0.35)
	elif _duck_hold > 0.0:
		_duck_hold = maxf(0.0, _duck_hold - delta)
	var target = 0.22 if _duck_hold > 0.0 else 1.0
	if absf(_duck_level - target) > 0.005:
		_duck_level = lerpf(_duck_level, target, minf(1.0, delta * 10.0))
		var idx = AudioServer.get_bus_index("Music")
		if idx != -1:
			AudioServer.set_bus_volume_db(idx, _lin(Settings.music_volume * 0.55 * _duck_level))


## Синтез чётких, звонких звуков интерфейса (как в Sfx из ostrova-znaniy/src/art.js).
func _build_modern_sfx() -> void:
	var tap_wav = _synth_tones([[660.0, 0.0, 0.08, "tri", 0.28]])
	_sfx_cache["tap"] = tap_wav
	_sfx_cache["click"] = tap_wav
	_sfx_cache["pick"] = _synth_tones([[520.0, 0.0, 0.09, "tri", 0.30]])
	var drop_wav = _synth_tones([[380.0, 0.0, 0.10, "tri", 0.32], [570.0, 0.05, 0.10, "tri", 0.22]])
	_sfx_cache["drop"] = drop_wav
	_sfx_cache["pop"] = drop_wav
	_sfx_cache["correct"] = _synth_tones([
		[523.25, 0.00, 0.25, "tri", 0.32],
		[659.25, 0.08, 0.25, "tri", 0.32],
		[783.99, 0.16, 0.25, "tri", 0.32],
		[1046.5, 0.24, 0.28, "tri", 0.34],
	])
	_sfx_cache["wrong"] = _synth_tones([
		[220.0, 0.00, 0.25, "saw", 0.16],
		[180.0, 0.12, 0.30, "saw", 0.14],
	])
	_sfx_cache["star"] = _synth_tones([
		[783.99, 0.00, 0.35, "sine", 0.30],
		[987.77, 0.10, 0.35, "sine", 0.30],
		[1318.5, 0.20, 0.38, "sine", 0.32],
	])

	_sfx_cache["snake_crawl"] = _synth_tones([[172.0, 0.0, 0.17, "tri", 0.2], [148.0, 0.22, 0.18, "tri", 0.18], [162.0, 0.43, 0.2, "tri", 0.2]])
	_sfx_cache["purple_blast"] = _synth_tones([[92.0, 0.12, 0.65, "tri", 0.44], [330.0, 0.0, 0.31, "sine", 0.22], [466.0, 0.10, 0.35, "tri", 0.30], [699.0, 0.24, 0.45, "sine", 0.22], [932.0, 0.42, 0.38, "sine", 0.16]])
	_sfx_cache["snake_laugh"] = _synth_tones([[275.0, 0.0, 0.17, "tri", 0.3], [245.0, 0.21, 0.17, "tri", 0.28], [208.0, 0.425, 0.27, "tri", 0.25]])
	_sfx_cache["build"] = _synth_tones([[152.0, 0.0, 0.12, "tri", 0.30], [176.0, 0.13, 0.12, "tri", 0.30], [523.0, 0.26, 0.33, "sine", 0.24], [784.0, 0.33, 0.30, "sine", 0.2]])


func _synth_tones(notes: Array) -> AudioStreamWAV:
	var total_sec := 0.05
	for nt in notes:
		total_sec = maxf(total_sec, float(nt[1]) + float(nt[2]) + 0.02)
	var count = int(total_sec * SYNTH_SR)
	var buf = PackedFloat32Array()
	buf.resize(count)
	buf.fill(0.0)
	for nt in notes:
		var freq: float = nt[0]
		var start_i = int(float(nt[1]) * SYNTH_SR)
		var dur: float = nt[2]
		var n = int(dur * SYNTH_SR)
		var kind: String = nt[3]
		var vol: float = nt[4]
		var atk = maxf(1.0, 0.015 * SYNTH_SR)
		for i in n:
			var idx = start_i + i
			if idx >= count:
				break
			var t = float(i) / float(SYNTH_SR)
			var ph = fmod(freq * t, 1.0)
			var w = 0.0
			if kind == "tri":
				w = 4.0 * absf(ph - 0.5) - 1.0
			elif kind == "saw":
				w = 2.0 * ph - 1.0
			else:
				w = sin(TAU * ph)
			var env = minf(1.0, float(i) / atk) * exp(-4.8 * t / maxf(dur, 0.01))
			buf[idx] += w * env * vol
	var bytes = PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var v = int(clampf(buf[i], -1.0, 1.0) * 32000.0)
		bytes.encode_s16(i * 2, v)
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SYNTH_SR
	wav.stereo = false
	wav.data = bytes
	return wav


func _ensure_buses() -> void:
	for n in ["Music", "SFX", "Speech"]:
		if AudioServer.get_bus_index(n) == -1:
			AudioServer.add_bus()
			var idx = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, n)
			AudioServer.set_bus_send(idx, "Master")


func _make_player(bus: String) -> AudioStreamPlayer:
	var p = AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _lin(v: float) -> float:
	return linear_to_db(maxf(v, 0.0001))


func apply_settings() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), _lin(Settings.master_volume))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), _lin(Settings.music_volume * 0.55 * _duck_level))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), _lin(Settings.sfx_volume))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Speech"), _lin(Settings.speech_volume))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), not Settings.music_on)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), not Settings.sfx_on)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Speech"), not Settings.speech_on)


func current_music() -> String:
	return _current_track


func music_subject(subject: String) -> void:
	music(subject if subject in ["math", "rus", "world", "eng", "read"] else "lesson")


func music(track: String) -> void:
	if track == _current_track:
		return
	var path: String = MUSIC.get(track, "")
	if path == "" or not ResourceLoader.exists(path):
		return
	var stream = _music_cache.get(path)
	if stream == null:
		stream = load(path)
		_music_cache[path] = stream
	if stream == null:
		return
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = true
	if _music_fade and _music_fade.is_valid():
		_music_fade.kill()
	var old = _active
	var next = _music_b if _active == _music_a else _music_a
	next.stop()
	next.stream = stream
	next.volume_db = -48.0
	next.play()
	next.stream_paused = _paused
	_current_track = track
	_active = next
	_music_fade = create_tween().set_parallel(true)
	_music_fade.tween_property(next, "volume_db", 0.0, 1.0)
	if old.playing:
		_music_fade.tween_property(old, "volume_db", -48.0, 1.0)
		_music_fade.chain().tween_callback(old.stop)


func stop_music() -> void:
	if _music_fade and _music_fade.is_valid():
		_music_fade.kill()
	_current_track = ""
	_music_a.stop()
	_music_b.stop()


func pause_all(paused: bool) -> void:
	_paused = paused
	_music_a.stream_paused = paused
	_music_b.stream_paused = paused


func sfx(name: String, pitch: float = 1.0) -> void:
	if not Settings.sfx_on or not _sfx_cache.has(name):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _sfx_cache[name]
			p.pitch_scale = pitch
			p.play()
			return
	_sfx_players[0].stream = _sfx_cache[name]
	_sfx_players[0].pitch_scale = pitch
	_sfx_players[0].play()


## Звонкая музыкальная лестница комбо (как в Duolingo): с каждым верным ответом подряд
## тон повышается по ступеням мажорной пентатоники.
func play_combo_correct(streak: int) -> void:
	var scale_pitches := [1.0, 1.122, 1.26, 1.335, 1.498, 1.682]
	var idx = clampi(streak - 1, 0, scale_pitches.size() - 1)
	sfx("correct", scale_pitches[idx])


# ---------------- речь ----------------
func _pick_tts_voices() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	var en = DisplayServer.tts_get_voices_for_language("en")
	if en.size() > 0:
		_tts_voice_en = en[0]
	var ru = DisplayServer.tts_get_voices_for_language("ru")
	if ru.size() > 0:
		_tts_voice_ru = ru[0]


func has_builtin_voice(text: String) -> bool:
	return _voice_index.has(text)


func tts_available(lang: String) -> bool:
	return (lang == "en" and _tts_voice_en != "") or (lang == "ru" and _tts_voice_ru != "")


func is_music_ducked() -> bool:
	return _duck_hold > 0.0 or _duck_level < 0.85


func _find_voice_file(text: String) -> String:
	var t = text.strip_edges()
	if _voice_index.has(t):
		return str(_voice_index[t])
	var tl = t.to_lower()
	if _voice_index_lower.has(tl):
		return str(_voice_index_lower[tl])
	var clean = tl.trim_suffix(".").trim_suffix("!").trim_suffix("?")
	if _voice_index_lower.has(clean):
		return str(_voice_index_lower[clean])
	return ""


static func is_english_text(s: String) -> bool:
	var lat = 0
	var cyr = 0
	for i in s.length():
		var code = s.unicode_at(i)
		if (code >= 65 and code <= 90) or (code >= 97 and code <= 122):
			lat += 1
		elif (code >= 1040 and code <= 1103) or code == 1025 or code == 1105:
			cyr += 1
	return lat > 0 and lat >= cyr


static func extract_english_phrases(s: String) -> Array:
	var out: Array = []
	var seen = {}
	var re = RegEx.new()
	re.compile("[A-Za-z][A-Za-z'\\- ]*[A-Za-z]|[A-Za-z]")
	for m in re.search_all(s):
		var phrase = m.get_string().strip_edges()
		if phrase.length() >= 2 and not seen.has(phrase.to_lower()):
			seen[phrase.to_lower()] = true
			out.append(phrase)
	return out


## Произносит английское слово/фразу с плавным приглушением музыки. Возвращает false, если озвучить нечем.
func speak_en(text: String) -> bool:
	if not Settings.speech_on:
		return false
	var clean_text = text.strip_edges()
	if clean_text == "":
		return false
	var vf = _find_voice_file(clean_text)
	var use_system = Settings.english_voice == "system" and _tts_voice_en != ""
	if not use_system and vf != "":
		var p = "res://assets/audio/voice/" + vf
		if ResourceLoader.exists(p):
			_duck_hold = 1.2
			_voice.stream = load(p)
			_voice.play()
			return true
	if _tts_voice_en != "":
		_duck_hold = 1.4
		_tts_speaking_until = Time.get_ticks_msec() / 1000.0 + clampf(0.9 + clean_text.length() * 0.07, 1.0, 4.5)
		DisplayServer.tts_stop()
		DisplayServer.tts_speak(clean_text, _tts_voice_en, int(Settings.speech_volume * 100), 1.0, 0.9)
		return true
	if vf != "":
		var p2 = "res://assets/audio/voice/" + vf
		if ResourceLoader.exists(p2):
			_duck_hold = 1.2
			_voice.stream = load(p2)
			_voice.play()
			return true
	return false


## Русская озвучка отключена по просьбе пользователя; озвучиваются только английские слова.
func speak_ru(_text: String) -> bool:
	return false


func stop_speech() -> void:
	_voice.stop()
	_duck_hold = 0.0
	_tts_speaking_until = 0.0
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()
