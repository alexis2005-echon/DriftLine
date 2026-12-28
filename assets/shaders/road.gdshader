// ENV detail pass: asphalt / gravel for the road mesh. Vertex colour still carries the paint and surface colour; the road mesh
// also writes UV = (role, lateral): role 0 road body, 1 paint (edge lines, centre dashes, crossings, bars), 2 tyre-wear lane,
// 3 curb, 4 run-off, 5 neutral (rails, walls: no detail); lateral is -1..1 across the road. Two samples of
// assets/textures/env/road_detail.png per pixel (fine scale, macro scale): R grain, G sealed cracks, B wear, A macro / patches.
// The old world-space value noise stays underneath. Total detail stays within about +-15% of the base colour; the red / white
// curbs and the paint keep their contrast. LOW quality uses road_lite.gdshader instead (the flat look, no texture reads).
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform float noise_scale : hint_range(0.005, 0.2) = 0.045;
uniform float noise_amount : hint_range(0.0, 0.4) = 0.12;
uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;
uniform float fine_scale : hint_range(0.02, 1.0) = 0.16;      // tiles per metre of the grain read
uniform float macro_scale : hint_range(0.005, 0.2) = 0.035;   // tiles per metre of the cracks / wear / patch read
uniform float gravel : hint_range(0.0, 1.0) = 0.0;            // 1 = gravel / dirt road
uniform float damp : hint_range(0.0, 1.0) = 0.0;              // night maps: a damp sheen (rougher surface loses roughness)
uniform vec3 ground_tint : source_color = vec3(0.36, 0.55, 0.30);   // ground colour the shoulder fades toward
uniform vec3 asphalt_color : source_color = vec3(0.30, 0.31, 0.34); // what shows through chipped paint
uniform vec3 edge_color : source_color = vec3(0.9);            // ENV-16: snow or dust along the road edge
uniform float edge_amount : hint_range(0.0, 1.0) = 0.0;
uniform float edge_from : hint_range(0.0, 1.5) = 1.0;          // where it begins across the road: 0 middle, 1 edge
uniform float rut_pos = 0.18;                                  // lateral position (-1..1 units) of the two gravel ruts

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
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road_uv = UV;
}

