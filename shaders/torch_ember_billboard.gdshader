shader_type spatial;
render_mode blend_add, depth_draw_opaque, cull_disabled, unshaded;

uniform vec4 inner_glow : source_color = vec4(1.0, 0.85, 0.42, 0.9);
uniform vec4 outer_glow : source_color = vec4(1.0, 0.32, 0.05, 0.0);
uniform float pulse_speed : hint_range(0.5, 10.0) = 4.2;
uniform float glow_scale : hint_range(0.2, 4.0) = 1.65;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered) * 2.0;
	float pulse = 0.88 + 0.12 * sin(TIME * pulse_speed + UV.y * 6.0);
	float falloff = pow(clamp(1.0 - dist, 0.0, 1.0), 2.4) * pulse;
	vec3 col = mix(outer_glow.rgb, inner_glow.rgb, falloff);
	ALBEDO = col * glow_scale;
	ALPHA = falloff * inner_glow.a;
}
