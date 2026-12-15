// Làm rõ ảnh bị thu nhỏ: tăng nét (unsharp mask), độ tương phản và độ bão hòa nhẹ.
shader_type canvas_item;

uniform float sharpen : hint_range(0.0, 2.0) = 0.6;
uniform float contrast : hint_range(0.5, 1.5) = 1.07;
uniform float saturation : hint_range(0.0, 2.0) = 1.15;
uniform float radius = 1.6; // tính theo điểm ảnh gốc (~ 1 / tỉ lệ thu nhỏ)

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * radius;
	vec3 blur = (texture(TEXTURE, UV + vec2(px.x, 0.0)).rgb + texture(TEXTURE, UV - vec2(px.x, 0.0)).rgb
		+ texture(TEXTURE, UV + vec2(0.0, px.y)).rgb + texture(TEXTURE, UV - vec2(0.0, px.y)).rgb) * 0.25;
	vec3 col = c.rgb + (c.rgb - blur) * sharpen;
	col = (col - 0.5) * contrast + 0.5;
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(l), col, saturation);
	COLOR = vec4(clamp(col, 0.0, 1.0), c.a) * COLOR;
}
