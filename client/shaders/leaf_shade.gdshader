// Bóng nắng xuyên tán cây bàng: mảng tối/sáng mềm trôi chậm (lớp phủ toàn màn hình)
shader_type canvas_item;

uniform float strength : hint_range(0.0, 0.5) = 0.16;
uniform float light : hint_range(0.0, 0.5) = 0.08;
uniform float scale = 5.0;
uniform vec2 drift = vec2(0.012, 0.006);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * noise(p); p *= 2.07; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 uv = UV * vec2(16.0 / 9.0, 1.0) * scale;
	float t = TIME;
	float n = fbm(uv + drift * t * 10.0 + vec2(sin(t * 0.35) * 0.08, cos(t * 0.27) * 0.06));
	// chỉ đậm ở mép màn hình (giữ bàn cờ dễ đọc)
	vec2 d = abs(UV - 0.5) * 2.0;
	float edge = smoothstep(0.35, 1.0, max(d.x * 0.9, d.y));
	float shade = smoothstep(0.48, 0.62, n);
	float sun = smoothstep(0.30, 0.22, n);
	float a = shade * strength * (0.35 + 0.65 * edge);
	COLOR = vec4(0.10, 0.12, 0.05, a);
	COLOR = mix(COLOR, vec4(1.0, 0.93, 0.7, sun * light * (0.3 + 0.7 * edge)), step(a, 0.001));
}