void fragment() {
	float role = floor(road_uv.x + 0.5);
	float lat = abs(road_uv.y);
	float d = detail_strength * (role < 4.5 ? 1.0 : 0.0);
	vec2 p = world_pos.xz;

	float n = value_noise(p * noise_scale) * 0.65 + value_noise(p * noise_scale * 3.7) * 0.35;
	vec3 lin = pow(COLOR.rgb, vec3(2.2));                   // vertex colours are authored as sRGB
	vec3 asphalt = asphalt_color;                           // source_color uniforms arrive linear
	vec3 ground = ground_tint;

	vec4 f = texture(detail, p * mix(fine_scale, fine_scale * 2.6, gravel));
	vec4 m = texture(detail, p * macro_scale);

	float grain = f.r - 0.5;
	float tone = 1.0;
	float rough = 0.95;
	float spec = 0.0;
	vec3 col = lin;

	if (role < 0.5) {                                        // --- road body
		float cracks = m.g * (1.0 - gravel);
		float patch = smoothstep(0.68, 0.75, m.a) * (1.0 - gravel);
		float agg = (value_noise(p * 0.95) - 0.5) * 0.10 * (1.0 - gravel);   // crisp stone aggregate micro-texture
		tone += d * (grain * 0.24 + (m.a - 0.5) * 0.11 + agg);
		tone *= 1.0 - d * 0.06 * patch;                      // repair patch: darker and flatter
		tone *= 1.0 - d * 0.10 * cracks;                     // sealed cracks: sharper dark lines
		float lane = exp(-pow((lat - 0.34) / 0.10, 2.0)) * (1.0 - gravel);   // MAP-09: two soft tyre tracks (the wear lanes were strips before)
		tone *= 1.0 - d * 0.10 * lane;
		float sh = smoothstep(0.74, 1.0, lat);               // shoulder: darker and a touch of ground colour
		col = mix(col, col * 0.88, d * sh);
		col = mix(col, ground * 0.55, d * sh * 0.08);
		if (gravel > 0.5) {
			float peb = smoothstep(0.76, 0.91, f.r) * 0.20 - smoothstep(0.24, 0.09, f.r) * 0.16;
			tone += d * (peb + (value_noise(p * 1.4) - 0.5) * 0.08);
			float rut = exp(-pow((lat - rut_pos) / 0.075, 2.0));        // two darker compacted rut tracks
			tone *= 1.0 - d * 0.17 * rut;
			float loose = smoothstep(0.82, 1.0, lat + (f.b - 0.5) * 0.35);
			col = mix(col, ground * 0.85, d * loose * 0.44);
		}
	} else if (role < 1.5) {                                 // --- paint (retro-reflective lift at night)
		float chip = smoothstep(0.66, 0.90, m.b) * smoothstep(0.35, 0.65, f.r);
		col = mix(col, asphalt, d * chip * 0.24);
		tone += d * grain * 0.07;
		tone *= 1.0 - d * 0.09 * smoothstep(0.45, 0.85, m.b);
		rough = 0.58;
		spec = 0.24;
	} else if (role < 2.5) {                                 // --- tyre-wear lane: darker, smoother
		tone += d * (grain * 0.15 + (m.b - 0.5) * 0.09);
		rough = 0.72;
		spec = 0.14;
	} else if (role < 3.5) {                                 // --- curb: contrast stays, grain only
		tone += d * grain * 0.09;
		rough = 0.78;
		spec = 0.10;
	} else if (role < 4.5) {                                 // --- run-off
		tone += d * (grain * 0.18 + (m.a - 0.5) * 0.12);
	} else if (role > 5.5) {                                 // --- intersection / junction paving
		float seam = 1.0 - smoothstep(0.0, 0.06, abs(fract(p.x * 0.25) - 0.5)) * 0.0;
		float j_grid = max(smoothstep(0.95, 0.99, abs(sin(p.x * 0.785))), smoothstep(0.95, 0.99, abs(sin(p.y * 0.785))));
		float j_wear = smoothstep(0.35, 0.78, m.b);
		float j_patch = (m.a - 0.5) * 0.14;
		col = mix(col, col * 1.06 + vec3(0.015), 0.55);      // slightly brighter concrete-asphalt deck
		tone += d * (grain * 0.22 + j_patch);
		tone *= 1.0 - d * 0.11 * j_wear;                     // polished turning tyre arcs
		tone *= 1.0 - d * 0.08 * j_grid * seam;              // subtle paving expansion seams
		rough = 0.76;
		spec = 0.12;
	}

	// Nighttime damp/puddle sheen: glossy puddles catch streetlamps and headlights naturally
	float puddle = smoothstep(0.56, 0.78, m.a) * damp * (1.0 - gravel) * (role < 0.5 || role > 5.5 ? 1.0 : 0.25);
	rough = max(rough - damp * 0.34 - puddle * 0.22, 0.22);
	spec = spec + (damp * 0.42 + puddle * 0.36) * (role < 4.5 || role > 5.5 ? 1.0 : 0.0);
	// tone is a perceptual (sRGB-space) change; on very dark asphalt (#1F2024) a pure multiply would vanish, so a small absolute
	// part (0.12 per unit of tone) rides along. The result stays within about +-15% of the colour and a few levels of grey.
	vec3 srgb = pow(max(col, vec3(0.0)), vec3(1.0 / 2.2));
	srgb = srgb * tone + (tone - 1.0) * 0.12;
	ALBEDO = pow(max(srgb, vec3(0.0)), vec3(2.2)) * (1.0 + (n - 0.5) * 2.0 * noise_amount);
	if (edge_amount > 0.0 && (role < 2.5 || role > 5.5)) {
		float wob = (value_noise(world_pos.xz * 0.33) - 0.5) * 0.13 + (value_noise(world_pos.xz * 1.3) - 0.5) * 0.05;
		ALBEDO = mix(ALBEDO, edge_color, edge_amount * smoothstep(edge_from - 0.03, edge_from + 0.04, abs(road_uv.y) + wob));
	}
	ROUGHNESS = rough;
	SPECULAR = spec;
	// Subtle retro-reflective emission lift on road paint at night so lane lines & crossings stay super readable
	if (role > 0.5 && role < 1.5 && damp > 0.15) {
		EMISSION = ALBEDO * damp * 0.22;
	}
}
