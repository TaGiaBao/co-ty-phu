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
const TILE_LAND := Color("#f3fbf3")
const TILE_SPECIAL := Color("#c8efd3")
const TILE_CORNER := Color("#dcf3e2")
const TILE_BEACH := Color("#d4f1fb")
const BEACH_COLOR := Color("#0ea5e9")
const GROOVE := Color("#b9a98e")
const GAP := 0.045
const INNER := Color("#ecdcbd")
const BEACH_STRIP := Color("#9be3f7")
const STRIP_BG := Color("#f6fbf4")
const GROUP_COLOR := {
	"HONG": Color("#ec5fa8"), "CAM": Color("#f7943a"), "NAU": Color("#9a5b34"), "TIM": Color("#9b59d0"),
	"XANH_LA": Color("#2fb35a"), "XANH_DUONG": Color("#2f7fd9"), "DO": Color("#e2413f"), "VANG": Color("#f2c935"),
}
## Biểu tượng ô đặc biệt: 4 ô Cơ Hội gần 4 góc, 1 ô Thuế, bến xe/ga, bãi biển, điện nước
const ICONS := {2: "icon_2", 12: "icon_17", 22: "icon_2", 32: "icon_17", 38: "money", 5: "icon_5", 15: "icon_15", 25: "icon_25",
	7: "beach", 17: "beach", 24: "beach", 33: "beach", 4: "icon_12", 28: "icon_28"}
const HOUSE_TEX := ["", "house_lv1", "house_lv2", "house_lv3", "house_tower"]
const SLOTS := [Vector2(-26, -6), Vector2(22, -10), Vector2(-6, 14), Vector2(30, 12)]
const PAWN_HEIGHT := 104.0
## Bố cục một ô theo chiều đọc chữ (h: 0 = mép trên → 1 = mép dưới): khoảng trống xây nhà, tên, giá
const H_NAME := 0.47
const H_PRICE := 0.76
const H_EDGE := 0.979
const LINE_H := 1.06   # chiều cao một dòng chữ theo cỡ chữ (đủ chỗ cho dấu tiếng Việt)
const CORNER_SCALE := {0: 0.9, 10: 0.76, 20: 0.9, 30: 0.88}
const PLATFORM_THICK := 24.0
## Ảnh v3 (tools/extract_board_v3.py): công trình góc + biểu tượng ô, PNG phóng 2x; REF_PX = 1 px ảnh mẫu theo đơn vị bàn
const ASSET3 := "res://assets/07_Board_V3/%s.png"
const REF_PX := 1.0 / (1.05 * 0.58)
## Bệ góc [s0, s1, t0, t1] + màu mặt: to hơn ô góc, lòi ra ngoài bàn, không lấn ô kế bên
const SLABS := [
	[-0.68, C, N - C, N + 1.15, Color("#a5a29e")],
	[N - C, N + 1.5, 0.0, C, Color("#aeaba7")],
	[C - 0.2, 2.95, -1.5, -0.06, Color("#a9a7a4")],
	[-1.5, -0.06, C - 0.2, 2.95, Color("#a9a7a4")],
	[-1.5, C, -1.5, C, Color("#a9a7a4")],
]

var board: Array = []
var manifest: Dictionary = {}
var manifest3: Dictionary = {}
var decor: Node2D             # lớp trên mặt bàn (dưới quân cờ)
var objects: Node2D           # nhà, vật cản, quân cờ (sắp xếp theo chiều sâu)
var tile_owner: Array[Polygon2D] = []
var tile_shade: Array[Polygon2D] = []
var tile_house: Array[Sprite2D] = []
var tile_badge := {}              # tile -> nhãn LV cạnh chân nhà
var tile_mark := {}               # tile -> OwnerMark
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


