// LOW quality (env_detail off): the original water shader, kept as the fallback for water.gdshader.
// ENV-01: flat water for the map builder. Shallow and deep colour come from the map's environment preset;
// two slow ripple bands scroll across the surface (scroll_speed), and a foam-like highlight rides the crests.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.31, 0.58, 0.67, 1.0);
uniform vec4 deep_color : source_color = vec4(0.11, 0.31, 0.40, 1.0);
uniform float scroll_speed : hint_range(0.0, 0.5) = 0.05;
uniform float alpha : hint_range(0.0, 1.0) = 0.78;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * scroll_speed * 20.0;
	float a = sin(world_pos.x * 0.11 + t) * sin(world_pos.z * 0.09 - t * 0.7);
	float b = sin(world_pos.x * 0.23 - t * 1.3 + world_pos.z * 0.17);
	float ripple = 0.5 + 0.25 * a + 0.25 * b;
	vec3 base = mix(deep_color.rgb, shallow_color.rgb, clamp(ripple, 0.0, 1.0));
	float crest = smoothstep(0.82, 1.0, ripple);
	ALBEDO = mix(base, vec3(1.0), crest * 0.35);
	ROUGHNESS = 0.2;
	METALLIC = 0.0;
	ALPHA = alpha;
}
