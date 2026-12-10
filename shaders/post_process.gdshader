shader_type canvas_item;
// Полноэкранный CanvasItem-шейдер пост-обработки: виньетка, иней по краям и вспышка урона.
// Исправляет ошибку старого проекта, где hint_screen_texture использовался в spatial-шейдере.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float frost_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 base = texture(screen_tex, SCREEN_UV);
	vec2 centered = SCREEN_UV - vec2(0.5);
	float dist = length(centered) * 1.4142;

	float vignette = smoothstep(0.45, 1.15, dist) * 0.35;
	base.rgb *= (1.0 - vignette);

	float frost_mask = smoothstep(0.55 - frost_ratio * 0.35, 1.05, dist) * frost_ratio;
	vec3 ice_color = vec3(0.72, 0.88, 1.0);
	base.rgb = mix(base.rgb, ice_color, frost_mask * 0.55);

	base.rgb = mix(base.rgb, vec3(0.95, 0.18, 0.15), hit_flash * 0.45);
	COLOR = base;
}
