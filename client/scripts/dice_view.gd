## Hai viên xúc xắc vẽ bằng code: bo góc, có khối, lăn tung lên rồi nảy xuống.
class_name DiceView
extends Control

var faces := [1, 1]
var rolling := 0.0
var _t := 0.0
var _land := 0.0  # nảy nhẹ lúc chạm đất
const ROLL_TIME := 0.7
const PIPS := {
	1: [Vector2(0.5, 0.5)],
	2: [Vector2(0.27, 0.27), Vector2(0.73, 0.73)],
	3: [Vector2(0.27, 0.27), Vector2(0.5, 0.5), Vector2(0.73, 0.73)],
	4: [Vector2(0.27, 0.27), Vector2(0.73, 0.27), Vector2(0.27, 0.73), Vector2(0.73, 0.73)],
	5: [Vector2(0.27, 0.27), Vector2(0.73, 0.27), Vector2(0.5, 0.5), Vector2(0.27, 0.73), Vector2(0.73, 0.73)],
	6: [Vector2(0.27, 0.24), Vector2(0.73, 0.24), Vector2(0.27, 0.5), Vector2(0.73, 0.5), Vector2(0.27, 0.76), Vector2(0.73, 0.76)],
}


func _init() -> void:
	custom_minimum_size = Vector2(120, 60)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func roll_to(d1: int, d2: int) -> void:
	rolling = ROLL_TIME
	await get_tree().create_timer(ROLL_TIME).timeout
	faces = [d1, d2]
	_land = 0.25
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if rolling > 0.0:
		rolling -= delta
		if int(_t * 20) % 2 == 0:
			faces = [randi_range(1, 6), randi_range(1, 6)]
		queue_redraw()
	elif _land > 0.0:
		_land -= delta
		queue_redraw()


func _draw() -> void:
	var s := 48.0
	for k in 2:
		var base := Vector2(k * (s + 18), 4)
		var lift := 0.0
		var rot := 0.0
		if rolling > 0.0:
			var p := 1.0 - rolling / ROLL_TIME
			lift = sin(p * PI * 2.0 + k) * 10.0 * (1.0 - p) - 6.0 * (1.0 - p)
			rot = sin(_t * 30.0 + k * 2.0) * 0.35 * (1.0 - p)
		elif _land > 0.0:
			lift = -sin(_land / 0.25 * PI) * 4.0
		var c := base + Vector2(s, s) * 0.5
		# bóng dưới đất
		var sh := 1.0 - clampf(-lift / 30.0, 0.0, 0.5)
		draw_set_transform(c + Vector2(3, s * 0.5 + 2), 0.0, Vector2(sh, 0.3 * sh))
		draw_circle(Vector2.ZERO, s * 0.5, Color(0, 0, 0, 0.25))
		draw_set_transform(c + Vector2(0, lift), rot, Vector2.ONE)
		var r := Rect2(Vector2(-s, -s) * 0.5, Vector2(s, s))
		# mặt cạnh (độ dày khối)
		var side := StyleBoxFlat.new()
		side.bg_color = Color("#cbd5e1")
		side.set_corner_radius_all(10)
		draw_style_box(side, Rect2(r.position + Vector2(0, 5), r.size))
		var face := StyleBoxFlat.new()
		face.bg_color = Color("#ffffff")
		face.border_color = Color("#334155")
		face.set_border_width_all(2)
		face.set_corner_radius_all(10)
		draw_style_box(face, r)
		# ánh sáng góc trên
		draw_rect(Rect2(r.position + Vector2(8, 5), Vector2(s - 16, 4)), Color(1, 1, 1, 0.9))
		var f: int = clampi(int(faces[k]), 1, 6)
		for pp in PIPS[f]:
			var pc: Vector2 = r.position + pp * s
			var col := Color("#dc2626") if f == 1 else Color("#0f172a")
			draw_circle(pc + Vector2(0, 1), 5.2 if f == 1 else 4.6, Color(0, 0, 0, 0.15))
			draw_circle(pc, 5.2 if f == 1 else 4.6, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
