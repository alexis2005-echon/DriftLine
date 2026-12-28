shader_type spatial;
render_mode cull_back;
// Car decals: the atlas art cut out by its alpha, tinted by the vertex colour (the one-colour versions).

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform bool hide_windshield = false;   // the driver view looks through that strip

instance uniform vec2 fade = vec2(0.0);   // near and far of the camera fade, 0 = off (CarController)

void vertex() {
	if (hide_windshield && UV2.x > 0.5) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (fade.y > 0.0 && fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.0671106, 0.0058372)))) > smoothstep(fade.x, fade.y, length(VERTEX))) {
		discard;
	}
	vec4 art = texture(atlas, UV);
	ALBEDO = art.rgb * COLOR.rgb;
	ALPHA = art.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.4;
	SPECULAR = 0.5;
	EMISSION = ALBEDO * 0.06;
}
