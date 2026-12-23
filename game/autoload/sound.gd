extends Node
## Sons et musique (autoload « Sound »).
##
## - play(nom) : bruitage de assets/audio/sfx/<nom>.wav, légère variation de
##   hauteur, limité quand le même son est demandé trop souvent (rafales).
## - music(nom) : musique de assets/audio/music/<nom>.wav, en boucle, avec un
##   fondu enchaîné. music("") coupe la musique.
## Deux bus, « Music » et « SFX », réglables dans le menu pause ; les volumes
## sont gardés dans user://settings.json.
## Sons et musiques sont générés par tools/gen_audio.py.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const SETTINGS_PATH := "user://settings.json"
const VOICES := 24
const MIN_GAP := 0.04          ## même son : au plus un départ par intervalle (s)
const FADE := 0.8

## Volume relatif de chaque bruitage (dB), pour équilibrer le mixage.
const GAIN := {
	"shoot_pepper": -9.0, "shoot_mixer": -11.0, "shoot_flame": -12.0, "shoot_salt": -9.0, "shoot_spray": -6.0,
	"hit": -10.0, "enemy_shot": -10.0, "coin": -6.0, "bounce": -12.0, "spawn": -9.0, "ui_move": -8.0,
	"dodge": -5.0, "door": -4.0, "boss_roar": -1.0, "explode": -2.0,
}

var music_volume := 0.7
var sfx_volume := 0.8
## Faux pendant les tests : aucun son n'est joué (plus rapide, et silencieux).
var enabled := true

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}               ## nom -> instant du dernier départ
var _cache := {}
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _current := ""
var _music_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("Music")
	_ensure_bus("SFX")
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_voices.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	for p in [_music_a, _music_b]:
		p.bus = "Music"
		add_child(p)
	_load_settings()
	_apply_volumes()
	# Tous les bruitages en mémoire dès le départ : pas d'à-coup au premier tir.
	for f in DirAccess.get_files_at(SFX_DIR):
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if name.ends_with(".wav"):
			_stream(SFX_DIR + name)


func _ensure_bus(name: String) -> void:
	if AudioServer.get_bus_index(name) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, name)
	AudioServer.set_bus_send(i, "Master")


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


# ------------------------------------------------------------------ bruitages
func play(name: String, volume_db := 0.0, pitch_var := 0.06) -> void:
	if not enabled or name == "":
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(name, -1.0)) < MIN_GAP:
		return
	_last[name] = now
	var stream := _stream(SFX_DIR + name + ".wav")
	if stream == null:
		return
	# Voix libre, sinon la plus ancienne.
	var p: AudioStreamPlayer = null
	for i in VOICES:
		var v := _voices[(_next + i) % VOICES]
		if not v.playing:
			p = v
			break
	if p == null:
		p = _voices[_next]
	_next = (_voices.find(p) + 1) % VOICES
	p.stream = stream
	p.volume_db = volume_db + float(GAIN.get(name, 0.0))
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


# -------------------------------------------------------------------- musique
func music(name: String) -> void:
	if name == _current:
		return
	_current = name
	if _music_tween:
		_music_tween.kill()
	var old: AudioStreamPlayer = _music_a if _music_a.playing else (_music_b if _music_b.playing else null)
	var nxt := _music_b if old == _music_a else _music_a
	_music_tween = create_tween().set_parallel(true)
	var stream: AudioStreamWAV = null
	if name != "" and enabled:
		stream = _stream(MUSIC_DIR + name + ".wav") as AudioStreamWAV
	if stream:
		if stream.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		nxt.stream = stream
		nxt.volume_db = -30.0
		nxt.play()
		_music_tween.tween_property(nxt, "volume_db", 0.0, FADE)
	if old:
		_music_tween.tween_property(old, "volume_db", -40.0, FADE)
		_music_tween.chain().tween_callback(old.stop)
	elif stream == null:
		_music_tween.kill()


func current_music() -> String:
	return _current


# ------------------------------------------------------------------- volumes
func set_volumes(music_v: float, sfx_v: float) -> void:
	music_volume = clampf(music_v, 0.0, 1.0)
	sfx_volume = clampf(sfx_v, 0.0, 1.0)
	_apply_volumes()
	_save_settings()


func _apply_volumes() -> void:
	for pair in [["Music", music_volume], ["SFX", sfx_volume]]:
		var i := AudioServer.get_bus_index(pair[0])
		var v: float = pair[1]
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.001)


func _save_settings() -> void:
	if not Game.persist:
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"music": music_volume, "sfx": sfx_volume}))


func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		music_volume = float(parsed.get("music", music_volume))
		sfx_volume = float(parsed.get("sfx", sfx_volume))
