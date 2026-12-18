## Autoload "Game": giữ kết nối mạng, dữ liệu bàn cờ, snapshot mới nhất và phiên đăng nhập.
extends Node

signal snapshot_changed(snap: Dictionary)
signal event(type: String, data: Variant)
signal connection_state(text: String)

const SESSION_FILE := "user://session.json"

const CHARACTERS := {
	"ANH_NAM": {"name": "Anh nam", "tex": "res://assets/01_Characters/char_anh_nam.png", "color": Color("#f59e0b")},
	"THO_NU": {"name": "Thợ nụ", "tex": "res://assets/01_Characters/char_tho_nu.png", "color": Color("#3b82f6")},
	"GRAB": {"name": "Tài xế Grab", "tex": "res://assets/01_Characters/char_grab.png", "color": Color("#16a34a")},
	"VAN_PHONG": {"name": "Anh em văn phòng", "tex": "res://assets/01_Characters/char_van_phong.png", "color": Color("#e5e7eb")},
}

## Màu người chơi (trùng thứ tự với server PLAYER_COLORS) — mỗi người một màu riêng
const COLORS := [
	["#f59e0b", "Cam"], ["#3b82f6", "Xanh dương"], ["#22c55e", "Xanh lá"],
	["#e11d74", "Hồng"], ["#8b5cf6", "Tím"], ["#ef4444", "Đỏ"],
]

var net: ColyseusClient
var board: Array = []
var items: Dictionary = {}
var level_names: Array = []
var weather_names: Dictionary = {}
var beach_level_names: Array = ["Cắm cờ", "Cắm ô dù"]
var rules: Dictionary = {}
var snap: Dictionary = {}
var my_id := ""
var server_offset_ms := 0.0

var settings := {"endpoint": "http://localhost:2567", "name": "", "character": "GRAB", "color": "#22c55e"}


func _ready() -> void:
	# Phông mặc định toàn game: Segoe UI (đủ dấu tiếng Việt, nét hiện đại)
	ThemeDB.fallback_font = UIKit.body_font()
	ThemeDB.fallback_font_size = 15
	net = ColyseusClient.new()
	add_child(net)
	net.message.connect(_on_message)
	net.joined.connect(func(_r, sid): my_id = sid; _save_session(); connection_state.emit(""))
	net.reconnecting.connect(func(n): connection_state.emit("Mất kết nối… đang thử lại (%d/%d)" % [n, ColyseusClient.MAX_RETRIES]))
	net.reconnected.connect(func(): _save_session(); connection_state.emit(""); net.send("sync"))
	net.left.connect(func(_c): connection_state.emit("Đã rời phòng"))
	_load_session()
	# Bản web: máy chủ chính là trang đang mở (Render phục vụ cả trang game lẫn Colyseus)
	if OS.has_feature("web"):
		var origin = JavaScriptBridge.eval("window.location.origin", true)
		if typeof(origin) == TYPE_STRING and origin.begins_with("http"):
			settings["endpoint"] = origin
	net.endpoint = settings["endpoint"]
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--boardshot")):
		add_child(load("res://tests/board_shot.gd").new())
	if Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--autotest")):
		add_child(load("res://tests/autotest.gd").new())


func _on_message(type: String, data: Variant) -> void:
	match type:
		"board":
			board = data.get("tiles", [])
			items.clear()
			for it in data.get("items", []):
				items[it["id"]] = it
			level_names = data.get("levelNames", [])
			weather_names = data.get("weatherNames", {})
			beach_level_names = data.get("beachLevelNames", beach_level_names)
			rules = data.get("rules", {})
		"snapshot":
			snap = data
			my_id = str(data.get("you", my_id))
			server_offset_ms = float(data.get("serverTime", 0)) - Time.get_unix_time_from_system() * 1000.0
			snapshot_changed.emit(snap)
		_:
			event.emit(type, data)


# ---------- Tiện ích ----------
func me() -> Dictionary:
	return player(my_id)


func player(id: String) -> Dictionary:
	for p in snap.get("players", []):
		if p["id"] == id:
			return p
	return {}


func is_my_turn() -> bool:
	return snap.get("currentTurn", "") == my_id and my_id != ""


func server_now_ms() -> float:
	return Time.get_unix_time_from_system() * 1000.0 + server_offset_ms


## Tiền gọn, dễ đọc: 15 tr, 1.45 tr, 600k (không còn chuỗi 000 dài)
static func fmt_money(v: float) -> String:
	return fmt_short(v)


static func fmt_short(v: float) -> String:
	if absf(v) >= 1_000_000:
		var t := String.num(v / 1_000_000.0, 2)
		if "." in t:
			t = t.rstrip("0").trim_suffix(".")
		return "%s tr" % t
	if absf(v) < 1000:
		return "%d" % int(v)
	return "%dk" % int(v / 1000)


# ---------- Phiên (để F5 / mở lại game vẫn vào lại ván) ----------
func _save_session() -> void:
	var f := FileAccess.open(SESSION_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"settings": settings, "token": net.reconnection_token, "time": Time.get_unix_time_from_system()}))


func _load_session() -> void:
	if not FileAccess.file_exists(SESSION_FILE):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SESSION_FILE))
	if typeof(d) == TYPE_DICTIONARY:
		settings.merge(d.get("settings", {}), true)
		net.reconnection_token = str(d.get("token", ""))
		# token cũ hơn 60s thì không thử nữa
		if Time.get_unix_time_from_system() - float(d.get("time", 0)) > 60.0:
			net.reconnection_token = ""


func save_settings() -> void:
	_save_session()


func clear_session() -> void:
	net.reconnection_token = ""
	_save_session()
