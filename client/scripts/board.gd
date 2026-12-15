## Bàn cờ isometric v2 — vẽ trong hệ tọa độ của ảnh tham chiếu 2000×1125
## (archive/board_v2_source). Mặt bàn, ô, dải màu, tên ô vẽ bằng code; lớp trung tâm,
## 4 công trình góc và biểu tượng ô lấy từ ảnh (tools/extract_board_v2.py).
## Node này được scale/dịch bởi màn chơi để vừa màn hình.
class_name BoardView
extends Node2D

signal tile_clicked(index: int)
signal tile_hovered(index: int)
## Quân đang di chuyển (toạ độ cục bộ của bàn cờ) — để camera bám theo
signal pawn_moving(id: String, pos: Vector2)
signal pawn_stopped(id: String, tile: int)
## Mọi quân đã đứng yên (không còn đi, không chờ xúc xắc) → lúc này mới hiện hộp thoại
signal idle

# ----- Hình học (khớp tools/board_v2_geom.py) -----
const T := Vector2(998, 70)
const R := Vector2(1968, 568)
const B := Vector2(998, 1074)
const L := Vector2(32, 568)
const N := 13.0
const C := 2.1   # ô góc (và chiều sâu ô cạnh) to hơn để công trình góc nằm gọn trong ô
const W := (N - 2.0 * C) / 9.0
const BAND := 0.42
const THICK := 26.0

const ASSET := "res://assets/06_Board_V2/%s.png"
const MINT := Color("#d6e9d5")
const MINT_DARK := Color("#c6ddc4")
const LINE := Color("#7d6b52")
## Ô đất: nền kem sáng; ô đặc biệt: xanh bạc hà; rãnh giữa các ô: xanh đậm
const TILE_LAND := Color("#fffdf6")
const TILE_SPECIAL := Color("#d3ead2")
const TILE_CORNER := Color("#e3f1da")
const TILE_BEACH := Color("#d4f1fb")
const BEACH_COLOR := Color("#0ea5e9")
const GROOVE := Color("#b9a98e")
const GAP := 0.045
const INNER := Color("#ecdcbd")
const STRIP_BG := Color("#fffaf0")
const GROUP_COLOR := {
	"HONG": Color("#ec5fa8"), "CAM": Color("#f7943a"), "NAU": Color("#9a5b34"), "TIM": Color("#9b59d0"),
	"XANH_LA": Color("#2fb35a"), "XANH_DUONG": Color("#2f7fd9"), "DO": Color("#e2413f"), "VANG": Color("#f2c935"),
}
## Biểu tượng ô đích ← ô nguồn trong ảnh (cạnh song song để hình nằm đúng chiều)
const ICON_SRC := {
	2: 7, 17: 36, 36: 36,        # Cơ Hội: dấu ?
	12: 12,                      # Điện Lực
	5: 5, 25: 5, 15: 4,          # Bến xe / Ga
	39: 31,                      # Landmark 81
	16: 24,                      # Phố cổ Hội An
}
const BOARD_BEACHES := [7, 22, 33]
const HOUSE_TEX := ["", "house_lv1", "house_lv2", "house_lv3", "house_tower"]
const SLOTS := [Vector2(-26, -6), Vector2(22, -10), Vector2(-6, 14), Vector2(30, 12)]
const PAWN_HEIGHT := 104.0
## Bố cục một ô (d: 0 = mép ngoài → 1 = mép trong): tên ở giữa, dải giá sát mép trong
const STRIP_D := 0.64          # dải giá chiếm d ∈ [STRIP_D, 1]
const NAME_D := 0.34
const CORNER_FOOT_DY := 52.0   # chân công trình lệch xuống từ tâm bệ
const CORNER_SCALE := {0: 0.9, 10: 0.86, 20: 1.3, 30: 0.95}
## Bệ góc lòi ra ngoài bàn (đơn vị ô): nhà tù lòi xuống trái, sân bay lòi xuống phải, sân vận động lòi lên trên
const CORNER_EXT := {10: 1.15, 20: 1.2, 30: 1.15}
const PLATFORM_THICK := 22.0
const PLATFORM_TOP := {10: Color("#d9d6cf"), 20: Color("#bfe3b0"), 30: Color("#dde3ea")}

var board: Array = []
var manifest: Dictionary = {}
var decor: Node2D             # lớp trên mặt bàn (dưới quân cờ)
var objects: Node2D           # nhà, vật cản, quân cờ (sắp xếp theo chiều sâu)
var tile_owner: Array[Polygon2D] = []
var tile_shade: Array[Polygon2D] = []
var tile_house: Array[Sprite2D] = []
var tile_plate: Array = []        # biển tên từng ô (PanelContainer hoặc null)
var festival_marks := {}  # tile -> Label "🎉 LỄ HỘI"
var tile_extra: Array[Sprite2D] = []
var highlight: Line2D
var pawns := {}
var pawn_tile := {}
var _anim_busy := {}
var _queue := {}
var _hold := {}      # id -> true: xúc xắc đang lăn, chưa được đặt quân theo snapshot
var _target_marks := {}  # id -> Node2D con trỏ ô đích
var _hover := -1


# ================= Hình học =================
static func P(s: float, t: float) -> Vector2:
	return T + (R - T) * (s / N) + (L - T) * (t / N)


static func tile_rect(i: int) -> Array:
	if i == 0: return [N - C, N, N - C, N]
	if i < 10: return [N - C - i * W, N - C - (i - 1) * W, N - C, N]
	if i == 10: return [0.0, C, N - C, N]
	if i < 20:
		var k := i - 10
		return [0.0, C, N - C - k * W, N - C - (k - 1) * W]
	if i == 20: return [0.0, C, 0.0, C]
	if i < 30:
		var k2 := i - 20
		return [C + (k2 - 1) * W, C + k2 * W, 0.0, C]
	if i == 30: return [N - C, N, 0.0, C]
	var k3 := i - 30
	return [N - C, N, C + (k3 - 1) * W, C + k3 * W]


## Bệ góc [s0, s1, t0, t1]: ô góc kéo dài ra phía ngoài bàn (xa các ô kế bên)
static func platform_rect(k: int) -> Array:
	var e: float = CORNER_EXT.get(k, 0.0)
	match k:
		10: return [0.0, C, N - C, N + e]
		20: return [-e, C, -e, C]
		30: return [N - C, N + e, 0.0, C]
	return tile_rect(k)


static func platform_center(k: int) -> Vector2:
	var r := platform_rect(k)
	return P((r[0] + r[1]) * 0.5, (r[2] + r[3]) * 0.5)


static func tile_poly(i: int) -> PackedVector2Array:
	var r := tile_rect(i)
	return PackedVector2Array([P(r[0], r[2]), P(r[1], r[2]), P(r[1], r[3]), P(r[0], r[3])])


## Điểm trong ô theo tỉ lệ: u dọc cạnh bàn (0..1), d theo chiều sâu từ mép ngoài (0) vào trong (1)
static func tile_point(i: int, u: float, d: float) -> Vector2:
	var r := tile_rect(i)
	var side := i / 10
	if i % 10 == 0:
		return P(lerpf(r[0], r[1], 0.5), lerpf(r[2], r[3], 0.5))
	match side:
		0: return P(lerpf(r[1], r[0], u), lerpf(r[3], r[2], d))
		1: return P(lerpf(r[0], r[1], d), lerpf(r[3], r[2], u))
		2: return P(lerpf(r[0], r[1], u), lerpf(r[2], r[3], d))
		_: return P(lerpf(r[1], r[0], d), lerpf(r[2], r[3], u))


