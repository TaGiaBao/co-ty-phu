## Công trình góc vẽ bằng code (nét, đồng bộ phong cách, không lỗi cắt ảnh): nhà tù, sân bay, cổng Xuất Phát.
## Trục cục bộ x ↔ trục s của bàn, y ↔ trục t (cùng phối cảnh iso với các ô).
class_name CornerArt
extends Node2D

const K := 0.514   # tỉ lệ dẹt iso của bàn (38.3 / 74.6)
const STONE_TOP := Color("#d9dcdf")
const STONE := Color("#aab0b6")
const LINE := Color(0.15, 0.17, 0.2, 0.45)

var kind := "jail"


func _init(p_kind := "jail") -> void:
	kind = p_kind


static func iso(x: float, y: float, z := 0.0) -> Vector2:
	return Vector2(x - y, (x + y) * K - z)


## Điểm giữa nóc (để đặt tên công trình phía trên)
func top_point() -> Vector2:
	match kind:
		"jail": return iso(-38, -58, 132)
		"airport": return iso(37, -57, 140)
	return iso(0, 0, 100)


## Chỗ quân cờ đứng (toạ độ cục bộ): sân trong nhà tù, sân đỗ sân bay — khoảng trống, không đè lên khối nhà
static func spot(p_kind: String) -> Vector2:
	match p_kind:
		"jail": return iso(26, 24)
		"airport": return iso(-52, -2)
	return Vector2.ZERO


func _draw() -> void:
	match kind:
		"jail": _draw_jail()
		"airport": _draw_airport()
		"go": _draw_go()


# ---------------- tiện ích vẽ khối ----------------
func _poly(pts: PackedVector2Array, col: Color, outline := true) -> void:
	draw_colored_polygon(pts, col)
	if outline:
		var l := pts.duplicate()
		l.append(pts[0])
		draw_polyline(l, LINE, 1.4, false)


func _box(x0: float, y0: float, x1: float, y1: float, z0: float, z1: float, top: Color, side: Color) -> void:
	_poly(PackedVector2Array([iso(x0, y1, z0), iso(x1, y1, z0), iso(x1, y1, z1), iso(x0, y1, z1)]), side)
	_poly(PackedVector2Array([iso(x1, y0, z0), iso(x1, y1, z0), iso(x1, y1, z1), iso(x1, y0, z1)]), side.darkened(0.18))
	_poly(PackedVector2Array([iso(x0, y0, z1), iso(x1, y0, z1), iso(x1, y1, z1), iso(x0, y1, z1)]), top)


func _shadow(rx: float, ry: float, off := Vector2(10, 10)) -> void:
	var pts := PackedVector2Array()
	for k in 24:
		var a := k / 24.0 * TAU
		pts.append(off + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, Color(0.15, 0.1, 0.05, 0.22))


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI / 2 + k * PI / 5
		var rr := r if k % 2 == 0 else r * 0.42
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)


