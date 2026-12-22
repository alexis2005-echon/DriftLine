// ENV-07: soft headlight beam for night races. Unshaded and additive (no real light, cheap on phones): fades along the
// beam (UV.y runs from the lamp to the far end) and towards the edges, so it reads as light and not as a solid cone.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 beam_color : source_color = vec3(1.0, 0.93, 0.7);
uniform float strength : hint_range(0.0, 1.0) = 0.10;

void fragment() {
	float along = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.6);
	float edge = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.4);
	ALBEDO = beam_color;
	ALPHA = along * edge * strength;
}
