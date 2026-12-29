shader_type spatial;
render_mode diffuse_burley;

uniform float flow_time = 0.0;
uniform float heat : hint_range(0.0, 1.0) = 1.0;
uniform bool cliff_flow = false;
varying vec3 world_pos;
varying vec2 pool_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise_at(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	pool_position = world_pos.xz;
}

void fragment() {
	if (cliff_flow) {
		// UV.y increases downhill. The bright threads move toward the lake.
		float down = UV.y - flow_time * 2.3;
		float ripples = noise_at(vec2(UV.x * 8.7, down * 0.35));
		float threads = sin(UV.x * 47.0 + 4.0 * ripples);
		float edge = smoothstep(0.015, 0.17, min(UV.x, 1.0 - UV.x));
		float molten = edge * (0.45 + 0.55 * ripples) * heat;
		float core = edge * smoothstep(0.21, 0.95, threads * 0.39 + ripples * 0.70) * heat;
		ALBEDO = mix(vec3(0.030, 0.018, 0.023), vec3(0.47, 0.071, 0.009), molten);
		EMISSION = vec3(1.7, 0.16, 0.009) * molten + vec3(2.7, 0.92, 0.082) * core;
		ROUGHNESS = mix(0.89, 0.49, molten);
	} else {
		// Drifting crust on one liquid level. Heat changes the surface, not its height.
		// Cut from 5 to 2-3 noise_at() evaluations via single-call warp + shared detail layer.
		vec2 p = pool_position * 0.38 + vec2(0.016, 0.039) * flow_time;
		float shear = noise_at(p * 0.68);
		float cross_warp = 0.5 + 0.5 * sin(p.x * 1.15 - p.y * 0.92 + shear * 3.14159);
		vec2 folded = p + vec2(shear, cross_warp) * 1.8;
		float base_plate = noise_at(folded);
		float cam_dist = distance(CAMERA_POSITION_WORLD, world_pos);
		float detail_n = shear;
		if (cam_dist < 44.0) {
			float far_blend = smoothstep(36.0, 44.0, cam_dist);
			detail_n = mix(noise_at(folded * 3.1), shear, far_blend);
		}
		float plate = base_plate * 0.76 + detail_n * 0.24;
		float grain = mix(base_plate, detail_n, 0.72);
		float channel = abs(plate - 0.53);
		float molten = (1.0 - smoothstep(0.027, 0.19, channel)) * heat;
		float core = (1.0 - smoothstep(0.012, 0.066, channel)) * heat;
		vec3 crust = mix(vec3(0.026, 0.016, 0.023), vec3(0.14, 0.041, 0.024), grain);
		ALBEDO = mix(crust, vec3(0.53, 0.086, 0.014), molten);
		EMISSION = vec3(1.32, 0.16, 0.015) * molten + vec3(1.30, 0.54, 0.060) * core;
		ROUGHNESS = mix(0.84, 0.43, molten);
	}
}