func _crenels_x(x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	var x := x0
	while x + 7 <= x1:
		_box(x, y0, x + 7, y1, z, z + 8, STONE_TOP, STONE)
		x += 14


func _crenels_y(y0: float, y1: float, x0: float, x1: float, z: float) -> void:
	var y := y0
	while y + 7 <= y1:
		_box(x0, y, x1, y + 7, z, z + 8, STONE_TOP, STONE)
		y += 14


# ---------------- Nhà tù (kiểu Hỏa Lò: tường vàng, mái ngói đỏ, sân trong) ----------------
const WALL_TOP := Color("#f6dc8e")
const WALL := Color("#e2b24c")
const ROOF := Color("#b8432c")


func _wire(a: Vector2, b: Vector2) -> void:
	# dây thép gai trên đỉnh tường
	var n := int(a.distance_to(b) / 6.0)
	var pts := PackedVector2Array()
	for k in n + 1:
		pts.append(a.lerp(b, float(k) / max(1, n)) + Vector2(0, -2.5 if k % 2 == 0 else 0.5))
	draw_polyline(pts, Color("#3b3f45"), 1.2, false)


func _windows_y(x0: float, x1: float, y: float, z: float, step: float) -> void:
	# cửa sổ chớp xanh trên mặt +y
	var x := x0
	while x + 7 <= x1:
		_poly(PackedVector2Array([iso(x, y, z), iso(x + 7, y, z), iso(x + 7, y, z + 11), iso(x, y, z + 11)]), Color("#2f6b4f"), false)
		draw_line(iso(x + 3.5, y, z), iso(x + 3.5, y, z + 11), Color("#1d4a35"), 1.0)
		x += step


func _windows_x(y0: float, y1: float, x: float, z: float, step: float) -> void:
	var y := y0
	while y + 7 <= y1:
		_poly(PackedVector2Array([iso(x, y, z), iso(x, y + 7, z), iso(x, y + 7, z + 11), iso(x, y, z + 11)]), Color("#245a42"), false)
		y += step


func _hip_roof(x0: float, y0: float, x1: float, y1: float, z: float, h: float) -> void:
	var o := 5.0
	var ym := (y0 + y1) * 0.5
	var r0 := iso(x0 + (y1 - y0) * 0.5, ym, z + h)
	var r1 := iso(x1 - (y1 - y0) * 0.5, ym, z + h)
	_poly(PackedVector2Array([iso(x0 - o, y1 + o, z), iso(x1 + o, y1 + o, z), r1, r0]), ROOF)
	_poly(PackedVector2Array([iso(x1 + o, y0 - o, z), iso(x1 + o, y1 + o, z), r1]), ROOF.darkened(0.22))
	# lằn ngói
	for k in range(1, 4):
		var f := k / 4.0
		draw_line(iso(x0 - o, y1 + o, z).lerp(r0, f), iso(x1 + o, y1 + o, z).lerp(r1, f), Color(0.45, 0.12, 0.06, 0.45), 1.2)


func _draw_jail() -> void:
	_shadow(130, 52, Vector2(10, 22))
	# nền + sân trong lát gạch
	_box(-80, -92, 80, 92, 0, 4, Color("#c9b99a"), Color("#9c8b6c"))
	_poly(PackedVector2Array([iso(-62, -74, 4.2), iso(64, -74, 4.2), iso(64, 76, 4.2), iso(-62, 76, 4.2)]), Color("#d8cdb6"), false)
	for gy in range(-60, 76, 16):
		draw_line(iso(-62, gy, 4.3), iso(64, gy, 4.3), Color(0.5, 0.4, 0.3, 0.18), 1.0)
	# tường sau + tường trái (cao), chân tường gạch nâu
	_box(-76, -88, 76, -76, 4, 46, WALL_TOP, WALL)
	_box(-76, -88, -64, 88, 4, 46, WALL_TOP, WALL)
	_poly(PackedVector2Array([iso(-64, -76, 4), iso(76, -76, 4), iso(76, -76, 10), iso(-64, -76, 10)]), Color("#9a5b34"), false)
	_wire(iso(-76, -82, 47), iso(76, -82, 47))
	_wire(iso(-70, -88, 47), iso(-70, 88, 47))
	# chòi canh góc sau
	_box(-84, -96, -60, -72, 4, 78, WALL_TOP, WALL)
	_hip_roof(-86, -98, -58, -70, 78, 16)
	# dãy nhà giam 2 tầng mái ngói đỏ
	_box(-60, -72, -6, -38, 4, 66, WALL_TOP, WALL)
	_windows_y(-56, -10, -38, 14, 12)
	_windows_y(-56, -10, -38, 40, 12)
	_windows_x(-68, -42, -6, 14, 12)
	_windows_x(-68, -42, -6, 40, 12)
	_poly(PackedVector2Array([iso(-60, -38, 34), iso(-6, -38, 34), iso(-6, -38, 36), iso(-60, -38, 36)]), Color("#c8963a"), false)
	_hip_roof(-60, -72, -6, -38, 66, 22)
	# cờ đỏ sao vàng
	var pole := iso(-33, -55, 88)
	draw_line(pole, pole + Vector2(0, -42), Color("#4b5563"), 2.5)
	var f0 := pole + Vector2(1, -42)
	draw_colored_polygon(PackedVector2Array([f0, f0 + Vector2(30, 4), f0 + Vector2(30, 22), f0 + Vector2(0, 18)]), Color("#da251d"))
	_star(f0 + Vector2(15, 11), 5.5, Color("#ffde00"))
	# tường trước + tường phải (thấp để thấy sân trong)
	_box(-76, 76, 76, 88, 4, 26, WALL_TOP, WALL)
	_box(64, -88, 76, 88, 4, 26, WALL_TOP, WALL)
	_poly(PackedVector2Array([iso(-76, 88, 4), iso(76, 88, 4), iso(76, 88, 9), iso(-76, 88, 9)]), Color("#9a5b34"), false)
	_wire(iso(-76, 82, 27), iso(76, 82, 27))
	_wire(iso(70, -88, 27), iso(70, 88, 27))
	# cổng chính + biển HỎA LÒ ở tường trước
	_box(-62, 72, -14, 92, 4, 44, WALL_TOP, WALL)
	_poly(PackedVector2Array([iso(-50, 92, 4), iso(-26, 92, 4), iso(-26, 92, 26), iso(-38, 92, 31), iso(-50, 92, 26)]), Color("#1f3b2c"))
	var gx := -47.0
	while gx <= -29.0:
		draw_line(iso(gx, 92, 4), iso(gx, 92, 27), Color("#7a8a80"), 1.4)
		gx += 4.5
	_poly(PackedVector2Array([iso(-58, 92, 33), iso(-18, 92, 33), iso(-18, 92, 42), iso(-58, 92, 42)]), Color("#7f1d1d"), false)
	var dir := (iso(1, 92) - iso(0, 92)).normalized()
	draw_set_transform_matrix(Transform2D(dir, Vector2(0, 1), iso(-58, 92, 34.5)))
	draw_string(UIKit.sign_font(), Vector2(0, 0), "HỎA LÒ", HORIZONTAL_ALIGNMENT_CENTER, 45.0, 9, Color("#ffe9a8"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_poly(PackedVector2Array([iso(-66, 68, 44), iso(-10, 68, 44), iso(-10, 96, 44), iso(-66, 96, 44)]), Color("#c8963a"))
	# chòi canh góc trước
	_box(60, 72, 82, 94, 4, 58, WALL_TOP, WALL)
	_hip_roof(58, 70, 84, 96, 58, 14)
	# cây bàng trong sân
	_tree(iso(50, -56, 4), 15.0)


func _tree(base: Vector2, r: float) -> void:
	draw_line(base, base + Vector2(0, -r * 1.3), Color("#6b4a2b"), 4.0)
	draw_circle(base + Vector2(0, -r * 1.6), r, Color("#3f8f3a"))
	draw_circle(base + Vector2(-r * 0.4, -r * 1.9), r * 0.6, Color("#5fae4e"))
	draw_circle(base + Vector2(r * 0.35, -r * 1.35), r * 0.55, Color("#2f7a2f"))


# ---------------- Sân bay ----------------
func _draw_airport() -> void:
	_shadow(150, 58, Vector2(10, 20))
	# sân đỗ
	_box(-122, -78, 122, 78, 0, 3, Color("#cfd6dd"), Color("#98a3ae"))
	# vạch dẫn vàng trên sân đỗ
	draw_line(iso(-110, 8, 3.2), iso(110, 8, 3.2), Color("#facc15"), 2.0)
	# đường băng (mép trước) + vạch giữa + vạch đầu đường băng
	_box(-120, 30, 120, 72, 3, 5, Color("#4b5563"), Color("#374151"))
	var x := -96.0
	while x < 112.0:
		_poly(PackedVector2Array([iso(x, 50, 5.5), iso(x + 12, 50, 5.5), iso(x + 12, 53, 5.5), iso(x, 53, 5.5)]), Color("#f8fafc"), false)
		x += 24.0
	for yy in [34.0, 40.0, 46.0, 56.0, 62.0, 68.0]:
		_poly(PackedVector2Array([iso(-118, yy, 5.5), iso(-104, yy, 5.5), iso(-104, yy + 3, 5.5), iso(-118, yy + 3, 5.5)]), Color("#f8fafc"), false)
	# nhà ga phía sau: mái trắng, kính xanh, dải đỏ "SÂN BAY"
	_box(-114, -74, 4, -34, 3, 40, Color("#eef2f6"), Color("#d5dde6"))
	_poly(PackedVector2Array([iso(-110, -34, 8), iso(0, -34, 8), iso(0, -34, 28), iso(-110, -34, 28)]), Color("#5fa8f5"))
	var mx := -98.0
	while mx < 0.0:
		draw_line(iso(mx, -34, 8), iso(mx, -34, 28), Color("#2f6db5"), 1.2)
		mx += 12.0
	_poly(PackedVector2Array([iso(4, -70, 8), iso(4, -38, 8), iso(4, -38, 28), iso(4, -70, 28)]), Color("#4a90db"))
	_poly(PackedVector2Array([iso(-110, -34, 30), iso(0, -34, 30), iso(0, -34, 38), iso(-110, -34, 38)]), Color("#da251d"), false)
	var dir := (iso(1, -34) - iso(0, -34)).normalized()
	draw_set_transform_matrix(Transform2D(dir, Vector2(0, 1), iso(-110, -34, 31.5)))
	draw_string(UIKit.sign_font(), Vector2.ZERO, "SÂN BAY  ✈  AIRPORT", HORIZONTAL_ALIGNMENT_CENTER, 122.0, 8, Color.WHITE)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# mái vòm nhẹ trên nhà ga
	_box(-104, -68, -6, -40, 40, 44, Color("#f8fafc"), Color("#cbd5e1"))
	# đài kiểm soát không lưu (góc sau bên phải)
	_box(28, -66, 46, -48, 3, 100, Color("#f1f5f9"), Color("#cbd5e1"))
	_box(20, -74, 54, -40, 100, 118, Color("#e2e8f0"), Color("#38bdf8"))
	_box(24, -70, 50, -44, 118, 124, Color("#64748b"), Color("#475569"))
	draw_line(iso(37, -57, 124), iso(37, -57, 140), Color("#475569"), 2.0)
	draw_circle(iso(37, -57, 141), 2.5, Color("#ef4444"))
	# hàng cây + ống gió
	_tree(iso(84, -64, 3), 11.0)
	_tree(iso(106, -50, 3), 12.0)
	draw_line(iso(110, 16, 3), iso(110, 16, 34), Color("#6b7280"), 2.0)
	draw_colored_polygon(PackedVector2Array([iso(110, 16, 34), iso(110, 16, 28), iso(110, 34, 29), iso(110, 34, 32)]), Color("#f97316"))
	# máy bay trên đường băng, mũi hướng ra trước: cánh sau → thân → cánh trước
	var y0 := 51.0
	var z := 14.0
	_poly(PackedVector2Array([iso(28, y0, z), iso(46, y0, z), iso(56, y0 - 32, z), iso(40, y0 - 32, z)]), Color("#dbe3ec"))
	draw_line(iso(-24, y0, z), iso(96, y0, z), Color("#6b7280"), 15.0)
	draw_line(iso(-24, y0, z), iso(96, y0, z), Color("#f8fafc"), 12.0)
	draw_circle(iso(97, y0, z), 6.0, Color("#f8fafc"))
	draw_line(iso(-20, y0, z - 2), iso(90, y0, z - 2), Color("#da251d"), 2.0)
	for wx in [0.0, 12.0, 24.0, 36.0, 48.0, 60.0, 72.0]:
		draw_circle(iso(wx, y0, z + 2), 1.3, Color("#1e3a5f"))
	_poly(PackedVector2Array([iso(-24, y0, z), iso(-10, y0, z), iso(-20, y0, z + 26), iso(-30, y0, z + 26)]), Color("#1d4ed8"))
	_star(iso(-22, y0, z + 16), 4.0, Color("#ffde00"))
	_poly(PackedVector2Array([iso(28, y0, z), iso(46, y0, z), iso(54, y0 + 20, z), iso(38, y0 + 20, z)]), Color("#e8eef4"))
	draw_circle(iso(40, y0 + 10, z - 4), 4.0, Color("#94a3b8"))


# ---------------- Cổng Xuất Phát ----------------
func _draw_go() -> void:
	_shadow(110, 40, Vector2(8, 16))
	# mũi tên sơn trên nền chỉ hướng đi (về phía ô 1)
	var ac := Color("#e23b3b")
	_poly(PackedVector2Array([iso(34, -8, 0.5), iso(-20, -8, 0.5), iso(-20, -20, 0.5), iso(-58, 0, 0.5), iso(-20, 20, 0.5), iso(-20, 8, 0.5), iso(34, 8, 0.5)]), Color(ac, 0.92))
	# trụ cổng
	_box(-8, -64, 8, -48, 0, 70, Color("#e53935"), Color("#c62828"))
	_box(-8, 48, 8, 64, 0, 70, Color("#e53935"), Color("#c62828"))
	for py in [-56.0, 56.0]:
		_box(-11, py - 11, 11, py + 11, 0, 8, Color("#fbbf24"), Color("#d97706"))
		_box(-11, py - 11, 11, py + 11, 68, 74, Color("#fbbf24"), Color("#d97706"))
	# vòm cổng cong
	var arch := PackedVector2Array()
	for k in 25:
		var t := k / 24.0
		var y := lerpf(-56, 56, t)
		arch.append(iso(0, y, 74 + 22 * sin(PI * t)))
	draw_polyline(arch, Color("#7f1d1d"), 17.0, false)
	draw_polyline(arch, Color("#d32f2f"), 13.0, false)
	draw_polyline(arch, Color("#fcd34d"), 3.0, false)
	_star(iso(0, 0, 100) + Vector2(0, -6), 12.0, Color("#ffde00"))
	# băng rôn "XUẤT PHÁT" treo dưới vòm (mặt hướng về người xem)
	var b0 := iso(0, 46, 44)
	var b1 := iso(0, -46, 44)
	var b2 := iso(0, -46, 64)
	var b3 := iso(0, 46, 64)
	_poly(PackedVector2Array([b0, b1, b2, b3]), Color("#c62828"))
	draw_polyline(PackedVector2Array([b0, b1, b2, b3, b0]), Color("#fcd34d"), 2.0)
	var dir := (b1 - b0).normalized()
	draw_set_transform_matrix(Transform2D(dir, Vector2(0, 1), b3 + dir * 10 + Vector2(0, 17)))
	draw_string(UIKit.sign_font(), Vector2.ZERO, "XUẤT PHÁT", HORIZONTAL_ALIGNMENT_CENTER, (b1 - b0).length() - 20, 17, Color("#fff4c2"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
