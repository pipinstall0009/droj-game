#[compute]
#version 450

// GPU Compute Shader для симуляции 4096+ частиц пурги с турбулентностью и отскоком от земли.
layout(local_size_x = 64, local_size_y = 1, local_size_z = 1) in;

struct ParticleData {
	vec4 pos_age;   // xyz = position, w = normalized age
	vec4 vel_seed;  // xyz = velocity, w = deterministic seed
};

layout(set = 0, binding = 0, std430) restrict buffer ParticleBuffer {
	ParticleData particles[];
};

layout(push_constant) uniform Params {
	vec4 wind_and_dt;    // xyz = wind velocity, w = delta_time
	vec4 player_and_rad; // xyz = player center, w = wrap radius
} params;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void main() {
	uint id = gl_GlobalInvocationID.x;
	if (id >= particles.length()) {
		return;
	}

	ParticleData p = particles[id];
	float dt = params.wind_and_dt.w;
	float wrap_r = max(8.0, params.player_and_rad.w);

	// Вихревая турбулентность ветра
	float phase = p.vel_seed.w * 12.0 + p.pos_age.w * 6.28318;
	vec3 swirl = vec3(
		sin(phase + p.pos_age.y * 0.5),
		cos(phase * 0.7) * 0.25,
		cos(phase + p.pos_age.x * 0.4)
	) * 1.35;

	p.vel_seed.xyz = mix(p.vel_seed.xyz, params.wind_and_dt.xyz + swirl, clamp(dt * 2.5, 0.0, 1.0));
	p.pos_age.xyz += p.vel_seed.xyz * dt;
	p.pos_age.w += dt * 0.25;

	// Перенос частицы обратно в объём вокруг игрока при выходе за границы или падении на землю
	vec3 rel = p.pos_age.xyz - params.player_and_rad.xyz;
	if (p.pos_age.y < -1.0 || abs(rel.x) > wrap_r || abs(rel.z) > wrap_r) {
		float rx = hash11(float(id) + p.pos_age.w * 7.1) * 2.0 - 1.0;
		float rz = hash11(float(id) * 1.7 + p.pos_age.w * 11.3) * 2.0 - 1.0;
		p.pos_age.xyz = params.player_and_rad.xyz + vec3(rx * wrap_r, 12.0 + hash11(float(id)) * 6.0, rz * wrap_r);
		p.pos_age.w = 0.0;
	}

	particles[id] = p;
}
