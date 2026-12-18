## Cảnh chụp nhanh bàn cờ với dữ liệu giả (không cần server): --boardshot=<file.png>
extends Node

var out := ""
var weather := "NONE"  # --weather=SUONG_MU: xem thử lớp phủ thời tiết
var board_only := false  # --boardonly: ẩn giao diện, chỉ chụp bàn cờ (độ phân giải gấp đôi)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boardshot="):
			out = a.trim_prefix("--boardshot=")
		if a.begins_with("--weather="):
			weather = a.trim_prefix("--weather=")
		if a == "--boardonly":
			board_only = true
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://tests/board_fixture.json"))
	Game.board = d["tiles"]
	Game.rules = d["rules"]
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
	for k in 3:
		await get_tree().process_frame
	var cols := ["#22c55e", "#3b82f6", "#f59e0b", "#e11d74"]
	var chars := ["GRAB", "THO_NU", "ANH_NAM", "VAN_PHONG"]
	var players := []
	var pos := [0, 10, 20, 30]
	for k in 4:
		players.append({"id": "p%d" % k, "name": ["Tèo Grab", "Cô Tư", "Bác Ba", "Chú Bảy"][k], "character": chars[k], "color": cols[k],
			"money": 9000000 - k * 1500000, "tileIndex": pos[k], "isBot": k > 0, "connected": true, "itemCount": 1})
	var tiles := []
	var owners := {1: [0, 2], 3: [0, 1], 6: [1, 3], 9: [2, 4], 13: [3, 1], 16: [0, 0], 21: [1, 2], 26: [2, 3], 29: [3, 4], 34: [0, 1], 36: [1, 1], 4: [2, 1], 28: [3, 2], 39: [2, 4], 7: [3, 0], 17: [0, 1], 33: [1, 1], 5: [0, 1], 15: [2, 3]}
	for i in 40:
		var t := {"index": i, "level": 0, "mortgaged": false, "festival": 0}
		if owners.has(i):
			t["owner"] = "p%d" % owners[i][0]
			t["level"] = owners[i][1]
			t["rent"] = int(Game.board[i].get("rent", [0])[mini(owners[i][1], Game.board[i].get("rent", [0]).size() - 1)])
		tiles.append(t)
	tiles[26]["festival"] = 3
	var snap := {"phase": "AWAIT_ROLL", "currentTurn": "p0", "players": players, "tiles": tiles, "round": 4, "maxRounds": 30,
		"weather": {"type": weather, "rounds": 2}, "roomCode": "SHOT", "logs": [], "myItems": []}
	Game.my_id = "p0"
	Game.snap = snap
	Game.snapshot_changed.emit(snap)
	# --buybeach: xem thử hộp thoại mua bãi biển
	if "--buybeach" in OS.get_cmdline_user_args():
		tiles[7]["owner"] = null
		snap["phase"] = "ACTION"
		snap["offer"] = {"kind": "BUY", "tile": 7, "startLevel": 0, "cost": 2000000, "maxLevel": 1}
		await get_tree().process_frame
		Game.snapshot_changed.emit(snap)
	await get_tree().create_timer(1.6).timeout
	if board_only:
		var bv: Node = get_tree().root.find_children("*", "BoardView", true, false)[0]
		bv.set_process_unhandled_input(false)  # chuột rê qua không bật thẻ thông tin ô
		_hide_except(get_tree().current_scene, bv)
		get_window().size = Vector2i(2560, 1440)
		await get_tree().create_timer(0.5).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	print("SHOT ", out)
	get_tree().quit()


## Ẩn mọi nhánh không chứa bàn cờ (thẻ người chơi, nút, dây điện, lá rơi...)
func _hide_except(n: Node, keep: Node) -> void:
	for c in n.get_children():
		if c == keep:
			continue
		if c.is_ancestor_of(keep):
			_hide_except(c, keep)
		elif c is CanvasItem or c is CanvasLayer:
			c.visible = false
