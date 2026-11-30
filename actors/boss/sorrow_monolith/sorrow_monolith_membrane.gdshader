shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.42, 0.55, 0.74, 1.0);
uniform bool flowing_water = false;
uniform bool clip_to_surface = false;
uniform float waterline_y = 0.14;
uniform float motion_time = 0.0;
uniform float membrane_density = 1.0;
varying float world_y;

void vertex() {
	if (!flowing_water) {
		VERTEX.z += sin(motion_time * 1.5 + UV.y * 6.0) * UV.y * 0.026;
	}
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (clip_to_surface && world_y < waterline_y) {
		discard;
	}
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.7);
	float edge = 1.0 - smoothstep(0.006, 0.028, min(UV.x, 1.0 - UV.x));
	float fibre = pow(0.5 + 0.5 * sin(UV.x * 71.0 + UV.y * 2.7 + sin(UV.y * 11.0) * 0.38), 5.0);
	float run = 0.5 + 0.5 * sin(UV.x * 30.0 + UV.y * 12.0 - motion_time * 6.0);
	float foam = smoothstep(0.93, 1.0, run) * 0.24;
	ALBEDO = tint.rgb * (0.68 + rim * 0.45 + edge * 0.16);
	ROUGHNESS = 0.32;
	EMISSION = tint.rgb * (0.075 + rim * 0.15 + (flowing_water ? foam : edge * 0.19));
	ALPHA = clamp(flowing_water ? (0.22 + rim * 0.43 + foam) :
		(0.23 + rim * 0.24 + edge * 0.25 + fibre * 0.10) * membrane_density, 0.0, 0.78);
}
