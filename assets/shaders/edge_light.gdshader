// ENV-13: moonlight on the edges of the player's own car at night, so it never melts into the road. A second pass over the
// car's materials; strength follows the headlights (stronger with the lights off).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.45, 0.68, 1.0);
uniform float strength = 0.0;

void vertex() {
	// Slight outward bias prevents z-fighting flicker against the base car PBR pass on mobile GPUs.
	VERTEX += NORMAL * 0.004;
}

void fragment() {
	float f = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.7);
	ALBEDO = tint;
	ALPHA = (f + 0.06) * strength;
}
