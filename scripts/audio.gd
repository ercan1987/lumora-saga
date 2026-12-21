extends Node
## Audio-System: Musik mit Crossfade, Jingles mit Ducking, Umgebungsloops, 2D-Soundeffekte, Hall je Gebiet.

const SETTINGS_PATH := "user://lumora_settings.json"
const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"
const AMB_DIR := "res://assets/audio/amb/"

var vol := {"master": 0.9, "music": 0.75, "sfx": 0.9, "amb": 0.7}
var muted := false
var music_players: Array = []
var music_idx := 0
var cur_music := ""
var amb_players: Array = []
var amb_idx := 0
var cur_amb := ""
var jingle_player: AudioStreamPlayer
var ui_players: Array = []
var world_players: Array = []
var streams := {}
var last_play := {}
var duck_tween: Tween
var music_tweens := {}
var reverb: AudioEffectReverb
var bus_music := 0
var bus_sfx := 0
var bus_amb := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_manifest()
	_setup_buses()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80
		add_child(p)
		music_players.append(p)
		var a := AudioStreamPlayer.new()
		a.bus = "Ambience"
		a.volume_db = -80
		add_child(a)
		amb_players.append(a)
	jingle_player = AudioStreamPlayer.new()
	jingle_player.bus = "Music"
	add_child(jingle_player)
	jingle_player.finished.connect(_unduck)
	for i in 10:
		var u := AudioStreamPlayer.new()
		u.bus = "SFX"
		add_child(u)
		ui_players.append(u)
	for i in 28:
		var w := AudioStreamPlayer2D.new()
		w.bus = "SFX"
		w.max_distance = 900.0
		w.attenuation = 1.6
		w.panning_strength = 0.8
		add_child(w)
		world_players.append(w)
	load_settings()


func _setup_buses() -> void:
	for name in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(name) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, name)
			AudioServer.set_bus_send(i, "Master")
	bus_music = AudioServer.get_bus_index("Music")
	bus_sfx = AudioServer.get_bus_index("SFX")
	bus_amb = AudioServer.get_bus_index("Ambience")
	reverb = AudioEffectReverb.new()
	reverb.room_size = 0.6
	reverb.damping = 0.5
	reverb.wet = 0.0
	reverb.dry = 1.0
	reverb.predelay_msec = 30
	AudioServer.add_bus_effect(bus_sfx, reverb)
	var comp := AudioEffectCompressor.new()
	comp.threshold = -14.0
	comp.ratio = 3.0
	comp.attack_us = 2000
	comp.release_ms = 180
	AudioServer.add_bus_effect(bus_sfx, comp)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)


# ---------------------------------------------------------------- Einstellungen
func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(d) == TYPE_DICTIONARY:
			for k in vol:
				if d.has(k):
					vol[k] = float(d[k])
			muted = bool(d.get("muted", false))
	apply_volumes()


func save_settings() -> void:
	var d := vol.duplicate()
	d["muted"] = muted
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()


func _lin(v: float) -> float:
	return linear_to_db(max(0.0001, v))


func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, _lin(vol.master))
	AudioServer.set_bus_mute(0, muted)
	AudioServer.set_bus_volume_db(bus_music, _lin(vol.music))
	AudioServer.set_bus_volume_db(bus_sfx, _lin(vol.sfx))
	AudioServer.set_bus_volume_db(bus_amb, _lin(vol.amb))


func set_volume(k: String, v: float) -> void:
	vol[k] = clamp(v, 0.0, 1.0)
	apply_volumes()
	save_settings()


func toggle_mute() -> void:
	muted = not muted
	apply_volumes()
	save_settings()


# ---------------------------------------------------------------- Streams
func _stream(path: String, loop: bool = false) -> AudioStream:
	if streams.has(path):
		return streams[path]
	if not ResourceLoader.exists(path):
		streams[path] = null
		return null
	var s: AudioStream = load(path)
	if s is AudioStreamOggVorbis:
		s.loop = loop
	streams[path] = s
	return s


func preload_all() -> void:
	for dir in [SFX_DIR]:
		var da := DirAccess.open(dir)
		if da == null:
			continue
		for f in da.get_files():
			var n := f.trim_suffix(".import").trim_suffix(".remap")
			if n.ends_with(".ogg"):
				_stream(dir + n)


# ---------------------------------------------------------------- Musik
# ---------------------------------------------------------------- Musik aus dem Netz (Web)
# Im Browser steckt die Musik nicht im Spielpaket (halb so groß, schnellerer Start), sondern
# liegt daneben in music/<name>.<hash>.ogg und wird bei Bedarf geladen und zwischengespeichert.
var music_manifest := {}
var fetching := {}
var fetch_queue: Array = []


