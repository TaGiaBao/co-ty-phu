## Không khí "trà đá vỉa hè": dây điện chằng chịt, lá bàng rơi, ghế nhựa, bóng nắng qua tán cây.
## Street (Node2D) vẽ dây điện + lá rơi trong hệ tọa độ màn hình; các lớp con dựng cảnh nền.
class_name Street
extends Node2D

const LEAF_COLORS := [Color("#c0392b"), Color("#d35400"), Color("#e67e22"), Color("#e1b12c"), Color("#7a9a3a"), Color("#a83224")]

var wires: Array = []      # [{a, b, sag, w, col}]
var leaves: Array = []     # lá đang rơi
var area := Rect2(0, 0, 1280, 720)
var leaf_every := 2.6      # giây / chiếc lá
var max_leaves := 7
var _t := 0.0


## Bộ dây điện mặc định vắt ngang phía trên màn hình
func default_wires(y0 := 18.0) -> void:
	# hai bó dây vắt từ mép màn hình vào cột điện hai bên (không vắt qua giữa, tránh đè tên công trình)
	wires = [
		{"a": Vector2(-40, y0), "b": Vector2(470, y0 + 20), "sag": 30.0, "w": 2.6, "col": Color("#1d1d1f")},
		{"a": Vector2(-40, y0 + 14), "b": Vector2(470, y0 + 12), "sag": 38.0, "w": 2.2, "col": Color("#2a2a2c")},
		{"a": Vector2(-40, y0 + 30), "b": Vector2(470, y0 + 26), "sag": 24.0, "w": 3.0, "col": Color("#141416")},
		{"a": Vector2(830, y0 + 20), "b": Vector2(1320, y0), "sag": 30.0, "w": 2.6, "col": Color("#1d1d1f")},
		{"a": Vector2(830, y0 + 12), "b": Vector2(1320, y0 + 16), "sag": 36.0, "w": 2.2, "col": Color("#2a2a2c")},
		{"a": Vector2(830, y0 + 26), "b": Vector2(1320, y0 + 34), "sag": 22.0, "w": 3.0, "col": Color("#141416")},
	]
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if leaves.size() < max_leaves and fmod(_t, leaf_every) < delta:
		_spawn_leaf()
	var i := leaves.size() - 1
	while i >= 0:
		var l: Dictionary = leaves[i]
		l["age"] += delta
		var sway: float = sin(l["age"] * l["freq"] + l["phase"]) * l["amp"]
		l["pos"] += Vector2(l["drift"] + sway, l["fall"]) * delta
		l["rot"] += l["spin"] * delta * (1.0 + 0.6 * cos(l["age"] * l["freq"]))
		if l["pos"].y > area.end.y + 30:
			leaves.remove_at(i)
		i -= 1
	queue_redraw()


func _spawn_leaf() -> void:
	leaves.append({
		"pos": Vector2(area.position.x + randf() * area.size.x, area.position.y - 20),
		"age": 0.0, "phase": randf() * TAU, "freq": 1.2 + randf() * 1.2, "amp": 30.0 + randf() * 40.0,
		"drift": 6.0 + randf() * 18.0, "fall": 34.0 + randf() * 26.0,
		"rot": randf() * TAU, "spin": (randf() - 0.5) * 3.0,
		"size": 9.0 + randf() * 6.0, "col": LEAF_COLORS[randi() % LEAF_COLORS.size()],
	})


func _draw() -> void:
	for w in wires:
		draw_polyline(_sag_points(w["a"], w["b"], w["sag"]), w["col"], w["w"], true)
	# sứ cách điện ở đầu dây nằm trong màn hình
	for w in wires:
		for e in [w["a"], w["b"]]:
			if e.x > 0 and e.x < 1280:
				draw_circle(e, 4.0, Color("#e7e2d6"))
				draw_circle(e, 4.0, Color("#3a3a3c"), false, 1.2)
	for l in leaves:
		draw_set_transform(l["pos"], l["rot"], Vector2(1, 0.55 + 0.45 * absf(cos(l["age"] * l["freq"]))))
		draw_leaf(self, Vector2.ZERO, l["size"], l["col"])
	draw_set_transform(Vector2.ZERO)


