#[compute]
#version 450

// GPU Compute Shader для 256x256 карты деформации снега (следы актёров + постепенное заметание метелью).
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0, r32f) uniform restrict image2D snow_heightmap;

layout(push_constant) uniform StampParams {
	vec4 stamp_uv_rad;   // xy = stamp UV [0..1], z = radius UV, w = depth
	vec4 refill_and_dim; // x = refill_rate * dt, y = grid_width, z = grid_height, w = unused
} params;

void main() {
	ivec2 gid = ivec2(gl_GlobalInvocationID.xy);
	ivec2 dims = ivec2(int(params.refill_and_dim.y), int(params.refill_and_dim.z));
	if (gid.x >= dims.x || gid.y >= dims.y) {
		return;
	}

	vec2 uv = (vec2(gid) + vec2(0.5)) / vec2(dims);
	float current_indent = imageLoad(snow_heightmap, gid).r;

	// Постепенное заметание старых следов метелью
	current_indent = max(0.0, current_indent - params.refill_and_dim.x);

	// Применение нового отпечатка шага/удара
	float dist = distance(uv, params.stamp_uv_rad.xy);
	if (dist < params.stamp_uv_rad.z && params.stamp_uv_rad.w > 0.0) {
		float falloff = 1.0 - (dist / params.stamp_uv_rad.z);
		float stamp = falloff * falloff * params.stamp_uv_rad.w;
		current_indent = max(current_indent, stamp);
	}

	imageStore(snow_heightmap, gid, vec4(clamp(current_indent, 0.0, 1.0), 0.0, 0.0, 1.0));
}