func _load_manifest() -> void:
	var f := FileAccess.open("res://assets/audio/music_manifest.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			music_manifest = d


func _music_stream(file: String, loop: bool) -> AudioStream:
	var path := MUSIC_DIR + file + ".ogg"
	if ResourceLoader.exists(path):
		return _stream(path, loop)
	if streams.has("net:" + file):
		return streams["net:" + file]
	_fetch(file, true)
	return null


func _base_url() -> String:
	if not OS.has_feature("web"):
		return ""
	return str(JavaScriptBridge.eval("location.href.split('?')[0].split('#')[0].replace(/[^/]*$/, '')", true))


## Musikstück laden (vorne in die Warteschlange, wenn es gerade gebraucht wird)
func _fetch(file: String, urgent: bool = false) -> void:
	if fetching.has(file) or streams.has("net:" + file) or not music_manifest.has(file):
		return
	if urgent:
		fetch_queue.push_front(file)
	else:
		fetch_queue.append(file)
	_next_fetch()


func _next_fetch() -> void:
	if not fetching.is_empty() or fetch_queue.is_empty():
		return
	var file: String = fetch_queue.pop_front()
	if streams.has("net:" + file):
		_next_fetch()
		return
	fetching[file] = true
	var req := HTTPRequest.new()
	add_child(req)
	req.request_completed.connect(func(res: int, code: int, _h, body: PackedByteArray):
		req.queue_free()
		fetching.erase(file)
		if res == HTTPRequest.RESULT_SUCCESS and code == 200:
			var s := AudioStreamOggVorbis.load_from_buffer(body)
			if s:
				s.loop = not file.begins_with("j_")
				streams["net:" + file] = s
				if file == cur_music:
					_start_music(s, 1.2)
		_next_fetch())
	req.request(_base_url() + "music/%s.%s.ogg" % [file, music_manifest[file]])


## Nach dem Start im Hintergrund nachladen: Stadt, Wiese, Jingles, dann der Rest
func prefetch_music() -> void:
	for f in ["town", "field", "j_levelup", "j_jobup", "j_death", "j_jobchange", "j_mvp", "forest", "desert", "cave", "boss"]:
		_fetch(f)
	for f in music_manifest:
		_fetch(f)


func _start_music(s: AudioStream, fade: float) -> void:
	var nw: AudioStreamPlayer = music_players[music_idx]
	nw.stream = s
	nw.volume_db = -40.0
	nw.play()
	_fade(nw, 0.0, fade, false)


func music(name: String, fade: float = 1.6) -> void:
	if name == cur_music:
		return
	cur_music = name
	var old: AudioStreamPlayer = music_players[music_idx]
	music_idx = 1 - music_idx
	_fade(old, -80.0, fade, true)
	if name == "":
		return
	var s := _music_stream(name, true)
	if s == null:
		return  # wird geladen und startet dann von selbst
	_start_music(s, fade)


func _fade(p: AudioStreamPlayer, to_db: float, t: float, stop_after: bool) -> void:
	if music_tweens.has(p) and music_tweens[p].is_valid():
		music_tweens[p].kill()
	var tw := create_tween()
	tw.tween_property(p, "volume_db", to_db, t).set_trans(Tween.TRANS_SINE)
	if stop_after:
		tw.tween_callback(p.stop)
	music_tweens[p] = tw


func jingle(name: String) -> void:
	var s := _music_stream("j_" + name, false)
	if s == null:
		return
	jingle_player.stream = s
	jingle_player.volume_db = 0.0
	jingle_player.play()
	_duck(-18.0)


func _duck(db: float) -> void:
	if duck_tween and duck_tween.is_valid():
		duck_tween.kill()
	duck_tween = create_tween()
	duck_tween.tween_method(func(v): AudioServer.set_bus_volume_db(bus_music, _lin(vol.music) + v), 0.0, db, 0.25)


func _unduck() -> void:
	if duck_tween and duck_tween.is_valid():
		duck_tween.kill()
	duck_tween = create_tween()
	duck_tween.tween_interval(0.3)
	duck_tween.tween_method(func(v): AudioServer.set_bus_volume_db(bus_music, _lin(vol.music) + v), -18.0, 0.0, 2.0)


# ---------------------------------------------------------------- Umgebung
func ambience(name: String, fade: float = 2.0) -> void:
	if name == cur_amb:
		return
	cur_amb = name
	var old: AudioStreamPlayer = amb_players[amb_idx]
	amb_idx = 1 - amb_idx
	var nw: AudioStreamPlayer = amb_players[amb_idx]
	_fade(old, -80.0, fade, true)
	if name == "":
		return
	var s := _stream(AMB_DIR + name + ".ogg", true)
	if s == null:
		return
	nw.stream = s
	nw.volume_db = -40.0
	nw.play()
	_fade(nw, -4.0, fade, false)


func environment(kind: String) -> void:
	## Hall für Soundeffekte je nach Umgebung
	var wet := 0.0
	var room := 0.5
	match kind:
		"cave", "crystal":
			wet = 0.28
			room = 0.85
		"town":
			wet = 0.08
			room = 0.4
		"forest":
			wet = 0.1
			room = 0.55
	var tw := create_tween()
	tw.tween_property(reverb, "wet", wet, 1.0)
	reverb.room_size = room


# ---------------------------------------------------------------- Effekte
func _allowed(name: String) -> bool:
	var t := Time.get_ticks_msec()
	if last_play.has(name) and t - int(last_play[name]) < 35:
		return false
	last_play[name] = t
	return true


func ui(name: String, db: float = 0.0, pitch: float = 1.0) -> void:
	var s := _stream(SFX_DIR + name + ".ogg")
	if s == null or not _allowed(name):
		return
	var best: AudioStreamPlayer = ui_players[0]
	for p in ui_players:
		if not p.playing:
			best = p
			break
	best.stream = s
	best.volume_db = db
	best.pitch_scale = pitch
	best.play()


func sfx(name: String, pos: Vector2, db: float = 0.0, rand_pitch: float = 0.06, pitch: float = 1.0) -> void:
	var s := _stream(SFX_DIR + name + ".ogg")
	if s == null or not _allowed(name + str(int(pos.x / 64))):
		return
	var best: AudioStreamPlayer2D = null
	var oldest := INF
	for p in world_players:
		if not p.playing:
			best = p
			break
		var pos_s: float = p.get_playback_position()
		if pos_s < oldest:
			pass
	if best == null:
		best = world_players[randi() % world_players.size()]
	best.stream = s
	best.global_position = pos
	best.volume_db = db
	best.pitch_scale = pitch * (1.0 + randf_range(-rand_pitch, rand_pitch))
	best.play()


func stop_world() -> void:
	for p in world_players:
		p.stop()
