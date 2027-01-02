shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.93, 0.78, 0.22);
uniform float fresnel_power : hint_range(0.5, 5.0) = 2.2;
uniform float fade_dist : hint_range(10.0, 200.0) = 95.0;

void fragment() {
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(clamp(ndotv, 0.0, 1.0), fresnel_power);
	float along = clamp(1.0 - UV.y, 0.0, 1.0);
	float cam_dist = length(VERTEX);
	float dist_fade = 1.0 - smoothstep(fade_dist * 0.45, fade_dist, cam_dist);
	float alpha = beam_color.a * edge * along * along * dist_fade;
	ALBEDO = beam_color.rgb * alpha;
	ALPHA = alpha;
}
