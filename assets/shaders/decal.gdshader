shader_type spatial;
// alpha_to_coverage smooths the cut edge where MSAA is on; depth is still written, so nothing sorts or flickers.
render_mode cull_back, alpha_to_coverage;
// Car decals: the atlas art cut out by its alpha, tinted by the vertex colour (the one-colour versions).

#include "res://assets/shaders/car_dents.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform bool hide_windshield = false;   // the driver view looks through that strip

instance uniform vec2 fade = vec2(0.0);   // near and far of the camera fade, 0 = off (CarController)

varying vec3 v_rest;
varying vec3 v_rest_n;

void vertex() {
	v_rest = VERTEX;
	v_rest_n = NORMAL;
	if (dent_count > 0) {   // a sticker bends with the panel it is on
		push_dents(VERTEX, NORMAL);
	}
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
	float hurt = dent_count > 0 ? dent_hurt(v_rest) : 0.0;
	if (hurt > 0.01) {   // and tears with the paint
		vec4 m = dent_marks(v_rest, v_rest_n);
		ALPHA *= 1.0 - max(smoothstep(0.90 - hurt * 0.62, 0.98 - hurt * 0.62, m.g), m.r * smoothstep(0.1, 0.5, hurt));
	}
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(atlas, 0));
	ROUGHNESS = 0.18;   // glossy vinyl
	SPECULAR = 0.72;
	METALLIC = UV2.y > 0.5 ? 0.85 : 0.0;   // gold foil
	EMISSION = ALBEDO * 0.06;
}
