## Sảnh: nhập tên, chọn nhân vật, đấu nhanh / phòng riêng bằng mã mời / vào lại ván cũ.
extends Control

var name_edit: LineEdit
var code_edit: LineEdit
var server_edit: LineEdit
var status: Label
var char_buttons := {}
var buttons: Array[Button] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Cảnh mặt phố: tường vôi, cửa cuốn, mái bạt, vỉa hè gạch đỏ, quán trà đá
	add_child(Street.Scene.new())

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var ps := UIKit.glass_style(Color("#fff6e0"), UIKit.VH_WOOD, 10, 5)
	ps.shadow_color = Color(0.15, 0.06, 0.0, 0.5)
	ps.shadow_offset = Vector2(0, 14)
	ps.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", ps)
	UIKit.glassify(panel, 0.0, 0.05)
	UIKit.add_screws(panel, 15.0, 5.0)
	center.add_child(panel)
	# khung bật lên khi vào sảnh
	panel.modulate.a = 0.0
	(func():
		await get_tree().process_frame
		panel.pivot_offset = panel.size * 0.5
		panel.scale = Vector2(0.9, 0.9)
		var tw := panel.create_tween().set_parallel(true)
		tw.tween_property(panel, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(panel, "modulate:a", 1.0, 0.25)).call()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	# Logo chữ trên ruy băng đỏ có vệt sáng quét
	var rib := PanelContainer.new()
	var rs := UIKit.glass_style(UIKit.VH_RED, Color("#ffd84a"), 6, 3)
	rs.content_margin_top = 0
	rs.content_margin_bottom = 4
	rib.add_theme_stylebox_override("panel", rs)
	UIKit.glassify(rib, 0.8, 0.12)
	UIKit.add_screws(rib, 10.0, 4.0)
	v.add_child(rib)
	var title := UIKit.label("CỜ TỶ PHÚ VIỆT NAM", 54, Color("#ffd84a"), false)
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_outline_color", Color("#6b0f0b"))
	title.add_theme_color_override("font_shadow_color", Color(0.25, 0.02, 0.0, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 4)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rib.add_child(title)
	var sub := UIKit.label("☕ Phiên bản trà đá vỉa hè • Kê ghế, gọi cốc trà, đổ xúc xắc!", 15, UIKit.VH_TEA, false)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	row.add_child(UIKit.label("Tên:", 16, Color("#292524"), false))
	name_edit = LineEdit.new()
	name_edit.custom_minimum_size = Vector2(260, 0)
	name_edit.max_length = 16
	name_edit.placeholder_text = "Tèo Grab"
	name_edit.text = Game.settings.get("name", "")
	_style_edit(name_edit)
	row.add_child(name_edit)

	v.add_child(UIKit.label("Chọn nhân vật:", 16, Color("#292524"), false))
	var chars := HBoxContainer.new()
	chars.add_theme_constant_override("separation", 10)
	chars.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(chars)
	for id in Game.CHARACTERS:
		var info: Dictionary = Game.CHARACTERS[id]
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(120, 170)
		b.icon = UIKit.tex(info["tex"])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.text = info["name"]
		b.add_theme_font_size_override("font_size", 13)
		var sn := UIKit.glass_style(Color("#fffaf0"), Color("#d8c7a4"), 10, 2)
		var sh := UIKit.glass_style(Color("#fff0b8"), UIKit.VH_TEA, 10, 3)
		var sp := UIKit.glass_style(Color("#ffe27a"), UIKit.VH_RED, 10, 4)
		sp.shadow_size = 12
		sp.shadow_color = Color(0.85, 0.2, 0.15, 0.5)
		sp.shadow_offset = Vector2.ZERO
		b.add_theme_stylebox_override("normal", sn)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_stylebox_override("pressed", sp)
		b.add_theme_stylebox_override("hover_pressed", sp)
		b.add_theme_font_override("font", UIKit.bold_font())
		UIKit.glassify(b, 0.0, 0.18)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(st, Color("#292524"))
		b.pressed.connect(_pick_char.bind(id))
		chars.add_child(b)
		char_buttons[id] = b
	_pick_char(Game.settings.get("character", "GRAB"))

	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 8)
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(crow)
	color_row = crow
	_build_colors()

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(actions)
	var quick := UIKit.button("☕ ĐẤU NHANH", UIKit.VH_GREEN, 20)
	quick.pressed.connect(func(): _join(""))
	actions.add_child(quick)
	var create := UIKit.button("🪑 KÊ BÀN RIÊNG", UIKit.VH_BLUE, 20)
	create.pressed.connect(_create_private)
	actions.add_child(create)
	buttons.append_array([quick, create])

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row2)
	row2.add_child(UIKit.label("Mã mời:", 16, Color("#292524"), false))
	code_edit = LineEdit.new()
	code_edit.custom_minimum_size = Vector2(140, 0)
	code_edit.max_length = 12
	code_edit.placeholder_text = "VD: PHO24"
	_style_edit(code_edit)
	row2.add_child(code_edit)
	var join_code := UIKit.button("VÀO PHÒNG", UIKit.VH_TEA, 16)
	join_code.pressed.connect(func():
		if code_edit.text.strip_edges() == "":
			status.text = "Nhập mã mời trước đã!"
			return
		_join(code_edit.text.strip_edges().to_upper()))
	row2.add_child(join_code)
	buttons.append(join_code)

	if Game.net.reconnection_token != "":
		var rejoin := UIKit.button("VÀO LẠI VÁN ĐANG CHƠI", Color("#7c3aed"), 16)
		rejoin.pressed.connect(_rejoin)
		v.add_child(rejoin)
		buttons.append(rejoin)

	# bật/tắt tiếng ở góc trên trái, không chiếm chỗ trong bảng
	var snd := Sound.toggle_row(12)
	snd.position = Vector2(14, 12)
	add_child(snd)

	var row3 := HBoxContainer.new()
	row3.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row3)
	row3.add_child(UIKit.label("Máy chủ:", 12, Color("#78716c"), false))
	server_edit = LineEdit.new()
	server_edit.custom_minimum_size = Vector2(260, 0)
	server_edit.text = Game.settings.get("endpoint", "http://localhost:2567")
	server_edit.add_theme_font_size_override("font_size", 12)
	_style_edit(server_edit)
	row3.add_child(server_edit)

	status = UIKit.label("", 15, UIKit.VH_RED, false)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(status)

	# lá bàng rơi lả tả trước mặt
	var leaves := Street.new()
	leaves.leaf_every = 1.6
	add_child(leaves)

	Game.net.joined.connect(_on_joined)
	Game.net.failed.connect(_on_failed)


