## Autoload "Sound": tiếng động, tiếng mưa và nhạc nền (tạo bằng tools/make_sounds.py). Bật/tắt được, nhớ lựa chọn.
extends Node

const DIR := "res://assets/09_Audio/%s.ogg"
## Âm lượng riêng từng tiếng (dB)
const VOLUME := {"hop": -9.0, "click": -7.0, "gain": -5.0, "loss": -6.0, "card": -4.0, "error": -8.0, "turn": -2.0}
const MUSIC_DB := -15.0
const RAIN_DB := -14.0

var _cache := {}
var _pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _raining := false
var _last := {}        # tiếng -> lúc phát gần nhất (ms), tránh phát chồng cùng một tiếng
var _unlocked := false
var _log := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in 12:
		_pool.append(_player(0.0))
	_music = _player(MUSIC_DB)
	_rain = _player(RAIN_DB)
	_log = "--soundlog" in OS.get_cmdline_user_args()
	# trình duyệt chỉ cho phát tiếng sau khi người chơi chạm vào trang → nhạc chờ lần bấm đầu tiên
	_unlocked = not OS.has_feature("web")
	_refresh_loops()


func _player(db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = db
	add_child(p)
	return p


func _input(ev: InputEvent) -> void:
	if not _unlocked and (ev is InputEventMouseButton or ev is InputEventKey or ev is InputEventScreenTouch) and ev.is_pressed():
		_unlocked = true
		_refresh_loops()


func _stream(name: String, loop := false) -> AudioStream:
	if not _cache.has(name):
		var s: AudioStreamOggVorbis = load(DIR % name)
		s.loop = loop
		_cache[name] = s
	return _cache[name]


## Phát một tiếng động; pitch > 1 là cao hơn
func play(name: String, pitch := 1.0) -> void:
	if not enabled("sfx"):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(name, -1000)) < 60:
		return
	_last[name] = now
	var free: AudioStreamPlayer = _pool[0]
	for p in _pool:
		if not p.playing:
			free = p
			break
	_pool.erase(free)
	_pool.append(free)  # khi hết chỗ thì lấy lại tiếng cũ nhất
	free.stream = _stream(name)
	free.volume_db = VOLUME.get(name, -3.0)
	free.pitch_scale = pitch
	free.play()
	if _log:
		print("SOUND ", name)


## Tiếng này vừa phát trong khoảng ms gần đây?
func recent(name: String, ms := 400) -> bool:
	return Time.get_ticks_msec() - int(_last.get(name, -100000)) < ms


func rain(on: bool) -> void:
	_raining = on
	_refresh_loops()


func enabled(kind: String) -> bool:
	return bool(Game.settings.get(kind, true))


func toggle(kind: String) -> void:
	Game.settings[kind] = not enabled(kind)
	Game.save_settings()
	_refresh_loops()


func _refresh_loops() -> void:
	_loop(_music, "music", _unlocked and enabled("music"))
	_loop(_rain, "rain", _unlocked and _raining and enabled("sfx"))


func _loop(p: AudioStreamPlayer, name: String, on: bool) -> void:
	if on and not p.playing:
		p.stream = _stream(name, true)
		p.play()
		if _log:
			print("SOUND loop ", name)
	elif not on and p.playing:
		p.stop()


## Hai nút bật/tắt tiếng động và nhạc nền
func toggle_row(size := 14) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	for d in [["sfx", "TIẾNG"], ["music", "NHẠC"]]:
		var kind: String = d[0]
		var b := UIKit.button("", Color("#0f766e"), size)
		var show := func():
			var on := enabled(kind)
			b.text = "%s %s: %s" % ["🎵" if kind == "music" else ("🔊" if on else "🔇"), d[1], "BẬT" if on else "TẮT"]
			b.self_modulate = Color.WHITE if on else Color(0.72, 0.72, 0.72)
		show.call()
		b.pressed.connect(func():
			toggle(kind)
			show.call())
		h.add_child(b)
	return h
