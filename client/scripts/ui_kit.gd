## Bộ tiện ích dựng UI pixel bằng code (khung tre/sắt rỉ, nút, nhãn).
class_name UIKit
extends RefCounted

const C_BG := Color("#1f1f22")
const C_PANEL := Color("#2b2620")
const C_BORDER := Color("#8a6a3b")
const C_TEXT := Color("#f8f1e3")
const C_GOLD := Color("#fbbf24")
const C_GREEN := Color("#16a34a")
const C_RED := Color("#dc2626")
const C_BLUE := Color("#2563eb")
# Bảng màu "trà đá vỉa hè": ghế nhựa đỏ/xanh, biển hiệu vàng, nước chè, bảng phấn
const VH_RED := Color("#d9342b")
const VH_BLUE := Color("#1f6fd0")
const VH_YELLOW := Color("#ffc93c")
const VH_GREEN := Color("#21924a")
const VH_TEA := Color("#b8661a")
const VH_CREAM := Color("#fff4da")
const VH_INK := Color("#2b1a0f")
const VH_WOOD := Color("#7a4a24")
const VH_CHALK := Color("#233b30")

static var _tex_cache := {}


static func tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


static func panel_style(bg := C_PANEL, border := C_BORDER, width := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(2)
	s.set_content_margin_all(8)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 0
	s.shadow_offset = Vector2(3, 3)
	return s


static func panel(bg := C_PANEL, border := C_BORDER) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style(bg, border))
	return p


static func label(text: String, size := 16, color := C_TEXT, outline := true) -> Label:
	var l := Label.new()
	l.text = text
	if size >= 22:
		l.add_theme_font_override("font", sign_font())
	elif size >= 15:
		l.add_theme_font_override("font", bold_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		# bóng đổ cứng kiểu chữ kẻ biển hiệu
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 3)
	return l


static var _engine_font: Font
static var _bold: Font
static var _body: Font
static var _black: Font
static var _glass_shader: Shader
static var _sign: Font
static var _emo: Font


## Phông đóng gói kèm game (tools/build_fonts.py): trình duyệt không có phông hệ thống của Windows
const FONT_DIR := "res://assets/08_Fonts/"


static func _emoji() -> Font:
	if _emo == null:
		var f: FontFile = load(FONT_DIR + "emoji_subset.ttf").duplicate()
		f.fallbacks = [load(FONT_DIR + "symbols.ttf")]
		_emo = f
	return _emo


static var _chalk: Font


static func _barlow(embolden: float) -> Font:
	var fv := FontVariation.new()
	fv.base_font = load(FONT_DIR + "BarlowCondensed-Bold.ttf")
	fv.variation_embolden = embolden
	fv.fallbacks = [_emoji(), body_font()]
	return fv


## Phông biển hiệu: Barlow Condensed đậm, hẹp ngang (đủ dấu tiếng Việt), giống nhau trên mọi máy và trên web
static func sign_font() -> Font:
	if _sign == null:
		_sign = _barlow(0.0)
	return _sign


## Phông viết phấn trên bảng tin (nét mảnh hơn)
static func chalk_font() -> Font:
	if _chalk == null:
		_chalk = _barlow(-0.3)
	return _chalk


static func _sys(weight: int) -> Font:
	if _engine_font == null:
		_engine_font = ThemeDB.fallback_font  # phông có sẵn của Godot (lấy trước khi game.gd thay phông mặc định)
		# nút và nhãn không đặt phông riêng dùng thẳng phông của Godot → gắn biểu tượng vào luôn
		for df: Font in [_engine_font, ThemeDB.get_default_theme().default_font]:
			if df != null:
				df.fallbacks = [_emoji()]
	if OS.has_feature("web"):
		# trình duyệt không cho dùng phông hệ thống và SystemFont bỏ qua fallbacks → dùng phông của Godot + biểu tượng đóng gói
		var fv := FontVariation.new()
		fv.base_font = _engine_font
		fv.variation_embolden = {700: 0.25, 900: 0.5}.get(weight, 0.0)
		fv.fallbacks = [_emoji()]
		return fv
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Segoe UI", "Arial", "Noto Sans"])
	f.font_weight = weight
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	f.allow_system_fallback = true
	f.fallbacks = [_emoji()]
	return f


## Phông thân bài (Segoe UI — đủ dấu tiếng Việt), dùng làm phông mặc định toàn game
static func body_font() -> Font:
	if _body == null:
		_body = _sys(500)
	return _body


## Phông đậm cho nút, tên, số tiền
static func bold_font() -> Font:
	if _bold == null:
		_bold = _sys(700)
	return _bold


## Phông rất đậm cho tiêu đề, banner
static func black_font() -> Font:
	if _black == null:
		_black = _sys(900)
	return _black


