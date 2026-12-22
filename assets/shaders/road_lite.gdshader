// LOW quality (env_detail off): the flat asphalt / gravel look from before the detail pass (ENV-02). Vertex colour carries the paint
// (surface, edge lines, centre dashes, tyre-wear lanes, curbs); low-frequency noise in world space breaks the flat colour up. No textures.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled;

uniform float noise_scale : hint_range(0.005, 0.2) = 0.045;
uniform float noise_amount : hint_range(0.0, 0.4) = 0.12;

varying vec3 world_pos;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = value_noise(world_pos.xz * noise_scale) * 0.65 + value_noise(world_pos.xz * noise_scale * 3.7) * 0.35;
	vec3 srgb = COLOR.rgb;                                  // vertex colours are authored as sRGB
	vec3 lin = pow(srgb, vec3(2.2));
	ALBEDO = lin * (1.0 + (n - 0.5) * 2.0 * noise_amount);
	ROUGHNESS = 0.95;
}
