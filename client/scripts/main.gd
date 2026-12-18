## Màn chơi chính: bàn cờ lớn + 4 góc người chơi + khu điều khiển giữa bàn + hộp thoại.
## Mọi hành động gửi lên server; UI chỉ phản ánh snapshot/sự kiện.
extends Control

const PLAYER_COLORS := [Color("#f59e0b"), Color("#3b82f6"), Color("#22c55e"), Color("#e11d74")]
const ITEM_TEX := "res://assets/04_Items_And_Currency/item_%s.png"
const CARD_TEX := "res://assets/03_Cards_And_UI/%s.png"
const HOUSE_TEX := "res://assets/02_Dice_And_Board/house_lv%d.png"
## Biểu tượng cho thẻ không có tranh riêng
const CARD_ICONS := {
	"VE_QUE": "🏠", "DI_HO_GUOM": "🐢", "TANG_MU": "🎁", "SINH_NHAT": "🎂", "LUI_BA_BUOC": "👛", "SUA_NHA": "🔨",
	"LE_HOI": "🎉", "THIEN_THAN": "😇", "DU_LICH": "✈️", "MUA_NGAP": "🌧️", "TROI_DEP": "☀️", "BAO_TO": "🌪️",
	"NANG_NONG": "🔥", "GIO_MUA": "💨", "TRIEU_CUONG": "🌊", "MUA_THUAN": "🌾",
	"SUONG_MU": "🌁", "MUA_DA": "🧊", "SAM_SET": "⚡", "KET_XE_CA_NHAN": "🔧",
}
const WEATHER_ICONS := {"MUA_NGAP_LUT": "🌧", "KET_XE": "🚗", "NANG_NONG": "🔥", "SUONG_MU": "🌁", "MUA_THUAN": "🌾", "TRIEU_CUONG": "🌊"}
const LANDMARK_TEX := "res://assets/02_Dice_And_Board/house_tower.png"
## Bàn cờ vẽ theo tọa độ ảnh 2000×1125 → thu nhỏ cho vừa màn 1280×720
## Bàn cờ vẽ theo tọa độ ảnh 2000×1125 → thu nhỏ cho vừa màn 1280×720
const BOARD_OFFSET := Vector2(60, 40)
const BOARD_SCALE := 0.58
const CORNERS := [Vector2(10, 10), Vector2(1010, 10), Vector2(1010, 600), Vector2(10, 600)]
const CHALK_COLORS := {"PROPERTY": "#b9f6ca", "MONEY": "#ffe082", "CARD": "#f8bbd0", "JAIL": "#c5cae9", "ITEM": "#dcedc8", "WEATHER": "#b3e5fc", "SYSTEM": "#f5f5f0"}
const LOG_COLORS := {"PROPERTY": "#15803d", "MONEY": "#a16207", "CARD": "#be185d", "JAIL": "#4338ca", "ITEM": "#4d7c0f", "WEATHER": "#0369a1", "SYSTEM": "#44403c"}

# Màu giao diện sáng
const C_CARD := Color("#fffbeb")
const C_CARD_BORDER := Color("#b45309")
const C_INK := Color("#292524")
const C_MUTED := Color("#78716c")

var board_view: BoardView
var dice: DiceView
var weather_fx: WeatherFX
var top_info: Label
var hover_label: Label
var corner_panels: Array[Control] = []
var center_box: VBoxContainer
var center_panel: PanelContainer
var turn_title: Label
var center_hint: Label
var center_buttons: HBoxContainer
var items_box: HBoxContainer
var toast_box: VBoxContainer
var conn_banner: Label
var auto_layer: Control       # hộp thoại tự bật theo trạng thái (mua đất, tù, thanh lý, phòng chờ)
var modal_layer: Control      # hộp thoại người chơi mở (tài sản, nhật ký, luật, menu, ô đất)
var card_popup: Control
var game_over_shown := false

var player_colors := {}
var prev_money := {}
var pending_item := ""        # LO_COT / VE_XE_OM / TRAVEL / FREE_UPGRADE đang chờ chọn ô
var open_modal := ""          # "", "tile:<i>", "assets", "log", "rules", "menu"
var auto_key := ""
var board_built := false
var timer_bars: Array[ProgressBar] = []
# Camera: phóng to bám theo quân đang đi, rung màn hình khi có biến cố
var world: Node2D
var cam_w := 0.0              # mức "zoom vào" hiện tại 0..1
var cam_target_w := 0.0
var cam_focus := Vector2(640, 360)
var cam_target_focus := Vector2(640, 360)
var cam_release := -1.0       # đếm ngược trả camera về toàn cảnh
var shake := 0.0
const CAM_ZOOM := 1.32
var prev_snap: Dictionary = {}
var banner_free_at := 0.0
var tile_tip: PanelContainer      # thẻ thông tin ô khi rê chuột
var tip_box: VBoxContainer
var feed_box: VBoxContainer       # dòng tin sự kiện bên trái
var feed_last_id := -1
var street: Street
var auto_pending := false
var pending_moments: Array = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_layout()
	Game.snapshot_changed.connect(_on_snapshot)
	Game.event.connect(_on_event)
	Game.connection_state.connect(_on_conn)
	Game.net.left.connect(func(_c): if is_inside_tree(): _on_conn("Đã ngắt kết nối khỏi phòng"))
	Game.net.send("sync")


# ======================= Dựng giao diện =======================
func _light_overlay() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.z_index = 0  # nằm trên bàn cờ, dưới các khung giao diện
	var vg := Gradient.new()
	vg.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	vg.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.12, 0.08, 0.02, 0.28)])
	var vt := GradientTexture2D.new()
	vt.gradient = vg
	vt.fill = GradientTexture2D.FILL_RADIAL
	vt.fill_from = Vector2(0.5, 0.5)
	vt.fill_to = Vector2(1.05, 1.0)
	var vr := TextureRect.new()
	vr.texture = vt
	vr.set_anchors_preset(Control.PRESET_FULL_RECT)
	vr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vr)
	var sg := Gradient.new()
	sg.colors = PackedColorArray([Color(1, 0.92, 0.65, 0.22), Color(1, 0.92, 0.65, 0)])
	var stx := GradientTexture2D.new()
	stx.gradient = sg
	stx.fill = GradientTexture2D.FILL_RADIAL
	stx.fill_from = Vector2(0.5, 0.5)
	stx.fill_to = Vector2(1.0, 0.5)
	var sun := TextureRect.new()
	sun.texture = stx
	sun.size = Vector2(900, 700)
	sun.position = Vector2(-250, -300)
	sun.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sun)
	return root


func _build_layout() -> void:

	world = Node2D.new()
	# thu nhỏ bàn cờ bằng mipmap: chi tiết rõ, không răng cưa
	world.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(world)
	board_view = BoardView.new()
	board_view.position = BOARD_OFFSET
	board_view.scale = Vector2.ONE * BOARD_SCALE
	board_view.tile_clicked.connect(_on_tile_clicked)
	board_view.tile_hovered.connect(_on_tile_hovered)
	board_view.pawn_moving.connect(_on_pawn_moving)
	board_view.pawn_stopped.connect(_on_pawn_stopped)
	board_view.idle.connect(_on_board_idle)
	world.add_child(board_view)

	weather_fx = WeatherFX.new()
	weather_fx.z_index = 40
	add_child(weather_fx)

	# Ánh nắng ấm góc trên + viền tối nhẹ quanh màn hình (tập trung vào bàn cờ)
	add_child(_light_overlay())
	# Bóng nắng xuyên tán bàng + dây điện + lá rơi (không khí trà đá vỉa hè)
	var leaf_shade := ColorRect.new()
	leaf_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	leaf_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lsm := ShaderMaterial.new()
	lsm.shader = load("res://shaders/leaf_shade.gdshader")
	lsm.set_shader_parameter("strength", 0.08)
	lsm.set_shader_parameter("light", 0.05)
	leaf_shade.material = lsm
	add_child(leaf_shade)
	street = Street.new()
	street.default_wires(-6)
	add_child(street)

	# Dải thông tin trên cùng
	var top := PanelContainer.new()
	# Biển hiệu đỏ treo trên dây điện
	var tst := UIKit.glass_style(UIKit.VH_RED, Color("#ffd84a"), 6, 2)
	tst.content_margin_top = 3
	tst.content_margin_bottom = 4
	tst.content_margin_left = 22
	tst.content_margin_right = 22
	top.add_theme_stylebox_override("panel", tst)
	UIKit.glassify(top, 0.0, 0.1)
	top.draw.connect(func():
		for x in [26.0, top.size.x - 26.0]:
			top.draw_line(Vector2(x, -20), Vector2(x, 2), Color("#1a1a1c"), 2.0)
			top.draw_circle(Vector2(x, 2), 3.0, Color("#1a1a1c")))
	# đặt lệch phải để chừa chỗ cho tên Sân Vận Động Trống Đồng ở giữa phía trên
	top.position = Vector2(764, 10)
	top.custom_minimum_size = Vector2(262, 0)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	top.add_child(tv)
	top_info = UIKit.label("", 16, Color("#ffe27a"), false)
	top_info.add_theme_font_override("font", UIKit.sign_font())
	top_info.add_theme_constant_override("outline_size", 4)
	top_info.add_theme_color_override("font_outline_color", Color("#6b0f0b"))
	top_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_info.clip_text = true
	top_info.custom_minimum_size = Vector2(236, 0)
	top_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(top_info)
	hover_label = UIKit.label("", 12, Color("#fff4da"), false)
	hover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(hover_label)
	hover_label.visible = false  # thông tin ô đã có thẻ nổi theo chuột

	# 4 góc người chơi
	for i in 4:
		var c := Control.new()
		c.position = CORNERS[i]
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		corner_panels.append(c)

	# Khu điều khiển giữa bàn cờ
	center_panel = PanelContainer.new()
	var cps := UIKit.glass_style(Color(1, 0.96, 0.86, 0.93), UIKit.VH_WOOD, 10, 3)
	cps.set_content_margin_all(14)
	center_panel.add_theme_stylebox_override("panel", cps)
	UIKit.glassify(center_panel, 0.0, 0.06)
	UIKit.add_screws(center_panel, 8.0, 3.5)
	center_panel.position = Vector2(500, 262)
	center_panel.custom_minimum_size = Vector2(280, 0)
	center_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_panel)
	center_box = VBoxContainer.new()
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center_box.add_theme_constant_override("separation", 4)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_panel.add_child(center_box)
	turn_title = UIKit.label("", 22, C_INK, false)
	turn_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_box.add_child(turn_title)
	var dc := CenterContainer.new()
	dc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_child(dc)
	dice = DiceView.new()
	dc.add_child(dice)
	center_hint = UIKit.label("", 14, Color("#57534e"), false)
	center_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center_hint.custom_minimum_size = Vector2(264, 0)
	center_box.add_child(center_hint)
	center_buttons = HBoxContainer.new()
	center_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	center_buttons.add_theme_constant_override("separation", 8)
	center_box.add_child(center_buttons)

	# Thanh công cụ dưới cùng
	var tools := HBoxContainer.new()
	tools.position = Vector2(400, 676)
	tools.custom_minimum_size = Vector2(480, 0)
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_theme_constant_override("separation", 8)
	add_child(tools)
	for t in [["🏠 TÀI SẢN", "assets", UIKit.VH_GREEN], ["📜 NHẬT KÝ", "log", UIKit.VH_TEA], ["📖 LUẬT CHƠI", "rules", UIKit.VH_BLUE], ["☰ MENU", "menu", UIKit.VH_RED]]:
		var b := UIKit.button(t[0], t[2], 14)
		b.pressed.connect(_open_modal.bind(t[1]))
		tools.add_child(b)

	toast_box = VBoxContainer.new()
	toast_box.position = Vector2(440, 160)
	toast_box.custom_minimum_size = Vector2(400, 0)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.z_index = 80
	add_child(toast_box)

	conn_banner = UIKit.label("", 18, Color("#b91c1c"))
	conn_banner.position = Vector2(390, 560)
	conn_banner.custom_minimum_size = Vector2(500, 0)
	conn_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	conn_banner.z_index = 90
	add_child(conn_banner)

	# Dòng tin sự kiện (cột trái, giữa 2 thẻ người chơi)
	feed_box = VBoxContainer.new()
	feed_box.position = Vector2(8, 512)  # góc trái dưới, nằm ngoài mép bàn (chừa chỗ nhà tù phía trên)
	feed_box.custom_minimum_size = Vector2(262, 0)
	feed_box.add_theme_constant_override("separation", 5)
	feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(feed_box)

	# Thẻ thông tin ô (đi theo chuột)
	tile_tip = PanelContainer.new()
	var tts := UIKit.glass_style(Color("#fff6e0"), UIKit.VH_WOOD, 8, 2)
	tts.set_content_margin_all(10)
	tile_tip.add_theme_stylebox_override("panel", tts)
	UIKit.glassify(tile_tip, 0.0, 0.1)
	tile_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile_tip.z_index = 66
	tile_tip.visible = false
	tip_box = VBoxContainer.new()
	tip_box.add_theme_constant_override("separation", 1)
	tile_tip.add_child(tip_box)
	add_child(tile_tip)

	auto_layer = _full_layer(60)
	modal_layer = _full_layer(70)