## Gắn hiệu ứng kính bóng (gradient + vệt bóng + vệt sáng quét) lên một Control
static func glassify(c: CanvasItem, shine := 0.0, gloss := 0.16) -> ShaderMaterial:
	if _glass_shader == null:
		_glass_shader = load("res://shaders/glass.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _glass_shader
	m.set_shader_parameter("shine", shine)
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("shine_speed", 0.35 + randf() * 0.1)
	c.material = m
	if c is Control:
		var ctl := c as Control
		var upd := func(): m.set_shader_parameter("size", ctl.size)
		ctl.resized.connect(upd)
		upd.call()
	return m


## Khung kính bo tròn: nền + viền mảnh + bóng đổ mềm
static func glass_style(bg: Color, border: Color, radius := 16, border_w := 2) -> StyleBoxFlat:
	# Kiểu bảng tôn kẻ tay: góc bo nhỏ, viền dày, bóng đổ cứng lệch xuống
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(border_w + (1 if border_w >= 2 else 0))
	st.set_corner_radius_all(mini(radius, 10))
	st.set_content_margin_all(10)
	st.shadow_color = Color(0.16, 0.08, 0.02, 0.38)
	st.shadow_size = 2
	st.shadow_offset = Vector2(0, 6)
	st.anti_aliasing = true
	return st


## Đinh vít 4 góc bảng tôn (vẽ đè lên nền khung, dưới nội dung)
static func add_screws(c: Control, inset := 9.0, r := 4.0) -> void:
	c.draw.connect(func():
		for p in [Vector2(inset, inset), Vector2(c.size.x - inset, inset), Vector2(inset, c.size.y - inset), Vector2(c.size.x - inset, c.size.y - inset)]:
			c.draw_circle(p + Vector2(0, 1), r + 1.0, Color(0, 0, 0, 0.35))
			c.draw_circle(p, r, Color("#d7dbde"))
			c.draw_circle(p + Vector2(-1, -1), r * 0.45, Color(1, 1, 1, 0.8))
			c.draw_line(p + Vector2(-r * 0.7, r * 0.7), p + Vector2(r * 0.7, -r * 0.7), Color("#6b7075"), 1.5))
	c.resized.connect(c.queue_redraw)


## Bảng phấn quán nước: nền xanh đen, khung gỗ
static func chalk_style() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(VH_CHALK, 0.94)
	st.border_color = VH_WOOD
	st.set_border_width_all(6)
	st.set_corner_radius_all(4)
	st.set_content_margin_all(10)
	st.shadow_color = Color(0.1, 0.05, 0.0, 0.4)
	st.shadow_size = 2
	st.shadow_offset = Vector2(0, 6)
	st.anti_aliasing = true
	return st


## Nút bóng kiểu game mobile: gradient, vệt bóng, viền đáy tạo khối, lún khi bấm
static func button(text: String, color := C_GREEN, size := 16, shine := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Sound.play("click"))
	b.add_theme_font_override("font", sign_font())
	b.add_theme_font_size_override("font_size", size + 2)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1, 0.92))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.7))
	b.add_theme_constant_override("outline_size", maxi(4, size / 4))
	b.add_theme_color_override("font_outline_color", color.darkened(0.55))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled"]:
		var c := color
		match state:
			"hover": c = color.lightened(0.1)
			"pressed": c = color.darkened(0.08)
			"disabled": c = Color("#b8b2ac")
		var st := StyleBoxFlat.new()
		st.bg_color = c
		st.border_color = c.darkened(0.42)
		st.set_border_width_all(2)
		st.set_border_width_all(3)
		st.border_width_bottom = 3 if state == "pressed" else 7
		st.set_corner_radius_all(10)
		st.content_margin_left = 18
		st.content_margin_right = 18
		st.content_margin_top = 9 if state == "pressed" else 6
		st.content_margin_bottom = 5 if state == "pressed" else 8
		st.shadow_color = Color(0.15, 0.07, 0.0, 0.35)
		st.shadow_size = 0 if state == "pressed" else 1
		st.shadow_offset = Vector2(0, 4)
		st.anti_aliasing = true
		b.add_theme_stylebox_override(state, st)
	glassify(b, 0.8 if shine else 0.0, 0.22)
	# phóng nhẹ khi rê chuột
	b.mouse_entered.connect(func():
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(1.05, 1.05), 0.12).set_trans(Tween.TRANS_BACK))
	b.mouse_exited.connect(func(): b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.12))
	return b


## Khung bo tròn nền sáng (dải thông tin, thông báo)
static func pill(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var s := panel_style(bg, border, 2)
	s.set_corner_radius_all(14)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", s)
	return p


## Nền trời sáng: trời xanh nhạt phía trên chuyển dần xuống nền đất ấm phía dưới
static func sky_background() -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color("#9fd8ff"), Color("#d9f2ff"), Color("#f6e7c1")])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	var r := TextureRect.new()
	r.texture = gt
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_index = -100
	return r


static func texture_rect(path: String, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(path)
	t.custom_minimum_size = size
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return t


## Ô chọn màu tròn; màu đã có người chọn hiển thị mờ + dấu ✖
static func color_swatch(hex: String, name: String, selected: bool, taken: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(34, 34)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = name + (" (đã có người chọn)" if taken else "")
	b.disabled = taken
	b.text = "✔" if selected else ("✖" if taken else "")
	var col := Color(hex)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := panel_style(col if not taken else col.lerp(Color("#e7e5e4"), 0.65), Color("#1c1917") if selected else Color.WHITE, 4 if selected else 2)
		sb.set_corner_radius_all(17)
		b.add_theme_stylebox_override(st, sb)
	for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(fc, Color.WHITE)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(func(): Sound.play("click"))
	b.pressed.connect(cb)
	return b