static func tile_pos(i: int) -> Vector2:
	return tile_point(i, 0.5, 0.5)


## Tâm công trình góc (cổng Xuất Phát đặt sát góc ngoài để không che dải giá ô 1 và ô 39)
static func corner_center(k: int) -> Vector2:
	match k:
		0: return P(N - 0.5, N - 0.5)
		10: return platform_center(10) + Vector2(-4, 6)
		20: return platform_center(20) + Vector2(0, -6)
		30: return platform_center(30) + Vector2(0, 4)
	return tile_pos(k)


## Chỗ quân cờ đứng: ô thường lệch về phía không có biển tên; ô góc đứng ở khoảng trống của công trình
## (sân trong nhà tù, giữa sân vận động, sân đỗ sân bay, trong ô Xuất Phát phía sau cổng)
static func stand_pos(i: int) -> Vector2:
	match i:
		0: return P(N - 1.3, N - 1.3)
		10: return corner_center(10) + CornerArt.spot("jail") * float(CORNER_SCALE[10])
		20: return corner_center(20) + Vector2(0, 8)
		30: return corner_center(30) + CornerArt.spot("airport") * float(CORNER_SCALE[30])
	return tile_point(i, 0.5, 0.42)


# ================= Dựng bàn cờ =================
func build(p_board: Array) -> void:
	board = p_board
	for c in get_children():
		c.queue_free()
	tile_owner.clear(); tile_shade.clear(); tile_house.clear(); tile_extra.clear(); festival_marks.clear(); tile_plate.clear()
	pawns.clear(); pawn_tile.clear(); _hold.clear(); _target_marks.clear(); _prev_level.clear(); _prev_owner.clear()
	var f := FileAccess.open("res://assets/06_Board_V2/manifest.json", FileAccess.READ)
	manifest = JSON.parse_string(f.get_as_text()) if f else {}
	decor = Node2D.new()
	add_child(decor)
	objects = Node2D.new()
	objects.y_sort_enabled = true
	add_child(objects)

	# Lớp trung tâm (đường vòng, địa danh, xe cộ): thu lại theo lòng bàn (ô góc to hơn bản vẽ gốc 1.72)
	var shrink := (N - 2.0 * C) / (N - 2.0 * 1.72)
	var ctr := P(N * 0.5, N * 0.5)
	var cen: Dictionary = manifest.get("center", {})
	if not cen.is_empty():
		var cd := _sprite("center_decor", ctr + (Vector2(cen["x"], cen["y"]) - ctr) * shrink)
		cd.scale = Vector2.ONE * shrink
		# thành phố + mặt nước giữa bàn: làm nét lại sau khi thu nhỏ
		var vm := ShaderMaterial.new()
		vm.shader = load("res://shaders/vivid.gdshader")
		cd.material = vm
		decor.add_child(cd)
	# Logo + bộ thẻ đặt lại vị trí để chừa chỗ khu điều khiển giữa bàn
	_prop("logo", ctr + (Vector2(1000, 292) - ctr) * shrink, 0.68)
	# (bỏ chồng thẻ Cơ Hội giữa bàn: hay bị nhà ở cạnh gần che; thẻ vẫn bật lên khi rút)
	_street_props()

	for i in 40:
		_build_tile(i)

	# Công trình 4 góc: đứng gọn giữa ô góc (ô góc đã phóng to), gốc lùi sau tâm ô để quân đứng góc luôn ở phía trước
	var tops := {}
	# Công trình vẽ bằng code (nét, không lỗi cắt ảnh): cổng Xuất Phát, nhà tù, sân bay
	_corner_art("go", 0, corner_center(0))
	tops[10] = _corner_art("jail", 10, corner_center(10))
	tops[30] = _corner_art("airport", 30, corner_center(30))
	# Góc 20: Sân Vận Động Trống Đồng (vẽ bằng code)
	var st := Stadium.new()
	st.scale = Vector2.ONE * CORNER_SCALE[20]
	st.position = corner_center(20)
	tops[20] = st.position - Vector2(0, (Stadium.RY + 6.0) * CORNER_SCALE[20])  # tính trước khi chuyển lớp
	_stand(st, platform_center(20) + Vector2(0, -30))
	# Tên công trình đặt ngay phía trên nóc mỗi công trình góc
	_corner_label(10, "NHÀ TÙ / THĂM NUÔI", tops[10])
	_corner_label(20, "SÂN VẬN ĐỘNG TRỐNG ĐỒNG", tops[20])
	_corner_label(30, "SÂN BAY QUỐC TẾ", tops[30])

	highlight = Line2D.new()
	highlight.width = 6
	highlight.default_color = Color("#f59e0b")
	highlight.closed = true
	highlight.visible = false
	decor.add_child(highlight)
	_make_clouds()
	queue_redraw()