func _full_layer(z: int) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.z_index = z
	add_child(c)
	return c


# ======================= Snapshot =======================
func _on_snapshot(s: Dictionary) -> void:
	if not board_built and not Game.board.is_empty():
		board_view.build(Game.board)
		board_built = true
	var players: Array = s.get("players", [])
	for i in players.size():
		var hex: String = players[i].get("color", "")
		player_colors[players[i]["id"]] = Color(hex) if hex != "" else PLAYER_COLORS[i % PLAYER_COLORS.size()]
	if board_built:
		board_view.apply_snapshot(s, player_colors)
	if not prev_snap.is_empty():
		if board_built and not board_view.is_idle():
			pending_moments.append([prev_snap, s])  # đợi quân đi tới nơi mới báo
		else:
			_detect_moments(prev_snap, s)
	prev_snap = s.duplicate(true)
	_refresh_corners(players, s)
	_refresh_feed(s)
	_refresh_top(s)
	_refresh_center(s)
	# Hộp thoại mua/xây/mua lại/tù… chỉ hiện khi quân đã đi tới ô
	if board_built and s.get("phase") != "WAITING" and not board_view.is_idle():
		auto_pending = true
		for c in auto_layer.get_children():
			c.queue_free()
		auto_key = ""
	else:
		auto_pending = false
		_refresh_auto(s)
	weather_fx.set_weather(s.get("weather", {}).get("type", "NONE"))
	if open_modal != "" and open_modal != "rules" and open_modal != "menu":
		_open_modal(open_modal)
	if s.get("phase") == "GAME_OVER" and not game_over_shown:
		game_over_shown = true
		_show_game_over(s)


func _refresh_top(s: Dictionary) -> void:
	var w: Dictionary = s.get("weather", {})
	var wname: String = Game.weather_names.get(w.get("type", "NONE"), "Trời đẹp")
	var wtxt := "☀ " + wname if w.get("type", "NONE") == "NONE" else "%s %s · %d vòng" % [WEATHER_ICONS.get(w.get("type"), "🌧"), wname, int(w.get("rounds", 0))]
	var code: String = s.get("roomCode", "")
	# 2 dòng gọn trong khung cố định (không tràn sang thẻ người chơi)
	top_info.text = "☕ Vòng %d/%d%s\n%s" % [int(s.get("round", 1)), int(s.get("maxRounds", 0)), ("  •  Phòng " + code) if code != "" else "", wtxt]


# ---------- 4 góc người chơi ----------
func _refresh_corners(players: Array, s: Dictionary) -> void:
	timer_bars.clear()
	var losers: Array = []
	var gainers: Array = []
	for i in 4:
		var c := corner_panels[i]
		for ch in c.get_children():
			ch.queue_free()
		c.position = CORNERS[i]
		if i >= 2 and i < players.size() and players[i]["id"] == Game.my_id:
			c.position.y -= 40
		if i >= players.size():
			continue
		var p: Dictionary = players[i]
		var id: String = p["id"]
		var col: Color = player_colors.get(id, Color.WHITE)
		var current: bool = s.get("currentTurn") == id and s.get("phase") not in ["WAITING", "GAME_OVER"]
		var panel := PanelContainer.new()
		var st := UIKit.glass_style(Color("#fff6e0") if not current else Color("#fff0b8"), col, 10, 4 if current else 3)
		st.border_width_left = 10
		st.content_margin_left = 12
		st.content_margin_top = 6
		st.content_margin_bottom = 6
		panel.add_theme_stylebox_override("panel", st)
		UIKit.glassify(panel, 0.0, 0.08)
		UIKit.add_screws(panel, 7.0, 3.0)
		panel.custom_minimum_size = Vector2(262, 0)
		c.add_child(panel)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		panel.add_child(h)
		h.add_child(_avatar_circle(p, col, 68))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		var name_txt: String = p["name"] + (" (Bạn)" if id == Game.my_id else "")
		v.add_child(UIKit.label(name_txt, 15, col.darkened(0.4), false))
		var money := UIKit.label("", 22, Color("#15803d") if p["money"] >= 0 else Color("#b91c1c"), false)
		money.add_theme_constant_override("outline_size", 4)
		money.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
		v.add_child(money)
		var old_money: float = prev_money.get(id, p["money"])
		if old_money != p["money"]:
			# số tiền chạy dần tới giá trị mới
			var tw_m := money.create_tween()
			tw_m.tween_method(func(x: float): money.text = "💰 " + Game.fmt_money(x), old_money, float(p["money"]), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		else:
			money.text = "💰 " + Game.fmt_money(p["money"])
		var tags: Array[String] = ["🏠 %d ô" % _owned_count(id, s), "🎒 %d" % int(p.get("itemCount", 0)), "🔁 %d" % int(p.get("lap", 1))]
		if p.get("isBankrupt"): tags = ["💀 Phá sản"]
		if p.get("inJail"): tags.append("⛓ Ngồi tù")
		if p.get("isBot"): tags.append("🤖 Bot")
		elif p.get("isAutoPilot"): tags.append("🤖 Đánh thay")
		elif not p.get("connected", true): tags.append("📶 Rớt mạng")
		if p.get("skipTurns", 0) > 0: tags.append("🚦 Mất lượt")
		v.add_child(UIKit.label("  ".join(tags), 12, C_MUTED, false))
		if current:
			var badge := UIKit.label("▶ ĐANG ĐI", 12, Color.WHITE, false)
			var bp := PanelContainer.new()
			badge.add_theme_color_override("font_color", Color("#ffe27a"))
			var bst := UIKit.glass_style(UIKit.VH_RED, Color("#ffd84a"), 4, 1)
			bst.set_content_margin_all(2)
			bst.content_margin_left = 8
			bst.content_margin_right = 8
			bst.shadow_size = 3
			bp.add_theme_stylebox_override("panel", bst)
			bp.add_child(badge)
			# thẻ ở hàng trên: nhãn treo dưới đáy thẻ (không bị mép màn hình cắt)
			var by: float = 76.0 if i < 2 else -12.0
			bp.position = Vector2(176, by)
			bp.z_index = 2
			c.add_child(bp)
			var btw := bp.create_tween().set_loops()
			btw.tween_property(bp, "position:y", by - 4.0, 0.45).set_trans(Tween.TRANS_SINE)
			btw.tween_property(bp, "position:y", by, 0.45).set_trans(Tween.TRANS_SINE)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 6)
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.visible = current
		var fill := StyleBoxFlat.new()
		fill.bg_color = UIKit.VH_TEA
		fill.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("fill", fill)
		var bgb := StyleBoxFlat.new()
		bgb.bg_color = Color(0.4, 0.25, 0.1, 0.18)
		bgb.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("background", bgb)
		v.add_child(bar)
		if current:
			timer_bars.append(bar)
		if id == Game.my_id and not p.get("isBankrupt"):
			items_box = HBoxContainer.new()
			items_box.add_theme_constant_override("separation", 3)
			v.add_child(items_box)
			_refresh_items(s.get("myItems", []))
		if p.get("isBankrupt"):
			panel.modulate = Color(1, 1, 1, 0.45)
		if prev_money.has(id) and prev_money[id] != p["money"]:
			var delta: float = p["money"] - prev_money[id]
			_float_money(c, delta)
			# tiền của mình vào/ra (mua đất, xây nhà đã có tiếng riêng)
			if id == Game.my_id and not (Sound.recent("buy") or Sound.recent("build")):
				Sound.play("gain" if delta > 0 else "loss")
			(gainers if delta > 0 else losers).append([c.position + Vector2(130, 50), absf(delta)])
		prev_money[id] = p["money"]
		if current:
			# Khung người đang tới lượt: viền sáng nhịp nhàng
			st.shadow_color = Color(col, 0.75)
			st.shadow_offset = Vector2.ZERO
			var gtw := panel.create_tween().set_loops()
			gtw.tween_property(st, "shadow_size", 22, 0.7).set_trans(Tween.TRANS_SINE)
			gtw.tween_property(st, "shadow_size", 8, 0.7).set_trans(Tween.TRANS_SINE)
	# Tiền bay từ người trả sang người nhận (cùng số tiền trong cùng một lần cập nhật)
	for g in gainers:
		for l in losers:
			if absf(g[1] - l[1]) < 1.0:
				FX.coins(self, l[0], g[0], clampi(int(g[1] / 400000.0) + 4, 4, 12))
				losers.erase(l)
				break


func _owned_count(id: String, s: Dictionary) -> int:
	var n := 0
	for t in s.get("tiles", []):
		if t.get("owner") == id:
			n += 1
	return n


func _float_money(anchor: Control, delta: float) -> void:
	var l := UIKit.label(("+" if delta > 0 else "") + Game.fmt_short(delta), 22, Color("#16a34a") if delta > 0 else Color("#dc2626"))
	l.z_index = 90
	add_child(l)
	l.position = anchor.position + Vector2(190, 30)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 34, 1.3)
	tw.tween_property(l, "modulate:a", 0.0, 1.3).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