static func _sag_points(a: Vector2, b: Vector2, sag: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 25:
		var t := k / 24.0
		pts.append(a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
	return pts


## Lá bàng: phiến rộng đầu tròn, có gân giữa
static func draw_leaf(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 14:
		var a := k / 14.0 * TAU
		var r := s * (0.55 + 0.45 * sin(a * 0.5))
		pts.append(c + Vector2(cos(a) * r * 0.62, sin(a) * r))
	ci.draw_colored_polygon(pts, col)
	ci.draw_line(c + Vector2(0, -s * 0.9), c + Vector2(0, s * 1.25), col.darkened(0.35), 1.2)


## Vẽ dây điện võng giữa hai điểm (dùng cho cảnh nền)
static func draw_wire(ci: CanvasItem, a: Vector2, b: Vector2, sag: float, w: float, col: Color) -> void:
	ci.draw_polyline(_sag_points(a, b, sag), col, w, true)


# ===================== Ghế nhựa =====================
## Ghế đẩu nhựa thấp kiểu quán vỉa hè (vẽ bằng code, đủ mọi màu)
class Stool extends Control:
	var col := Color("#d9342b")

	func _init(c := Color("#d9342b"), sz := Vector2(64, 46)) -> void:
		col = c
		custom_minimum_size = sz
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var sh := h * 0.24
		# bóng dưới chân ghế
		var shadow := PackedVector2Array()
		for k in 16:
			var a := k / 16.0 * TAU
			shadow.append(Vector2(w * 0.5 + cos(a) * w * 0.56, h - 2 + sin(a) * h * 0.07))
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.22))
		# thân + 2 chân (khoét vòm ở giữa)
		var leg := col.darkened(0.14)
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.07, sh), Vector2(w * 0.93, sh), Vector2(w, h), Vector2(w * 0.76, h),
			Vector2(w * 0.68, h * 0.6), Vector2(w * 0.32, h * 0.6), Vector2(w * 0.24, h), Vector2(0, h)]), leg)
		# lỗ thoáng trên hai chân
		draw_rect(Rect2(w * 0.1, sh + h * 0.12, w * 0.1, h * 0.2), leg.darkened(0.35))
		draw_rect(Rect2(w * 0.8, sh + h * 0.12, w * 0.1, h * 0.2), leg.darkened(0.35))
		# mép trong của vòm khoét
		draw_line(Vector2(w * 0.32, h * 0.6), Vector2(w * 0.68, h * 0.6), leg.darkened(0.4), 2.0)
		# mặt ghế
		var seat := StyleBoxFlat.new()
		seat.bg_color = col.lightened(0.06)
		seat.set_corner_radius_all(int(sh * 0.45))
		seat.border_color = col.darkened(0.3)
		seat.set_border_width_all(1)
		seat.anti_aliasing = true
		draw_style_box(seat, Rect2(0, 0, w, sh))
		draw_line(Vector2(w * 0.1, 2.5), Vector2(w * 0.9, 2.5), Color(1, 1, 1, 0.55), 2.0)
		# khe cầm tay giữa mặt ghế
		var slot := StyleBoxFlat.new()
		slot.bg_color = col.darkened(0.5)
		slot.set_corner_radius_all(3)
		draw_style_box(slot, Rect2(w * 0.38, sh * 0.32, w * 0.24, sh * 0.36))


