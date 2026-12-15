## Client Colyseus 0.18 tối giản viết bằng GDScript thuần (không cần GDExtension).
## - Ghép trận qua HTTP: POST /matchmake/<method>/<room>
## - Kết nối WebSocket: ws://host/<processId>/<roomId>?sessionId=...
## - Giao thức nhị phân: JOIN_ROOM(10) → gửi ACK [10]; ROOM_DATA(13) = [13][type][msgpack]
## - Bỏ qua ROOM_STATE/PATCH (14/15): trạng thái game đọc từ message "snapshot".
## - Tự kết nối lại theo hàm mũ (tối đa 15 lần, 100ms → 5s), đệm tối đa 10 tin nhắn.
class_name ColyseusClient
extends Node

signal joined(room_id: String, session_id: String)
signal message(type: String, data: Variant)
signal reconnecting(attempt: int)
signal reconnected
signal left(code: int)
signal failed(reason: String)

const JOIN_ROOM := 10
const ERROR := 11
const LEAVE_ROOM := 12
const ROOM_DATA := 13
const PROTOCOL_CODE_MASK := 0x1F

const MAX_RETRIES := 15
const MIN_DELAY := 0.1
const MAX_DELAY := 5.0
const MAX_ENQUEUED := 10

var endpoint := "http://localhost:2567"
var room_id := ""
var session_id := ""
var room_name := ""
## Dạng "roomId:token" — lưu lại để kết nối lại sau khi tải lại game
var reconnection_token := ""

var _ws: WebSocketPeer
var _http: HTTPRequest
var _last_state := WebSocketPeer.STATE_CLOSED
var _joined := false
var _leaving := false
var _retry := 0
var _retry_timer := -1.0
var _enqueued: Array[PackedByteArray] = []


func _init() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 10.0
	add_child(_http)


func is_connected_to_room() -> bool:
	return _joined and _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN


# ================== Ghép trận ==================
func join_or_create(p_room: String, options: Dictionary) -> void:
	_matchmake("joinOrCreate", p_room, options)


func create(p_room: String, options: Dictionary) -> void:
	_matchmake("create", p_room, options)


## token dạng "roomId:reconnectionToken"
func reconnect(token: String) -> void:
	var parts := token.split(":")
	if parts.size() != 2:
		failed.emit("Mã kết nối lại không hợp lệ")
		return
	_matchmake("reconnect", parts[0], {"reconnectionToken": parts[1]}, parts[1])


func _matchmake(method: String, p_room: String, options: Dictionary, reconnect_secret := "") -> void:
	_leaving = false
	if not is_inside_tree():
		await ready
	room_name = p_room
	var url := "%s/matchmake/%s/%s" % [endpoint, method, p_room]
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()
	var err := _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(options))
	if err != OK:
		failed.emit("Không gửi được yêu cầu ghép trận (%d)" % err)
		return
	var res: Array = await _http.request_completed
	var result: int = res[0]
	var code: int = res[1]
	var body: PackedByteArray = res[3]
	if result != HTTPRequest.RESULT_SUCCESS:
		failed.emit("Không kết nối được máy chủ %s" % endpoint)
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if code >= 400 or typeof(data) != TYPE_DICTIONARY or data.has("error"):
		var msg := "Lỗi ghép trận (%d)" % code
		if typeof(data) == TYPE_DICTIONARY and data.has("error"):
			msg = str(data["error"])
		failed.emit(msg)
		return
	room_id = str(data.get("roomId", ""))
	session_id = str(data.get("sessionId", ""))
	var process_id := str(data.get("processId", ""))
	var public_address := str(data.get("publicAddress", ""))
	var ws_base := endpoint.replace("http://", "ws://").replace("https://", "wss://")
	if public_address != "":
		ws_base = ("wss://" if endpoint.begins_with("https") else "ws://") + public_address
	var query := "sessionId=%s" % session_id
	if reconnect_secret != "":
		query += "&reconnectionToken=%s" % reconnect_secret
	_open_socket("%s/%s/%s?%s" % [ws_base, process_id, room_id, query])


