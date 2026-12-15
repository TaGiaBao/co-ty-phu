// Panel kính bóng: gradient dọc, vệt bóng nửa trên, vệt sáng quét chéo (tùy chọn).
// Đặt lên PanelContainer/Button (stylebox vẫn lo bo góc + viền); gán uniform size theo kích thước node.
shader_type canvas_item;

uniform vec2 size = vec2(200.0, 100.0);
uniform float top_light : hint_range(0.0, 0.6) = 0.18;
uniform float bottom_dark : hint_range(0.0, 0.6) = 0.14;
uniform float gloss : hint_range(0.0, 0.6) = 0.16;
uniform float shine : hint_range(0.0, 1.0) = 0.0;
uniform float shine_speed = 0.6;
uniform float grain : hint_range(0.0, 0.3) = 0.07;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec4 c = COLOR;
	float t = clamp(local.y / max(size.y, 1.0), 0.0, 1.0);
	c.rgb *= mix(1.0 + top_light, 1.0 - bottom_dark, t);
	// vệt bóng ở nửa trên (mép dưới mềm)
	float g = smoothstep(0.52, 0.30, t) * smoothstep(0.0, 0.06, t);
	c.rgb = mix(c.rgb, vec3(1.0), g * gloss);
	// vân sơn tay / nhựa sần (nhiễu hạt nhỏ, cố định)
	float n = fract(sin(dot(floor(local / 2.0), vec2(12.9898, 78.233))) * 43758.5453);
	c.rgb *= 1.0 + (n - 0.5) * grain;
	// vệt sáng quét chéo
	if (shine > 0.0) {
		float x = (local.x + local.y * 0.6) / max(size.x + size.y * 0.6, 1.0);
		float p = fract(TIME * shine_speed) * 2.2 - 0.6;
		float band = smoothstep(0.09, 0.0, abs(x - p));
		c.rgb = mix(c.rgb, vec3(1.0), band * shine * 0.55);
	}
	COLOR = c;
}
