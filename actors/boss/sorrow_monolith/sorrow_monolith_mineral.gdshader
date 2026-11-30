shader_type spatial;

#include "res://assets/materials/crystal_optics.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.05, 0.16, 0.35, 1.0);
uniform bool crystalline = true;
uniform bool polished_portrait = false;
uniform bool portrait_lips = false;
uniform bool clip_to_surface = false;
uniform float waterline_y = 0.14;
uniform float cast_light = 0.0;
uniform bool animate_tail = false;
uniform float tail_time = 0.0;
uniform float tail_strength = 0.095;
varying vec3 local_point;
varying float world_y;

void vertex() {
	local_point = VERTEX;
	if (animate_tail) {
		float weight = smoothstep(0.45, 1.0, UV.x);
		float wave = tail_time - weight * 3.0;
		VERTEX += vec3(sin(wave), cos(wave) * 0.38, sin(wave + 1.0) * 0.59) * tail_strength * weight;
	}
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (clip_to_surface && world_y < waterline_y) {
		discard;
	}
	float face_tone = mix(0.56, 1.00, COLOR.r);
	if (crystalline) {
		vec3 rim = mix(tint.rgb, vec3(0.26, 0.47, 0.72), 0.75);
		CrystalSurface crystal = evaluate_crystal(VERTEX, NORMAL, VIEW, INV_VIEW_MATRIX, local_point,
			tint.rgb, rim, 0.057 + cast_light, rim, 0.37, 2.7,
			vec3(0.34, 0.53, 0.72), 0.40, 0.35, 0.095, 0.49);
		float mineral = sin(local_point.y * 8.0 + local_point.x * 6.4 + sin(local_point.z * 10.0) * 0.7);
		float grain = sin(local_point.y * 31.0 - local_point.x * 21.0 + sin(local_point.z * 29.0));
		float seam = smoothstep(0.975, 1.0, abs(mineral)) * (0.052 + 0.042 * grain);
		NORMAL = crystal.normal;
		ALBEDO = mix(crystal.albedo, tint.rgb * 0.85, 0.42) * face_tone + rim * seam * 0.20;
		ROUGHNESS = 0.26 + grain * 0.034;
		METALLIC = crystal.metallic;
		SPECULAR = crystal.specular;
		CLEARCOAT = 0.17;
		CLEARCOAT_ROUGHNESS = 0.28;
		EMISSION = crystal.emission * 0.64 + tint.rgb * 0.05;
	} else if (portrait_lips) {
		float corner = sin(3.14159 * UV.x);
		float seam = 1.0 - smoothstep(0.012, 0.085, abs(UV.y - 0.41 + 0.055 * cos(UV.x * 12.56)));
		float sheen = exp(-16.0 * abs(UV.y - 0.65)) * corner;
		ALBEDO = tint.rgb * (0.86 + 0.22 * corner - seam * 0.38 + sheen * 0.16);
		ROUGHNESS = 0.68 - 0.10 * sheen;
		EMISSION = ALBEDO * 0.30;
	} else if (polished_portrait) {
		float across = clamp((abs(local_point.x) - 0.049) / 0.149, 0.0, 1.0);
		float lash_y = mix(0.073, 0.082, across) - 0.023 * sin(across * 3.14159);
		vec2 eyelid_distance = vec2((abs(local_point.x) - 0.137) * 15.5,
			(local_point.y - lash_y - 0.022) * 39.0);
		vec2 nostril_distance = (vec2(abs(local_point.x), local_point.y) - vec2(0.030, -0.053)) * vec2(58.0, 75.0);
		vec2 cheek_distance = (vec2(abs(local_point.x), local_point.y) - vec2(0.163, 0.012)) * vec2(15.0, 18.0);
		float eyelid = exp(-dot(eyelid_distance, eyelid_distance));
		float nostril = exp(-dot(nostril_distance, nostril_distance));
		float cheek = exp(-dot(cheek_distance, cheek_distance));
		float front = 1.0 - smoothstep(-0.17, -0.05, local_point.z);
		vec3 porcelain = mix(tint.rgb, tint.rgb * vec3(1.04, 0.89, 0.97), cheek * front * 0.55);
		porcelain = mix(porcelain, porcelain * vec3(0.82, 0.71, 1.03), eyelid * front * 0.72);
		ALBEDO = porcelain * (0.95 - front * 0.32 * nostril);
		ROUGHNESS = 0.69 - front * eyelid * 0.11;
		METALLIC = 0.0;
		SPECULAR = 0.20;
		EMISSION = porcelain * (0.42 - front * 0.22 * nostril);
	} else {
		float layering = 0.95 + 0.05 * sin(local_point.y * 38.0 + local_point.x * 9.0);
		ALBEDO = tint.rgb * layering;
		ROUGHNESS = 0.58;
		METALLIC = 0.12;
	}
}
