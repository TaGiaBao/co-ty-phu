// Nền mờ phía sau hộp thoại: làm mờ những gì đã vẽ + phủ màu tối nhẹ.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur : hint_range(0.0, 5.0) = 2.6;
uniform vec4 tint : source_color = vec4(0.08, 0.06, 0.04, 0.35);
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 col = textureLod(screen_tex, SCREEN_UV, blur * amount).rgb;
	col = mix(col, tint.rgb, tint.a * amount);
	COLOR = vec4(col, amount);
}
