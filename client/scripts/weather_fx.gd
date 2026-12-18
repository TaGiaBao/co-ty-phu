## Lớp phủ thời tiết: mưa, kẹt xe, nắng nóng, sương mù, triều cường.
class_name WeatherFX
extends Node2D

var type := "NONE"
var _t := 0.0
var drops: Array[Vector2] = []
var vehicles: Array[Sprite2D] = []
var screen := Vector2(1280, 720)
const RAINY := ["MUA_NGAP_LUT", "MUA_THUAN"]
const VEH := ["veh_cub", "veh_dream", "veh_bus", "veh_grab"]


func set_weather(t: String) -> void:
	if t == type:
		return
	type = t
	Sound.rain(type in RAINY)
	drops.clear()
	for v in vehicles:
		v.queue_free()
	vehicles.clear()
	if type in RAINY:
		for i in (160 if type == "MUA_NGAP_LUT" else 50):
			drops.append(Vector2(randf() * screen.x, randf() * screen.y))
	elif type == "KET_XE":
		for i in 6:
			var s := Sprite2D.new()
			s.texture = UIKit.tex("res://assets/05_Environment_And_VFX/%s.png" % VEH[i % VEH.size()])
			s.scale = Vector2(0.5, 0.5)
			s.position = Vector2(randf() * screen.x, screen.y - 30 - (i % 2) * 26)
			s.modulate = Color(1, 1, 1, 0.85)
			s.z_index = 5
			add_child(s)
			vehicles.append(s)
	queue_redraw()


func _process(delta: float) -> void:
	screen = get_viewport_rect().size
	_t += delta
	if type in ["SUONG_MU", "TRIEU_CUONG"]:
		queue_redraw()
	if type in RAINY:
		for i in drops.size():
			drops[i] += Vector2(-120, 620) * delta
			if drops[i].y > screen.y:
				drops[i] = Vector2(randf() * (screen.x + 200), -10)
		queue_redraw()
	elif type == "KET_XE":
		for i in vehicles.size():
			var v := vehicles[i]
			v.position.x += (40.0 + i * 7.0) * delta * (1 if i % 2 == 0 else -1)
			v.flip_h = i % 2 == 1
			if v.position.x > screen.x + 100: v.position.x = -100
			if v.position.x < -100: v.position.x = screen.x + 100
		queue_redraw()


func _draw() -> void:
	if type == "MUA_NGAP_LUT":
		draw_rect(Rect2(Vector2.ZERO, screen), Color(0.1, 0.2, 0.4, 0.18))
		for d in drops:
			draw_line(d, d + Vector2(-3, 12), Color(0.75, 0.85, 1.0, 0.6), 2.0)
		draw_rect(Rect2(0, screen.y - 40, screen.x, 40), Color(0.2, 0.45, 0.7, 0.35))
	elif type == "KET_XE":
		draw_rect(Rect2(Vector2.ZERO, screen), Color(0.4, 0.4, 0.4, 0.15))
		draw_rect(Rect2(0, screen.y - 70, screen.x, 70), Color(0.15, 0.15, 0.15, 0.5))
	elif type == "MUA_THUAN":
		draw_rect(Rect2(Vector2.ZERO, screen), Color(0.5, 0.85, 0.4, 0.07))
		for d in drops:
			draw_line(d, d + Vector2(-2, 8), Color(0.8, 0.95, 1.0, 0.5), 1.5)
	elif type == "NANG_NONG":
		draw_rect(Rect2(Vector2.ZERO, screen), Color(1.0, 0.55, 0.1, 0.13))
	elif type == "SUONG_MU":
		draw_rect(Rect2(Vector2.ZERO, screen), Color(0.93, 0.95, 0.97, 0.22))
		for k in 5:
			var x := fmod(_t * (14.0 + k * 5.0) + k * 420.0, screen.x + 900.0) - 450.0
			draw_set_transform(Vector2(x, 120.0 + k * 130.0), 0.0, Vector2(1.0, 0.22))
			draw_circle(Vector2.ZERO, 380.0, Color(1, 1, 1, 0.10))
			draw_circle(Vector2.ZERO, 240.0, Color(1, 1, 1, 0.10))
		draw_set_transform(Vector2.ZERO)
	elif type == "TRIEU_CUONG":
		var pts := PackedVector2Array([Vector2(0, screen.y)])
		for k in 41:
			var wx := screen.x * k / 40.0
			pts.append(Vector2(wx, screen.y - 46.0 + sin(wx * 0.02 + _t * 1.6) * 6.0))
		pts.append(screen)
		draw_colored_polygon(pts, Color(0.2, 0.5, 0.75, 0.38))
