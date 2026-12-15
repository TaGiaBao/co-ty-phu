## Chạy: Godot --headless --path client --script res://tests/net_test.gd
extends SceneTree

var net: ColyseusClient
var step := 0
var deadline := 0.0

func _initialize() -> void:
	net = ColyseusClient.new()
	root.add_child(net)
	net.endpoint = OS.get_environment("CTP_SERVER") if OS.get_environment("CTP_SERVER") != "" else "http://localhost:2567"
	net.joined.connect(func(rid, sid): print("JOINED ", rid, " ", sid); net.send("add_bot"); net.send("start_game", {"x": 1}))
	net.failed.connect(func(r): print("FAILED ", r); quit(1))
	net.message.connect(_on_msg)
	deadline = Time.get_ticks_msec() + 15000
	# kiểm tra msgpack khứ hồi
	var sample := {"a": 1, "b": -5, "c": "Tiếng Việt", "d": [1.5, true, null], "e": 70000, "f": -40000}
	var back = MsgPack.decode(MsgPack.encode(sample))[0]
	assert(back["c"] == "Tiếng Việt" and back["e"] == 70000 and back["f"] == -40000 and back["d"][0] == 1.5)
	print("MSGPACK OK")
	net.join_or_create("game", {"name": "Godot Test", "character": "GRAB", "code": "GDTEST%d" % randi()})

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > deadline:
		print("TIMEOUT step=", step)
		quit(1)
	return false

func _on_msg(type: String, data: Variant) -> void:
	if type == "snapshot":
		if step == 0 and data["phase"] == "AWAIT_ROLL" and data["currentTurn"] == net.session_id:
			step = 1
			print("SNAPSHOT players=", data["players"].size(), " items=", data["myItems"])
			net.send("roll_dice", {})
	elif type == "dice_result" and step == 1:
		step = 2
		print("DICE ", data["d1"], "-", data["d2"], " path=", data["pathTiles"])
		net.send("end_turn")
	elif type == "board":
		print("BOARD tiles=", data["tiles"].size(), " first=", data["tiles"][1]["name"])
	elif type == "action_result" and step == 2:
		print("END_TURN result ", data)
		print("PASS")
		net.leave()
		quit(0)
