shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

#include "res://assets/shaders/vfx_weapon_common.gdshaderinc"

// Lightweight rising thermal vent plasma plume & shimmering heat haze (no full-screen copy).
uniform vec4 tint_color : source_color = vec4(1.0, 0.52, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.92, 0.72, 1.0);
uniform float distortion_strength : hint_range(0.0, 0.05) = 0.012;
uniform float heat_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float plume_speed : hint_range(0.5, 12.0) = 4.5;
uniform float glow_amount : hint_range(0.0, 5.0) = 2.2;

void fragment() {
	// UV.y = 0 at vent nozzle -> 1 rising outward
	float along = clamp(UV.y, 0.0, 1.0);
	float across = abs(UV.x * 2.0 - 1.0);
	float envelope = smoothstep(0.95, 0.15, across) * smoothstep(0.0, 0.12, along) * pow(clamp(1.0 - along, 0.0, 1.0), 1.15);

	float n1 = vfx_vnoise(vec2(UV.x * 3.5, along * 4.5 - TIME * plume_speed));
	float n2 = vfx_vnoise(vec2(UV.x * 6.0 + 4.1, along * 7.5 - TIME * plume_speed * 1.45));
	float shimmer = 0.65 + 0.35 * sin(along * 18.0 - TIME * plume_speed * 3.2 + n1 * 6.0);
	float wisp = smoothstep(0.28, 0.78, n1 * 0.65 + n2 * 0.35);

	float mask = envelope * wisp * clamp(heat_intensity, 0.0, 1.5);

	// Hot vent base glows incandescent gold-orange and rapidly cools into shimmering amber haze
	float hot_base = pow(clamp(1.0 - along, 0.0, 1.0), 2.1) * smoothstep(0.85, 0.05, across) * wisp;
	vec3 ember_glow = mix(tint_color.rgb, core_color.rgb, smoothstep(0.25, 0.85, hot_base)) * hot_base * glow_amount * heat_intensity;
	vec3 haze_tint = tint_color.rgb * (0.28 + 0.32 * shimmer) * (0.5 + distortion_strength * 24.0);

	ALBEDO = haze_tint + ember_glow;
	ALPHA = clamp(mask * 0.42 + hot_base * 0.55, 0.0, 0.86);
}