# ===================== Cảnh nền vỉa hè (sảnh) =====================
## Mặt tiền phố + vỉa hè gạch đỏ + dây điện + quầy trà đá: nền cho sảnh chờ
class Scene extends Control:
	const PAVE_TOP := 452.0

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = -50
		_sign_label("TRÀ ĐÁ • NƯỚC CHÈ", Vector2(34, 74), Vector2(340, 58), Color("#d9342b"), Color("#ffd84a"), 30)
		_sign_label("Hướng dương • Kẹo lạc • Bánh mì", Vector2(34, 132), Vector2(340, 22), Color("#d9342b"), Color("#fff4da"), 13)
		_sign_label("SỬA XE • BƠM VÁ", Vector2(905, 74), Vector2(340, 58), Color("#1f6fd0"), Color("#ffffff"), 30)
		_sign_label("Thay nhớt • Vá săm 24/7", Vector2(905, 132), Vector2(340, 22), Color("#1f6fd0"), Color("#ffe9a8"), 13)
		var props := [
			["res://assets/05_Environment_And_VFX/deco_pole.png", Vector2(22, 300), 1.5],
			["res://assets/05_Environment_And_VFX/deco_chairs.png", Vector2(185, 590), 1.45],
			["res://assets/04_Items_And_Currency/item_tra_da.png", Vector2(300, 640), 0.7],
			["res://assets/05_Environment_And_VFX/deco_banh_mi.png", Vector2(1105, 560), 1.2],
			["res://assets/05_Environment_And_VFX/veh_cub.png", Vector2(1010, 640), 1.15],
			["res://assets/05_Environment_And_VFX/veh_dream.png", Vector2(1225, 655), 1.1],
		]
		for d in props:
			var s := Sprite2D.new()
			s.texture = UIKit.tex(d[0])
			s.position = d[1]
			s.scale = Vector2.ONE * d[2]
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(s)

	func _sign_label(text: String, pos: Vector2, sz: Vector2, bg: Color, fg: Color, fs: int) -> void:
		var p := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = bg
		st.border_color = bg.darkened(0.45)
		st.set_border_width_all(3)
		st.set_corner_radius_all(3)
		st.shadow_color = Color(0, 0, 0, 0.3)
		st.shadow_size = 1
		st.shadow_offset = Vector2(0, 4)
		p.add_theme_stylebox_override("panel", st)
		p.position = pos
		p.custom_minimum_size = sz
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.text = text
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", UIKit.sign_font())
		l.add_theme_font_size_override("font_size", fs)
		l.add_theme_color_override("font_color", fg)
		l.add_theme_constant_override("outline_size", 5 if fs > 20 else 0)
		l.add_theme_color_override("font_outline_color", bg.darkened(0.5))
		p.add_child(l)
		add_child(p)

	func _draw() -> void:
		var W := size.x if size.x > 0 else 1280.0
		var H := size.y if size.y > 0 else 720.0
		var rng := RandomNumberGenerator.new()
		rng.seed = 36
		# Tường vôi vàng, loang ố
		draw_rect(Rect2(0, 0, W, PAVE_TOP), Color("#ecc25c"))
		for k in 40:
			var c := Vector2(rng.randf() * W, rng.randf() * PAVE_TOP)
			_blob(c, 14 + rng.randf() * 34, Color(0.45, 0.3, 0.05, 0.03 + rng.randf() * 0.03))
		# chân tường xi măng
		draw_rect(Rect2(0, PAVE_TOP - 26, W, 26), Color("#9c958b"))
		draw_line(Vector2(0, PAVE_TOP - 26), Vector2(W, PAVE_TOP - 26), Color("#6f6a63"), 2)
		# Hai mặt tiền: cửa cuốn trái, cửa hàng sửa xe phải (cửa cuốn kéo nửa)
		_shopfront(Rect2(30, 160, 350, PAVE_TOP - 26 - 160), 1.0)
		_shopfront(Rect2(900, 160, 350, PAVE_TOP - 26 - 160), 0.45)
		# mái bạt sọc xanh trắng
		_awning(Rect2(18, 156, 374, 46), Color("#1f6fd0"))
		_awning(Rect2(888, 156, 374, 46), Color("#d9342b"))
		# biển số nhà xanh
		draw_rect(Rect2(408, 182, 46, 30), Color("#1f4fa0"))
		draw_rect(Rect2(408, 182, 46, 30), Color.WHITE, false, 2)
		draw_string(UIKit.sign_font(), Vector2(414, 205), "36", HORIZONTAL_ALIGNMENT_CENTER, 34, 20, Color.WHITE)
		# Vỉa hè gạch đỏ phối cảnh
		var vp := Vector2(W * 0.5, PAVE_TOP - 260)
		var rows := 7
		var ys: Array[float] = []
		for r in rows + 1:
			ys.append(PAVE_TOP + (H - PAVE_TOP) * pow(float(r) / rows, 1.35))
		var cols := 26
		for r in rows:
			for cidx in cols:
				var xb0 := -900.0 + cidx * 120.0
				var xb1 := xb0 + 120.0
				var q := PackedVector2Array([_pv(vp, xb0, ys[r], H), _pv(vp, xb1, ys[r], H), _pv(vp, xb1, ys[r + 1], H), _pv(vp, xb0, ys[r + 1], H)])
				var tone := 0.9 + rng.randf() * 0.16
				var base := Color("#c4795a") if (r + cidx) % 2 == 0 else Color("#b86c50")
				if rng.randf() < 0.05:
					base = Color("#8f8a82")  # viên gạch thay tạm bằng xi măng
				draw_colored_polygon(q, Color(base.r * tone, base.g * tone, base.b * tone))
				var ql := q.duplicate()
				ql.append(q[0])
				draw_polyline(ql, Color("#7d4a36"), 1.6)
		# mép bó vỉa
		draw_rect(Rect2(0, H - 14, W, 14), Color("#a9a49b"))
		draw_line(Vector2(0, H - 14), Vector2(W, H - 14), Color("#e2ddd2"), 2)
		# lá bàng rụng trên vỉa hè
		for k in 26:
			var p := Vector2(rng.randf() * W, PAVE_TOP + 20 + rng.randf() * (H - PAVE_TOP - 40))
			draw_set_transform(p, rng.randf() * TAU, Vector2(1, 0.55))
			Street.draw_leaf(self, Vector2.ZERO, 7 + rng.randf() * 6, Street.LEAF_COLORS[rng.randi() % Street.LEAF_COLORS.size()].darkened(0.1))
		draw_set_transform(Vector2.ZERO)
		# vỏ hướng dương quanh chỗ ngồi
		for k in 40:
			var p2 := Vector2(120 + rng.randf() * 260, 600 + rng.randf() * 90)
			draw_set_transform(p2, rng.randf() * TAU, Vector2.ONE)
			draw_colored_polygon(PackedVector2Array([Vector2(-3, 0), Vector2(0, -1.6), Vector2(3, 0), Vector2(0, 1.6)]), Color("#2b2622"))
			draw_line(Vector2(-2, 0), Vector2(2, 0), Color("#d8d2c4"), 0.8)
		draw_set_transform(Vector2.ZERO)
		# Dây điện từ cột điện vắt qua phố
		for k in 6:
			var y := 150.0 + k * 9.0
			Street.draw_wire(self, Vector2(40, y), Vector2(W + 40, 40.0 + k * 14.0), 60.0 + k * 8.0, 2.0 + (k % 3) * 0.8, Color("#1a1a1c"))
		# một bó dây rối quấn quanh cột
		for k in 5:
			Street.draw_wire(self, Vector2(10, 190 + k * 6), Vector2(70, 200 + k * 4), 26.0 + k * 6.0, 2.0, Color("#202022"))

	func _pv(vp: Vector2, xb: float, y: float, H: float) -> Vector2:
		var t := (y - vp.y) / (H - vp.y)
		return Vector2(vp.x + (xb - vp.x) * t, y)

	func _blob(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for k in 12:
			var a := k / 12.0 * TAU
			pts.append(c + Vector2(cos(a) * r, sin(a) * r * 0.7) * (0.8 + 0.2 * sin(a * 3.0 + r)))
		draw_colored_polygon(pts, col)

	func _shopfront(r: Rect2, shutter: float) -> void:
		# lòng cửa hàng tối
		draw_rect(r, Color("#3a2a20"))
		# kệ hàng lờ mờ bên trong
		for k in 3:
			draw_rect(Rect2(r.position.x + 20, r.position.y + 70 + k * 60, r.size.x - 40, 6), Color("#5a4232"))
		# hộp cuốn + cửa cuốn
		draw_rect(Rect2(r.position.x - 6, r.position.y - 8, r.size.x + 12, 16), Color("#6b7075"))
		var sh := r.size.y * shutter
		draw_rect(Rect2(r.position.x, r.position.y + 8, r.size.x, sh - 8), Color("#a6adb3"))
		var y := r.position.y + 12
		while y < r.position.y + sh:
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color("#7f878e"), 1.5)
			y += 7
		draw_rect(Rect2(r.position.x, r.position.y + sh - 6, r.size.x, 6), Color("#5c6268"))
		draw_rect(r, Color("#2b2b2b"), false, 3)

	func _awning(r: Rect2, col: Color) -> void:
		var n := 12
		var w := r.size.x / n
		for k in n:
			var c := col if k % 2 == 0 else Color("#f4f1ea")
			var x0 := r.position.x + k * w
			draw_colored_polygon(PackedVector2Array([Vector2(x0, r.position.y), Vector2(x0 + w, r.position.y), Vector2(x0 + w + 2, r.end.y), Vector2(x0 + 2, r.end.y)]), c)
		# mép rèm lượn sóng
		for k in n:
			var x0 := r.position.x + k * w + 2
			draw_circle(Vector2(x0 + w * 0.5, r.end.y), w * 0.5, col if k % 2 == 0 else Color("#f4f1ea"))
		draw_line(r.position, Vector2(r.end.x, r.position.y), col.darkened(0.4), 3)