func _open_socket(url: String) -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	_joined = false
	var err := _ws.connect_to_url(url)
	if err != OK:
		failed.emit("Không mở được WebSocket (%d)" % err)
		return
	_last_state = WebSocketPeer.STATE_CONNECTING


# ================== Gửi ==================
func send(type: String, data: Variant = null) -> void:
	var buf := PackedByteArray([ROOM_DATA])
	buf.append_array(MsgPack.encode(type))
	if data != null:
		buf.append_array(MsgPack.encode(data))
	if is_connected_to_room():
		_ws.send(buf)
	elif _enqueued.size() < MAX_ENQUEUED:
		_enqueued.append(buf)


func leave() -> void:
	_leaving = true
	reconnection_token = ""
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send(PackedByteArray([LEAVE_ROOM]))
		_ws.close(4000, "consented")


# ================== Vòng lặp ==================
func _process(delta: float) -> void:
	if _retry_timer >= 0.0:
		_retry_timer -= delta
		if _retry_timer < 0.0:
			_retry_timer = -1.0
			_do_reconnect()
	if _ws == null:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		while _ws.get_available_packet_count() > 0:
			_handle(_ws.get_packet())
	if state == WebSocketPeer.STATE_CLOSED and _last_state != WebSocketPeer.STATE_CLOSED:
		_on_closed(_ws.get_close_code())
	_last_state = state


func _on_closed(code: int) -> void:
	var was_joined := _joined
	_joined = false
	_ws = null
	if _leaving or code == 4000:
		left.emit(code)
		return
	if not was_joined and _retry == 0:
		failed.emit("Kết nối bị từ chối (mã %d)" % code)
		return
	# Rớt mạng: tự động kết nối lại
	if reconnection_token != "" and _retry < MAX_RETRIES:
		_schedule_retry()
	else:
		left.emit(code)


func _schedule_retry() -> void:
	_retry += 1
	_retry_timer = minf(MAX_DELAY, MIN_DELAY * pow(2.0, _retry - 1))
	reconnecting.emit(_retry)


func _do_reconnect() -> void:
	var parts := reconnection_token.split(":")
	if parts.size() != 2:
		left.emit(-1)
		return
	# Thử lại qua HTTP; nếu lỗi thì lên lịch lần kế
	if not failed.is_connected(_on_retry_failed):
		failed.connect(_on_retry_failed, CONNECT_ONE_SHOT)
	reconnect(reconnection_token)


func _on_retry_failed(_reason: String) -> void:
	if _retry < MAX_RETRIES:
		_schedule_retry()
	else:
		left.emit(-1)


func _handle(buf: PackedByteArray) -> void:
	if buf.is_empty():
		return
	var code := buf[0] & PROTOCOL_CODE_MASK
	var off := 1
	if buf[0] & 0x20:  # ProtocolModifier.TIMED: [uint32][uint32]
		off += 8
	match code:
		JOIN_ROOM:
			var n1: int = buf[off]; off += 1
			var token := buf.slice(off, off + n1).get_string_from_utf8(); off += n1
			reconnection_token = "%s:%s" % [room_id, token]
			_ws.send(PackedByteArray([JOIN_ROOM]))  # ACK
			for m in _enqueued:
				_ws.send(m)
			_enqueued.clear()
			var was_retry := _retry > 0
			_joined = true
			_retry = 0
			if failed.is_connected(_on_retry_failed):
				failed.disconnect(_on_retry_failed)
			if was_retry:
				reconnected.emit()
			else:
				joined.emit(room_id, session_id)
		ERROR:
			var r := MsgPack.decode(buf, off)
			var r2 := MsgPack.decode(buf, r[1]) if r[1] < buf.size() else ["", 0]
			push_warning("Colyseus lỗi %s: %s" % [r[0], r2[0]])
			failed.emit(str(r2[0]))
		LEAVE_ROOM:
			leave()
		ROOM_DATA:
			var t := MsgPack.decode(buf, off)
			var payload = null
			if t[1] < buf.size():
				payload = MsgPack.decode(buf, t[1])[0]
			message.emit(str(t[0]), payload)
		_:
			pass  # ROOM_STATE / PATCH / PING: không dùng
