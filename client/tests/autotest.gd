## Tự chơi để kiểm thử giao diện: chạy game với  -- --autotest=<thư_mục_ảnh>
extends Node

var out_dir := ""
var t := 0.0
## [thời điểm, tên ảnh, việc cần làm trước khi chụp]
var plan := [
	[0.8, "01_sanh", ""],
	[5.0, "02_phong_cho", ""],
	[13.0, "03_ban_co", ""],
	[17.0, "04_tai_san", "assets"],
	[19.0, "05_luat_choi", "rules"],
	[21.0, "06_nhat_ky", "log"],
	[23.0, "07_the_dat", "tile:39"],
	[25.0, "07b_dang_choi", "close"],
	[31.0, "08_dang_choi_2", ""],
	[39.0, "09_dang_choi_3", ""],
	[60.0, "17_dang_choi_4", ""],
	[85.0, "18_dang_choi_5", ""],
	[90.0, "26_toan_canh", "overview"],
	[92.0, "27_the_thong_tin_o", "tip"],
	[94.0, "23_the_co_hoi", "card_co_hoi"],
	[97.0, "24_the_khi_tuong", "card_khi_tuong"],
	[100.0, "21_banner", "banner"],
	[104.0, "22_xuc_xac", "dice"],
	[110.0, "19_ket", ""],
	[112.0, "20_ket_thuc_fx", "gameover"],
]
var step := 0
var started := false
var joined := false
var shots_done := {}
var busy := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			out_dir = a.substr(11)
	Game.snapshot_changed.connect(_on_snap)


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
	print("SHOT ", name)


func _main() -> Node:
	var s := get_tree().current_scene
	return s if s and s.has_method("_open_modal") else null


func _process(d: float) -> void:
	t += d
	if not joined and t > 1.0:
		joined = true
		Game.settings["name"] = "Tèo Grab"
		Game.net.join_or_create("game", {"name": "Tèo Grab", "character": "GRAB", "color": "#e11d74", "code": "AUTO%d" % randi()})
	if not started and t > 5.6 and Game.snap.get("phase") == "WAITING":
		started = true
		Game.net.send("add_bot"); Game.net.send("add_bot"); Game.net.send("add_bot")
		get_tree().create_timer(2.5).timeout.connect(func(): Game.net.send("start_game"))
	if step < plan.size() and t > plan[step][0] and not busy:
		busy = true
		var m := _main()
		var act: String = plan[step][2]
		if m and act == "close":
			m._close_modal()
		elif m and act.begins_with("card_"):
			var co := act == "card_co_hoi"
			m._show_card({"deckType": "CO_HOI" if co else "KHI_TUONG", "title": "Trúng Vietlott" if co else "Mưa ngập lụt",
				"memeText": "Đổi đời sau một đêm!" if co else "Nước ngập tới yên xe, đi chậm lại!",
				"cardId": "VIETLOTT" if co else "MUA_NGAP", "art": "card_vietlott" if co else "card_back_khi_tuong", "moneyDelta": 3000000 if co else 0,
				"desc": "Nhận 3 triệu" if co else "3 vòng: mọi người chỉ đi nửa số bước"})
			await get_tree().create_timer(1.3).timeout
		elif m and act == "overview":
			m.cam_target_w = 0.0
			m.cam_w = 0.0
			m.cam_release = -1.0
			m._close_modal()
			await get_tree().create_timer(0.05).timeout
		elif m and act == "tip":
			m.auto_key = ""
			var owned := 39
			for k in Game.snap.get("tiles", []).size():
				if Game.snap["tiles"][k].get("owner"):
					owned = k
			m._show_tile_tip(owned)
			Input.warp_mouse(Vector2(700, 420))
			await get_tree().create_timer(0.1).timeout
		elif m and act == "banner":
			m._banner("LANDMARK!", "Landmark 81", Color("#d97706"))
			await get_tree().create_timer(0.7).timeout
		elif m and act == "dice":
			m._throw_dice(3, 4, Game.my_id)
			await get_tree().create_timer(0.5).timeout
		elif m and act == "gameover":
			m._show_game_over(Game.snap)
			await get_tree().create_timer(1.0).timeout
		elif m and act != "":
			if m.card_popup and is_instance_valid(m.card_popup):
				m.card_popup.visible = false
			m._open_modal(act)
		await get_tree().process_frame
		await get_tree().process_frame
		_shot(plan[step][1])
		step += 1
		busy = false
		if step >= plan.size():
			get_tree().quit()


func _on_snap(s: Dictionary) -> void:
	if not Game.is_my_turn():
		return
	match s.get("phase"):
		"AWAIT_ROLL":
			if Game.me().get("inJail"):
				get_tree().create_timer(1.5).timeout.connect(func(): _shot("10_trong_tu"); Game.net.send("roll_dice", {}))
			elif Game.me().get("travelPending"):
				get_tree().create_timer(1.5).timeout.connect(func(): _shot("15_san_bay"); Game.net.send("travel", {"targetTile": 39}))
			else:
				get_tree().create_timer(0.8).timeout.connect(func(): Game.net.send("roll_dice", {}))
		"ACTION":
			var o = s.get("offer")
			if o is Dictionary:
				var kind: String = o.get("kind", "")
				var shot_name: String = {"BUY": "11_mua_dat", "UPGRADE": "13_xay_nha", "TAKEOVER": "14_mua_lai", "FREE_UPGRADE": "16_xay_mien_phi", "FESTIVAL_PICK": "25_san_van_dong"}.get(kind, "")
				var first := not shots_done.has(kind)
				shots_done[kind] = true
				get_tree().create_timer(2.0).timeout.connect(_answer_offer.bind(o, first, shot_name))
			else:
				get_tree().create_timer(1.5).timeout.connect(func(): Game.net.send("end_turn"))
		"LIQUIDATE":
			get_tree().create_timer(1.5).timeout.connect(func(): _shot("12_thanh_ly"); Game.net.send("declare_bankrupt"))


func _answer_offer(o: Dictionary, first: bool, shot_name: String) -> void:
	if first:
		_shot(shot_name)
	var kind: String = o.get("kind", "")
	if kind == "BUY":
		Game.net.send("property_action", {"action": "BUY", "level": 1})
	elif kind == "UPGRADE" and Game.me().get("money", 0) > 8000000:
		Game.net.send("property_action", {"action": "UPGRADE", "tileId": int(o["tile"])})
	else:
		Game.net.send("property_action", {"action": "SKIP_BUY"})