func _sprite(name: String, top_left: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = UIKit.tex(ASSET % name)
	s.centered = false
	s.position = top_left
	return s


func _prop(name: String, center: Vector2, scale_f: float) -> void:
	var s := Sprite2D.new()
	s.texture = UIKit.tex(ASSET % name)
	s.position = center
	s.scale = Vector2.ONE * scale_f
	decor.add_child(s)


func _build_tile(i: int) -> void:
	var def: Dictionary = board[i] if i < board.size() else {}
	var poly := tile_poly(i)
	# lớp tối khi thế chấp
	var shade := Polygon2D.new()
	shade.polygon = poly
	shade.color = Color(0.1, 0.1, 0.1, 0.38)
	shade.visible = false
	decor.add_child(shade)
	tile_shade.append(shade)
	# Biểu tượng (chỉ ô đặc biệt / bến xe / biển / điện nước; ô thành phố để trống cho gọn, nhà mọc lên khi mua)
	# Gốc đặt ở mép sao cho hình vươn lên KHÔNG đè chữ: cạnh gần người xem → mép ngoài, cạnh xa → giữa ô
	var far := i / 10 == 1 or i / 10 == 2
	var ibase := tile_point(i, 0.5, 0.46 if far else 0.08)
	var kind0: String = def.get("kind", "")
	if kind0 != "PROPERTY":
		if ICON_SRC.has(i):
			var src: int = ICON_SRC[i]
			var info: Dictionary = manifest.get("tiles", {}).get(str(src), {})
			if not info.is_empty():
				# thu cho vừa bề ngang ô (không tràn sang ô bên cạnh)
				# cạnh xa: nhỏ hơn để hình không lấn sang dải tên ở mép trong
				var sc := minf(0.78, (W - 2.0 * GAP) * ((R - T) / N).length() * (0.62 if far else 0.82) / float(info["w"]))
				var ic := _sprite("tile_%d" % src, ibase - Vector2(info["w"] * 0.5, info["h"] * 0.92) * sc)
				ic.scale *= sc
				_stand(ic, ibase)
		elif i == 4:
			var m := Sprite2D.new()
			m.texture = UIKit.tex(ASSET % "money")
			m.scale = Vector2(0.34, 0.34)
			m.position = ibase + Vector2(0, -m.texture.get_height() * 0.34 * 0.45 if m.texture else -30)
			_stand(m, ibase)
		elif i == 38:
			var cup := Sprite2D.new()
			cup.texture = UIKit.tex("res://assets/04_Items_And_Currency/item_tra_da.png")
			cup.scale = Vector2(0.5, 0.5)
			cup.position = ibase + Vector2(0, -24)
			_stand(cup, ibase)
		elif BOARD_BEACHES.has(i):
			_emoji_icon("🏖", 50, ibase)
		elif i == 28:
			_emoji_icon("🚰", 38, ibase)
	# biển tên vẽ sau hình minh họa (nằm trên hình) nhưng vẫn dưới lớp quân cờ/nhà
	if i % 10 != 0:
		_tile_label(i, def)
	else:
		tile_plate.append(null)
	# chủ đất
	var own := Polygon2D.new()
	var pts := PackedVector2Array()
	for a in 16:
		pts.append(Vector2(cos(a * TAU / 16) * 16, sin(a * TAU / 16) * 8))
	# ô có chủ: phủ nhẹ màu chủ đất lên phần mặt ô (dưới chữ)
	if i % 10 != 0:
		own.polygon = PackedVector2Array([tile_point(i, 0.05, 0.04), tile_point(i, 0.95, 0.04), tile_point(i, 0.95, STRIP_D - 0.01), tile_point(i, 0.05, STRIP_D - 0.01)])
	else:
		own.polygon = PackedVector2Array()
	own.visible = false
	decor.add_child(own)
	decor.move_child(own, 0)  # dưới tên ô và dải màu
	tile_owner.append(own)
	# nhà + vật cản (theo chiều sâu cùng quân cờ)
	var house := Sprite2D.new()
	var far_side := i / 10 == 1 or i / 10 == 2
	# nhà mọc ở mép ô, vươn ra ngoài phần chữ (cạnh xa: mép ngoài; cạnh gần: mép trong, hướng vào giữa bàn)
	house.position = tile_point(i, 0.5, 0.06 if far_side else 0.97)
	house.offset = Vector2(0, -42)
	house.scale = Vector2(0.95, 0.95)
	house.visible = false
	objects.add_child(house)
	tile_house.append(house)
	var extra := Sprite2D.new()
	extra.position = tile_point(i, 0.25, 0.4)
	extra.offset = Vector2(0, -40)
	extra.scale = Vector2(0.55, 0.55)
	extra.visible = false
	objects.add_child(extra)
	tile_extra.append(extra)


## Tên + giá in thẳng lên mặt ô, chữ chạy song song cạnh bàn (cùng một hướng đọc trên mỗi cạnh)
func _tile_label(i: int, def: Dictionary) -> void:
	var side := i / 10
	var su := (R - T) / N
	var tu := (L - T) / N
	var x_axis: Vector2
	var y_axis: Vector2
	if side == 0 or side == 2:
		x_axis = su.normalized()
		y_axis = tu.normalized()
	else:
		x_axis = -tu.normalized()
		y_axis = su.normalized()
	var depth_len := C * su.length()
	var width_len := (W - 2.0 * GAP) * su.length()
	var kind: String = def.get("kind", "")
	var buyable: bool = def.has("price")
	var gcol: Color = GROUP_COLOR.get(def.get("group", ""), BEACH_COLOR if kind == "BEACH" else Color("#5b7a6e"))

	# --- Tên ô
	var name_txt := short_name(def)
	if kind == "PROPERTY":
		var nh := _holder(i, NAME_D, x_axis, y_axis)
		var nl := _sign_text(name_txt.to_upper(), _fit_size(name_txt.to_upper(), 27, width_len * 0.94), Color("#1f2937"))
		nl.size = Vector2(width_len * 0.98, depth_len * 0.5)
		nl.position = -nl.size * 0.5
		nh.add_child(nl)

	# --- Dải giá / tên (PanelContainer: đổi màu theo chủ đất ở apply_snapshot)
	var sh := _holder(i, (STRIP_D + 1.0) * 0.5 - GAP * 0.3, x_axis, y_axis)
	var plate := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = gcol if kind == "PROPERTY" else STRIP_BG
	ps.border_color = gcol
	ps.border_width_top = 0
	ps.set_content_margin_all(0)
	ps.anti_aliasing = true
	plate.add_theme_stylebox_override("panel", ps)
	plate.set_meta("group_color", gcol)
	var pbox := Vector2(width_len, depth_len * (1.0 - STRIP_D - GAP * 0.6))
	plate.custom_minimum_size = pbox
	plate.size = pbox
	plate.position = -pbox * 0.5
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sh.add_child(plate)
	tile_plate.append(plate)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", -6)
	plate.add_child(vb)
	if kind != "PROPERTY":
		var tl := _sign_text(name_txt.to_upper(), _fit_size(name_txt.to_upper(), 23 if buyable else 25, pbox.x - 8), Color("#1f2937"))
		tl.custom_minimum_size = Vector2(pbox.x - 4, 0)
		vb.add_child(tl)
	var sub := ""
	var sub_color := Color("#14532d")
	if kind == "TAX":
		sub = ("−%d%%" % int(def["taxRate"] * 100)) if def.has("taxRate") else "−" + Game.fmt_short(def.get("tax", 0))
		sub_color = Color("#b91c1c")
	if sub != "" or buyable:
		# ô chưa có nhà: không ghi tiền (chỉ hiện tiền thuê khi đã xây / đã có chủ)
		var pl := _sign_text(sub.to_upper(), 30 if kind == "PROPERTY" else 22, sub_color)
		pl.custom_minimum_size = Vector2(pbox.x - 4, 0)
		vb.add_child(pl)
		plate.set_meta("sub_label", pl)
		plate.set_meta("sub_text", sub.to_upper())
		plate.set_meta("sub_color", sub_color)
		plate.set_meta("sub_size", 30 if kind == "PROPERTY" else 22)


## Cỡ chữ lớn nhất ≤ max_size sao cho từ dài nhất vừa bề ngang (không ngắt giữa từ như "LANDM/ARK")
func _fit_size(text: String, max_size: int, width: float) -> int:
	var f := UIKit.sign_font()
	var size := max_size
	while size > 14:
		var ok := true
		for word in text.split(" "):
			if f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
				ok = false
				break
		if ok:
			break
		size -= 1
	return size


func _holder(i: int, d: float, x_axis: Vector2, y_axis: Vector2) -> Node2D:
	var h := Node2D.new()
	h.transform = Transform2D(x_axis, y_axis, tile_point(i, 0.5, d))
	decor.add_child(h)
	return h


func _sign_text(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UIKit.sign_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return l


func _emoji_icon(e: String, size: int, base: Vector2) -> void:
	var l := Label.new()
	l.text = e
	l.add_theme_font_size_override("font_size", size)
	l.position = base + Vector2(-size * 0.62, -size * 1.2)
	_stand(l, base)


static func bold_font() -> Font:
	return UIKit.black_font()


func _flat_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", bold_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	l.add_theme_constant_override("line_spacing", -4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l


## Tên gọn để in trên ô: bỏ "Đường"/"Phố" (trừ Phố Cổ), bỏ phần trong ngoặc
static func short_name(def: Dictionary) -> String:
	var n: String = def.get("name", "")
	var paren := n.find(" (")
	if paren > 0:
		n = n.substr(0, paren)
	if n.begins_with("Đường "):
		n = n.substr(6)
	elif n.begins_with("Phố ") and not n.begins_with("Phố Cổ"):
		n = n.substr(4)
	const SHORT := {"Biển Vũng Tàu": "Vũng Tàu", "Biển Mỹ Khê": "Mỹ Khê", "Biển Phú Quốc": "Phú Quốc", "Bến Xe Miền Đông": "BX Miền Đông", "Bến Xe Mỹ Đình": "BX Mỹ Đình", "Nhà Thờ Đức Bà": "Nhà Thờ Đức Bà",
		"Thuế Thu Nhập": "Thuế", "Thuế Đặc Biệt / Trà Đá": "Trà Đá", "Phố Cổ Hội An": "Hội An"}
	n = SHORT.get(n, n)
	return n.to_upper()


func _corner_label(_i: int, text: String, top_center: Vector2) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", UIKit.sign_font())
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", Color("#fff7d6"))
	lbl.add_theme_constant_override("outline_size", 9)
	lbl.add_theme_color_override("font_outline_color", Color("#3b1f0e"))
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	lbl.add_theme_constant_override("shadow_offset_y", 3)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.size = Vector2(380, 34)
	lbl.position = Vector2(clampf(top_center.x, 200.0, 1880.0), top_center.y) - Vector2(190, 40)
	lbl.z_index = 20  # nổi trên lớp công trình/quân cờ
	decor.add_child(lbl)


## Công trình góc vẽ bằng code đặt tại center (tâm bệ); trả về điểm giữa nóc để đặt tên
func _corner_art(kind: String, corner: int, center: Vector2) -> Vector2:
	var art := CornerArt.new(kind)
	art.scale = Vector2.ONE * float(CORNER_SCALE[corner])
	art.position = center
	var top := center + art.top_point() * art.scale
	_stand(art, center + Vector2(0, -30))
	return top


## Hình công trình góc: chân (giữa đáy ảnh) đặt tại foot, phóng theo sc; trả về điểm giữa nóc
func _corner_sprite(tex_name: String, corner: int, foot: Vector2, sc: float) -> Vector2:
	var tex: Texture2D = UIKit.tex(ASSET % tex_name)
	var sz := tex.get_size() if tex else Vector2(200, 180)
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.scale = Vector2.ONE * sc
	spr.position = foot - Vector2(sz.x * 0.5, sz.y) * sc
	_stand(spr, platform_center(corner) + Vector2(0, -30))
	return foot - Vector2(0, sz.y * sc)


## Đặt vật đứng (hình minh họa, công trình) vào lớp sắp theo chiều sâu; base = điểm chân vật trên mặt bàn
func _stand(node: CanvasItem, base: Vector2) -> void:
	var h := Node2D.new()
	h.position = base
	objects.add_child(h)
	node.set("position", node.get("position") - base)
	h.add_child(node)


# ================= Vẽ mặt bàn =================
func _draw() -> void:
	# Vỉa hè gạch đỏ quanh bàn cờ (vẽ theo trục bàn để khớp phối cảnh)
	var view := Rect2(-2400, -1600, 6800, 4400)  # rộng để camera phóng to không lộ mép
	draw_rect(view, Color("#c7b597"))
	var su := (R - T) / N
	var tu := (L - T) / N
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	for a in range(-22, 36):
		for b in range(-20, 34):
			var o := T + su * a + tu * b
			if o.x < -900 or o.x > 2900 or o.y < -700 or o.y > 1800:
				continue
			if a >= 0 and a < N and b >= 0 and b < N:
				continue  # nằm dưới bàn cờ
			var tone := 0.96 + rng.randf() * 0.06
			var base := Color("#dccbae") if (a + b) % 2 == 0 else Color("#d3c1a3")
			if rng.randf() < 0.045:
				base = Color("#c9c4ba")  # viên vá xi măng
			draw_colored_polygon(PackedVector2Array([o, o + su, o + su + tu, o + tu]), Color(base.r * tone, base.g * tone, base.b * tone))
			if rng.randf() < 0.06:  # vết nứt
				var c0 := o + su * rng.randf() + tu * rng.randf()
				draw_polyline(PackedVector2Array([c0, c0 + su * 0.3 + tu * 0.1, c0 + su * 0.45 + tu * 0.35]), Color(0.35, 0.25, 0.15, 0.25), 1.5)
	var grout := Color("#b9a282")
	for k in range(-22, 36):
		draw_line(T + su * k + tu * -20, T + su * k + tu * 34, grout, 2.0)
	for k in range(-20, 34):
		draw_line(T + tu * k + su * -22, T + tu * k + su * 36, grout, 2.0)
	# lá bàng rụng + vỏ hướng dương
	for k in 70:
		var p := Vector2(-500 + rng.randf() * 3000, -300 + rng.randf() * 1700)
		if tile_at(p) >= 0 or _inside_board(p):
			continue
		draw_set_transform(p, rng.randf() * TAU, Vector2(1, 0.55))
		Street.draw_leaf(self, Vector2.ZERO, 14 + rng.randf() * 10, Street.LEAF_COLORS[rng.randi() % Street.LEAF_COLORS.size()].darkened(0.08))
	for k in 90:
		var p2 := Vector2(430 + rng.randf() * 330, 110 + rng.randf() * 140) if k < 60 else Vector2(1330 + rng.randf() * 260, 150 + rng.randf() * 120)
		if _inside_board(p2):
			continue
		draw_set_transform(p2, rng.randf() * TAU, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), Vector2(0, -2.6), Vector2(5, 0), Vector2(0, 2.6)]), Color("#2b2622"))
		draw_line(Vector2(-3.5, 0), Vector2(3.5, 0), Color("#d8d2c4"), 1.2)
	draw_set_transform(Vector2.ZERO)
	# Bóng + thành bàn
	var drop := Vector2(0, THICK)
	draw_colored_polygon(PackedVector2Array([L + Vector2(10, 18), B + Vector2(0, 30), R + Vector2(-10, 18), B + Vector2(0, 50)]), Color(0, 0, 0, 0.10))
	draw_colored_polygon(PackedVector2Array([L, B, B + drop, L + drop]), Color("#7c5a43"))
	draw_colored_polygon(PackedVector2Array([B, R, R + drop, B + drop]), Color("#6a4b37"))
	draw_colored_polygon(PackedVector2Array([L, B, B + Vector2(0, 7), L + Vector2(0, 7)]), Color("#5f857a"))
	draw_colored_polygon(PackedVector2Array([B, R, R + Vector2(0, 7), B + Vector2(0, 7)]), Color("#527468"))
	# Lòng bàn
	draw_colored_polygon(PackedVector2Array([P(C, C), P(N - C, C), P(N - C, N - C), P(C, N - C)]), INNER)
	# Vành ô: nền rãnh tối, mỗi ô là một tấm nổi tách rời
	var ring_outer := PackedVector2Array([T, R, B, L])
	draw_colored_polygon(ring_outer, GROOVE)
	draw_colored_polygon(PackedVector2Array([P(C, C), P(N - C, C), P(N - C, N - C), P(C, N - C)]), INNER)
	# Bệ góc lòi ra ngoài: bóng → thành bệ → mặt bệ (các ô cạnh vẽ sau sẽ phủ lên phần thành sát ô)
	for k in [10, 20, 30]:
		var r := platform_rect(k)
		var g := GAP
		var top := PackedVector2Array([P(r[0] + g, r[2] + g), P(r[1] - g, r[2] + g), P(r[1] - g, r[3] - g), P(r[0] + g, r[3] - g)])
		var sh := PackedVector2Array()
		var side := PackedVector2Array()
		for v in top:
			sh.append(v + Vector2(14, PLATFORM_THICK + 16))
			side.append(v + Vector2(0, PLATFORM_THICK))
		draw_colored_polygon(sh, Color(0.2, 0.12, 0.04, 0.18))
		draw_colored_polygon(side, Color("#8a7a62"))
		# hai mặt thành phía trước (đậm nhạt khác nhau cho khối nổi)
		draw_colored_polygon(PackedVector2Array([top[3], top[2], side[2], side[3]]), Color("#9c8a6c"))
		draw_colored_polygon(PackedVector2Array([top[2], top[1], side[1], side[2]]), Color("#857458"))
		draw_colored_polygon(top, PLATFORM_TOP[k])
		# viền trong + họa tiết mặt bệ (sân cỏ kẻ sọc / sân gạch / bê tông)
		var inner := PackedVector2Array([P(r[0] + 0.16, r[2] + 0.16), P(r[1] - 0.16, r[2] + 0.16), P(r[1] - 0.16, r[3] - 0.16), P(r[0] + 0.16, r[3] - 0.16)])
		var il := inner.duplicate()
		il.append(inner[0])
		draw_polyline(il, Color(PLATFORM_TOP[k]).darkened(0.12), 2.0)
		var steps: int = int((r[1] - r[0]) / 0.35)
		for q in steps:
			if k == 20 and q % 2 == 0:
				var sa: float = r[0] + 0.16 + q * 0.35
				var sb: float = minf(sa + 0.35, r[1] - 0.16)
				draw_colored_polygon(PackedVector2Array([P(sa, r[2] + 0.16), P(sb, r[2] + 0.16), P(sb, r[3] - 0.16), P(sa, r[3] - 0.16)]), Color(1, 1, 1, 0.07))
			elif k != 20:
				var sx: float = r[0] + 0.16 + q * 0.35
				draw_line(P(sx, r[2] + 0.16), P(sx, r[3] - 0.16), Color(0, 0, 0, 0.05), 1.0)
		draw_line(top[0], top[1], Color(1, 1, 1, 0.75), 2.0)
		draw_line(top[0], top[3], Color(1, 1, 1, 0.55), 2.0)
		var tl := top.duplicate()
		tl.append(top[0])
		draw_polyline(tl, LINE, 2.5)
	for i in 40:
		if i in [10, 20, 30]:
			continue  # đã vẽ thành bệ
		var poly := _inset_poly(i, GAP)
		var def: Dictionary = board[i] if i < board.size() else {}
		var kind: String = def.get("kind", "")
		var base: Color = TILE_CORNER if i % 10 == 0 else (TILE_LAND if kind == "PROPERTY" else (TILE_BEACH if kind == "BEACH" else TILE_SPECIAL))

		# độ dày tấm ô (mép dưới tối) → cảm giác nổi
		var thick := PackedVector2Array()
		for v in poly:
			thick.append(v + Vector2(0, 5))
		draw_colored_polygon(thick, base.darkened(0.35))
		draw_colored_polygon(poly, base)
		# vệt sáng mép trên của tấm
		draw_line(poly[0], poly[1], Color(1, 1, 1, 0.75), 2.0)
		draw_line(poly[0], poly[3], Color(1, 1, 1, 0.55), 2.0)
		var pl := poly.duplicate()
		pl.append(pl[0])
		draw_polyline(pl, LINE, 2.0)
	# Bóng đổ từ vành ô xuống khu trung tâm → tách lớp rõ ràng
	var ic := [P(C, C), P(N - C, C), P(N - C, N - C), P(C, N - C)]
	var ctr := P(N * 0.5, N * 0.5)
	for k in 4:
		var a0: Vector2 = ic[k]
		var a1: Vector2 = ic[(k + 1) % 4]
		var b0 := a0.lerp(ctr, 0.07)
		var b1 := a1.lerp(ctr, 0.07)
		draw_polygon(PackedVector2Array([a0, a1, b1, b0]), PackedColorArray([Color(0, 0, 0, 0.30), Color(0, 0, 0, 0.30), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
	var inner_line := PackedVector2Array(ic)
	inner_line.append(ic[0])
	draw_polyline(inner_line, Color("#1f2d28"), 4.0)
	var outer := PackedVector2Array([T, R, B, L, T])
	draw_polyline(outer, LINE, 4.0)


func _inside_board(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, PackedVector2Array([T + Vector2(0, -30), R + Vector2(30, 0), B + Vector2(0, 60), L + Vector2(-30, 0)]))


## Đồ quán trà đá bày trên vỉa hè quanh bàn cờ
func _street_props() -> void:
	var items := [
		["res://assets/05_Environment_And_VFX/deco_chairs.png", Vector2(565, 92), 1.3],
		["res://assets/04_Items_And_Currency/item_tra_da.png", Vector2(700, 140), 0.8],
		["res://assets/04_Items_And_Currency/item_tra_da.png", Vector2(430, 205), 0.7],
		["res://assets/05_Environment_And_VFX/veh_cub.png", Vector2(1500, 175), 1.4],
		["res://assets/04_Items_And_Currency/item_tra_da.png", Vector2(1385, 220), 0.75],
		["res://assets/05_Environment_And_VFX/deco_banh_mi.png", Vector2(575, 1015), 1.25],
		["res://assets/05_Environment_And_VFX/veh_dream.png", Vector2(1520, 1010), 1.4],
	]
	for d in items:
		var sh := Polygon2D.new()
		var pts := PackedVector2Array()
		var tex: Texture2D = UIKit.tex(d[0])
		var w: float = (tex.get_width() if tex else 80) * d[2] * 0.5
		for k in 16:
			var a := k / 16.0 * TAU
			pts.append(Vector2(cos(a) * w, sin(a) * w * 0.22))
		sh.polygon = pts
		sh.color = Color(0.2, 0.08, 0.02, 0.28)
		sh.position = d[1] + Vector2(0, (tex.get_height() if tex else 80) * d[2] * 0.44)
		decor.add_child(sh)
		var s := Sprite2D.new()
		s.texture = tex
		s.position = d[1]
		s.scale = Vector2.ONE * d[2]
		decor.add_child(s)
	# thêm vài ghế đẩu nhựa lẻ
	for st in [[Vector2(760, 70), Color("#d9342b")]]:
		var stool := Street.Stool.new(st[1], Vector2(70, 50))
		stool.position = st[0]
		stool.size = Vector2(70, 50)
		decor.add_child(stool)


## Ô thu nhỏ vào trong một chút (để lộ rãnh)
func _inset_poly(i: int, g: float) -> PackedVector2Array:
	var r := tile_rect(i)
	return PackedVector2Array([P(r[0] + g, r[2] + g), P(r[1] - g, r[2] + g), P(r[1] - g, r[3] - g), P(r[0] + g, r[3] - g)])


func _band_poly_inset(i: int, g: float) -> PackedVector2Array:
	var r := tile_rect(i)
	var b := BAND + 0.08
	match i / 10:
		0: return PackedVector2Array([P(r[0] + g, N - C + g), P(r[1] - g, N - C + g), P(r[1] - g, N - C + b), P(r[0] + g, N - C + b)])
		1: return PackedVector2Array([P(C - b, r[2] + g), P(C - g, r[2] + g), P(C - g, r[3] - g), P(C - b, r[3] - g)])
		2: return PackedVector2Array([P(r[0] + g, C - b), P(r[1] - g, C - b), P(r[1] - g, C - g), P(r[0] + g, C - g)])
		_: return PackedVector2Array([P(N - C + g, r[2] + g), P(N - C + b, r[2] + g), P(N - C + b, r[3] - g), P(N - C + g, r[3] - g)])


func _band_poly(i: int) -> PackedVector2Array:
	var r := tile_rect(i)
	match i / 10:
		0: return PackedVector2Array([P(r[0], N - C), P(r[1], N - C), P(r[1], N - C + BAND), P(r[0], N - C + BAND)])
		1: return PackedVector2Array([P(C - BAND, r[2]), P(C, r[2]), P(C, r[3]), P(C - BAND, r[3])])
		2: return PackedVector2Array([P(r[0], C - BAND), P(r[1], C - BAND), P(r[1], C), P(r[0], C)])
		_: return PackedVector2Array([P(N - C, r[2]), P(N - C + BAND, r[2]), P(N - C + BAND, r[3]), P(N - C, r[3])])


# ================= Snapshot =================
var _colors := {}
var _prev_level := {}   # tile -> cấp ở snapshot trước (để diễn nhà mọc lên)
var _prev_owner := {}
var _current_id := ""
var _clouds: Array[Sprite2D] = []


func apply_snapshot(snap: Dictionary, player_colors: Dictionary) -> void:
	_colors = player_colors
	if tile_owner.is_empty():
		return
	var first := _prev_level.is_empty()
	_current_id = snap.get("currentTurn", "") if snap.get("phase") not in ["WAITING", "GAME_OVER"] else ""
	var tiles: Array = snap.get("tiles", [])
	for i in min(tiles.size(), 40):
		var t: Dictionary = tiles[i]
		var oid = t.get("owner")
		tile_owner[i].visible = oid != null and oid != ""
		if tile_owner[i].visible:
			tile_owner[i].color = Color(player_colors.get(oid, Color.WHITE), 0.3)
		tile_shade[i].visible = t.get("mortgaged", false)
		var plate = tile_plate[i] if i < tile_plate.size() else null
		if plate != null and is_instance_valid(plate):
			var pst: StyleBoxFlat = plate.get_theme_stylebox("panel")
			var sl: Label = plate.get_meta("sub_label") if plate.has_meta("sub_label") else null
			if tile_owner[i].visible:
				var oc: Color = player_colors.get(oid, Color.WHITE)
				# ô có chủ: dải đổi sang màu chủ đất; tiền thuê chỉ hiện khi đã có nhà (ô đất thường) hoặc với bến xe/biển/điện nước
				pst.bg_color = oc
				var show_rent := int(t.get("level", 0)) > 0 or str(board[i].get("kind", "")) != "PROPERTY"
				if sl and (not show_rent or int(t.get("rent", 0)) <= 0):
					sl.text = ""
				if sl and show_rent and int(t.get("rent", 0)) > 0:
					sl.text = "THUÊ " + Game.fmt_short(float(t["rent"])).to_upper()
					sl.add_theme_color_override("font_color", Color.WHITE)
					sl.add_theme_constant_override("outline_size", 6)
					sl.add_theme_color_override("font_outline_color", oc.darkened(0.55))
					sl.add_theme_font_size_override("font_size", int(plate.get_meta("sub_size", 26)) - 6)
			else:
				pst.bg_color = plate.get_meta("group_color") if str(board[i].get("kind", "")) == "PROPERTY" else STRIP_BG
				if sl:
					sl.text = plate.get_meta("sub_text")
					sl.add_theme_color_override("font_color", plate.get_meta("sub_color"))
					sl.add_theme_constant_override("outline_size", 0)
					sl.add_theme_font_size_override("font_size", int(plate.get_meta("sub_size", 26)))
		if plate != null and is_instance_valid(plate) and int(t.get("festival", 0)) > 0:
			var fl: Label = plate.get_meta("sub_label") if plate.has_meta("sub_label") else null
			if fl:
				fl.text = ("🎉×%d  " % int(t["festival"])) + fl.text
		var lv := int(t.get("level", 0))
		tile_house[i].visible = lv > 0
		if lv > 0:
			# Nhà tô theo màu chủ đất (biến thể tạo bằng tools/recolor_houses.py)
			var base: String = HOUSE_TEX[mini(lv, 4)]
			var owned_tex := UIKit.tex("res://assets/02_Dice_And_Board/owned/%s_%s.png" % [base, _owner_hex(oid)])
			tile_house[i].texture = owned_tex if owned_tex else UIKit.tex("res://assets/02_Dice_And_Board/%s.png" % base)
			# đáy ảnh nhà chạm đúng chân (không thòng xuống che chữ trên ô)
			if tile_house[i].texture:
				tile_house[i].offset = Vector2(0, -tile_house[i].texture.get_height() * 0.5 + 4)
			# Landmark: to hơn
			var near_side: bool = i / 10 == 0 or i / 10 == 3
			var hs: float = (0.95 if lv >= 4 else 0.85) * (0.8 if near_side else 1.0)  # cạnh gần: nhỏ hơn để không chen vào giữa bàn/cổng
			tile_house[i].scale = Vector2(hs, hs)
		_set_festival(i, int(t.get("festival", 0)))
		# ---- Hiệu ứng: nhà mọc lên, mua đất, Landmark
		var owner_s: String = str(oid) if oid != null else ""
		if not first:
			if lv > int(_prev_level.get(i, 0)):
				_pop_house(i, lv, player_colors.get(oid, Color.WHITE))
			elif owner_s != "" and owner_s != _prev_owner.get(i, ""):
				FX.sparkle(decor, tile_point(i, 0.5, 0.55), player_colors.get(oid, Color.WHITE), 22)
		_prev_level[i] = lv
		_prev_owner[i] = owner_s
		var ex := tile_extra[i]
		if t.get("hasBarrier", false):
			ex.texture = UIKit.tex("res://assets/04_Items_And_Currency/item_lo_cot.png")
			ex.visible = true
		elif int(t.get("marketRounds", 0)) > 0:
			ex.texture = UIKit.tex("res://assets/05_Environment_And_VFX/deco_banh_mi.png")
			ex.visible = true
		else:
			ex.visible = false

	var players: Array = snap.get("players", [])
	for idx in players.size():
		var p: Dictionary = players[idx]
		var id: String = p["id"]
		if not pawns.has(id):
			_make_pawn(id, p, idx)
		var pawn: Node2D = pawns[id]
		pawn.visible = not p.get("isBankrupt", false)
		var spr: Sprite2D = pawn.get_node("Body/Sprite")
		pawn.get_node("Ring").visible = id == _current_id
		(pawn.get_node("Ring") as Node2D).modulate = _colors.get(id, Color.WHITE)
		spr.modulate = Color(0.6, 0.6, 0.75) if p.get("inJail", false) else Color.WHITE
		var mood: String = p.get("mood", "IDLE")
		if pawn.get_meta("mood", "IDLE") != mood:
			pawn.set_meta("mood", mood)
			var emo: String = {"HOORAY": "😄", "SAD": "😭", "JAIL": "😱"}.get(mood, "")
			if emo != "" and not first:
				show_emote(id, emo)
		pawn.get_node("Bars").visible = p.get("inJail", false)
		if not _anim_busy.get(id, false) and (_queue.get(id, []) as Array).is_empty() and not _hold.has(id):
			if pawn_tile.get(id, -1) != int(p["tileIndex"]):
				_place(id, int(p["tileIndex"]))
	for id in pawns.keys():
		if not players.any(func(p): return p["id"] == id):
			pawns[id].queue_free()
			pawns.erase(id)


# ================= Quân cờ =================
func _make_pawn(id: String, p: Dictionary, idx: int) -> void:
	var pawn := Node2D.new()
	pawn.set_meta("slot", idx)
	var shadow := Polygon2D.new()
	shadow.color = Color(0, 0, 0, 0.3)
	var pts := PackedVector2Array()
	for a in 14:
		pts.append(Vector2(cos(a * TAU / 14) * 22, sin(a * TAU / 14) * 10))
	shadow.polygon = pts
	pawn.add_child(shadow)
	# Vòng sáng dưới chân người đang tới lượt
	var ring := Node2D.new()
	ring.name = "Ring"
	ring.visible = false
	var rl := Line2D.new()
	var rp := PackedVector2Array()
	for a in 33:
		rp.append(Vector2(cos(a * TAU / 32) * 34, sin(a * TAU / 32) * 16))
	rl.points = rp
	rl.width = 5
	rl.default_color = Color(1, 1, 1, 0.95)
	ring.add_child(rl)
	pawn.add_child(ring)
	var rtw := ring.create_tween().set_loops()
	rtw.tween_property(ring, "scale", Vector2(1.18, 1.18), 0.5).set_trans(Tween.TRANS_SINE)
	rtw.tween_property(ring, "scale", Vector2(1.0, 1.0), 0.5).set_trans(Tween.TRANS_SINE)
	var spr := Sprite2D.new()
	spr.name = "Sprite"
	spr.texture = UIKit.tex(Game.CHARACTERS.get(p["character"], Game.CHARACTERS["ANH_NAM"])["tex"])
	spr.scale = Vector2.ONE * (PAWN_HEIGHT / max(1.0, spr.texture.get_height()))
	spr.offset = Vector2(0, -spr.texture.get_height() * 0.5)
	# lọc tuyến tính không mipmap: mipmap ảnh vài nhân vật bị lỗi kênh alpha → quân trông mờ như bóng ma
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Body: dùng để nén/giãn khi nhảy, Sprite: thở nhẹ khi đứng yên
	var body := Node2D.new()
	body.name = "Body"
	pawn.add_child(body)
	body.add_child(spr)
	# Thở nhẹ khi đứng yên (lệch pha theo người chơi)
	var base_sy := spr.scale.y
	var btw := spr.create_tween().set_loops()
	btw.tween_interval(0.05 + idx * 0.21)
	btw.tween_property(spr, "scale:y", base_sy * 1.035, 0.7).set_trans(Tween.TRANS_SINE)
	btw.tween_property(spr, "scale:y", base_sy, 0.7).set_trans(Tween.TRANS_SINE)
	var bars := Sprite2D.new()
	bars.name = "Bars"
	bars.texture = UIKit.tex("res://assets/01_Characters/pose_jail.png")
	bars.scale = Vector2(1.05, 1.05)
	bars.offset = Vector2(0, -45)
	bars.visible = false
	pawn.add_child(bars)
	objects.add_child(pawn)
	pawns[id] = pawn
	_place(id, int(p["tileIndex"]))


func _slot_offset(id: String) -> Vector2:
	return SLOTS[int(pawns[id].get_meta("slot", 0)) % SLOTS.size()]


func _place(id: String, tile: int) -> void:
	pawn_tile[id] = tile
	pawns[id].position = stand_pos(tile) + _slot_offset(id)


## Gọi ngay khi có kết quả xúc xắc: giữ quân ở chỗ cũ và hiện con trỏ ở ô sẽ tới
func expect_path(id: String, path: Array) -> void:
	if not pawns.has(id) or path.is_empty():
		return
	_hold[id] = true
	_show_target(id, int(path[-1]))
	# phòng khi không có animate_path theo sau
	get_tree().create_timer(4.0).timeout.connect(func():
		if _hold.has(id):
			_hold.erase(id)
			_clear_target(id)
			var p := Game.player(id)
			if not p.is_empty() and not _anim_busy.get(id, false) and pawns.has(id):
				_place(id, int(p["tileIndex"]))
			if is_idle():
				idle.emit())


func _show_target(id: String, tile: int) -> void:
	_clear_target(id)
	var color: Color = _colors.get(id, Color.WHITE)
	var m := Node2D.new()
	m.position = stand_pos(tile)
	m.z_index = 40
	var ring := Line2D.new()
	var pts := PackedVector2Array()
	for a in 25:
		pts.append(Vector2(cos(a * TAU / 24) * 46, sin(a * TAU / 24) * 22))
	ring.points = pts
	ring.width = 5
	ring.default_color = color
	m.add_child(ring)
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2(-16, -70), Vector2(16, -70), Vector2(0, -44)])
	arrow.color = color
	m.add_child(arrow)
	var outline := Line2D.new()
	outline.points = PackedVector2Array([Vector2(-16, -70), Vector2(16, -70), Vector2(0, -44), Vector2(-16, -70)])
	outline.width = 3
	outline.default_color = Color.WHITE
	m.add_child(outline)
	decor.add_child(m)
	_target_marks[id] = m
	var tw := m.create_tween().set_loops()
	tw.tween_property(arrow, "position:y", -12.0, 0.35).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(outline, "position:y", -12.0, 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_property(arrow, "position:y", 0.0, 0.35).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(outline, "position:y", 0.0, 0.35).set_ease(Tween.EASE_IN)


func _clear_target(id: String) -> void:
	if _target_marks.has(id):
		if is_instance_valid(_target_marks[id]):
			_target_marks[id].queue_free()
		_target_marks.erase(id)


func animate_path(id: String, path: Array, teleport := false, delay := 0.0) -> void:
	if not pawns.has(id) or path.is_empty():
		_hold.erase(id)
		_clear_target(id)
		if is_idle():
			idle.emit()
		return
	_enqueue(id, func():
		if delay > 0.0:
			await get_tree().create_timer(delay).timeout
		_hold.erase(id)
		await _walk(id, path, teleport))


## Xếp một việc (lật thẻ, chờ…) vào hàng đợi của quân, chạy sau các bước đi trước đó
func enqueue_action(id: String, job: Callable) -> void:
	if pawns.has(id):
		_enqueue(id, job)
	else:
		job.call()


func is_idle() -> bool:
	if not _hold.is_empty():
		return false
	for id in _anim_busy:
		if _anim_busy[id]:
			return false
	for id in _queue:
		if not (_queue[id] as Array).is_empty():
			return false
	return true


func _enqueue(id: String, job: Callable) -> void:
	if not _queue.has(id):
		_queue[id] = []
	_queue[id].append(job)
	if not _anim_busy.get(id, false):
		_run_queue(id)


func _run_queue(id: String) -> void:
	_anim_busy[id] = true
	while not (_queue[id] as Array).is_empty():
		var job: Callable = _queue[id].pop_front()
		await job.call()
	_anim_busy[id] = false
	_clear_target(id)
	var p := Game.player(id)
	if not p.is_empty() and pawns.has(id) and pawn_tile.get(id, -1) != int(p["tileIndex"]):
		_place(id, int(p["tileIndex"]))
	if is_idle():
		idle.emit()


func _walk(id: String, path: Array, teleport: bool) -> void:
	var pawn: Node2D = pawns.get(id)
	if pawn == null:
		return
	if teleport:
		var tw0 := pawn.create_tween()
		tw0.tween_property(pawn, "modulate:a", 0.0, 0.2)
		await tw0.finished
		_place(id, int(path[-1]))
		var tw1 := pawn.create_tween()
		tw1.tween_property(pawn, "modulate:a", 1.0, 0.2)
		await tw1.finished
		return
	var body: Node2D = pawn.get_node("Body")
	var spr: Node2D = body.get_node("Sprite")
	var shadow: Node2D = pawn.get_child(0)
	var n := path.size()
	# nhảy nhanh dần khi đường dài
	var step_t := clampf(0.3 - n * 0.012, 0.17, 0.28)
	for k in n:
		if not is_instance_valid(pawn):
			return
		var t = path[k]
		var from := pawn.position
		var target := stand_pos(int(t)) + _slot_offset(id)
		spr.scale.x = absf(spr.scale.x) * (-1.0 if target.x < from.x else 1.0)
		# lấy đà: nén xuống
		var pre := body.create_tween()
		pre.tween_property(body, "scale", Vector2(1.12, 0.84), step_t * 0.22).set_ease(Tween.EASE_OUT)
		await pre.finished
		# bay vòng cung, giãn người lúc bay
		var hop := 34.0 + minf(18.0, n * 1.5)
		var tw := pawn.create_tween().set_parallel(true)
		tw.tween_method(func(u: float):
			pawn.position = from.lerp(target, u)
			body.position.y = -sin(u * PI) * hop
			shadow.scale = Vector2.ONE * (1.0 - sin(u * PI) * 0.35)
			pawn_moving.emit(id, pawn.position), 0.0, 1.0, step_t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(body, "scale", Vector2(0.9, 1.12), step_t * 0.4).set_ease(Tween.EASE_OUT)
		tw.chain().tween_property(body, "scale", Vector2.ONE, step_t * 0.3)
		await tw.finished
		pawn_tile[id] = int(t)
		if int(t) == 0:
			float_text(tile_pos(0) + Vector2(0, -90), "+" + Game.fmt_short(Game.rules.get("goSalary", 1500000)), Color("#16a34a"))
		# chạm đất: nén nhẹ rồi bật lại
		var land := body.create_tween()
		land.tween_property(body, "scale", Vector2(1.14, 0.86), 0.05)
		land.tween_property(body, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if k == n - 1:
			await land.finished
	if is_instance_valid(pawn):
		FX.dust(objects, pawn.position + Vector2(0, 6), 1.1)
		pawn_stopped.emit(id, pawn_tile.get(id, -1))


# ================= Chuột =================
func tile_at(local: Vector2) -> int:
	for i in 40:
		if Geometry2D.is_point_in_polygon(local, tile_poly(i)):
			return i
	return -1


func _unhandled_input(ev: InputEvent) -> void:
	if tile_owner.is_empty():
		return
	if ev is InputEventMouseMotion:
		var i := tile_at(to_local(get_global_mouse_position()))
		if i != _hover:
			_hover = i
			highlight.visible = i >= 0
			if i >= 0:
				highlight.points = tile_poly(i)
			tile_hovered.emit(i)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var i := tile_at(to_local(get_global_mouse_position()))
		if i >= 0:
			tile_clicked.emit(i)
			get_viewport().set_input_as_handled()


## Lễ hội: không còn nhãn bay lơ lửng đè lên ô — hiện "🎉×N" ngay trên dải tiền thuê (xem apply_snapshot)
func _set_festival(i: int, mult: int) -> void:
	if festival_marks.has(i):
		if is_instance_valid(festival_marks[i]):
			festival_marks[i].queue_free()
		festival_marks.erase(i)
	var _unused := mult

func _owner_hex(oid) -> String:
	if oid == null or oid == "":
		return ""
	var p := Game.player(oid)
	return String(p.get("color", "")).trim_prefix("#").to_lower()


# ================= Hiệu ứng =================
func _pop_house(i: int, lv: int, color: Color) -> void:
	var h := tile_house[i]
	var target := h.scale
	h.scale = Vector2(target.x * 0.2, 0.05)
	var tw := h.create_tween()
	tw.tween_property(h, "scale", target * Vector2(1.0, 1.2), 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_property(h, "scale", target, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	FX.dust(decor, h.position, 1.3)
	FX.sparkle(decor, h.position + Vector2(0, -40), color, 26)
	if lv >= 4:
		FX.fireworks_show(decor, h.position + Vector2(0, -180), Vector2(160, 60), 5)


## Bóng mây trôi chậm qua bàn cờ
func _make_clouds() -> void:
	_clouds.clear()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.1, 0.15, 0.25, 0.10), Color(0.1, 0.15, 0.25, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	for k in 3:
		var c := Sprite2D.new()
		c.texture = gt
		c.scale = Vector2(3.2 + k * 0.6, 1.5 + k * 0.3)
		c.position = Vector2(200 + k * 700, 250 + k * 280)
		c.z_index = 30
		decor.add_child(c)
		_clouds.append(c)


func _process(delta: float) -> void:
	# quân đứng ở ô góc luôn vẽ trên công trình góc (không bị tường/mái che)
	for pid in pawns:
		var pw: Node2D = pawns[pid]
		if is_instance_valid(pw):
			var pt := int(pawn_tile.get(pid, -1))
			pw.z_index = 1 if pt % 10 == 0 and pt != 0 else 0  # ô Xuất Phát: quân đứng sau cổng, theo chiều sâu
	for k in _clouds.size():
		var c := _clouds[k]
		if not is_instance_valid(c):
			continue
		c.position += Vector2(18 + k * 6, 4) * delta
		if c.position.x > 2400:
			c.position = Vector2(-400, 150 + randf() * 800)


## Bong bóng cảm xúc trên đầu quân cờ
func show_emote(id: String, emoji: String) -> void:
	if not pawns.has(id):
		return
	var pawn: Node2D = pawns[id]
	var bubble := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1, 1, 1, 0.96)
	st.border_color = _colors.get(id, Color("#78716c"))
	st.set_border_width_all(4)
	st.set_corner_radius_all(30)
	st.set_content_margin_all(4)
	st.shadow_color = Color(0, 0, 0, 0.25)
	st.shadow_size = 4
	st.anti_aliasing = true
	bubble.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = emoji
	l.add_theme_font_size_override("font_size", 44)
	bubble.add_child(l)
	bubble.z_index = 60
	bubble.position = Vector2(-34, -PAWN_HEIGHT - 86)
	bubble.pivot_offset = Vector2(34, 60)
	bubble.scale = Vector2(0.1, 0.1)
	pawn.add_child(bubble)
	var tw := bubble.create_tween()
	tw.tween_property(bubble, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(bubble, "position:y", bubble.position.y - 10, 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bubble, "modulate:a", 0.0, 0.3)
	tw.tween_callback(bubble.queue_free)


## Chữ bay lên tại một điểm trên bàn cờ (lương, phí…)
func float_text(pos: Vector2, text: String, color: Color) -> void:
	var l := _flat_label(text, 40, color)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_constant_override("outline_size", 10)
	l.size = Vector2(220, 50)
	l.position = pos - Vector2(110, 25)
	l.z_index = 70
	decor.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 60, 1.2).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.8)
	tw.chain().tween_callback(l.queue_free)
