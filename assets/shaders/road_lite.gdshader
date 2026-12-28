// LOW quality (env_detail off): the flat asphalt / gravel look from before the detail pass (ENV-02). Vertex colour carries the paint
// (surface, edge lines, centre dashes, tyre-wear lanes, curbs); low-frequency noise in world space breaks the flat colour up. No textures.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled;

uniform float noise_scale : hint_range(0.005, 0.2) = 0.045;
uniform float noise_amount : hint_range(0.0, 0.4) = 0.12;

uniform vec3 edge_color : source_color = vec3(0.9);            // ENV-16: snow or dust along the road edge
uniform float edge_amount : hint_range(0.0, 1.0) = 0.0;
uniform float edge_from : hint_range(0.0, 1.5) = 1.0;          // where it begins across the road: 0 middle, 1 edge

varying vec3 world_pos;
varying vec2 road_uv;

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
	road_uv = UV;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = value_noise(world_pos.xz * noise_scale) * 0.65 + value_noise(world_pos.xz * noise_scale * 3.7) * 0.35;
	vec3 srgb = COLOR.rgb;                                  // vertex colours are authored as sRGB
	vec3 lin = pow(srgb, vec3(2.2));
	ALBEDO = lin * (1.0 + (n - 0.5) * 2.0 * noise_amount);
	if (edge_amount > 0.0 && (road_uv.x < 2.5 || road_uv.x > 5.5)) {
		float wob = (value_noise(world_pos.xz * 0.33) - 0.5) * 0.13 + (value_noise(world_pos.xz * 1.3) - 0.5) * 0.05;
		ALBEDO = mix(ALBEDO, edge_color, edge_amount * smoothstep(edge_from - 0.03, edge_from + 0.04, abs(road_uv.y) + wob));
	}
	ROUGHNESS = 0.95;
}