## Điểm trong ô theo chiều đọc chữ: h = 0 mép trên, 1 mép dưới (cạnh xa: trên = ngoài bàn; cạnh gần: trên = phía giữa bàn)
static func tile_h(i: int, u: float, h: float) -> Vector2:
	return tile_point(i, u, h if i / 10 == 1 or i / 10 == 2 else 1.0 - h)


static func _band(i: int, h0: float, h1: float, u0 := 0.046) -> PackedVector2Array:
	return PackedVector2Array([tile_h(i, u0, h0), tile_h(i, 1.0 - u0, h0), tile_h(i, 1.0 - u0, h1), tile_h(i, u0, h1)])


static func tile_pos(i: int) -> Vector2:
	return tile_point(i, 0.5, 0.5)


## Điểm neo công trình góc: cổng ở góc ngoài; nhà tù, sân bay theo đỉnh trước của bệ; sân vận động theo tâm
static func corner_center(k: int) -> Vector2:
	match k:
		0: return P(N - 0.5, N - 0.5)
		10: return P(C, N + 1.15)
		20: return Vector2(T.x, 107)
		30: return P(N + 1.5, C)
	return tile_pos(k)


## Chỗ quân cờ đứng: ô thường lệch về phía không có biển tên; ô góc đứng ở khoảng sân trống
## (vỉa hè trước nhà tù / sân bay, giữa sân cỏ, trong ô Xuất Phát phía sau cổng)
static func stand_pos(i: int) -> Vector2:
	match i:
		0: return P(N - 1.3, N - 1.3)
		10: return P(C * 0.76, N - 1.5)
		20: return corner_center(20) + Vector2(0, -2)
		30: return P(N - 1.72, C * 0.5)
	return tile_h(i, 0.5, 0.42)  # đứng ở khoảng trống, không che tên và giá


