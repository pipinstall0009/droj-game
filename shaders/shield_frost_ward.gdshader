shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform vec4 ward_color : source_color = vec4(0.32, 0.80, 1.0, 0.72);
uniform float ward_charge : hint_range(0.0, 1.0) = 0.85;
uniform float impact_ripple : hint_range(0.0, 1.0) = 0.0;
uniform float hex_scale : hint_range(2.0, 24.0) = 9.0;

float hex_dist(vec2 p) {
	p = abs(p);
	float c = dot(p, normalize(vec2(1.0, 1.73205)));
	return max(c, p.x);
}

void fragment() {
	vec3 view_dir = normalize(VIEW);
	vec3 n = normalize(NORMAL);
	float fresnel = pow(1.0 - clamp(dot(n, view_dir), 0.0, 1.0), 2.6);

	vec2 r = vec2(1.0, 1.73205);
	vec2 h = r * 0.5;
	vec2 uv = UV * hex_scale;
	vec2 a = mod(uv, r) - h;
	vec2 b = mod(uv - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	float edge = smoothstep(0.42, 0.49, hex_dist(gv));

	float scan = 0.5 + 0.5 * sin(UV.y * 18.0 - TIME * 4.5);
	float alpha = (fresnel * 0.75 + edge * 0.45 + impact_ripple * 0.4) * ward_charge * ward_color.a;
	ALBEDO = ward_color.rgb * (1.2 + edge * 1.4 + scan * 0.35 + impact_ripple * 1.8);
	ALPHA = clamp(alpha, 0.0, 0.95);
}