# ---------- Khu điều khiển giữa bàn ----------
func _refresh_center(s: Dictionary) -> void:
	var phase: String = s.get("phase", "")
	var my := Game.is_my_turn()
	var me := Game.me()
	var cur := Game.player(s.get("currentTurn", ""))
	center_panel.visible = phase not in ["WAITING"]
	# quân còn đang đi thì chưa hiện nút hành động (hiện lại khi quân dừng)
	center_buttons.visible = not (board_built and not board_view.is_idle())
	for c in center_buttons.get_children():
		c.queue_free()
	turn_title.text = ""
	center_hint.text = ""
	if phase == "GAME_OVER":
		turn_title.text = "Ván đấu kết thúc"
		return
	turn_title.text = "Lượt của BẠN" if my else "Lượt của %s" % cur.get("name", "")
	turn_title.add_theme_color_override("font_color", player_colors.get(cur.get("id", ""), C_INK).darkened(0.3))
	match phase:
		"AWAIT_ROLL":
			if my and not me.get("inJail", false):
				center_hint.text = "Bấm để tung xúc xắc"
				if me.get("travelPending", false):
					center_hint.text = "Vé máy bay: chọn ô bất kỳ để bay tới, hoặc tung xúc xắc"
					_center_btn("✈  BAY TỚI Ô…", Color("#0284c7"), 22, func(): _start_pick("TRAVEL"))
				_center_btn("🎲  ĐỔ XÚC XẮC", Color("#dc2626"), 26, func(): Game.net.send("roll_dice", {}))
			elif not my:
				center_hint.text = "%s đang tung xúc xắc…" % cur.get("name", "")
		"ACTION":
			var offer = s.get("offer")
			if my and offer is Dictionary and offer.get("kind") == "FESTIVAL_PICK":
				center_hint.text = "Sân Vận Động Trống Đồng: chọn thành phố của bạn để tổ chức lễ hội"
				_center_btn("🎉 CHỌN THÀNH PHỐ", Color("#c026d3"), 24, func(): _start_pick("FESTIVAL"))
				_center_btn("✖ BỎ QUA", Color("#78716c"), 16, func(): Game.net.send("property_action", {"action": "SKIP_BUY"}))
			elif my and offer is Dictionary and offer.get("kind") == "FREE_UPGRADE":
				center_hint.text = "Xuất Phát: chọn một ô đất của bạn để xây miễn phí 1 cấp"
				_center_btn("🏗 CHỌN Ô XÂY MIỄN PHÍ", Color("#2563eb"), 18, func(): _start_pick("FREE_UPGRADE"))
				_center_btn("✖ BỎ QUA", Color("#78716c"), 16, func(): Game.net.send("property_action", {"action": "SKIP_BUY"}))
			elif my and not (offer is Dictionary):
				var again: bool = s.get("canRollAgain", false) and not me.get("inJail", false)
				_center_btn("🎲 TUNG TIẾP" if again else "➜ KẾT THÚC LƯỢT", Color("#16a34a"), 20, func(): Game.net.send("end_turn"))
				center_hint.text = "Chỉ xây nhà được trên ô vừa dừng chân"
			elif not my:
				center_hint.text = "%s đang suy nghĩ…" % cur.get("name", "")
		"LIQUIDATE":
			if not my:
				center_hint.text = "%s đang thanh lý tài sản để trả nợ…" % cur.get("name", "")
	if pending_item == "TRAVEL":
		center_hint.text = "✈ Chọn ô muốn bay tới (chuột phải để hủy)"
	elif pending_item == "FESTIVAL":
		center_hint.text = "🎉 Bấm vào thành phố của bạn để tổ chức lễ hội (chuột phải để hủy)"
	elif pending_item == "FREE_UPGRADE":
		center_hint.text = "🏗 Chọn ô đất của bạn để xây miễn phí (chuột phải để hủy)"
	elif pending_item != "":
		center_hint.text = "Chọn một ô trên bàn cờ để dùng %s (chuột phải để hủy)" % Game.items.get(pending_item, {}).get("name", pending_item)


func _start_pick(kind: String) -> void:
	pending_item = kind
	_close_modal()
	_refresh_center(Game.snap)


func _center_btn(text: String, color: Color, size: int, cb: Callable) -> void:
	var primary := size >= 24
	var b := UIKit.button(text, color, size, primary)
	b.custom_minimum_size = Vector2(0, 58 if primary else 46)
	b.pressed.connect(cb)
	center_buttons.add_child(b)
	if primary:
		_pulse(b)


## Nhịp đập mời bấm cho nút chính
func _pulse(b: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(b):
		return
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween().set_loops()
	tw.tween_property(b, "scale", Vector2(1.06, 1.06), 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)


func _can_upgrade(i: int) -> bool:
	if i < 0 or i >= Game.board.size():
		return false
	var d: Dictionary = Game.board[i]
	var tiles: Array = Game.snap.get("tiles", [])
	if d.get("kind") not in ["PROPERTY", "BEACH"] or i >= tiles.size():
		return false
	var t: Dictionary = tiles[i]
	var offer = Game.snap.get("offer")
	if t.get("owner") != Game.my_id or not (offer is Dictionary) or offer.get("kind") != "UPGRADE" or int(offer.get("tile", -1)) != i:
		return false
	return int(t.get("level", 0)) < int(offer.get("maxLevel", 3)) and Game.me().get("money", 0) >= offer.get("cost", 0)


func _refresh_items(my_items: Array) -> void:
	if items_box == null or not is_instance_valid(items_box):
		return
	for c in items_box.get_children():
		c.queue_free()
	for id in my_items:
		var meta: Dictionary = Game.items.get(id, {"name": id, "desc": "", "usage": "active"})
		var b := Button.new()
		b.icon = UIKit.tex(ITEM_TEX % String(id).to_lower())
		if b.icon == null:
			b.text = "😇" if id == "THIEN_THAN" else "?"
		b.expand_icon = true
		b.custom_minimum_size = Vector2(32, 34)
		b.focus_mode = Control.FOCUS_NONE
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		b.tooltip_text = "%s\n%s%s" % [meta["name"], meta["desc"], "\n(Nhấn để dùng)" if meta.get("usage") == "active" else "\n(Tự kích hoạt khi bị phạt)"]
		var n := UIKit.panel_style(Color("#ecfccb"), Color("#65a30d"), 2)
		n.set_corner_radius_all(8)
		b.add_theme_stylebox_override("normal", n)
		var hv := UIKit.panel_style(Color("#d9f99d"), Color("#3f6212"), 2)
		hv.set_corner_radius_all(8)
		b.add_theme_stylebox_override("hover", hv)
		b.pressed.connect(_use_item.bind(String(id)))
		items_box.add_child(b)


# ======================= Hộp thoại tự bật =======================
func _refresh_auto(s: Dictionary) -> void:
	var phase: String = s.get("phase", "")
	var my := Game.is_my_turn()
	var me := Game.me()
	var key := ""
	if phase == "WAITING":
		key = "waiting"
	elif my and phase == "ACTION" and s.get("offer") is Dictionary and s["offer"].get("kind") not in ["FREE_UPGRADE", "FESTIVAL_PICK"]:
		var o: Dictionary = s["offer"]
		var lv := int(s.get("tiles", [])[int(o["tile"])].get("level", 0))
		key = "%s:%d:%d" % [String(o["kind"]).to_lower(), int(o["tile"]), lv]
	elif my and phase == "AWAIT_ROLL" and me.get("inJail", false):
		key = "jail"
	elif my and phase == "LIQUIDATE":
		key = "liquidate"
	auto_key = key
	for c in auto_layer.get_children():
		c.queue_free()
	match key.get_slice(":", 0):
		"waiting": _dialog_waiting(s)
		"buy": _dialog_buy(int(s["offer"]["tile"]))
		"upgrade": _dialog_upgrade(s["offer"])
		"takeover": _dialog_takeover(s["offer"])
		"jail": _dialog_jail(me)
		"liquidate": _dialog_liquidate(s, me)


## Khung hộp thoại: lớp mờ + thẻ ở giữa. Trả về VBox nội dung.
func _dialog(layer: Control, title: String, accent: Color, width := 420, dim := true) -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP if dim else Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	if dim:
		var shade := ColorRect.new()
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/backdrop_blur.gdshader")
		mat.set_shader_parameter("amount", 0.0)
		shade.material = mat
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(shade)
		shade.create_tween().tween_method(func(x: float): mat.set_shader_parameter("amount", x), 0.0, 1.0, 0.22)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cc)
	var panel := PanelContainer.new()
	var st := UIKit.glass_style(Color("#fff6e0"), accent.darkened(0.15), 10, 5)
	st.shadow_size = 2
	st.shadow_color = Color(0.1, 0.04, 0.0, 0.5)
	st.shadow_offset = Vector2(0, 12)
	st.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", st)
	UIKit.glassify(panel, 0.0, 0.05)
	UIKit.add_screws(panel, 14.0, 4.5)
	panel.custom_minimum_size = Vector2(width, 0)
	cc.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	if title != "":
		# ruy băng tiêu đề màu nhấn, có vệt sáng quét
		var rib := PanelContainer.new()
		# biển hiệu kẻ tay: nền màu nhấn, viền vàng, chữ kem đậm
		var rst := UIKit.glass_style(accent, Color("#ffd84a"), 6, 2)
		rst.content_margin_top = 2
		rst.content_margin_bottom = 4
		rib.add_theme_stylebox_override("panel", rst)
		UIKit.glassify(rib, 0.5, 0.12)
		var t := UIKit.label(title, 30, Color("#fff7d6"), false)
		t.add_theme_constant_override("outline_size", 8)
		t.add_theme_color_override("font_outline_color", accent.darkened(0.6))
		t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
		t.add_theme_constant_override("shadow_offset_y", 3)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rib.add_child(t)
		v.add_child(rib)
	# bật lên có độ nảy
	if dim:
		_pop_in(panel)
	return v


## Hộp thoại bật lên có độ nảy (chờ 1 khung hình để container tính xong kích thước)
func _pop_in(panel: Control) -> void:
	panel.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(panel):
		return
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.82, 0.82)
	var tw := panel.create_tween().set_parallel(true)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)


func _row(parent: Control, center := true) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	if center:
		h.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(h)
	return h


func _ink(text: String, size := 15, color := C_INK, center := false) -> Label:
	var l := UIKit.label(text, size, color, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _deadline_bar(parent: Control) -> void:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 8)
	bar.show_percentage = false
	bar.max_value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#f59e0b")
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	timer_bars.append(bar)