# ================= Dựng bàn cờ =================
func build(p_board: Array) -> void:
	board = p_board
	for c in get_children():
		c.queue_free()
	tile_owner.clear(); tile_shade.clear(); tile_house.clear(); tile_extra.clear(); festival_marks.clear(); tile_plate.clear(); tile_mark.clear(); tile_badge.clear()
	pawns.clear(); pawn_tile.clear(); _hold.clear(); _target_marks.clear(); _prev_level.clear(); _prev_owner.clear()
	var f := FileAccess.open("res://assets/06_Board_V2/manifest.json", FileAccess.READ)
	manifest = JSON.parse_string(f.get_as_text()) if f else {}
	var f3 := FileAccess.open("res://assets/07_Board_V3/manifest.json", FileAccess.READ)
	manifest3 = JSON.parse_string(f3.get_as_text()) if f3 else {}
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

	# Công trình góc (tên công trình in sẵn trên biển trong hình)
	_corner_art("go", 0, corner_center(0))
	for d in [["jail", 10], ["airport", 30], ["stadium", 20]]:
		var m: Dictionary = manifest3.get(d[0], {})
		if not m.is_empty():
			_ref_sprite(d[0], corner_center(d[1]), CORNER_SCALE[d[1]], Vector2(m["ax"], m["ay"]))
	# sân trước sân vận động: cổng đỏ, cây, xe buýt
	_ref_sprite("red_gate", P(-1.05, 1.95), 0.9)
	_ref_sprite("tree", P(-0.62, 2.35), 0.9)
	_ref_sprite("tree", P(1.75, -1.35), 0.9)
	_ref_sprite("tree", P(2.2, -1.2), 0.8)
	_ref_sprite("bus", P(2.45, -0.6), 0.85)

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
	var icon: String = ICONS.get(i, "")
	if icon != "":
		if icon == "beach":
			_beach_decor(i)
		elif icon == "money":
			_prop("money", tile_h(i, 0.5, 0.24), 0.36)
		else:
			_tile_icon(icon, tile_h(i, 0.5, 0.24), 0.82)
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
	# ô có chủ: phủ nhẹ màu chủ đất lên khoảng trống xây nhà
	if i % 10 != 0:
		own.polygon = _band(i, 1.0 - H_EDGE, H_NAME)
	else:
		own.polygon = PackedVector2Array()
	own.visible = false
	decor.add_child(own)
	decor.move_child(own, 0)  # dưới tên ô và dải màu
	tile_owner.append(own)
	# nhà + vật cản (theo chiều sâu cùng quân cờ)
	var house := Sprite2D.new()
	# nhà xây trong khoảng trống phía trên của ô, vươn lên trên nên không che tên và giá
	house.position = tile_h(i, 0.5, 0.34)
	house.offset = Vector2(0, -42)
	house.scale = Vector2(0.95, 0.95)
	house.visible = false
	objects.add_child(house)
	tile_house.append(house)
	var extra := Sprite2D.new()
	extra.position = tile_h(i, 0.25, 0.4)
	extra.offset = Vector2(0, -40)
	extra.scale = Vector2(0.55, 0.55)
	extra.visible = false
	objects.add_child(extra)
	tile_extra.append(extra)
	if def.get("kind", "") == "PROPERTY":
		# đất đã mua mà chưa xây: cắm cờ màu chủ
		_owner_mark(i, tile_h(i, 0.5, 0.36))
		var bh := Node2D.new()
		bh.position = tile_h(i, 0.5, 0.34) + Vector2(0, 2)
		bh.visible = false
		objects.add_child(bh)
		var bp := PanelContainer.new()
		var bst := StyleBoxFlat.new()
		bst.set_corner_radius_all(5)
		bst.set_border_width_all(2)
		bst.content_margin_left = 5
		bst.content_margin_right = 5
		bp.add_theme_stylebox_override("panel", bst)
		bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bp.size = Vector2(38, 17)
		bp.position = Vector2(-19, -18)
		bh.add_child(bp)
		var bl := _sign_text("LV1", 15, Color.WHITE)
		bl.autowrap_mode = TextServer.AUTOWRAP_OFF
		bp.add_child(bl)
		bh.set_meta("style", bst)
		bh.set_meta("label", bl)
		tile_badge[i] = bh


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

	# --- Tên ô
	var name_h := depth_len * (H_PRICE - H_NAME)
	var name_txt := short_name(def).to_upper()
	var nl := _sign_text("", 20, Color("#1b2437"))
	_put_text(nl, name_txt, 26, Vector2(width_len * 0.94, name_h - 5.0))
	_holder(i, (H_NAME + H_PRICE) * 0.5, x_axis, y_axis).add_child(nl)

	# --- Dải giá (PanelContainer: đổi màu theo chủ đất ở apply_snapshot)
	var price_col: Color = {"CO_HOI": Color("#f59e0b"), "TAX": Color("#dc2626")}.get(kind, Color.WHITE)  # ô mua được: trắng tới khi có chủ
	var plate := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = price_col
	ps.set_content_margin_all(0)
	ps.anti_aliasing = true
	plate.add_theme_stylebox_override("panel", ps)
	plate.set_meta("base_color", price_col)
	var pbox := Vector2(width_len, depth_len * (H_EDGE - H_PRICE) - 4.0)
	plate.custom_minimum_size = pbox
	plate.size = pbox
	plate.position = -pbox * 0.5
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var ph := _holder(i, (H_PRICE + H_EDGE) * 0.5 + 0.011, x_axis, y_axis)
	ph.add_child(plate)
	tile_plate.append(plate)
	var txt := ""
	# ô chưa ai mua: để trống dải giá (giá xem ở thẻ rê chuột / hộp thoại mua); có chủ mới ghi tiền thuê
	if kind == "TAX":
		txt = ("−%d%%" % int(def["taxRate"] * 100)) if def.has("taxRate") else "−" + Game.fmt_short(def.get("tax", 0))
	elif kind == "CO_HOI":
		txt = "RÚT THẺ"
	var pl := _sign_text("", 24, Color.WHITE)
	pl.add_theme_constant_override("outline_size", 6)
	ph.add_child(pl)
	plate.set_meta("label", pl)
	plate.set_meta("text", txt.to_upper())
	plate.set_meta("box", pbox)
	_set_price(plate, txt.to_upper(), price_col)


