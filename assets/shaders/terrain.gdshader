// ENV detail pass: ground for the map builder. The vertex-coloured biome base stays (COLOR, sRGB). UV = (sand weight, rock weight)
// picks the fine detail: grass mottling (R), dirt grain (G), sand ripples (B), rock striation (A) from ground_detail.png.
// Two samples per pixel (fine, macro). A large-scale colour variation breaks up the flat fields, and steep faces fade toward
// rock using the normal. Detail stays within about +-15% of the base colour. LOW quality uses a plain vertex-colour material.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;
uniform float fine_scale : hint_range(0.01, 1.0) = 0.12;
uniform float macro_scale : hint_range(0.002, 0.1) = 0.011;
uniform float dirt_mix : hint_range(0.0, 1.0) = 0.0;          // 1 on dirt / straw maps
uniform vec3 rock_color : source_color = vec3(0.46, 0.43, 0.41);
uniform float lift : hint_range(0.0, 1.0) = 0.0;          // ENV-10: moonlight floor, a share of the ground colour
uniform vec3 moon_color : source_color = vec3(0.69, 0.80, 0.92);

varying vec3 world_pos;
varying float n_up;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec4 f = texture(detail, p * fine_scale);
	vec4 m = texture(detail, p * macro_scale);
	vec3 base = pow(COLOR.rgb, vec3(2.2));                 // vertex colours are authored as sRGB
	float sand = clamp(UV.x, 0.0, 1.0);
	float rock = clamp(UV.y, 0.0, 1.0);
	float steep = smoothstep(0.88, 0.74, n_up);                // steep faces fade toward rock
	rock = max(rock, steep);
	float soil = (1.0 - sand) * (1.0 - rock);
	float grass_w = soil * (1.0 - dirt_mix);
	float dirt_w = soil * dirt_mix;
	float fine = (f.r - 0.5) * 0.20 * grass_w + (f.g - 0.5) * 0.24 * dirt_w + (f.b - 0.5) * 0.14 * sand + (f.a - 0.5) * 0.18 * rock;
	float macro = (m.r - 0.5) * 0.20 * (1.0 - sand * 0.6);
	vec3 col = mix(base, rock_color * (0.92 + (f.a - 0.5) * 0.3), steep * 0.55 * detail_strength);
	ALBEDO = col * pow(max(1.0 + detail_strength * (fine + macro), 0.2), 2.2);   // sRGB-space tone, +-15% perceptual
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * moon_color * lift;
}