## Thẻ đất: dải màu cụm, giá, bảng tiền thuê theo cấp nhà
func _property_card(i: int, parent: Control) -> void:
	var d: Dictionary = Game.board[i]
	var tiles: Array = Game.snap.get("tiles", [])
	var t: Dictionary = tiles[i] if i < tiles.size() else {}
	var band := PanelContainer.new()
	var color: Color = BoardView.GROUP_COLOR.get(d.get("group", ""), Color("#a8a29e"))
	var bs := UIKit.panel_style(color, color.darkened(0.4), 2)
	bs.set_corner_radius_all(6)
	band.add_theme_stylebox_override("panel", bs)
	parent.add_child(band)
	var name := UIKit.label(d["name"], 22, Color.WHITE)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	band.add_child(name)
	var kind: String = d.get("kind", "")
	if d.has("price"):
		parent.add_child(_ink("Giá mua: " + Game.fmt_money(d["price"]), 17, C_INK, true))
	if kind == "PROPERTY":
		var rent: Array = d["rent"]
		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 10)
		parent.add_child(grid)
		var level := int(t.get("level", 0))
		for lv in rent.size():
			var icon := TextureRect.new()
			icon.custom_minimum_size = Vector2(30, 26)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if lv > 3:
				icon.texture = UIKit.tex(LANDMARK_TEX)
			elif lv > 0:
				icon.texture = UIKit.tex(HOUSE_TEX % lv)
			grid.add_child(icon)
			var nm: String = Game.level_names[lv] if lv < Game.level_names.size() else str(lv)

			var nl := UIKit.label(("▶ " if t.get("owner") and level == lv else "") + nm, 14, C_INK, false)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(nl)
			var rl := UIKit.label(Game.fmt_money(rent[lv]), 14, Color("#15803d"), false)
			rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(rl)
		parent.add_child(_ink("Đủ cụm màu: thuê ×2  •  Lễ Hội: thuê ×3 → ×20", 13, Color("#15803d"), true))
		parent.add_child(_ink("Xây mỗi nhà: %s  •  Landmark: %s  •  Thế chấp: %s" % [Game.fmt_short(d["buildCost"]), Game.fmt_short(d["buildCost"] * Game.rules.get("landmarkCostMult", 2)), Game.fmt_short(d["price"] * 0.5)], 13, C_MUTED, true))
	elif kind == "BEACH":
		var rb: Array = d["rent"]
		parent.add_child(_ink("🚩 Cắm cờ: thuê %s   •   🏖 Cắm ô dù: thuê %s\nMỗi bãi biển có thêm: thuê ×2 (đủ 4 bãi là THẮNG LUÔN)." % [Game.fmt_short(rb[0]), Game.fmt_short(rb[mini(1, rb.size() - 1)])], 14, C_INK, true))
		if t.get("owner"):
			parent.add_child(_ink("▶ Đang: " + _level_name(i, int(t.get("level", 0))), 14, Color("#0369a1"), true))
	elif kind == "TAX":
		if d.has("taxRate"):
			parent.add_child(_ink("Nộp %d%% tổng tài sản (tối thiểu %s)" % [int(d["taxRate"] * 100), Game.fmt_short(d["tax"])], 16, Color("#b91c1c"), true))
		else:
			parent.add_child(_ink("Nộp ngay: " + Game.fmt_money(d["tax"]), 16, Color("#b91c1c"), true))
	else:
		var desc := {"GO": "Đi qua nhận lương %s. Dừng đúng ô: xây miễn phí 1 cấp nhà trên đất bất kỳ của bạn." % Game.fmt_short(Game.rules.get("goSalary", 2000000)),
			"TRAVEL": "Dừng ở đây: lượt sau được bay tới bất kỳ ô nào (qua Xuất Phát vẫn nhận lương).",
			"STADIUM": "Dừng ở đây: chọn một thành phố của bạn tổ chức lễ hội. Tổ chức lại cùng thành phố: tiền thuê ×3 → ×4 → ×6 → ×10 → ×20.",
			"JAIL": "Thăm tù hoặc ngồi tù. Ra tù: tung đôi, nộp phạt %s hoặc dùng chìa khóa." % Game.fmt_short(Game.rules.get("bail", 500000)),
			"GO_TO_JAIL": "Gặp CSGT: vào thẳng Nhà Tù (Mũ bảo hiểm giúp thoát).",
			"FREE": "Nghỉ chân ngắm máy bay, không mất gì.",
			"CO_HOI": "Rút một thẻ Cơ Hội hoặc thẻ Khí Tượng.", "KHI_TUONG": "Rút một thẻ Khí Tượng."}
		parent.add_child(_ink(desc.get(kind, ""), 14, C_INK, true))
	var oid = t.get("owner")
	if oid != null and oid != "":
		var owner_txt: String = "Chủ đất: " + str(Game.player(oid).get("name", "?"))
		if t.get("mortgaged"):
			owner_txt += " (đang thế chấp)"
		parent.add_child(_ink(owner_txt, 14, player_colors.get(oid, C_INK).darkened(0.3), true))
	if int(t.get("festival", 0)) > 0:
		parent.add_child(_ink("🎉 Đang tổ chức Lễ Hội: tiền thuê ×%d" % int(t["festival"]), 15, Color("#be185d"), true))
	if oid != null and oid != "" and oid != Game.my_id and d.has("price") and int(t.get("level", 0)) < 4:
		parent.add_child(_ink("Giá mua lại: " + Game.fmt_short(_invested(i, int(t.get("level", 0))) * Game.rules.get("takeoverRate", 2)), 13, C_MUTED, true))
	elif int(t.get("level", 0)) >= 4:
		parent.add_child(_ink("🏛 LANDMARK — không thể bị mua lại", 13, Color("#b45309"), true))
	if t.get("hasBarrier"):
		parent.add_child(_ink("🚧 Đang có Lô cốt chắn đường", 13, Color("#b45309"), true))
	if int(t.get("marketRounds", 0)) > 0:
		parent.add_child(_ink("🥖 Chợ vỉa hè: đi qua nộp phí (còn %d vòng)" % int(t["marketRounds"]), 13, Color("#b45309"), true))


func _dialog_buy(i: int) -> void:
	var d: Dictionary = Game.board[i]
	var beach: bool = d.get("kind") == "BEACH"
	var v := _dialog(auto_layer, "🏖 MUA BÃI BIỂN?" if beach else "MUA ĐẤT?", Color("#0284c7") if beach else Color("#16a34a"), 520 if d.get("kind") == "PROPERTY" else 420)
	_property_card(i, v)
	var money: float = Game.me().get("money", 0)
	var price: float = d.get("price", 0)
	if d.get("kind") == "PROPERTY":
		# chọn luôn loại nhà xây kèm (giống Cờ Tỷ Phú ZingPlay)
		v.add_child(_ink("Chọn nhà xây kèm (Lv3 xây được từ vòng sau):", 15, C_INK, true))
		_house_picker(v, i, 0, 2, price, true, Color("#16a34a"), func(level: int):
			Game.net.send("property_action", {"action": "BUY", "level": level}))
	elif beach:
		# lần đầu chỉ cắm cờ; ô dù để lần sau dừng lại
		v.add_child(_ink("Lần đầu chỉ cắm cờ. Lần sau dừng lại đây sẽ được cắm ô dù.", 14, Color("#0369a1"), true))
		_house_picker(v, i, 0, 0, price, true, Color("#0284c7"), func(level: int):
			Game.net.send("property_action", {"action": "BUY", "level": level}))
	else:
		v.add_child(_ink("Tiền mặt sau khi mua: " + Game.fmt_money(money - price), 14, C_MUTED if money >= price else Color("#b91c1c"), true))
		_deadline_bar(v)
		var h := _row(v)
		var buy := UIKit.button("✔ MUA (%s)" % Game.fmt_short(price), Color("#16a34a"), 18)
		buy.disabled = money < price
		buy.pressed.connect(func(): Game.net.send("property_action", {"action": "BUY"}))
		h.add_child(buy)
		var skip := UIKit.button("✖ BỎ QUA", Color("#78716c"), 18)
		skip.pressed.connect(func(): Game.net.send("property_action", {"action": "SKIP_BUY"}))
		h.add_child(skip)


## Tên cấp của ô: nhà (thành phố) hoặc cờ / ô dù (bãi biển)
func _level_name(i: int, lv: int) -> String:
	var names: Array = Game.beach_level_names if Game.board[i].get("kind") == "BEACH" else Game.level_names
	return str(names[lv]) if lv < names.size() else ""


func _level_cost(i: int, lv: int) -> float:
	var b: float = Game.board[i].get("buildCost", 0)
	return b * (Game.rules.get("landmarkCostMult", 2) if lv > 3 else 1)


## Hàng thẻ chọn loại nhà: mỗi thẻ có hình nhà (màu của bạn), tên, tổng tiền. Bấm thẻ để chọn, bấm nút để xác nhận.
func _house_picker(v: VBoxContainer, i: int, from_level: int, max_level: int, base_cost: float, land_option: bool, accent: Color, on_confirm: Callable) -> void:
	var money: float = Game.me().get("money", 0)
	var beach: bool = Game.board[i].get("kind") == "BEACH"
	var hex: String = String(Game.me().get("color", "")).trim_prefix("#").to_lower()
	var row := _row(v)
	row.add_theme_constant_override("separation", 8)
	var options: Array = []
	if land_option:
		options.append(from_level)
	for lv in range(from_level + 1, max_level + 1):
		options.append(lv)
	var state := {"sel": -1, "cards": {}}
	var confirm := UIKit.button("", accent, 18, true)
	var total_of := func(lv: int) -> float:
		var t := base_cost
		for k in range(from_level + 1, lv + 1):
			t += _level_cost(i, k)
		return t
	var select := func(lv: int):
		state["sel"] = lv
		for k in state["cards"]:
			var card: Button = state["cards"][k]
			card.button_pressed = k == lv
		var tot: float = total_of.call(lv)
		var nm: String = "CHỈ MUA ĐẤT" if lv == 0 and not beach else _level_name(i, lv).to_upper()
		confirm.text = "✔ %s — %s" % [nm, Game.fmt_short(tot)]
		confirm.disabled = money < tot
	for lv in options:
		var tot: float = total_of.call(lv)
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(104, 128)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sn := UIKit.glass_style(Color("#fffaf0"), Color("#e7d3b0"), 14, 2)
		sn.shadow_size = 3
		var sp := UIKit.glass_style(accent.lightened(0.75), accent, 14, 4)
		sp.shadow_size = 12
		sp.shadow_color = Color(accent, 0.45)
		sp.shadow_offset = Vector2.ZERO
		var sd := UIKit.glass_style(Color("#e7e5e4"), Color("#d6d3d1"), 14, 2)
		sd.shadow_size = 0
		b.add_theme_stylebox_override("normal", sn)
		b.add_theme_stylebox_override("hover", sn)
		b.add_theme_stylebox_override("pressed", sp)
		b.add_theme_stylebox_override("hover_pressed", sp)
		b.add_theme_stylebox_override("disabled", sd)
		b.disabled = money < tot
		var bv := VBoxContainer.new()
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		bv.set_anchors_preset(Control.PRESET_FULL_RECT)
		bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bv.add_theme_constant_override("separation", 0)
		b.add_child(bv)
		var img := TextureRect.new()
		img.custom_minimum_size = Vector2(0, 66)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if beach:
			# cờ / ô dù đúng màu của bạn
			var bx := Control.new()
			bx.custom_minimum_size = Vector2(0, 66)
			bx.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mark := BoardView.OwnerMark.new()
			mark.setup(Color(Game.me().get("color", "#ef4444")), lv)
			mark.position = Vector2(52 if lv > 0 else 40, 60)
			mark.scale = Vector2.ONE * 1.1
			bx.add_child(mark)
			bv.add_child(bx)
		elif lv > 0:
			var base: String = BoardView.HOUSE_TEX[mini(lv, 4)]
			var tex := UIKit.tex("res://assets/02_Dice_And_Board/owned/%s_%s.png" % [base, hex])
			img.texture = tex if tex else UIKit.tex("res://assets/02_Dice_And_Board/%s.png" % base)
			bv.add_child(img)
		else:
			var flag := UIKit.label("🌱", 46, Color.WHITE, false)
			flag.custom_minimum_size = Vector2(0, 66)
			flag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			flag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bv.add_child(flag)
		var nm := UIKit.label("Chỉ đất" if lv == 0 and not beach else _level_name(i, lv), 13, C_INK, false)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bv.add_child(nm)
		var pr := UIKit.label(Game.fmt_short(tot), 16, Color("#15803d") if money >= tot else Color("#b91c1c"), false)
		pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bv.add_child(pr)
		b.pressed.connect(func(): select.call(lv))
		row.add_child(b)
		state["cards"][lv] = b
	# mặc định: cấp cao nhất còn đủ tiền
	var best: int = options[0]
	for lv in options:
		if money >= total_of.call(lv):
			best = lv
	select.call(best)
	_deadline_bar(v)
	var h := _row(v)
	confirm.pressed.connect(func(): on_confirm.call(int(state["sel"])))
	h.add_child(confirm)
	var skip := UIKit.button("✖ BỎ QUA", Color("#78716c"), 17)
	skip.pressed.connect(func(): Game.net.send("property_action", {"action": "SKIP_BUY"}))
	h.add_child(skip)


func _invested(i: int, level: int) -> float:
	var d: Dictionary = Game.board[i]
	var b: float = d.get("buildCost", 0)
	return d.get("price", 0) + mini(level, 3) * b + (b * Game.rules.get("landmarkCostMult", 2) if level > 3 else 0.0)


func _dialog_upgrade(o: Dictionary) -> void:
	var i := int(o["tile"])
	var t: Dictionary = Game.snap.get("tiles", [])[i]
	var lv := int(t.get("level", 0))
	var max_lv := int(o.get("maxLevel", 3))
	var v := _dialog(auto_layer, "🏖 CẮM Ô DÙ?" if Game.board[i].get("kind") == "BEACH" else "🏛 XÂY LANDMARK?" if max_lv > 3 else "🏗 CHỌN LOẠI NHÀ", Color("#2563eb"), 520)
	_property_card(i, v)
	if lv >= max_lv:
		v.add_child(_ink("Đã đạt cấp cao nhất của lượt này.", 14, C_MUTED, true))
		var h := _row(v)
		var done := UIKit.button("✔ XONG", Color("#78716c"), 17)
		done.pressed.connect(func(): Game.net.send("property_action", {"action": "SKIP_BUY"}))
		h.add_child(done)
		return
	_house_picker(v, i, lv, max_lv, 0.0, false, Color("#2563eb"), func(level: int):
		Game.net.send("property_action", {"action": "UPGRADE", "tileId": i, "targetLevel": level}))