## Ghi chữ vào dải giá, tự chọn cỡ chữ vừa dải
func _set_price(plate: PanelContainer, text: String, bg: Color) -> void:
	(plate.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = bg
	var l: Label = plate.get_meta("label")
	var box: Vector2 = plate.get_meta("box")
	_put_text(l, text, 27, box * Vector2(0.94, 1.0) - Vector2(0, 3))
	l.add_theme_color_override("font_outline_color", bg.darkened(0.6))


## Đặt chữ vừa khung, canh giữa quanh gốc; giãn dòng khít theo cỡ chữ
func _put_text(l: Label, text: String, max_size: int, box: Vector2) -> void:
	var f := _fit_text(text, max_size, box)
	var size: int = f[1]
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text = f[0]
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("line_spacing", int(round(size * LINE_H - UIKit.sign_font().get_height(size))))
	l.size = Vector2(box.x + 40.0, box.y + 60.0)  # rộng hơn khung để nhãn không tự nở lệch tâm
	l.position = -l.size * 0.5


## Chia dòng (chỉ ngắt giữa các từ) để chữ to nhất có thể mà vẫn vừa khung → [chữ đã xuống dòng, cỡ chữ]
func _fit_text(text: String, max_size: int, box: Vector2) -> Array:
	var f := UIKit.sign_font()
	var words := text.split(" ", false)
	var gaps := maxi(0, words.size() - 1)
	var best := [text, 11]
	for mask in 1 << mini(gaps, 5):
		var lines: Array[String] = [words[0] if words.size() > 0 else ""]
		for k in range(1, words.size()):
			if mask & (1 << (k - 1)):
				lines.append(words[k])
			else:
				lines[-1] += " " + words[k]
		if lines.size() > 3:
			continue
		var size := max_size
		while size > best[1]:
			var ok := lines.size() * size * LINE_H <= box.y
			for ln in lines:
				ok = ok and f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= box.x
			if ok:
				best = ["\n".join(lines), size]
				break
			size -= 1
	return best


func _holder(i: int, h_pos: float, x_axis: Vector2, y_axis: Vector2) -> Node2D:
	var h := Node2D.new()
	h.transform = Transform2D(x_axis, y_axis, tile_h(i, 0.5, h_pos))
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
	const SHORT := {"Biển Vũng Tàu": "Vũng Tàu", "Biển Mỹ Khê": "Mỹ Khê", "Biển Phú Quốc": "Phú Quốc", "Biển Sầm Sơn": "Sầm Sơn", "Bến Xe Miền Đông": "BX Miền Đông", "Bến Xe Mỹ Đình": "BX Mỹ Đình", "Nhà Thờ Đức Bà": "Nhà Thờ Đức Bà",
		"Thủy Điện Trị An": "Trị An", "Phố Cổ Hội An": "Hội An"}
	n = SHORT.get(n, n)
	return n.to_upper()


## Cổng Xuất Phát vẽ bằng code
func _corner_art(kind: String, corner: int, center: Vector2) -> void:
	var art := CornerArt.new(kind)
	art.scale = Vector2.ONE * float(CORNER_SCALE[corner])
	art.position = center
	_stand(art, center + Vector2(0, -30))


## Hình v3 đặt trên mặt bàn (dưới quân cờ và nhà). anchor = điểm neo theo px ảnh mẫu; mặc định: giữa đáy hình
func _ref_sprite(tex_name: String, at: Vector2, sc: float, anchor := Vector2.INF) -> void:
	var m: Dictionary = manifest3.get(tex_name, {})
	if m.is_empty():
		return
	var top_left := Vector2(m["x"], m["y"])
	if anchor == Vector2.INF:
		anchor = top_left + Vector2(float(m["w"]) * 0.5, m["h"])
	var spr := Sprite2D.new()
	spr.texture = UIKit.tex(ASSET3 % tex_name)
	spr.centered = false
	spr.scale = Vector2.ONE * REF_PX * sc * 0.5
	spr.position = at + (top_left - anchor) * REF_PX * sc
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	decor.add_child(spr)


## Cây dừa + dù trên bãi cát (biển, sóng, cát vẽ ở _draw_beach)
func _beach_decor(i: int) -> void:
	var palm := Palm.new()
	# hình vươn lên trên màn hình → gốc đặt lệch để cả cây nằm gọn trong khoảng trống của ô
	var flip := i / 10 >= 2
	palm.scale = Vector2.ONE * 0.56
	palm.position = tile_h(i, 0.92 if flip else 0.08, 0.31)
	decor.add_child(palm)
	_owner_mark(i, tile_h(i, 0.6 if flip else 0.4, 0.41))


func _owner_mark(i: int, at: Vector2) -> void:
	var mark := OwnerMark.new()
	mark.position = at
	mark.scale = Vector2.ONE * 0.74
	mark.visible = false
	objects.add_child(mark)  # cùng lớp nhà/quân cờ
	tile_mark[i] = mark


## Dấu của chủ đất theo màu người chơi: cờ (đất chưa xây, bãi biển cấp 1) hoặc ô dù (bãi biển cấp 2)
class OwnerMark extends Node2D:
	var color := Color.RED
	var level := 0

	func setup(c: Color, lv: int) -> void:
		color = c
		level = lv
		queue_redraw()

	func _draw() -> void:
		var ink := color.darkened(0.6)
		draw_set_transform(Vector2(5, 1), 0.0, Vector2(1, 0.4))
		draw_circle(Vector2.ZERO, 17.0 if level > 0 else 10.0, Color(0.35, 0.22, 0.05, 0.3))
		draw_set_transform(Vector2.ZERO)
		if level == 0:
			draw_line(Vector2(0, 1), Vector2(0, -44), Color("#4a3a2a"), 5.0)
			draw_line(Vector2(0, 0), Vector2(0, -43), Color("#f5f0e6"), 2.6)
			var flag := PackedVector2Array([Vector2(1, -43), Vector2(11, -46), Vector2(20, -42), Vector2(30, -45), Vector2(30, -26), Vector2(20, -23), Vector2(11, -27), Vector2(1, -24)])
			draw_colored_polygon(flag, color)
			draw_colored_polygon(PackedVector2Array([Vector2(1, -29), Vector2(11, -32), Vector2(20, -28), Vector2(30, -31), Vector2(30, -26), Vector2(20, -23), Vector2(11, -27), Vector2(1, -24)]), color.darkened(0.18))
			flag.append(flag[0])
			draw_polyline(flag, ink, 2.0)
			draw_circle(Vector2(0, -45), 3.0, Color("#ffd84a"))
			return
		# khăn trải trên cát
		var towel := PackedVector2Array([Vector2(-12, 0), Vector2(0, -6), Vector2(14, 1), Vector2(2, 7)])
		draw_colored_polygon(towel, color.lightened(0.55))
		towel.append(towel[0])
		draw_polyline(towel, ink, 1.4)
		draw_line(Vector2(0, 0), Vector2(0, -40), Color("#4a3a2a"), 5.0)
		draw_line(Vector2(0, -1), Vector2(0, -40), Color("#f5f0e6"), 2.6)
		# tán dù: 6 múi xen kẽ màu chủ và trắng
		var apex := Vector2(0, -50)
		var rim := func(f: float) -> Vector2:
			var a := PI * f
			return Vector2(-cos(a) * 28.0, -25.0 + sin(a) * 6.0)
		var dome := func(f: float, h: float) -> Vector2:
			# điểm trên sống múi dù: từ vành lên chóp
			return (rim.call(f) as Vector2).lerp(apex, h) + Vector2((f - 0.5) * 18.0 * sin(h * PI), -5.0 * sin(h * PI))
		for k in 6:
			var gore := PackedVector2Array()
			for h in 7:
				gore.append(dome.call(k / 6.0, h / 6.0))
			for h in range(5, -1, -1):
				gore.append(dome.call((k + 1) / 6.0, h / 6.0))
			draw_colored_polygon(gore, color if k % 2 == 0 else Color.WHITE)
			draw_polyline(gore, ink, 1.4)
		draw_circle(apex, 3.0, ink)


## Cảnh bãi biển trong khoảng trống của ô: biển xanh phía trên, bọt sóng, cát vàng phía dưới
func _draw_beach(i: int) -> void:
	var quad := func(d0: float, d1: float, amp0: float, amp1: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for k in 17:
			var u := lerpf(0.046, 0.954, k / 16.0)
			pts.append(tile_h(i, u, d0 + sin(u * 13.0) * amp0))
		for k in 17:
			var u := lerpf(0.954, 0.046, k / 16.0)
			pts.append(tile_h(i, u, d1 + sin(u * 13.0) * amp1))
		return pts
	draw_colored_polygon(quad.call(0.021, H_NAME, 0.0, 0.0), Color("#f8dc96"))   # cát
	draw_colored_polygon(quad.call(0.021, 0.245, 0.0, 0.012), Color("#e6c47a"))  # cát ướt
	draw_colored_polygon(quad.call(0.021, 0.225, 0.0, 0.012), Color.WHITE)       # bọt sóng
	draw_colored_polygon(quad.call(0.021, 0.2, 0.0, 0.012), Color("#4fd0e8"))  # nước nông
	draw_colored_polygon(quad.call(0.021, 0.12, 0.0, 0.01), Color("#1f9fdc"))   # nước sâu
	for w in [[0.15, 0.42, 0.075], [0.55, 0.85, 0.05], [0.3, 0.6, 0.15], [0.68, 0.9, 0.14]]:
		var line := PackedVector2Array()
		for k in 9:
			var u := lerpf(w[0], w[1], k / 8.0)
			line.append(tile_h(i, u, w[2] + sin(k * 1.6) * 0.006))
		draw_polyline(line, Color(1, 1, 1, 0.8), 2.2)
	var rim: PackedVector2Array = quad.call(0.021, H_NAME, 0.0, 0.0)
	rim.append(rim[0])
	draw_polyline(rim, Color("#2b6f8f"), 1.8)


class Palm extends Node2D:
	func _draw() -> void:
		draw_set_transform(Vector2(4, 1), 0.0, Vector2(1, 0.4))
		draw_circle(Vector2.ZERO, 13.0, Color(0.35, 0.22, 0.05, 0.28))
		draw_set_transform(Vector2.ZERO)
		var trunk := PackedVector2Array([Vector2(0, 0), Vector2(1, -14), Vector2(4, -28), Vector2(9, -42)])
		draw_polyline(trunk, Color("#4a2c14"), 8.0)
		draw_polyline(trunk, Color("#a9713a"), 5.0)
		for y: float in [-8.0, -16.0, -24.0, -32.0]:
			var x: float = -y * 0.16
			draw_line(Vector2(x - 2, y), Vector2(x + 3, y), Color("#7a4c22"), 1.4)
		var top := Vector2(9, -43)
		for t in [Vector2(-27, 4), Vector2(27, 5), Vector2(-21, -13), Vector2(22, -12), Vector2(-13, 15), Vector2(14, 16), Vector2(1, -19)]:
			var mid: Vector2 = t * 0.55 + Vector2(0, -8)
			var n: Vector2 = t.normalized().orthogonal() * 5.0
			var leaf := PackedVector2Array([top, top + mid + n, top + t, top + mid - n])
			draw_colored_polygon(leaf, Color("#2f9e44") if t.y < 8 else Color("#237a35"))
			leaf.append(top)
			draw_polyline(leaf, Color("#14532d"), 1.4)
		for c in [Vector2(-3, 3), Vector2(4, 4)]:
			draw_circle(top + c, 3.4, Color("#5b3716"))


## Biểu tượng ô: tâm hình đặt tại center
func _tile_icon(tex_name: String, center: Vector2, sc: float) -> void:
	var m: Dictionary = manifest3.get(tex_name, {})
	if not m.is_empty():
		_ref_sprite(tex_name, center, sc, Vector2(m["x"], m["y"]) + Vector2(m["w"], m["h"]) * 0.5)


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
	# Bệ góc lòi ra ngoài: bóng → thành bệ → mặt bệ
	var dn := Vector2(0, PLATFORM_THICK)
	for sl in SLABS + [[N - 3.2, N + 1.5, -2.9, C, null]]:
		var sh := PackedVector2Array([P(sl[0], sl[2]), P(sl[1], sl[2]), P(sl[1], sl[3]), P(sl[0], sl[3])])
		for k in 4:
			sh[k] += Vector2(10, PLATFORM_THICK + 14)
		draw_colored_polygon(sh, Color(0.2, 0.12, 0.04, 0.10))
	for sl in SLABS:
		var f := P(sl[1], sl[3])
		var l := P(sl[0], sl[3])
		var r := P(sl[1], sl[2])
		draw_colored_polygon(PackedVector2Array([l, f, f + dn, l + dn]), Color("#7a5138"))
		draw_colored_polygon(PackedVector2Array([f, r, r + dn, f + dn]), Color("#63402b"))
		draw_colored_polygon(PackedVector2Array([l, f, f + Vector2(0, 8), l + Vector2(0, 8)]), Color("#6d6c6b"))
		draw_colored_polygon(PackedVector2Array([f, r, r + Vector2(0, 8), f + Vector2(0, 8)]), Color("#5c5b5a"))
	for sl in SLABS:
		draw_colored_polygon(PackedVector2Array([P(sl[0], sl[2]), P(sl[1], sl[2]), P(sl[1], sl[3]), P(sl[0], sl[3])]), sl[4])
	# đường xe chạy trước sân bay nối vào ô góc
	draw_colored_polygon(PackedVector2Array([P(N - C, C - 0.92), P(N + 1.5, C - 0.92), P(N + 1.5, C), P(N - C, C)]), Color("#55565b"))
	draw_line(P(N - C, C - 0.05), P(N + 1.5, C - 0.05), Color("#d8d8d6"), 2.0)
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
		if i % 10 == 0:
			continue
		# khoảng trống xây nhà (phớt màu nhóm đất) / tên / giá, ngăn nhau bằng vạch đậm
		if kind == "BEACH":
			_draw_beach(i)
		elif def.has("price"):
			draw_colored_polygon(_band(i, 1.0 - H_EDGE, H_NAME), Color.WHITE)
		draw_colored_polygon(_band(i, H_NAME, H_PRICE), Color.WHITE if def.has("price") else STRIP_BG)
		draw_line(tile_h(i, 0.046, H_NAME), tile_h(i, 0.954, H_NAME), Color("#3f4a45"), 2.6)
		# vạch ngăn tên / giá mang màu nhóm đất để vẫn nhận ra các ô cùng cụm
		var gc: Color = GROUP_COLOR.get(def.get("group", ""), Color("#3f4a45"))
		draw_line(tile_h(i, 0.046, H_PRICE), tile_h(i, 0.954, H_PRICE), gc, 6.0 if def.has("group") else 2.6)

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
		["res://assets/05_Environment_And_VFX/deco_chairs.png", Vector2(490, 100), 1.3],
		["res://assets/04_Items_And_Currency/item_tra_da.png", Vector2(612, 205), 0.8],
		["res://assets/04_Items_And_Currency/item_tra_da.png", Vector2(350, 225), 0.7],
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
			tile_owner[i].color = Color(player_colors.get(oid, Color.WHITE), 0.1 if str(board[i].get("kind", "")) == "BEACH" else 0.38)
		tile_shade[i].visible = t.get("mortgaged", false)
		var plate = tile_plate[i] if i < tile_plate.size() else null
		if plate != null and is_instance_valid(plate):
			if tile_owner[i].visible:
				# ô có chủ: dải giá đổi sang màu chủ đất, ghi tiền thuê
				var rent := float(t.get("rent", 0))
				var fest := int(t.get("festival", 0))
				var rtxt := ("THUÊ " + Game.fmt_short(rent).to_upper()) if rent > 0 else ("THẾ CHẤP" if t.get("mortgaged", false) else "MIỄN THUÊ")
				_set_price(plate, ("🎉×%d " % fest if fest > 0 else "") + rtxt, player_colors.get(oid, Color.WHITE))
			else:
				_set_price(plate, plate.get_meta("text"), plate.get_meta("base_color"))
		var lv := int(t.get("level", 0))
		var is_beach := str(board[i].get("kind", "")) == "BEACH"
		if tile_mark.has(i):
			var mark: OwnerMark = tile_mark[i]
			mark.visible = tile_owner[i].visible and (is_beach or lv == 0)
			if mark.visible:
				mark.setup(player_colors.get(oid, Color.WHITE), lv)
		tile_house[i].visible = lv > 0 and not is_beach
		if tile_badge.has(i):
			var badge: Node2D = tile_badge[i]
			badge.visible = lv > 0
			if lv > 0:
				var bc: Color = player_colors.get(oid, Color.WHITE)
				(badge.get_meta("label") as Label).text = "★ 4" if lv >= 4 else "LV%d" % lv
				(badge.get_meta("style") as StyleBoxFlat).bg_color = bc.darkened(0.45)
				(badge.get_meta("style") as StyleBoxFlat).border_color = bc.lightened(0.35)
		if lv > 0 and not is_beach:
			# Nhà tô theo màu chủ đất (biến thể tạo bằng tools/recolor_houses.py)
			var base: String = HOUSE_TEX[mini(lv, 4)]
			var owned_tex := UIKit.tex("res://assets/02_Dice_And_Board/owned/%s_%s.png" % [base, _owner_hex(oid)])
			tile_house[i].texture = owned_tex if owned_tex else UIKit.tex("res://assets/02_Dice_And_Board/%s.png" % base)
			# đáy ảnh nhà chạm đúng chân (không thòng xuống che chữ trên ô)
			if tile_house[i].texture:
				tile_house[i].offset = Vector2(0, -tile_house[i].texture.get_height() * 0.5 + 4)
			# mỗi cấp to dần; Landmark to nhất
			var hs: float = [0.0, 0.7, 0.74, 0.78, 0.9][mini(lv, 4)]
			tile_house[i].scale = Vector2(hs, hs)
		_set_festival(i, int(t.get("festival", 0)))
		# ---- Hiệu ứng: nhà mọc lên, mua đất, Landmark
		var owner_s: String = str(oid) if oid != null else ""
		if not first:
			if lv > int(_prev_level.get(i, 0)):
				_pop_house(tile_mark[i] if is_beach else tile_house[i], lv, player_colors.get(oid, Color.WHITE))
			elif owner_s != "" and owner_s != _prev_owner.get(i, ""):
				if tile_mark.has(i) and tile_mark[i].visible:
					_pop_house(tile_mark[i], 1, player_colors.get(oid, Color.WHITE))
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
func _pop_house(h: Node2D, lv: int, color: Color) -> void:
	var target: Vector2 = h.get_meta("full_scale", h.scale) if h is OwnerMark else h.scale
	h.set_meta("full_scale", target)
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
