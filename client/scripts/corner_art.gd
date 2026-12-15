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
		"jail": return iso(-3, -15, 176)
		"airport": return iso(40, -52, 140)
	return iso(0, 0, 130)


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


# ---------------- Nhà tù ----------------
func _draw_jail() -> void:
	_shadow(130, 52, Vector2(10, 22))
	# nền sân đá
	_box(-78, -92, 78, 92, 0, 4, Color("#b9bec3"), Color("#8f969c"))
	# tường sau + răng cưa
	_box(-72, -86, 72, -74, 4, 48, STONE_TOP, STONE)
	_crenels_x(-70, 70, -86, -74, 48)
	_box(-72, -86, -60, 86, 4, 48, STONE_TOP, STONE)
	_crenels_y(-84, 84, -72, -60, 48)
	# tháp góc sau, trái, phải
	for c in [Vector2(-80, -94), Vector2(-80, 62), Vector2(48, -94)]:
		_box(c.x, c.y, c.x + 30, c.y + 30, 4, 64, STONE_TOP, STONE)
		_crenels_x(c.x + 2, c.x + 28, c.y, c.y + 6, 64)
	# tháp canh giữa + mái chóp
	_box(-30, -42, 24, 12, 4, 100, STONE_TOP, STONE)
	for wz in [52.0, 76.0]:
		_poly(PackedVector2Array([iso(-18, 12, wz), iso(-8, 12, wz), iso(-8, 12, wz + 12), iso(-18, 12, wz + 12)]), Color("#3f454b"), false)
		_poly(PackedVector2Array([iso(24, -26, wz), iso(24, -16, wz), iso(24, -16, wz + 12), iso(24, -26, wz + 12)]), Color("#33383d"), false)
	var apex := iso(-3, -15, 140)
	_poly(PackedVector2Array([iso(-36, 18, 100), iso(30, 18, 100), apex]), Color("#5b6470"))
	_poly(PackedVector2Array([iso(30, -48, 100), iso(30, 18, 100), apex]), Color("#46505b"))
	# cờ đỏ sao vàng trên chóp
	draw_line(apex, apex + Vector2(0, -36), Color("#4b5563"), 2.5)
	var f0 := apex + Vector2(1, -36)
	draw_colored_polygon(PackedVector2Array([f0, f0 + Vector2(30, 4), f0 + Vector2(30, 22), f0 + Vector2(0, 18)]), Color("#da251d"))
	_star(f0 + Vector2(15, 11), 5.5, Color("#ffde00"))
	# tường trước + răng cưa
	_box(-72, 74, 72, 86, 4, 48, STONE_TOP, STONE)
	_crenels_x(-70, 70, 74, 86, 48)
	_box(60, -86, 72, 86, 4, 48, STONE_TOP, STONE)
	_crenels_y(-84, 84, 60, 72, 48)
	# cổng song sắt ở tường trước
	_poly(PackedVector2Array([iso(-22, 86, 4), iso(22, 86, 4), iso(22, 86, 38), iso(-22, 86, 38)]), Color("#2a2e33"))
	var gx := -18.0
	while gx <= 18.0:
		draw_line(iso(gx, 86, 4), iso(gx, 86, 38), Color("#a3acb6"), 2.0)
		gx += 6.0
	draw_line(iso(-22, 86, 22), iso(22, 86, 22), Color("#a3acb6"), 2.0)
	# biển "TRẠI GIAM"
	_poly(PackedVector2Array([iso(-30, 86, 40), iso(30, 86, 40), iso(30, 86, 47), iso(-30, 86, 47)]), Color("#1f4fa0"), false)
	# tháp góc trước
	_box(48, 62, 78, 92, 4, 64, STONE_TOP, STONE)
	_crenels_x(50, 76, 86, 92, 64)


