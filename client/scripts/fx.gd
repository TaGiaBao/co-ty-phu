## Hiệu ứng dùng chung: bụi, lấp lánh, pháo hoa, pháo giấy, tiền bay.
## Mọi hàm đều tự dọn node sau khi chạy xong.
class_name FX
extends RefCounted

const CONFETTI := [Color("#f59e0b"), Color("#ef4444"), Color("#22c55e"), Color("#3b82f6"), Color("#e11d74"), Color("#fde047")]


static func _square(size := 6) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)


static func _soft_dot(size := 32) -> Texture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	return t


static func _particles(parent: Node, pos: Vector2, amount: int, lifetime: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = true
	p.z_index = 60
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	return p


## Bụi khi quân cờ đáp xuống / nhà mọc lên
static func dust(parent: Node, pos: Vector2, scale := 1.0) -> void:
	var p := _particles(parent, pos, 14, 0.6)
	p.texture = _soft_dot(24)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(30, 6) * scale
	p.direction = Vector2(0, -1)
	p.spread = 80
	p.initial_velocity_min = 30 * scale
	p.initial_velocity_max = 80 * scale
	p.gravity = Vector2(0, 60)
	p.scale_amount_min = 0.6 * scale
	p.scale_amount_max = 1.3 * scale
	p.color = Color(0.93, 0.87, 0.75, 0.8)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
	p.color_ramp = ramp


## Lấp lánh màu (mua đất, nâng cấp)
static func sparkle(parent: Node, pos: Vector2, color: Color, amount := 18) -> void:
	var p := _particles(parent, pos, amount, 0.9)
	p.texture = _square(5)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 20
	p.direction = Vector2(0, -1)
	p.spread = 70
	p.initial_velocity_min = 80
	p.initial_velocity_max = 180
	p.gravity = Vector2(0, 220)
	p.angular_velocity_min = -360
	p.angular_velocity_max = 360
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.6
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([color.lightened(0.5), color, Color(color, 0)])
	p.color_ramp = ramp


## Một quả pháo hoa: bay lên rồi nổ thành vòng tròn
static func firework(parent: Node, pos: Vector2, color: Color, delay := 0.0) -> void:
	var tree := parent.get_tree()
	if delay > 0.0:
		await tree.create_timer(delay).timeout
	if not is_instance_valid(parent):
		return
	var rocket := Sprite2D.new()
	rocket.texture = _soft_dot(16)
	rocket.modulate = color.lightened(0.4)
	rocket.position = pos + Vector2(0, 220)
	rocket.z_index = 60
	parent.add_child(rocket)
	var tw := rocket.create_tween()
	tw.tween_property(rocket, "position", pos, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	rocket.queue_free()
	if not is_instance_valid(parent):
		return
	var p := _particles(parent, pos, 46, 1.2)
	p.texture = _soft_dot(14)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINT
	p.direction = Vector2(0, -1)
	p.spread = 180
	p.initial_velocity_min = 180
	p.initial_velocity_max = 260
	p.damping_min = 120
	p.damping_max = 160
	p.gravity = Vector2(0, 90)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.1
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	ramp.colors = PackedColorArray([Color.WHITE, color.lightened(0.2), Color(color, 0)])
	p.color_ramp = ramp


static func fireworks_show(parent: Node, center: Vector2, spread: Vector2, count := 6) -> void:
	for i in count:
		var off := Vector2(randf_range(-spread.x, spread.x), randf_range(-spread.y, spread.y))
		firework(parent, center + off, CONFETTI[i % CONFETTI.size()], i * 0.28)


## Pháo giấy rơi phủ cả màn hình
static func confetti(parent: Node, width: float, amount := 140) -> void:
	var p := _particles(parent, Vector2(width * 0.5, -20), amount, 3.2)
	p.explosiveness = 0.25
	p.texture = _square(8)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(width * 0.5, 4)
	p.direction = Vector2(0, 1)
	p.spread = 25
	p.initial_velocity_min = 60
	p.initial_velocity_max = 160
	p.gravity = Vector2(0, 140)
	p.angular_velocity_min = -400
	p.angular_velocity_max = 400
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.z_index = 200
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.17, 0.34, 0.5, 0.67, 0.84])
	g.colors = PackedColorArray(CONFETTI)
	p.color_initial_ramp = g


## Tiền bay từ người trả sang người nhận (toạ độ màn hình)
static func coins(parent: Node, from: Vector2, to: Vector2, n := 7) -> void:
	for i in n:
		var c := Label.new()
		c.text = "💵"
		c.add_theme_font_size_override("font_size", 26)
		c.position = from + Vector2(randf_range(-20, 20), randf_range(-12, 12))
		c.z_index = 150
		c.pivot_offset = Vector2(14, 14)
		parent.add_child(c)
		var start := c.position
		var mid := (start + to) * 0.5 + Vector2(randf_range(-60, 60), -120)
		var tw := c.create_tween()
		tw.tween_interval(i * 0.06)
		tw.tween_method(func(t: float):
			var a := start.lerp(mid, t)
			var b := mid.lerp(to, t)
			c.position = a.lerp(b, t)
			c.rotation = t * 6.0, 0.0, 1.0, 0.75).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(c, "modulate:a", 0.0, 0.12)
		tw.tween_callback(c.queue_free)


## Tia sáng xoay phía sau (thẻ bài, banner) — tồn tại tới khi node cha bị xóa
static func rays(parent: Node, pos: Vector2, color: Color, radius := 300.0, scale_y := 1.0) -> Node2D:
	var root := Node2D.new()
	root.position = pos
	root.scale = Vector2(1.0, scale_y * 0.62)
	root.z_index = -1
	root.z_as_relative = true
	var spin := Node2D.new()
	root.add_child(spin)
	var n := 14
	for k in n:
		var a0 := k * TAU / n
		var a1 := a0 + TAU / n * 0.45
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array([Vector2.ZERO, Vector2(cos(a0), sin(a0)) * radius, Vector2(cos(a1), sin(a1)) * radius])
		poly.vertex_colors = PackedColorArray([Color(color, 0.55), Color(color, 0.0), Color(color, 0.0)])
		spin.add_child(poly)
	var glow := Sprite2D.new()
	glow.texture = _soft_dot(128)
	glow.modulate = Color(color, 0.8)
	glow.scale = Vector2.ONE * radius / 64.0 * 0.6
	root.add_child(glow)
	parent.add_child(root)
	if parent is Control:
		parent.move_child(root, 0)
	var tw := spin.create_tween().set_loops()
	tw.tween_property(spin, "rotation", TAU, 9.0).from(0.0)
	root.modulate.a = 0.0
	root.create_tween().tween_property(root, "modulate:a", 1.0, 0.3)
	return root