func _dialog_takeover(o: Dictionary) -> void:
	var i := int(o["tile"])
	var owner := Game.player(Game.snap.get("tiles", [])[i].get("owner", ""))
	var v := _dialog(auto_layer, "💰 MUA LẠI?", Color("#be185d"), 400)
	_property_card(i, v)
	var money: float = Game.me().get("money", 0)
	var cost: float = o.get("cost", 0)
	v.add_child(_ink("Trả %s cho %s để chiếm ô này (×%d giá trị đất + nhà)." % [Game.fmt_short(cost), owner.get("name", "?"), int(Game.rules.get("takeoverRate", 2))], 14, C_INK, true))
	v.add_child(_ink("Tiền mặt sau khi mua: " + Game.fmt_money(money - cost), 14, C_MUTED if money >= cost else Color("#b91c1c"), true))
	_deadline_bar(v)
	var h := _row(v)
	var buy := UIKit.button("✔ MUA LẠI (%s)" % Game.fmt_short(cost), Color("#be185d"), 17)
	buy.disabled = money < cost
	buy.pressed.connect(func(): Game.net.send("property_action", {"action": "TAKEOVER"}))
	h.add_child(buy)
	var skip := UIKit.button("✖ BỎ QUA", Color("#78716c"), 17)
	skip.pressed.connect(func(): Game.net.send("property_action", {"action": "SKIP_BUY"}))
	h.add_child(skip)


func _dialog_jail(me: Dictionary) -> void:
	var v := _dialog(auto_layer, "⛓ ĐANG NGỒI TÙ", Color("#4338ca"), 400)
	v.add_child(UIKit.texture_rect("res://assets/01_Characters/pose_jail.png", Vector2(0, 90)))
	v.add_child(_ink("Lần thử %d/3. Tung được đôi thì ra tù và đi luôn; hết 3 lần sẽ tự nộp phạt." % (int(me.get("jailTurns", 0)) + 1), 14, C_INK, true))
	_deadline_bar(v)
	var h := _row(v)
	var roll := UIKit.button("🎲 TUNG ĐÔI", Color("#dc2626"), 16)
	roll.pressed.connect(func(): Game.net.send("roll_dice", {}))
	h.add_child(roll)
	var bail: float = Game.rules.get("bail", 500000)
	var pay := UIKit.button("💸 NỘP %s" % Game.fmt_short(bail), Color("#7c3aed"), 16)
	pay.disabled = me.get("money", 0) < bail
	pay.pressed.connect(func(): Game.net.send("pay_bail"))
	h.add_child(pay)
	if "CHIA_KHOA" in Game.snap.get("myItems", []):
		var key := UIKit.button("🔑 CHÌA KHÓA", Color("#ca8a04"), 16)
		key.pressed.connect(func(): Game.net.send("use_item", {"itemId": "CHIA_KHOA"}))
		h.add_child(key)


func _dialog_liquidate(s: Dictionary, me: Dictionary) -> void:
	var v := _dialog(auto_layer, "⚠ THIẾU TIỀN!", Color("#dc2626"), 520)
	var debt: float = s.get("debt", 0)
	var money: float = me.get("money", 0)
	v.add_child(_ink("Cần trả: %s   •   Tiền mặt: %s   •   Còn thiếu: %s" % [Game.fmt_money(debt), Game.fmt_money(money), Game.fmt_money(maxf(0, debt - money))], 15, Color("#b91c1c"), true))
	v.add_child(_ink("Bán nhà hoặc thế chấp đất để trả nợ. Không còn gì để bán thì phải tuyên bố phá sản.", 13, C_MUTED, true))
	_deadline_bar(v)
	v.add_child(_asset_list(true))
	var h := _row(v)
	var bk := UIKit.button("💀 TUYÊN BỐ PHÁ SẢN", Color("#44403c"), 15)
	bk.pressed.connect(func(): Game.net.send("declare_bankrupt"))
	h.add_child(bk)


## Danh sách tài sản của tôi kèm nút xây / bán / thế chấp / chuộc
func _asset_list(liquidate_mode := false) -> Control:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	var tiles: Array = Game.snap.get("tiles", [])
	var phase: String = Game.snap.get("phase", "")
	var my := Game.is_my_turn()
	var count := 0
	for i in tiles.size():
		var t: Dictionary = tiles[i]
		if t.get("owner") != Game.my_id:
			continue
		count += 1
		var d: Dictionary = Game.board[i]
		var row := PanelContainer.new()
		var rs := UIKit.panel_style(Color("#fff"), BoardView.GROUP_COLOR.get(d.get("group", ""), Color("#a8a29e")), 2)
		rs.set_corner_radius_all(6)
		rs.set_content_margin_all(4)
		row.add_theme_stylebox_override("panel", rs)
		list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		row.add_child(h)
		var lv := int(t.get("level", 0))
		var is_beach: bool = d.get("kind") == "BEACH"
		var lvl_name := _level_name(i, lv)
		var label := _ink("%s — %s%s" % [d["name"], lvl_name if d.get("kind") == "PROPERTY" or is_beach else "", "  [THẾ CHẤP]" if t.get("mortgaged") else ""], 13)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(label)
		if not my:
			continue
		if not liquidate_mode and phase == "ACTION" and _can_upgrade(i):
			h.add_child(_small_btn(("CẮM DÙ −%s" if is_beach else "XÂY −%s") % Game.fmt_short(d["buildCost"]), Color("#2563eb"), "UPGRADE", i))
		if lv > 0 and phase in ["AWAIT_ROLL", "ACTION", "LIQUIDATE"]:
			h.add_child(_small_btn(("BÁN DÙ +%s" if is_beach else "BÁN NHÀ +%s") % Game.fmt_short(d["buildCost"] * 0.5), Color("#b45309"), "SELL_HOUSE", i))
		if lv == 0 and not t.get("mortgaged") and phase in ["AWAIT_ROLL", "ACTION", "LIQUIDATE"]:
			h.add_child(_small_btn("THẾ CHẤP +%s" % Game.fmt_short(d["price"] * 0.5), Color("#7c3aed"), "MORTGAGE", i))
		if t.get("mortgaged") and not liquidate_mode and phase in ["AWAIT_ROLL", "ACTION"]:
			h.add_child(_small_btn("CHUỘC −%s" % Game.fmt_short(ceilf(d["price"] * 0.55)), Color("#16a34a"), "UNMORTGAGE", i))
	if count == 0:
		list.add_child(_ink("Bạn chưa sở hữu ô đất nào.", 14, C_MUTED, true))
	return scroll


func _small_btn(text: String, color: Color, action: String, tile: int) -> Button:
	var b := UIKit.button(text, color, 12)
	b.pressed.connect(func(): Game.net.send("property_action", {"action": action, "tileId": tile}))
	return b


func _dialog_waiting(s: Dictionary) -> void:
	var v := _dialog(auto_layer, "KÊ GHẾ • PHÒNG CHỜ", UIKit.VH_RED, 640)
	var code: String = s.get("roomCode", "")
	if code != "":
		v.add_child(_ink("Mã mời: %s — gửi cho bạn bè để vào cùng phòng" % code, 16, Color("#b45309"), true))
	else:
		v.add_child(_ink("Phòng đấu nhanh — người chơi khác có thể vào bất cứ lúc nào", 14, C_MUTED, true))
	var slots := _row(v)
	var players: Array = s.get("players", [])
	for i in 4:
		var box := PanelContainer.new()
		var col: Color = Color(players[i].get("color", "#a8a29e")) if i < players.size() else Color("#d6d3d1")
		var filled := i < players.size()
		var bs := UIKit.glass_style(col.lightened(0.78) if filled else Color("#f3e9d2"), col if filled else Color("#d8c7a4"), 10, 4 if filled else 2)
		bs.shadow_size = 10 if filled else 0
		if filled:
			bs.shadow_color = Color(col, 0.4)
			bs.shadow_offset = Vector2.ZERO
		box.add_theme_stylebox_override("panel", bs)
		UIKit.glassify(box, 0.0, 0.2)
		box.custom_minimum_size = Vector2(136, 150)
		slots.add_child(box)
		var bv := VBoxContainer.new()
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(bv)
		if i < players.size():
			var p: Dictionary = players[i]
			var pic := UIKit.texture_rect(Game.CHARACTERS.get(p["character"], Game.CHARACTERS["ANH_NAM"])["tex"], Vector2(0, 100))
			pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			bv.add_child(pic)
			var stool := Street.Stool.new(col, Vector2(62, 30))
			bv.add_child(stool)
			var crown := "👑 " if p["id"] == s.get("hostId") else ""
			bv.add_child(_ink(crown + p["name"] + (" 🤖" if p.get("isBot") else ""), 14, col.darkened(0.4), true))
		else:
			var es := Street.Stool.new([UIKit.VH_RED, UIKit.VH_BLUE][i % 2], Vector2(70, 48))
			es.modulate = Color(1, 1, 1, 0.55)
			bv.add_child(es)
			bv.add_child(_ink("Ghế trống\nchờ bạn…", 13, C_MUTED, true))
	# Đổi màu / nhân vật của mình (màu đã có người chọn thì bị khóa)
	var mine := Game.me()
	var ch := _row(v)
	ch.add_child(UIKit.label("Màu của bạn:", 14, C_INK, false))
	for c in Game.COLORS:
		var taken := players.any(func(p): return p.get("color") == c[0] and p["id"] != Game.my_id)
		ch.add_child(_color_swatch(c[0], c[1], mine.get("color") == c[0], taken, func(): Game.net.send("set_color", {"color": c[0]})))
	var cr := _row(v)
	cr.add_child(UIKit.label("Nhân vật (được trùng):", 14, C_INK, false))
	for cid in Game.CHARACTERS:
		var cb := Button.new()
		cb.icon = UIKit.tex(Game.CHARACTERS[cid]["tex"])
		cb.expand_icon = true
		cb.custom_minimum_size = Vector2(40, 46)
		cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cb.focus_mode = Control.FOCUS_NONE
		cb.tooltip_text = Game.CHARACTERS[cid]["name"]
		var sel: bool = mine.get("character") == cid
		cb.add_theme_stylebox_override("normal", UIKit.panel_style(Color("#fcd34d") if sel else Color("#fef3c7"), Color("#b45309") if sel else Color("#d6b27a"), 3 if sel else 2))
		cb.pressed.connect(func(): Game.net.send("set_character", {"character": cid}))
		cr.add_child(cb)
	var is_host: bool = s.get("hostId") == Game.my_id
	if is_host:
		v.add_child(_ink("Bạn là chủ phòng: thêm Bot hoặc chờ bạn bè, rồi bấm BẮT ĐẦU (tối thiểu 2 người).", 13, C_MUTED, true))
		var h := _row(v)
		var add := UIKit.button("+ THÊM BOT", Color("#2563eb"), 15)
		add.disabled = players.size() >= 4
		add.pressed.connect(func(): Game.net.send("add_bot"))
		h.add_child(add)
		var rm := UIKit.button("− BỚT BOT", Color("#78716c"), 15)
		rm.disabled = not players.any(func(p): return p.get("isBot", false))
		rm.pressed.connect(func(): Game.net.send("remove_bot"))
		h.add_child(rm)
		var start := UIKit.button("▶ BẮT ĐẦU", Color("#16a34a"), 18)
		start.disabled = players.size() < 2
		start.pressed.connect(func(): Game.net.send("start_game"))
		h.add_child(start)
	else:
		v.add_child(_ink("Chờ chủ phòng bắt đầu…", 15, C_MUTED, true))
	var lh := _row(v)
	var leave := UIKit.button("RỜI PHÒNG", Color("#a8a29e"), 13)
	leave.pressed.connect(_leave_room)
	lh.add_child(leave)


func _color_swatch(hex: String, name: String, selected: bool, taken: bool, cb: Callable) -> Button:
	return UIKit.color_swatch(hex, name, selected, taken, cb)


