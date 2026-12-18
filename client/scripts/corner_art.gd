## Cổng Xuất Phát vẽ bằng code (nhà tù, sân bay, sân vận động lấy từ ảnh: assets/07_Board_V3).
## Trục cục bộ x ↔ trục s của bàn, y ↔ trục t (cùng phối cảnh iso với các ô).
class_name CornerArt
extends Node2D

const K := 0.514   # tỉ lệ dẹt iso của bàn (38.3 / 74.6)
const LINE := Color(0.15, 0.17, 0.2, 0.45)

var kind := "go"


func _init(p_kind := "go") -> void:
	kind = p_kind


static func iso(x: float, y: float, z := 0.0) -> Vector2:
	return Vector2(x - y, (x + y) * K - z)


func _draw() -> void:
	_draw_go()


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


# ---------------- Cổng Xuất Phát ----------------
func _draw_go() -> void:
	_shadow(62, 22, Vector2(4, 4))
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
	# biển trắng "XUẤT PHÁT" treo dưới vòm (mặt hướng về người xem)
	var b0 := iso(0, 49, 36)
	var b1 := iso(0, -49, 36)
	var b2 := iso(0, -49, 66)
	var b3 := iso(0, 49, 66)
	_poly(PackedVector2Array([b0, b1, b2, b3]), Color("#fdfaf0"))
	draw_polyline(PackedVector2Array([b0, b1, b2, b3, b0]), Color("#c62828"), 2.5)
	var dir := (b1 - b0).normalized()
	draw_set_transform_matrix(Transform2D(dir, Vector2(0, 1), b3 + dir * 4 + Vector2(0, 23)))
	draw_string(UIKit.sign_font(), Vector2.ZERO, "XUẤT PHÁT", HORIZONTAL_ALIGNMENT_CENTER, (b1 - b0).length() - 8, 22, Color("#17233c"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