# ---------------- Sân bay ----------------
func _draw_airport() -> void:
	_shadow(150, 58, Vector2(10, 20))
	# sân đỗ
	_box(-122, -78, 122, 78, 0, 3, Color("#c3cbd3"), Color("#98a3ae"))
	# đường băng + vạch giữa
	_box(-120, 18, 120, 64, 3, 5, Color("#4b5563"), Color("#374151"))
	var x := -108.0
	while x < 104.0:
		_poly(PackedVector2Array([iso(x, 40, 5.5), iso(x + 12, 40, 5.5), iso(x + 12, 43, 5.5), iso(x, 43, 5.5)]), Color("#f8fafc"), false)
		x += 24.0
	for yy in [22.0, 28.0, 54.0, 60.0]:
		_poly(PackedVector2Array([iso(-118, yy, 5.5), iso(-104, yy, 5.5), iso(-104, yy + 3, 5.5), iso(-118, yy + 3, 5.5)]), Color("#f8fafc"), false)
	# nhà ga: mái trắng, dải kính xanh
	_box(-104, -72, 12, -12, 3, 44, Color("#eef2f6"), Color("#cfd8e2"))
	_poly(PackedVector2Array([iso(-100, -12, 12), iso(8, -12, 12), iso(8, -12, 36), iso(-100, -12, 36)]), Color("#5fa8f5"))
	var mx := -88.0
	while mx < 8.0:
		draw_line(iso(mx, -12, 12), iso(mx, -12, 36), Color("#2f6db5"), 1.2)
		mx += 12.0
	_poly(PackedVector2Array([iso(12, -68, 12), iso(12, -16, 12), iso(12, -16, 36), iso(12, -68, 36)]), Color("#4a90db"))
	# chữ trên mái
	_poly(PackedVector2Array([iso(-80, -50, 44.5), iso(-20, -50, 44.5), iso(-20, -34, 44.5), iso(-80, -34, 44.5)]), Color("#da251d"), false)
	# đài kiểm soát không lưu
	_box(30, -62, 50, -42, 3, 104, Color("#f1f5f9"), Color("#cbd5e1"))
	_box(22, -70, 58, -34, 104, 122, Color("#e2e8f0"), Color("#38bdf8"))
	_box(26, -66, 54, -38, 122, 128, Color("#64748b"), Color("#475569"))
	draw_line(iso(40, -52, 128), iso(40, -52, 146), Color("#475569"), 2.0)
	draw_circle(iso(40, -52, 147), 2.5, Color("#ef4444"))
	# máy bay trên đường băng: cánh sau → thân → cánh trước
	var y0 := 41.0
	var z := 14.0
	_poly(PackedVector2Array([iso(-2, y0, z), iso(16, y0, z), iso(26, y0 - 34, z), iso(10, y0 - 34, z)]), Color("#dbe3ec"))
	draw_line(iso(-54, y0, z), iso(56, y0, z), Color("#6b7280"), 15.0)
	draw_line(iso(-54, y0, z), iso(56, y0, z), Color("#f8fafc"), 12.0)
	draw_circle(iso(57, y0, z), 6.0, Color("#f8fafc"))
	draw_line(iso(-50, y0, z - 2), iso(50, y0, z - 2), Color("#da251d"), 2.0)
	for wx in [-30.0, -18.0, -6.0, 6.0, 18.0, 30.0, 42.0]:
		draw_circle(iso(wx, y0, z + 2), 1.3, Color("#1e3a5f"))
	_poly(PackedVector2Array([iso(-54, y0, z), iso(-40, y0, z), iso(-50, y0, z + 26), iso(-60, y0, z + 26)]), Color("#1d4ed8"))
	_star(iso(-52, y0, z + 16), 4.0, Color("#ffde00"))
	_poly(PackedVector2Array([iso(-2, y0, z), iso(16, y0, z), iso(24, y0 + 36, z), iso(8, y0 + 36, z)]), Color("#e8eef4"))
	draw_circle(iso(10, y0 + 16, z - 4), 4.0, Color("#94a3b8"))


# ---------------- Cổng Xuất Phát ----------------
func _draw_go() -> void:
	_shadow(110, 40, Vector2(8, 16))
	# mũi tên sơn trên nền chỉ hướng đi (về phía ô 1)
	var ac := Color("#e23b3b")
	_poly(PackedVector2Array([iso(70, -9, 0.5), iso(-24, -9, 0.5), iso(-24, -22, 0.5), iso(-66, 0, 0.5), iso(-24, 22, 0.5), iso(-24, 9, 0.5), iso(70, 9, 0.5)]), Color(ac, 0.92))
	# trụ cổng
	_box(-8, -64, 8, -48, 0, 86, Color("#e53935"), Color("#c62828"))
	_box(-8, 48, 8, 64, 0, 86, Color("#e53935"), Color("#c62828"))
	for py in [-56.0, 56.0]:
		_box(-11, py - 11, 11, py + 11, 0, 8, Color("#fbbf24"), Color("#d97706"))
		_box(-11, py - 11, 11, py + 11, 84, 90, Color("#fbbf24"), Color("#d97706"))
	# vòm cổng cong
	var arch := PackedVector2Array()
	for k in 25:
		var t := k / 24.0
		var y := lerpf(-56, 56, t)
		arch.append(iso(0, y, 90 + 30 * sin(PI * t)))
	draw_polyline(arch, Color("#7f1d1d"), 17.0, false)
	draw_polyline(arch, Color("#d32f2f"), 13.0, false)
	draw_polyline(arch, Color("#fcd34d"), 3.0, false)
	_star(iso(0, 0, 124) + Vector2(0, -6), 13.0, Color("#ffde00"))
	# băng rôn "XUẤT PHÁT" treo dưới vòm (mặt hướng về người xem)
	var b0 := iso(0, 46, 58)
	var b1 := iso(0, -46, 58)
	var b2 := iso(0, -46, 80)
	var b3 := iso(0, 46, 80)
	_poly(PackedVector2Array([b0, b1, b2, b3]), Color("#c62828"))
	draw_polyline(PackedVector2Array([b0, b1, b2, b3, b0]), Color("#fcd34d"), 2.0)
	var dir := (b1 - b0).normalized()
	draw_set_transform_matrix(Transform2D(dir, Vector2(0, 1), b3 + dir * 10 + Vector2(0, 17)))
	draw_string(UIKit.sign_font(), Vector2.ZERO, "XUẤT PHÁT", HORIZONTAL_ALIGNMENT_CENTER, (b1 - b0).length() - 20, 17, Color("#fff4c2"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