# ======================= Hộp thoại người chơi mở =======================
func _open_modal(kind: String) -> void:
	open_modal = kind
	for c in modal_layer.get_children():
		c.queue_free()
	var v: VBoxContainer
	match kind.get_slice(":", 0):
		"tile":
			var i := int(kind.get_slice(":", 1))
			v = _dialog(modal_layer, "", Color("#b45309"), 400)
			_property_card(i, v)
			if Game.snap.get("tiles", [])[i].get("owner") == Game.my_id:
				v.add_child(_ink("Quản lý ô này trong mục 🏠 TÀI SẢN.", 12, C_MUTED, true))
		"assets":
			v = _dialog(modal_layer, "🏠 TÀI SẢN CỦA TÔI", Color("#0f766e"), 560)
			var me := Game.me()
			v.add_child(_ink("Tiền mặt: %s   •   Tổng tài sản: %s" % [Game.fmt_money(me.get("money", 0)), Game.fmt_money(me.get("netWorth", 0))], 15, C_INK, true))
			if not Game.is_my_turn():
				v.add_child(_ink("Chỉ xây nhà, bán, thế chấp được trong lượt của bạn.", 12, C_MUTED, true))
			v.add_child(_asset_list(false))
		"log":
			v = _dialog(modal_layer, "📜 NHẬT KÝ VÁN ĐẤU", Color("#a16207"), 560)
			var rt := RichTextLabel.new()
			rt.bbcode_enabled = true
			rt.custom_minimum_size = Vector2(0, 360)
			rt.scroll_following = true
			rt.add_theme_font_size_override("normal_font_size", 14)
			rt.add_theme_font_size_override("bold_font_size", 14)
			rt.add_theme_color_override("default_color", C_INK)
			var txt := ""
			for e in Game.snap.get("logs", []):
				txt += "[color=%s][b]%s[/b]: %s[/color]\n" % [LOG_COLORS.get(e["category"], "#292524"), e["actorName"], e["summary"]]
			rt.text = txt
			v.add_child(rt)
		"rules":
			v = _dialog(modal_layer, "📖 LUẬT CHƠI", Color("#1d4ed8"), 640)
			var sc := ScrollContainer.new()
			sc.custom_minimum_size = Vector2(0, 400)
			v.add_child(sc)
			var r := _ink(RULES_TEXT, 14)
			r.custom_minimum_size = Vector2(600, 0)
			sc.add_child(r)
		"menu":
			v = _dialog(modal_layer, "MENU", Color("#57534e"), 320)
			var cont := UIKit.button("TIẾP TỤC CHƠI", Color("#16a34a"), 16)
			cont.pressed.connect(_close_modal)
			v.add_child(cont)
			v.add_child(Sound.toggle_row(14))
			var rules := UIKit.button("LUẬT CHƠI", Color("#1d4ed8"), 16)
			rules.pressed.connect(_open_modal.bind("rules"))
			v.add_child(rules)
			var leave := UIKit.button("RỜI PHÒNG (Bot đánh thay)", Color("#b91c1c"), 16)
			leave.pressed.connect(_leave_room)
			v.add_child(leave)
	if v and kind != "menu":
		var close := UIKit.button("ĐÓNG", Color("#78716c"), 14)
		close.pressed.connect(_close_modal)
		v.add_child(close)


func _close_modal() -> void:
	open_modal = ""
	for c in modal_layer.get_children():
		c.queue_free()


const RULES_TEXT := """• Bắt đầu với 15 triệu; người đi sau được bù thêm 900k mỗi lượt đứng sau (bớt lợi thế đi trước). Tung 2 xúc xắc, đi theo chiều kim đồng hồ.
• Giá thành phố tăng dần theo chiều đi (600k → 4tr). Qua XUẤT PHÁT nhận lương 1.5 triệu; dừng đúng Xuất Phát được xây miễn phí 1 cấp nhà.
• VÒNG 1: đáp thành phố trống thì mua đất và xây Lv1 hoặc Lv2. Chỉ xây được trên ô vừa dừng chân.
• TỪ VÒNG 2 (đã qua Xuất Phát, xem số 🔁 trên thẻ): quay lại đất mình thì lên Lv3; đã có Lv3 thì xây LANDMARK.
• Đáp đất người khác: trả tiền thuê (ô có chủ hiện sẵn mức thuê), rồi từ vòng 2 được MUA LẠI với giá ×1.5 giá trị đất + nhà (trừ Landmark) và xây tiếp lên Lv3. Nhà đổi sang màu người mua.
• Đủ cụm màu: thuê ×2. BÃI BIỂN (mỗi dãy 1 ô): dừng lần đầu mua và cắm cờ, lần sau dừng lại trả 1 triệu cắm ô dù để thuê ×2; càng nhiều bãi thuê càng cao.
• SÂN VẬN ĐỘNG TRỐNG ĐỒNG: tổ chức lễ hội ×3; tổ chức lại cùng thành phố ×4 → ×6 → ×10 → ×20.
• SÂN BAY QUỐC TẾ: lượt sau bay tới ô bất kỳ. THUẾ (1 ô): nộp 10% tổng tài sản.
• CƠ HỘI (4 ô, mỗi góc 1 ô): rút thẻ Cơ Hội hoặc thẻ KHÍ TƯỢNG. Mỗi thẻ khí tượng một tác dụng: ngập lụt, kẹt xe, nắng nóng, sương mù, mưa thuận, triều cường, bão, mưa đá, sấm sét, gió mùa, trời quang.
• THẮNG ĐỘC QUYỀN ngay khi sở hữu: 3 cụm màu, HOẶC trọn một hàng, HOẶC cả 4 bãi biển (mỗi dãy 1 bãi).
• Tung đôi được tung tiếp; 3 lần đôi liên tiếp vào tù. Ra tù: tung đôi, nộp 500k, hoặc dùng Chìa khóa.
• Thiếu tiền: bán nhà, thế chấp đất để trả; không trả được thì phá sản. Hết 30 vòng: ai giàu nhất thắng.
• Rê chuột lên ô để xem chủ, mức thuê, lễ hội. Nhấn vào ô để xem chi tiết."""


# ======================= Sự kiện =======================
func _on_event(type: String, d: Variant) -> void:
	match type:
		"dice_result":
			if int(d["d1"]) > 0:
				dice.roll_to(int(d["d1"]), int(d["d2"]))
				_throw_dice(int(d["d1"]), int(d["d2"]), d["playerId"])
			if d.get("viaXeOm"):
				_toast("%s gọi xe ôm 🛵" % Game.player(d["playerId"]).get("name", ""), "info")
			if d.get("isFloodSlowed"):
				_toast("Ngập lụt! Chỉ đi được một nửa số bước", "bad")
			if int(d["barrierTile"]) >= 0:
				_toast("RẦM! Đâm vào Lô cốt!", "bad")
			var path: Array = d.get("pathTiles", [])
			if not path.is_empty():
				# giữ quân tại chỗ, chờ xúc xắc lăn xong rồi mới đi (xếp hàng cùng thẻ/di chuyển sau đó)
				board_view.expect_path(d["playerId"], path)
				board_view.animate_path(d["playerId"], path, false, 0.75 if int(d["d1"]) > 0 else 0.1)
		"move":
			board_view.animate_path(d["playerId"], d.get("pathTiles", []), d.get("teleport", false))
		"card_drawn":
			# lật thẻ khi quân đã tới ô Cơ Hội; các bước di chuyển do thẻ gây ra chờ thẻ hiện xong
			board_view.enqueue_action(str(d.get("playerId", "")), func():
				_show_card(d)
				await get_tree().create_timer(2.9).timeout)
		"toast":
			_toast(d.get("text", ""), d.get("kind", "info"))
		"action_result":
			if not d.get("ok", true) and d.get("reason", "") != "":
				Sound.play("error")
				_toast(d["reason"], "bad")
		"chat":
			_toast("%s: %s" % [d["name"], d["text"]], "info")


func _on_conn(text: String) -> void:
	conn_banner.text = text


func _toast(text: String, kind: String) -> void:
	var color: Color = {"good": Color("#15803d"), "bad": Color("#b91c1c"), "info": Color("#92400e")}.get(kind, C_INK)
	var p := PanelContainer.new()
	var pst := UIKit.glass_style(Color(1, 1, 1, 0.96), color, 18, 2)
	pst.content_margin_top = 6
	pst.content_margin_bottom = 6
	pst.content_margin_left = 18
	pst.content_margin_right = 18
	p.add_theme_stylebox_override("panel", pst)
	UIKit.glassify(p)
	var l := UIKit.label(text, 16, color.darkened(0.1), false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)
	toast_box.add_child(p)
	if toast_box.get_child_count() > 3:
		toast_box.get_child(0).queue_free()
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.18)
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