func _decor() -> void:
	var items := [
		["res://assets/05_Environment_And_VFX/deco_pole.png", Vector2(60, 330), 0.9],
		["res://assets/05_Environment_And_VFX/deco_banh_mi.png", Vector2(150, 560), 0.9],
		["res://assets/05_Environment_And_VFX/deco_chairs.png", Vector2(1080, 590), 0.8],
		["res://assets/05_Environment_And_VFX/veh_bus.png", Vector2(1110, 300), 0.8],
		["res://assets/05_Environment_And_VFX/veh_grab.png", Vector2(1160, 450), 0.7],
		["res://assets/05_Environment_And_VFX/deco_sign.png", Vector2(170, 170), 0.7],
	]
	for d in items:
		var s := Sprite2D.new()
		s.texture = UIKit.tex(d[0])
		s.position = d[1]
		s.scale = Vector2.ONE * d[2]
		s.modulate = Color(1, 1, 1, 0.75)
		add_child(s)
		var tw := s.create_tween().set_loops()
		tw.tween_interval(randf() * 0.8)
		tw.tween_property(s, "position:y", s.position.y - 8, 1.6 + randf()).set_trans(Tween.TRANS_SINE)
		tw.tween_property(s, "position:y", s.position.y, 1.6 + randf()).set_trans(Tween.TRANS_SINE)


var color_row: HBoxContainer


func _build_colors() -> void:
	for c in color_row.get_children():
		c.queue_free()
	color_row.add_child(UIKit.label("Màu quân:", 16, Color("#292524"), false))
	for c in Game.COLORS:
		color_row.add_child(UIKit.color_swatch(c[0], c[1], Game.settings.get("color") == c[0], false, func():
			Game.settings["color"] = c[0]
			_build_colors()))
	color_row.add_child(UIKit.label("(nhân vật được trùng, màu thì không)", 12, Color("#78716c"), false))


func _pick_char(id: String) -> void:
	Game.settings["character"] = id
	for k in char_buttons:
		char_buttons[k].button_pressed = (k == id)
	var b: Button = char_buttons.get(id)
	if b and b.is_inside_tree() and b.size.x > 0:
		b.pivot_offset = b.size * 0.5
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.08, 1.08), 0.1)
		tw.tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _style_edit(e: LineEdit) -> void:
	var n := UIKit.glass_style(Color("#ffffff"), Color("#d8c7a4"), 8, 2)
	n.shadow_size = 0
	n.content_margin_left = 12
	n.content_margin_top = 6
	n.content_margin_bottom = 6
	var f := UIKit.glass_style(Color("#ffffff"), UIKit.VH_RED, 8, 3)
	f.shadow_size = 6
	f.shadow_color = Color(0.96, 0.62, 0.04, 0.35)
	f.shadow_offset = Vector2.ZERO
	f.content_margin_left = 12
	f.content_margin_top = 6
	f.content_margin_bottom = 6
	e.add_theme_stylebox_override("normal", n)
	e.add_theme_stylebox_override("focus", f)
	e.add_theme_color_override("font_color", Color("#292524"))
	e.add_theme_color_override("font_placeholder_color", Color("#a8a29e"))
	e.add_theme_color_override("caret_color", Color("#d97706"))


func _options(code: String) -> Dictionary:
	var n := name_edit.text.strip_edges()
	if n == "":
		n = "Người chơi %d" % (randi() % 900 + 100)
	Game.settings["name"] = n
	Game.settings["endpoint"] = server_edit.text.strip_edges().trim_suffix("/")
	Game.net.endpoint = Game.settings["endpoint"]
	Game.save_settings()
	return {"name": n, "character": Game.settings["character"], "color": Game.settings.get("color", ""), "code": code}


func _busy(on: bool, text := "") -> void:
	for b in buttons:
		b.disabled = on
	status.add_theme_color_override("font_color", UIKit.VH_TEA if on else UIKit.VH_RED)
	status.text = text


func _join(code: String) -> void:
	var opts := _options(code)
	_busy(true, "Đang ghép trận…")
	Game.net.join_or_create("game", opts)


func _create_private() -> void:
	const CH := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var code := ""
	for i in 5:
		code += CH[randi() % CH.length()]
	code_edit.text = code
	var opts := _options(code)
	_busy(true, "Đang tạo phòng %s…" % code)
	Game.net.create("game", opts)


func _rejoin() -> void:
	Game.net.endpoint = server_edit.text.strip_edges().trim_suffix("/")
	_busy(true, "Đang vào lại ván cũ…")
	Game.net.reconnect(Game.net.reconnection_token)


func _on_joined(_room: String, _sid: String) -> void:
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _on_failed(reason: String) -> void:
	_busy(false, reason)
	if reason.contains("reconnect") or reason.contains("expired"):
		Game.clear_session()
