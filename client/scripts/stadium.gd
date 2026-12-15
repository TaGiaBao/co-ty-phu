## Sân Vận Động Trống Đồng (ô góc 20) — vẽ bằng code theo phối cảnh iso của bàn cờ.
## Khán đài bầu dục, mặt cỏ, giữa sân là mặt trống đồng Đông Sơn (vành hoa văn + ngôi sao 14 cánh).
class_name Stadium
extends Node2D

const RX := 118.0   # bán kính ngang
const RY := 58.0    # bán kính dọc (dẹt theo iso)
const H := 30.0     # chiều cao khán đài

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _ellipse(rx: float, ry: float, off := Vector2.ZERO, n := 48) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := k * TAU / n
		pts.append(off + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _draw() -> void:
	# bóng đổ
	draw_colored_polygon(_ellipse(RX + 14, RY + 10, Vector2(6, 14)), Color(0, 0, 0, 0.18))
	# thân khán đài (mặt ngoài): nửa dưới elip kéo xuống H
	var side := PackedVector2Array()
	for k in 25:
		var a := k * PI / 24
		side.append(Vector2(cos(a) * RX, sin(a) * RY))
	for k in 25:
		var a := PI - k * PI / 24
		side.append(Vector2(cos(a) * RX, sin(a) * RY + H))
	draw_colored_polygon(side, Color("#8d6e63"))
	# cửa vòm trên thân
	for k in 9:
		var a := 0.25 + k * (PI - 0.5) / 8
		var p := Vector2(cos(a) * RX * 0.98, sin(a) * RY + H * 0.55)
		draw_rect(Rect2(p - Vector2(5, 8), Vector2(10, 14)), Color("#4e342e"))
	# mặt trên khán đài: các tầng ghế đỏ / vàng xen kẽ
	draw_colored_polygon(_ellipse(RX, RY), Color("#b0bec5"))
	var tiers := [[RX * 0.97, RY * 0.97, Color("#dc2626")], [RX * 0.88, RY * 0.88, Color("#facc15")], [RX * 0.8, RY * 0.8, Color("#dc2626")]]
	for tr in tiers:
		draw_colored_polygon(_ellipse(tr[0], tr[1]), tr[2])
	# vạch lối đi trên khán đài
	for k in 16:
		var a := k * TAU / 16
		draw_line(Vector2(cos(a) * RX * 0.72, sin(a) * RY * 0.72), Vector2(cos(a) * RX * 0.98, sin(a) * RY * 0.98), Color(1, 1, 1, 0.55), 2.0)
	# mặt cỏ
	draw_colored_polygon(_ellipse(RX * 0.72, RY * 0.72), Color("#16a34a"))
	for k in 6:
		var x0 := -RX * 0.72 + k * RX * 0.24
		var stripe := PackedVector2Array([Vector2(x0, -RY), Vector2(x0 + RX * 0.12, -RY), Vector2(x0 + RX * 0.12, RY), Vector2(x0, RY)])
		var clipped := Geometry2D.intersect_polygons(stripe, _ellipse(RX * 0.72, RY * 0.72))
		for c in clipped:
			draw_colored_polygon(c, Color("#22c55e"))
	# mặt trống đồng giữa sân (đồng thau, vành hoa văn đồng tâm)
	var cx := RX * 0.46
	var cy := RY * 0.46
	draw_colored_polygon(_ellipse(cx + 4, cy + 3, Vector2(0, 3)), Color(0, 0, 0, 0.25))
	draw_colored_polygon(_ellipse(cx, cy), Color("#b7791f"))
	var rings := [0.92, 0.78, 0.64, 0.5, 0.36]
	for k in rings.size():
		var f: float = rings[k]
		draw_polyline(_ellipse(cx * f, cy * f) + PackedVector2Array([Vector2(cx * f, 0)]), Color("#f6d365") if k % 2 == 0 else Color("#7c4a12"), 2.0)
	# hoa văn chim Lạc chạy vòng (chấm nhỏ xoay chậm)
	for k in 14:
		var a := k * TAU / 14 + _t * 0.3
		draw_circle(Vector2(cos(a) * cx * 0.71, sin(a) * cy * 0.71), 2.2, Color("#fde68a"))
	# ngôi sao 14 cánh ở tâm
	var star := PackedVector2Array()
	for k in 28:
		var a := k * TAU / 28
		var r := (0.3 if k % 2 == 0 else 0.13)
		star.append(Vector2(cos(a) * cx * r, sin(a) * cy * r))
	draw_colored_polygon(star, Color("#fde047"))
	draw_circle(Vector2.ZERO, 3.0, Color("#7c4a12"))
	# cột đèn 4 góc
	for a in [0.6, PI - 0.6, PI + 0.6, TAU - 0.6]:
		var base := Vector2(cos(a) * RX * 0.99, sin(a) * RY * 0.99)
		draw_line(base, base + Vector2(0, -46), Color("#374151"), 3.0)
		draw_rect(Rect2(base + Vector2(-8, -54), Vector2(16, 8)), Color("#e5e7eb"))
		var glow := 0.5 + 0.5 * sin(_t * 3.0 + a)
		draw_circle(base + Vector2(0, -50), 5.0 + glow * 2.0, Color(1, 0.95, 0.6, 0.5))
	# viền ngoài
	draw_polyline(_ellipse(RX, RY) + PackedVector2Array([Vector2(RX, 0)]), Color("#3e2723"), 2.0)