func _show_card(d: Dictionary) -> void:
	if card_popup:
		card_popup.queue_free()
	tile_tip.visible = false
	var is_co_hoi: bool = d.get("deckType") == "CO_HOI"
	Sound.play("card")
	var root := Control.new()
	root.z_index = 85
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	card_popup = root
	# Tiêu đề lớn vẽ bằng chữ (không dùng ảnh nữa để không bị cắt nét): ruy băng bóng + chữ viền dày
	var accent := Color("#f59e0b") if is_co_hoi else Color("#0ea5e9")
	var rib := PanelContainer.new()
	var rst := UIKit.glass_style(accent, accent.darkened(0.5), 22, 4)
	rst.content_margin_left = 34
	rst.content_margin_right = 34
	rst.content_margin_top = 4
	rst.content_margin_bottom = 10
	rst.shadow_size = 14
	rib.add_theme_stylebox_override("panel", rst)
	UIKit.glassify(rib, 1.0, 0.3)
	var big := UIKit.label("CƠ HỘI!" if is_co_hoi else "KHÍ TƯỢNG!", 50, Color("#fef08a"), false)
	big.add_theme_constant_override("outline_size", 14)
	big.add_theme_color_override("font_outline_color", accent.darkened(0.62))
	big.add_theme_constant_override("shadow_offset_x", 0)
	big.add_theme_constant_override("shadow_offset_y", 5)
	big.add_theme_constant_override("shadow_outline_size", 14)
	big.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rib.add_child(big)
	root.add_child(rib)
	(func():
		await get_tree().process_frame
		if not is_instance_valid(rib):
			return
		rib.position = Vector2(640 - rib.size.x * 0.5, 96)
		rib.pivot_offset = rib.size * 0.5
		rib.scale = Vector2(0.3, 0.3)
		rib.create_tween().tween_property(rib, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)).call()
	FX.rays(root, Vector2(640, 365), Color("#fde68a") if is_co_hoi else Color("#bae6fd"), 330)
	var holder := Control.new()
	holder.position = Vector2(515, 175)
	holder.size = Vector2(250, 380)
	holder.pivot_offset = Vector2(125, 190)
	root.add_child(holder)
	# Mặt sau thẻ vẽ bằng code (ảnh cũ bị cắt lệch)
	var back := PanelContainer.new()
	var bks := UIKit.glass_style(accent, accent.darkened(0.5), 18, 6)
	bks.shadow_size = 12
	back.add_theme_stylebox_override("panel", bks)
	UIKit.glassify(back, 0.8, 0.28)
	back.custom_minimum_size = Vector2(250, 360)
	back.size = Vector2(250, 360)
	holder.add_child(back)
	var bv := VBoxContainer.new()
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	back.add_child(bv)
	var sym := UIKit.label("?" if is_co_hoi else "☁", 130, Color("#fef08a"), false)
	sym.add_theme_constant_override("outline_size", 16)
	sym.add_theme_color_override("font_outline_color", accent.darkened(0.6))
	sym.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(sym)
	var bt := UIKit.label("CƠ HỘI" if is_co_hoi else "KHÍ TƯỢNG", 30, Color.WHITE, false)
	bt.add_theme_constant_override("outline_size", 8)
	bt.add_theme_color_override("font_outline_color", accent.darkened(0.6))
	bt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(bt)
	var p := PanelContainer.new()
	var st := UIKit.panel_style(Color("#fffbeb"), Color("#d97706") if is_co_hoi else Color("#0284c7"), 5)
	st.set_corner_radius_all(12)
	st.shadow_size = 10
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(250, 0)
	p.visible = false
	holder.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var art_name: String = d.get("art", "")
	if art_name.begins_with("card_back") or UIKit.tex(CARD_TEX % art_name) == null:
		# thẻ không có tranh riêng: biểu tượng lớn trên nền màu bộ thẻ
		var ip := PanelContainer.new()
		var ips := UIKit.glass_style(accent.lightened(0.55), accent, 14, 3)
		ips.shadow_size = 0
		ip.add_theme_stylebox_override("panel", ips)
		UIKit.glassify(ip, 0.0, 0.25)
		ip.custom_minimum_size = Vector2(230, 190)
		var ic := UIKit.label(CARD_ICONS.get(d.get("cardId", ""), "🎴"), 96, Color.WHITE, false)
		ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ic.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ip.add_child(ic)
		v.add_child(ip)
	else:
		var art := UIKit.texture_rect(CARD_TEX % art_name, Vector2(230, 210))
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		v.add_child(art)
	v.add_child(_ink(d.get("title", ""), 20, Color("#7c2d12"), true))
	var m := _ink("“%s”" % d.get("memeText", ""), 14, Color("#44403c"), true)
	m.custom_minimum_size = Vector2(230, 0)
	v.add_child(m)
	var fx: String = d.get("desc", "")
	if fx != "":
		# tác dụng của thẻ: ô nổi bật dưới tranh
		var fp := PanelContainer.new()
		var fst := StyleBoxFlat.new()
		fst.bg_color = accent.lightened(0.72)
		fst.border_color = accent
		fst.set_border_width_all(2)
		fst.set_corner_radius_all(8)
		fst.set_content_margin_all(6)
		fp.add_theme_stylebox_override("panel", fst)
		var fl := _ink(fx, 16, accent.darkened(0.6), true)
		fl.custom_minimum_size = Vector2(214, 0)
		fp.add_child(fl)
		v.add_child(fp)
	var md := int(d.get("moneyDelta", 0))
	if md != 0:
		v.add_child(_ink(("+" if md > 0 else "") + Game.fmt_money(md), 18, Color("#15803d") if md > 0 else Color("#b91c1c"), true))
	holder.scale = Vector2(0.6, 0.6)
	var tw := root.create_tween()
	tw.tween_property(holder, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_property(holder, "scale:x", 0.0, 0.15)
	tw.tween_callback(func():
		back.visible = false
		p.visible = true
		Sound.play("chance" if is_co_hoi else "thunder"))
	tw.tween_property(holder, "scale:x", 1.0, 0.15)
	tw.tween_interval(3.0)
	tw.tween_property(root, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func(): if card_popup == root: card_popup = null; root.queue_free())


# ======================= Thẻ thông tin ô & dòng tin =======================
func _show_tile_tip(i: int) -> void:
	if tile_tip == null:
		return
	if i < 0 or i >= Game.board.size() or auto_key != "" or open_modal != "" or card_popup != null:
		tile_tip.visible = false
		return
	for c in tip_box.get_children():
		c.queue_free()
	var d: Dictionary = Game.board[i]
	var tiles: Array = Game.snap.get("tiles", [])
	var t: Dictionary = tiles[i] if i < tiles.size() else {}
	var gcol: Color = BoardView.GROUP_COLOR.get(d.get("group", ""), Color("#0ea5e9") if d.get("kind") == "BEACH" else Color("#57534e"))
	var tst: StyleBoxFlat = tile_tip.get_theme_stylebox("panel")
	tst.border_color = gcol
	var title := UIKit.label(d["name"], 17, gcol.darkened(0.35), false)
	tip_box.add_child(title)
	var oid = t.get("owner")
	var kind: String = d.get("kind", "")
	if oid != null and oid != "":
		var op := Game.player(oid)
		var oc: Color = player_colors.get(oid, C_INK)
		tip_box.add_child(UIKit.label("👤 " + str(op.get("name", "?")), 14, oc.darkened(0.3), false))
		var lv := int(t.get("level", 0))
		if kind == "PROPERTY":
			tip_box.add_child(UIKit.label("🏠 " + String(Game.level_names[lv]), 13, C_INK, false))
		elif kind == "BEACH":
			tip_box.add_child(UIKit.label(("🏖 " if lv > 0 else "🚩 ") + _level_name(i, lv), 13, C_INK, false))
		if t.get("mortgaged"):
			tip_box.add_child(UIKit.label("⛔ Đang thế chấp — không thu thuê", 13, Color("#b91c1c"), false))
		else:
			tip_box.add_child(UIKit.label("💸 Thuê: " + Game.fmt_short(float(t.get("rent", 0))), 16, Color("#b91c1c") if oid != Game.my_id else Color("#15803d"), false))
		if int(t.get("festival", 0)) > 0:
			tip_box.add_child(UIKit.label("🎉 Lễ hội ×%d" % int(t["festival"]), 14, Color("#be185d"), false))
		if lv < 4 and oid != Game.my_id and d.has("price"):
			tip_box.add_child(UIKit.label("Mua lại: " + Game.fmt_short(_invested(i, lv) * Game.rules.get("takeoverRate", 1.5)), 12, C_MUTED, false))
	elif d.has("price"):
		tip_box.add_child(UIKit.label("Còn trống — giá " + Game.fmt_short(d["price"]), 14, Color("#15803d"), false))
		if kind == "PROPERTY":
			tip_box.add_child(UIKit.label("Thuê đất trống: " + Game.fmt_short(d["rent"][0]), 12, C_MUTED, false))
	else:
		var desc := {"GO": "Qua: nhận lương • Dừng: xây miễn phí", "JAIL": "Thăm tù / ngồi tù", "TRAVEL": "Lượt sau bay tới ô bất kỳ",
			"STADIUM": "Tổ chức lễ hội ×3 → ×20", "CO_HOI": "Rút thẻ Cơ Hội / Khí Tượng", "TAX": "Nộp 10% tổng tài sản"}
		tip_box.add_child(UIKit.label(desc.get(kind, ""), 13, C_MUTED, false))
	# ai đang đứng ở đây
	var here: Array = []
	for p in Game.snap.get("players", []):
		if int(p.get("tileIndex", -1)) == i and not p.get("isBankrupt"):
			here.append(p["name"])
	if not here.is_empty():
		tip_box.add_child(UIKit.label("📍 " + ", ".join(here), 12, C_MUTED, false))
	tile_tip.visible = true
	tile_tip.reset_size()


func _refresh_feed(s: Dictionary) -> void:
	if feed_box == null:
		return
	var logs: Array = s.get("logs", [])
	if logs.is_empty():
		return
	var last_id := int(logs[-1].get("id", 0))
	if last_id == feed_last_id:
		return
	var fresh := last_id - feed_last_id if feed_last_id >= 0 else 0
	feed_last_id = last_id
	for c in feed_box.get_children():
		c.queue_free()
	# Bảng phấn của quán: 3 tin gần nhất viết phấn màu
	var board := PanelContainer.new()
	var bst := UIKit.chalk_style()
	bst.content_margin_top = 6
	bst.content_margin_bottom = 8
	board.add_theme_stylebox_override("panel", bst)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed_box.add_child(board)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 3)
	board.add_child(bv)
	var head := UIKit.label("📋 BẢNG TIN QUÁN", 15, Color("#ffe27a"), false)
	head.add_theme_font_override("font", UIKit.sign_font())
	bv.add_child(head)
	var show: Array = logs.slice(maxi(0, logs.size() - 2))  # 2 tin gần nhất (vừa khoảng trống dưới nhà tù)
	for k in show.size():
		var e: Dictionary = show[k]
		var col := Color(CHALK_COLORS.get(e.get("category", "SYSTEM"), "#f5f5f0"))
		var l := UIKit.label("• %s: %s" % [e.get("actorName", ""), e.get("summary", "")], 13, col, false)
		l.add_theme_font_override("font", UIKit.chalk_font())
		# mỗi tin 1 dòng (dài thì "…"), để bảng tin không chạm thẻ người chơi bên dưới
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.custom_minimum_size = Vector2(230, 0)
		l.tooltip_text = l.text
		# cũ mờ dần như phấn bị xóa
		l.modulate.a = 0.5 + 0.5 * float(k + 1) / show.size()
		bv.add_child(l)
		if k >= show.size() - fresh:
			var target_a := l.modulate.a
			l.modulate.a = 0.0
			l.create_tween().tween_property(l, "modulate:a", target_a, 0.35)


# ======================= Hiệu ứng điện ảnh =======================
## Ảnh đại diện tròn có viền màu người chơi (cắt nửa trên nhân vật)
func _avatar_circle(p: Dictionary, col: Color, d: int) -> Control:
	var ring := PanelContainer.new()
	var rst := StyleBoxFlat.new()
	rst.bg_color = col.lightened(0.55)
	rst.border_color = col
	rst.set_border_width_all(4)
	rst.set_corner_radius_all(d)
	rst.anti_aliasing = true
	rst.shadow_color = Color(col, 0.45)
	rst.shadow_size = 4
	ring.add_theme_stylebox_override("panel", rst)
	ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	ring.custom_minimum_size = Vector2(d, d)
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIKit.glassify(ring, 0.0, 0.25)
	var info: Dictionary = Game.CHARACTERS.get(p["character"], Game.CHARACTERS["ANH_NAM"])
	var full: Texture2D = UIKit.tex(info["tex"])
	var tr := TextureRect.new()
	if full:
		var at := AtlasTexture.new()
		at.atlas = full
		var w := full.get_width()
		at.region = Rect2(0, 0, w, w * 1.05)
		tr.texture = at
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.custom_minimum_size = Vector2(d, d)
	ring.add_child(tr)
	return ring


func _on_pawn_moving(_id: String, pos: Vector2) -> void:
	cam_target_focus = board_view.position + pos * BOARD_SCALE + Vector2(0, -25)
	cam_target_w = 1.0
	cam_release = -1.0


func _on_board_idle() -> void:
	for m in pending_moments:
		_detect_moments(m[0], m[1])
	pending_moments.clear()
	if auto_pending:
		auto_pending = false
		_refresh_auto(Game.snap)
	if not Game.snap.is_empty():
		_refresh_center(Game.snap)


func _on_pawn_stopped(_id: String, _tile: int) -> void:
	cam_release = 1.0


func _update_camera(delta: float) -> void:
	if cam_release > 0.0:
		cam_release -= delta
		if cam_release <= 0.0:
			cam_target_w = 0.0
	if world == null:
		return
	cam_w = lerpf(cam_w, cam_target_w, 1.0 - exp(-delta * 4.0))
	cam_focus = cam_focus.lerp(cam_target_focus, 1.0 - exp(-delta * 7.0))
	var vp := get_viewport_rect().size
	var z := lerpf(1.0, CAM_ZOOM, cam_w)
	var pos := (vp * 0.5 - cam_focus * z) * cam_w
	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 1.8)
		pos += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 14.0
	world.scale = Vector2(z, z)
	world.position = pos
	# khung điều khiển mờ đi khi camera đang bám quân để thấy rõ bàn cờ
	if center_panel:
		center_panel.modulate.a = lerpf(1.0, 0.18, cam_w)
	if feed_box:
		feed_box.modulate.a = lerpf(1.0, 0.0, cam_w)


func _shake(amount: float) -> void:
	shake = maxf(shake, amount)


