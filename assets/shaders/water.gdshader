// ENV detail pass: water for the map builder. Shallow and deep colour come from the map's environment preset. Two scrolling
// normal layers (two samples of water_detail.png: R/G normal, B foam noise), a fresnel tint toward the sky colour, and a soft
// foam band at the shore. The shore proximity is baked into the vertex colour (R = shore, G = shallows) by the map builder, so no
// depth texture is read and the Mobile renderer stays cheap. Water keeps scrolling in Reduced motion (it is not a UI effect).
// LOW quality uses water_lite.gdshader (the original sine ripples).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform vec4 shallow_color : source_color = vec4(0.31, 0.58, 0.67, 1.0);
uniform vec4 deep_color : source_color = vec4(0.11, 0.31, 0.40, 1.0);
uniform vec3 sky_color : source_color = vec3(0.55, 0.72, 0.90);
uniform float scroll_speed : hint_range(0.0, 0.5) = 0.05;
uniform float alpha : hint_range(0.0, 1.0) = 0.78;
uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.55;

varying vec3 world_pos;
varying vec2 shore;       // x = foam proximity (1 at the waterline), y = shallows (1 at the bank)

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore = COLOR.rg;
}

void fragment() {
	float t = TIME * scroll_speed * 20.0;
	float a = sin(world_pos.x * 0.11 + t) * sin(world_pos.z * 0.09 - t * 0.7);
	float b = sin(world_pos.x * 0.23 - t * 1.3 + world_pos.z * 0.17);
	float ripple = 0.5 + 0.25 * a + 0.25 * b;
	vec4 l1 = texture(detail, world_pos.xz * 0.032 + vec2(t * 0.007, t * 0.004));
	vec4 l2 = texture(detail, world_pos.xz * 0.071 + vec2(-t * 0.006, t * 0.009) + vec2(0.37, 0.61));
	vec2 nrm = ((l1.rg - 0.5) + (l2.rg - 0.5) * 0.7) * normal_strength * detail_strength;
	NORMAL_MAP = vec3(0.5 + nrm, 1.0);
	NORMAL_MAP_DEPTH = 1.0;

	vec3 base = mix(deep_color.rgb, shallow_color.rgb, clamp(ripple * 1.1, 0.0, 1.0));
	base = mix(base, shallow_color.rgb * 1.12, shore.y * 0.62);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	base = mix(base, sky_color, (0.08 + 0.60 * fres) * detail_strength);
	// Subtle animated sun glint / caustic sparkle on wave crests
	float caustic = smoothstep(0.62, 0.92, l1.b * l2.b * 2.2);
	float crest = smoothstep(0.76, 1.0, ripple);
	vec3 col = mix(base, vec3(0.95, 0.99, 1.0), (crest * 0.38 + caustic * 0.22 * detail_strength));
	float foam_noise = l1.b * 0.5 + l2.b * 0.5;
	float pulse = sin(TIME * 1.6 + world_pos.x * 0.12 + world_pos.z * 0.10) * 0.10;
	float foam = smoothstep(0.38, 0.66, shore.x + pulse + (foam_noise - 0.5) * 0.55) * detail_strength;
	ALBEDO = mix(col, vec3(0.94, 0.97, 1.0), foam * 0.72);
	ROUGHNESS = 0.14;
	METALLIC = 0.05;
	ALPHA = mix(alpha, 1.0, foam * 0.60);
}
