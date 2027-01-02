shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

uniform vec4 outline_color : source_color = vec4(0.05, 0.05, 0.08, 1.0);
uniform float base_thickness : hint_range(0.005, 0.08) = 0.024;
uniform float max_distance : hint_range(40.0, 220.0) = 120.0;

varying float v_fade;

void vertex() {
	float nlen = length(NORMAL);
	if (nlen < 0.001) {
		v_fade = 0.0;
	} else {
		vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float dist = distance(CAMERA_POSITION_WORLD, world_pos);
		// Clean distance thinning: thicker up close, smoothly thinner with distance, zero past max_distance (no flicker).
		float thin = clamp(1.0 / (1.0 + dist * 0.032), 0.16, 1.0);
		v_fade = 1.0 - smoothstep(max_distance * 0.65, max_distance, dist);
		float width = min(base_thickness * thin * v_fade, 0.028);
		VERTEX += (NORMAL / nlen) * width;
	}
}

void fragment() {
	if (v_fade < 0.04) {
		discard;
	}
	ALBEDO = outline_color.rgb;
}
