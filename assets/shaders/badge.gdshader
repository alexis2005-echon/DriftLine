shader_type spatial;
render_mode cull_back;
// Maker badges and chrome: vertex colour, with the decal atlas over it where the vertex alpha says so.

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

instance uniform vec2 fade = vec2(0.0);   // near and far of the camera fade, 0 = off (CarController)

void fragment() {
	if (fade.y > 0.0 && fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.0671106, 0.0058372)))) > smoothstep(fade.x, fade.y, length(VERTEX))) {
		discard;
	}
	vec4 logo = texture(atlas, UV);
	ALBEDO = mix(COLOR.rgb, logo.rgb, logo.a * COLOR.a);
	ROUGHNESS = 0.35;
	SPECULAR = 0.6;
	EMISSION = ALBEDO * 0.12;   // still readable on a night road
}