## Hai viên xúc xắc lớn bay từ góc người chơi ra giữa bàn, xoay, nảy rồi hiện tổng
func _throw_dice(d1: int, d2: int, pid: String) -> void:
	var players: Array = Game.snap.get("players", [])
	Sound.play("dice")
	var idx := 0
	for i in players.size():
		if players[i]["id"] == pid:
			idx = i
	var from: Vector2 = CORNERS[idx % 4] + Vector2(130, 50)
	var to := Vector2(820, 500)
	var big := DiceView.new()
	big.z_index = 55  # dưới các hộp thoại (z 60+)
	big.scale = Vector2(1.7, 1.7)
	add_child(big)
	big.roll_to(d1, d2)
	var mid := (from + to) * 0.5 + Vector2(0, -220)
	var tw := big.create_tween()
	tw.tween_method(func(u: float):
		var a := from.lerp(mid, u)
		var b := mid.lerp(to, u)
		big.position = a.lerp(b, u)
		big.rotation = (1.0 - u) * 5.0, 0.0, 1.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(big, "position:y", to.y - 26, 0.1).set_ease(Tween.EASE_OUT)
	tw.tween_property(big, "position:y", to.y, 0.12).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_shake(0.25)
		var sum := UIKit.label(str(d1 + d2) + ("  ĐÔI!" if d1 == d2 else ""), 54, Color("#fde047"))
		sum.add_theme_constant_override("outline_size", 12)
		sum.add_theme_color_override("font_outline_color", Color("#7c2d12"))
		sum.position = to + Vector2(40, -90)
		sum.z_index = 56
		add_child(sum)
		sum.pivot_offset = Vector2(40, 30)
		sum.scale = Vector2(0.2, 0.2)
		var st := sum.create_tween()
		st.tween_property(sum, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		st.tween_interval(0.7)
		st.tween_property(sum, "modulate:a", 0.0, 0.3)
		st.tween_callback(sum.queue_free))
	tw.tween_interval(0.8)
	tw.tween_property(big, "modulate:a", 0.0, 0.25)
	tw.tween_callback(big.queue_free)


## Banner sự kiện lớn giữa màn hình: phóng ra, tia sáng xoay, vệt sáng quét
func _banner(title: String, sub: String, color: Color, snd := "") -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var wait := maxf(0.0, banner_free_at - now)
	banner_free_at = now + wait + 1.5
	if wait > 0.0:
		await get_tree().create_timer(wait).timeout
	if snd != "":
		Sound.play(snd)
	var root := Control.new()
	root.z_index = 88
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	FX.rays(root, Vector2(640, 250), color.lightened(0.5), 260, 1.6)
	var p := PanelContainer.new()
	var st := UIKit.glass_style(color, color.darkened(0.45), 26, 4)
	st.shadow_size = 22
	st.content_margin_left = 40
	st.content_margin_right = 40
	st.content_margin_top = 6
	st.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", st)
	UIKit.glassify(p, 1.0, 0.3)
	root.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -6)
	p.add_child(v)
	var t := UIKit.label(title, 54, Color.WHITE, false)
	t.add_theme_constant_override("outline_size", 12)
	t.add_theme_color_override("font_outline_color", color.darkened(0.6))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if sub != "":
		var sl := UIKit.label(sub, 18, Color.WHITE, false)
		sl.add_theme_constant_override("outline_size", 5)
		sl.add_theme_color_override("font_outline_color", color.darkened(0.6))
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sl)
	await get_tree().process_frame
	if not is_instance_valid(p):
		return
	p.position = Vector2(640, 250) - p.size * 0.5
	p.pivot_offset = p.size * 0.5
	p.scale = Vector2(0.2, 0.2)
	p.rotation = -0.12
	var tw := p.create_tween().set_parallel(true)
	tw.tween_property(p, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "rotation", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(1.0)
	tw.chain().tween_property(root, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(p, "scale", Vector2(1.15, 1.15), 0.3)
	tw.chain().tween_callback(root.queue_free)


## So sánh snapshot cũ/mới để bắn banner + rung màn hình đúng lúc
func _detect_moments(a: Dictionary, b: Dictionary) -> void:
	var pa := {}
	for p in a.get("players", []):
		pa[p["id"]] = p
	for p in b.get("players", []):
		var o: Dictionary = pa.get(p["id"], {})
		if o.is_empty():
			continue
		var col: Color = player_colors.get(p["id"], Color("#f59e0b"))
		if p.get("isBankrupt") and not o.get("isBankrupt"):
			_banner("PHÁ SẢN!", p["name"], Color("#dc2626"), "bankrupt")
			_shake(1.0)
		elif p.get("inJail") and not o.get("inJail"):
			_banner("VÀO TÙ!", p["name"] + " bị tạm giữ", Color("#4f46e5"), "jail")
			_shake(0.6)
		if p.get("travelPending") and not o.get("travelPending"):
			_banner("DU LỊCH ✈", p["name"] + " được bay tới ô bất kỳ", Color("#0284c7"), "plane")
		var loss: float = float(o.get("money", 0)) - float(p.get("money", 0))
		if loss >= 3_000_000:
			_shake(0.5)
		elif loss > 0 and loss >= 1_000_000:
			_shake(0.2)
		if col == Color.BLACK:
			pass
	# tới lượt mình: báo một tiếng (kể cả khi đang nhìn chỗ khác)
	if b.get("currentTurn") == Game.my_id and b.get("phase") == "AWAIT_ROLL" and (a.get("currentTurn") != Game.my_id or a.get("phase") == "WAITING"):
		Sound.play("turn")
	var ta: Array = a.get("tiles", [])
	var tb: Array = b.get("tiles", [])
	for i in mini(ta.size(), tb.size()):
		var x: Dictionary = ta[i]
		var y: Dictionary = tb[i]
		var tname: String = Game.board[i].get("name", "") if i < Game.board.size() else ""
		if int(y.get("level", 0)) >= 4 and int(x.get("level", 0)) < 4:
			_banner("LANDMARK!", tname, Color("#d97706"), "landmark")
			_shake(0.5)
		var xo = x.get("owner")
		var yo = y.get("owner")
		if xo != null and xo != "" and yo != null and yo != "" and xo != yo and not Game.player(xo).get("isBankrupt", false):
			_banner("MUA LẠI!", "%s chiếm %s" % [Game.player(yo).get("name", "?"), tname], Color("#db2777"), "takeover")
			_shake(0.4)
		if int(y.get("festival", 0)) > int(x.get("festival", 0)):
			_banner("LỄ HỘI ×%d! 🎉" % int(y["festival"]), tname, Color("#c026d3") if int(y["festival"]) < 10 else Color("#dc2626"), "festival")


# ======================= Ô đất & vật phẩm =======================
func _on_tile_hovered(i: int) -> void:
	_show_tile_tip(i)
	if i < 0 or i >= Game.board.size():
		hover_label.text = ""
		return
	var d: Dictionary = Game.board[i]
	var tiles: Array = Game.snap.get("tiles", [])
	var txt: String = d["name"]
	if d.has("price"):
		txt += " • " + Game.fmt_short(d["price"])
	if i < tiles.size():
		var oid = tiles[i].get("owner")
		if oid != null and oid != "":
			txt += " • chủ: " + Game.player(oid).get("name", "?")
	hover_label.text = txt + "   (nhấn để xem)"


func _on_tile_clicked(i: int) -> void:
	if pending_item == "TRAVEL":
		Game.net.send("travel", {"targetTile": i})
		pending_item = ""
		_refresh_center(Game.snap)
		return
	if pending_item == "FESTIVAL":
		Game.net.send("property_action", {"action": "FESTIVAL", "tileId": i})
		pending_item = ""
		_refresh_center(Game.snap)
		return
	if pending_item == "FREE_UPGRADE":
		Game.net.send("property_action", {"action": "UPGRADE", "tileId": i})
		pending_item = ""
		_refresh_center(Game.snap)
		return
	if pending_item != "":
		if pending_item == "VE_XE_OM":
			Game.net.send("roll_dice", {"useItem": "VE_XE_OM", "targetTile": i})
		else:
			Game.net.send("use_item", {"itemId": pending_item, "targetTile": i})
		pending_item = ""
		_refresh_center(Game.snap)
		return
	if not auto_key.is_empty():
		return
	_open_modal("tile:%d" % i)


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		if pending_item != "":
			pending_item = ""
			_refresh_center(Game.snap)
		elif open_modal != "":
			_close_modal()
	elif ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		if open_modal != "":
			_close_modal()
		else:
			_open_modal("menu")


func _use_item(id: String) -> void:
	var meta: Dictionary = Game.items.get(id, {})
	if meta.get("usage") != "active":
		_toast("%s tự kích hoạt khi bạn bị phạt" % meta.get("name", id), "info")
		return
	if not Game.is_my_turn():
		_toast("Chỉ dùng vật phẩm trong lượt của bạn", "bad")
		return
	if id == "LO_COT" or id == "VE_XE_OM":
		pending_item = id
		_close_modal()
		_refresh_center(Game.snap)
		return
	Game.net.send("use_item", {"itemId": id})


# ======================= Đồng hồ lượt & kết thúc =======================
func _process(_d: float) -> void:
	_update_camera(_d)
	if tile_tip and tile_tip.visible:
		var mp := get_viewport().get_mouse_position()
		var vp := get_viewport_rect().size
		var pos := mp + Vector2(20, 18)
		if pos.x + tile_tip.size.x > vp.x - 6:
			pos.x = mp.x - tile_tip.size.x - 14
		if pos.y + tile_tip.size.y > vp.y - 6:
			pos.y = mp.y - tile_tip.size.y - 10
		tile_tip.position = pos
	var dl := float(Game.snap.get("turnDeadline", 0))
	var val := 0.0
	if dl > 0 and Game.snap.get("phase") in ["AWAIT_ROLL", "ACTION", "LIQUIDATE"]:
		val = clampf((dl - Game.server_now_ms()) / 30000.0, 0.0, 1.0)
	for b in timer_bars:
		if is_instance_valid(b):
			b.value = val


func _show_game_over(s: Dictionary) -> void:
	_close_modal()
	var vp := get_viewport_rect().size
	FX.confetti(self, vp.x, 180)
	Sound.play("win")
	FX.fireworks_show(self, Vector2(vp.x * 0.5, vp.y * 0.3), Vector2(vp.x * 0.35, 80), 9)
	var w := Game.player(s.get("winnerId", ""))
	var v := _dialog(modal_layer, "🏆 KẾT THÚC VÁN", Color("#d97706"), 460)
	open_modal = "gameover"
	if not w.is_empty():
		var pic := UIKit.texture_rect(Game.CHARACTERS.get(w["character"], Game.CHARACTERS["ANH_NAM"])["tex"], Vector2(0, 120))
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		v.add_child(pic)
		v.add_child(_ink("%s LÀ TỶ PHÚ!" % w["name"], 26, Color("#b45309"), true))
		var why := {"MONOPOLY_GROUPS": "Thắng ĐỘC QUYỀN: sở hữu trọn 3 cụm màu!", "MONOPOLY_SIDE": "Thắng ĐỘC QUYỀN: sở hữu trọn một hàng!",
			"MONOPOLY_BEACH": "Thắng ĐỘC QUYỀN DU LỊCH: sở hữu cả 4 bãi biển!", "LAST_STANDING": "Mọi đối thủ đã phá sản.",
			"NET_WORTH": "Hết số vòng — giàu nhất bàn."}
		v.add_child(_ink(why.get(s.get("winReason", ""), ""), 16, Color("#be185d"), true))
	var rank: Array = s.get("ranking", [])
	for i in rank.size():
		var p := Game.player(rank[i])
		var medal: String = ["🥇", "🥈", "🥉", "4."][min(i, 3)]
		v.add_child(_ink("%s %s — %s" % [medal, p.get("name", "?"), Game.fmt_money(p.get("netWorth", 0))], 17, player_colors.get(rank[i], C_INK).darkened(0.3), true))
	var back := UIKit.button("VỀ SẢNH", Color("#16a34a"), 18)
	back.pressed.connect(_leave_room)
	v.add_child(back)
	Game.clear_session()


func _leave_room() -> void:
	Game.net.leave()
	Sound.rain(false)
	Game.clear_session()
	Game.snap = {}
	get_tree().change_scene_to_file("res://scenes/Lobby.tscn")
