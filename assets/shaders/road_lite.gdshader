// LOW quality (env_detail off): the flat asphalt / gravel look from before the detail pass (ENV-02). Vertex colour carries the paint
// (surface, edge lines, centre dashes, tyre-wear lanes, curbs); low-frequency noise in world space breaks the flat colour up. No textures.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled;

uniform float noise_scale : hint_range(0.005, 0.2) = 0.045;
uniform float noise_amount : hint_range(0.0, 0.4) = 0.12;

uniform vec3 edge_color : source_color = vec3(0.9);            // ENV-16: snow or dust along the road edge
uniform float edge_amount : hint_range(0.0, 1.0) = 0.0;
uniform float edge_from : hint_range(0.0, 1.5) = 1.0;          // where it begins across the road: 0 middle, 1 edge

uniform vec4 mark_half;                                        // ENV-18 chevrons 1..4 (GutterMesh.style)
uniform vec4 mark_tip;
uniform float band_m;
uniform float halo_m;
uniform float edge_gap_m;
uniform float half_width;
uniform float glow;
uniform float gutter_dark = 0.0;                               // 0 by day, the dusk share, 1 at night
uniform vec3 gutter_color : source_color;
uniform vec3 line_color : source_color;
uniform vec2 line_m;                                           // the white edge line, metres in from the edge; 0 on dirt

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

// x = how much chevron, y = its halo. u: metres from the middle; y: metres along from its back.
vec2 chevron(float u, float y, float h, float len) {
	float v = y - len * (1.0 - u / h);
	float aa = max(fwidth(v), 0.001);
	float core = smoothstep(-aa, aa, v) * (1.0 - smoothstep(band_m - aa, band_m + aa, v));
	float au = max(fwidth(u), 0.001);
	core *= 1.0 - smoothstep(h - au, h + au, u);
	vec2 a = vec2(h, band_m * 0.5);
	vec2 ab = vec2(-h, len);
	vec2 ap = vec2(u, y) - a;
	float d = max(length(ap - ab * clamp(dot(ap, ab) / dot(ab, ab), 0.0, 1.0)) - 0.16, 0.0);
	return vec2(core, pow(max(0.0, 1.0 - d / 0.8), 2.6));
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
	float role = floor(road_uv.x + 0.5);
	float lat = abs(road_uv.y);
	bool mark = role > 6.5;                                  // ENV-18: road body, then the chevron on it
	int k = mark ? int(role - 6.5) : 0;
	float h = mark_half[k];
	float along = 0.0;
	float from_edge = 0.0;
	if (mark) {
		along = mix(-halo_m, mark_tip[k] + band_m + halo_m, COLOR.a);
		from_edge = edge_gap_m + h - road_uv.y;
		lat = clamp(1.0 - from_edge / half_width, 0.0, 1.0);
		role = 0.0;
	}
	float on_line = 0.0;
	if (mark && line_m.y > 0.0) {                            // the quad lies over the edge line: paint it again
		float fe = max(fwidth(from_edge), 0.001);
		on_line = smoothstep(line_m.x - fe, line_m.x + fe, from_edge) * (1.0 - smoothstep(line_m.y - fe, line_m.y + fe, from_edge));
		ALBEDO = mix(ALBEDO, line_color, on_line);
	}
	if (edge_amount > 0.0 && (role < 2.5 || role > 5.5)) {
		float wob = (value_noise(world_pos.xz * 0.33) - 0.5) * 0.13 + (value_noise(world_pos.xz * 1.3) - 0.5) * 0.05;
		ALBEDO = mix(ALBEDO, edge_color, edge_amount * smoothstep(edge_from - 0.03, edge_from + 0.04, lat + wob));
	}
	if (mark) {
		vec2 c = chevron(abs(road_uv.y), along, h, mark_tip[k]);
		float border = min(min(along + halo_m, mark_tip[k] + band_m + halo_m - along),
				min(road_uv.y + h + halo_m, h + min(halo_m, edge_gap_m) - road_uv.y));
		float halo = c.y * smoothstep(0.0, min(halo_m, edge_gap_m), border);
		float g = glow * gutter_dark * 0.8;
		float free = 1.0 - on_line;
		ALBEDO = mix(ALBEDO, gutter_color, c.x * free);
		EMISSION = gutter_color * (c.x + halo * 0.3) * g * free;
	}
	ROUGHNESS = 0.95;
}
