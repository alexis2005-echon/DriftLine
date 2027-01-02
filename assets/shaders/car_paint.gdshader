shader_type spatial;
// cull_disabled: many GLB faces are wound the wrong way round (their normals follow the winding, so Godot's
// back-face flip lights them correctly).
render_mode cull_disabled, specular_schlick_ggx;

#include "res://assets/shaders/car_dents.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(0.8, 0.15, 0.15, 1.0);
uniform float metallic_val : hint_range(0.0, 1.0) = 0.35;
uniform float roughness_val : hint_range(0.04, 1.0) = 0.24;
uniform float clearcoat_val : hint_range(0.0, 1.0) = 0.85;
uniform float clearcoat_rough : hint_range(0.02, 0.5) = 0.08;
uniform float flake_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 pearl_tint : source_color = vec4(0.0, 0.0, 0.0, 0.0);

// A livery is one pattern with its own colours, width (pat_scale) and shift (pat_offset): data/liveries.json and
// data/paint.json, numbered by Liveries.PATTERNS. car_dims = (nose z, length, half width, belt height) of this car, so a
// pattern sits the same on every body, and kit parts that share this material carry it on.
uniform int pattern = 0;
uniform vec4 pat_a : source_color = vec4(0.95, 0.95, 0.95, 1.0);
uniform vec4 pat_b : source_color = vec4(0.0, 0.0, 0.0, 0.0);   // alpha 0 = this part of the pattern is off
uniform vec4 pat_c : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float pat_scale = 1.0;
uniform float pat_offset = 0.0;
uniform vec4 car_dims = vec4(-2.1, 4.2, 0.92, 0.9);
instance uniform vec2 cam_fade = vec2(0.0);   // near and far of the camera fade, 0 = off (CarController.set_camera_fade)
uniform int police_look = 0;   // the police cars in races: 1 black and white, 2 dark with a silver slash

uniform bool stripe_enabled = false;
uniform vec4 stripe_color : source_color = vec4(0.95, 0.95, 0.95, 1.0);

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float damage_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local_pos;
varying vec3 v_local_nrm;
varying float v_ao;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_local_pos = VERTEX;
	v_local_nrm = normalize(NORMAL);
	v_ao = clamp(mix(0.65, 1.0, COLOR.r), 0.55, 1.0);
	if (dent_count > 0) {   // the livery stays where it was painted and bends with the metal
		push_dents(VERTEX, NORMAL);
	}
}

// lo <= v <= hi, the edges softened over one pixel
float band(float v, float lo, float hi) {
	float w = max(fwidth(v), 1e-5) * 0.7;
	return smoothstep(lo - w, lo + w, v) * (1.0 - smoothstep(hi - w, hi + w, v));
}

float past(float v, float edge) {
	float w = max(fwidth(v), 1e-5) * 0.7;
	return smoothstep(edge - w, edge + w, v);
}

vec3 lay(vec3 col, vec4 paint, float mask) {
	return mix(col, paint.rgb, mask * paint.a);
}

vec3 apply_pattern(vec3 col, vec3 p, vec3 n) {
	float len = car_dims.y;
	float belt = car_dims.w;
	float t = (p.z - car_dims.x) / len;   // 0 at the nose, 1 at the tail
	float x = p.x / car_dims.z;           // -1 .. 1 across
	float ax = abs(x);
	float h = p.y / belt;                 // 1 at the belt line
	float s = pat_scale;
	float o = pat_offset;
	float k = s * len / 4.3;              // metres of a pattern drawn for a 4.3 m car
	float up = smoothstep(0.30, 0.40, n.y);
	float side = smoothstep(0.50, 0.60, abs(n.x));

	if (pattern == 1) {          // twin stripe
		col = lay(col, pat_a, up * band(ax, 0.07 * s + o, 0.25 * s + o));
		col = lay(col, pat_b, up * band(ax, 0.29 * s + o, 0.33 * s + o));
	} else if (pattern == 2) {   // centre stripe with a border
		col = lay(col, pat_a, up * band(ax, -1.0, 0.27 * s));
		col = lay(col, pat_b, up * band(ax, 0.30 * s, 0.37 * s));
	} else if (pattern == 3) {   // offset stripe
		float d = x - (o - 0.42);
		col = lay(col, pat_a, up * band(abs(d), -1.0, 0.15 * s));
		col = lay(col, pat_b, up * band(d, 0.20 * s, 0.26 * s));
	} else if (pattern == 4) {   // diagonal slashes
		float d = ((p.z - car_dims.x - len * (0.58 + o)) * 0.6 + (p.y - belt * 0.65)) / k;
		col = lay(col, pat_a, side * band(d, 0.0, 0.20));
		col = lay(col, pat_b, side * band(d, 0.26, 0.38));
		col = lay(col, pat_c, side * band(d, 0.44, 0.50));
	} else if (pattern == 5) {   // two-tone: lower colour and the line on the split
		float lvl = 0.62 * s + o;
		col = lay(col, pat_a, 1.0 - past(h, lvl));
		col = lay(col, pat_b, band(h, lvl, lvl + 0.045));
	} else if (pattern == 6) {   // hood chevron, apex towards the nose
		float d = (p.z - car_dims.x - len * (0.16 + o) - ax * car_dims.z * 0.7) / k;
		float front = up * (1.0 - past(t, 0.42));
		col = lay(col, pat_a, front * band(d, -0.12, 0.12));
		col = lay(col, pat_b, front * band(d, 0.18, 0.26));
	} else if (pattern == 7) {   // rear checker, fading in
		float cell = 0.13 * s;
		vec2 u = vec2(p.z, abs(n.x) > 0.55 ? p.y : p.x) / cell * PI;
		float f = sin(u.x) * sin(u.y);
		float w = max(fwidth(f), 1e-5) * 0.7;
		float fade = smoothstep(0.58 + o, 0.82 + o, t);
		col = lay(col, pat_a, smoothstep(-w, w, f) * fade * max(side, up));
		col = lay(col, pat_b, band(t, 0.565 + o, 0.58 + o) * max(side, up));
	} else if (pattern == 8) {   // door roundel on a belt pin line
		float r = length(vec2(p.z - car_dims.x - len * (0.52 + o), p.y - belt * 0.66));
		float big = belt * 0.34 * s;
		col = lay(col, pat_c, side * band(h, 0.93, 0.98));
		col = lay(col, pat_b, side * band(r, big, big * 1.18));
		col = lay(col, pat_a, side * band(r, -1.0, big));
	} else if (pattern == 9) {   // nose and tail wedge, the cut leaning back
		float te = t + (h - 0.6) * 0.05;
		float front = 0.15 * s + o;
		float back = 1.0 - 0.13 * s - o;
		col = lay(col, pat_a, max(1.0 - past(te, front), past(te, back)));
		col = lay(col, pat_b, max(band(te, front, front + 0.022), band(te, back - 0.022, back)));
	} else if (pattern == 10) {  // side bands
		float y0 = 0.50 + o;
		col = lay(col, pat_a, side * band(h, y0, y0 + 0.12 * s));
		col = lay(col, pat_b, side * band(h, y0 + 0.16 * s, y0 + 0.23 * s));
		col = lay(col, pat_c, side * band(h, y0 + 0.27 * s, y0 + 0.31 * s));
	} else if (pattern == 11) {  // hood panel with a border
		float front = up * (1.0 - past(t, 0.36 + o)) * (1.0 - past(h, 1.25));
		col = lay(col, pat_a, front * band(ax, -1.0, 0.50 * s));
		col = lay(col, pat_b, front * band(ax, 0.50 * s, 0.58 * s));
	} else if (pattern == 12) {  // police two-tone: doors and roof, belt and rocker lines
		float mid = band(t, 0.30 + o, 0.70 + o);
		col = lay(col, pat_a, mid * past(h, 0.42));
		col = lay(col, pat_b, side * band(t, 0.18, 0.84) * band(h, 0.66 * s, 0.66 * s + 0.05));
		col = lay(col, pat_c, mid * band(h, 0.40, 0.46));
	} else if (pattern == 13) {  // police flank slash with a roof plate
		float d = (p.y - belt * 0.62 - (p.z - car_dims.x - len * 0.5) * 0.14) / s + o;
		float run = side * band(t, 0.18, 0.82);
		col = lay(col, pat_a, run * band(d, -0.10, 0.05));
		col = lay(col, pat_b, run * band(d, 0.065, 0.11));
		col = lay(col, pat_c, up * past(h, 1.3) * band(t, 0.47, 0.62));
	} else if (pattern == 14) {  // race GT sweeping spears + tapered hood/roof canopy (widebody-ready)
		float ts = clamp((t - (0.20 + o)) / (0.68 * s), 0.0, 1.0);
		float curve = 0.24 + 0.72 * pow(ts, 0.78);
		float upper_spear = side * band(t, 0.20 + o, 0.96) * band(h - curve, -0.16, 0.04);
		float lower_spear = side * band(t, 0.34 + o, 0.94) * band(h - (curve - 0.24), -0.09, 0.01);
		float pin_spear = side * band(t, 0.22 + o, 0.92) * band(h - curve, 0.045, 0.082);
		float fa_cut = 0.25 + (h - 0.50) * 0.18;
		float front_arch = side * band(t, 0.06, fa_cut) * past(h, 0.52);
		float rear_wrap = side * past(t, 0.76) * past(h, 0.48);
		float hood_w = mix(0.28, 0.48, clamp(t / 0.40, 0.0, 1.0)) * s;
		float hood_cap = up * (1.0 - past(t, 0.42)) * band(ax, -1.0, hood_w);
		float hood_pin = up * (1.0 - past(t, 0.42)) * band(ax, hood_w + 0.025, hood_w + 0.065);
		float roof_cap = up * past(h, 1.08);
		float deck_cap = up * past(t, 0.76) * band(ax, -1.0, 0.62);
		float rocker = (1.0 - past(h, 0.28)) * band(t, 0.04, 0.96);
		col = lay(col, pat_c, rocker);
		col = lay(col, pat_a, clamp(front_arch + upper_spear + lower_spear + rear_wrap + hood_cap + roof_cap + deck_cap, 0.0, 1.0));
		col = lay(col, pat_b, clamp(pin_spear + hood_pin, 0.0, 1.0));
	} else if (pattern == 15) {  // panda touge: high-contrast two-tone lower apron, belt pinstripe & optional carbon hood
		float split_h = 0.56 * s + o;
		float lower_wrap = 1.0 - past(h, split_h);
		float belt_line = side * band(h, split_h + 0.16, split_h + 0.215) * band(t, 0.06, 0.94);
		float pin_accent = side * band(h, split_h + 0.015, split_h + 0.042) * band(t, 0.08, 0.92);
		float hood_carbon = up * (1.0 - past(t, 0.37)) * (1.0 - past(h, 1.18)) * band(ax, -1.0, 0.68);
		col = lay(col, pat_a, clamp(lower_wrap + belt_line, 0.0, 1.0));
		col = lay(col, pat_b, hood_carbon);
		col = lay(col, pat_c, pin_accent);
	} else if (pattern == 16) {  // rally blocks: bold geometric color-block fenders, angled door flash & roof accent
		float nose_blk = (1.0 - past(t + (h - 0.5) * 0.12, 0.26 * s + o));
		float tail_blk = past(t - (h - 0.5) * 0.14, 0.72 + o);
		float door_diag = side * band(t - (h - 0.55) * 0.28, 0.34 + o, 0.52 + o);
		float door_acc = side * band(t - (h - 0.55) * 0.28, 0.54 + o, 0.60 + o);
		float roof_blk = up * past(h, 1.12) * band(ax, -1.0, 0.52);
		col = lay(col, pat_a, clamp(nose_blk + tail_blk + roof_blk, 0.0, 1.0));
		col = lay(col, pat_b, door_diag);
		col = lay(col, pat_c, door_acc);
	} else if (pattern == 17) {  // drift shards: aggressive layered angled shards sweeping doors & rear haunches
		float u1 = (t - (0.28 + o)) * 1.15 - (h - 0.35) * 0.72;
		float u2 = (t - (0.48 + o)) * 1.35 - (h - 0.45) * 0.85;
		float shard_a = side * band(t, 0.22, 0.96) * band(u1, -0.14 * s, 0.10 * s);
		float shard_b = side * band(t, 0.36, 0.98) * band(u2, -0.09 * s, 0.06 * s);
		float shard_c = side * band(t, 0.18, 0.90) * band(u1, 0.12 * s, 0.165 * s);
		float hood_slash = up * (1.0 - past(t, 0.40)) * band(x - (t - 0.20) * 1.6, -0.22, 0.12);
		float rear_blk = past(t, 0.80) * past(h, 0.42);
		col = lay(col, pat_a, clamp(shard_a + hood_slash + rear_blk, 0.0, 1.0));
		col = lay(col, pat_b, shard_b);
		col = lay(col, pat_c, shard_c);
	} else if (pattern == 18) {  // circuit aero: endurance GT nose/hood aero frame, roof stripe & flank speed arc
		float hood_frame = up * (1.0 - past(t, 0.40)) * band(ax, 0.16, 0.48 * s);
		float roof_band = up * past(h, 1.10) * band(ax, -1.0, 0.34 * s);
		float flank_arc = side * band(t, 0.12, 0.90) * band(h - (0.42 + 0.34 * sin(clamp((t - 0.12) / 0.78, 0.0, 1.0) * 3.14159)), -0.11, 0.08);
		float nose_tip = (1.0 - past(t, 0.12 * s)) * (1.0 - past(h, 0.82));
		float accent_line = side * band(t, 0.14, 0.90) * band(h - (0.54 + 0.34 * sin(clamp((t - 0.12) / 0.78, 0.0, 1.0) * 3.14159)), -0.025, 0.025);
		col = lay(col, pat_a, clamp(hood_frame + roof_band + flank_arc, 0.0, 1.0));
		col = lay(col, pat_b, clamp(nose_tip + accent_line, 0.0, 1.0));
		col = lay(col, pat_c, (1.0 - past(h, 0.25)) * band(t, 0.05, 0.95));
	} else if (pattern == 19) {  // retro horizon: 80s/90s triple horizontal speed ribbons wrapping nose & flanks
		float y0 = 0.46 + o;
		float r1 = band(h, y0, y0 + 0.10 * s);
		float r2 = band(h, y0 + 0.11 * s, y0 + 0.19 * s);
		float r3 = band(h, y0 + 0.20 * s, y0 + 0.26 * s);
		float wrap = max(side, 1.0 - past(t, 0.16));
		float hood_off = up * (1.0 - past(t, 0.40)) * band(x - 0.24, -0.12 * s, 0.12 * s);
		col = lay(col, pat_a, clamp(r1 * wrap + hood_off, 0.0, 1.0));
		col = lay(col, pat_b, r2 * wrap);
		col = lay(col, pat_c, r3 * wrap);
	} else if (pattern == 20) {  // street fade: modern tuner layered chevron sweep + twin rocker bars
		float chev = t + ax * 0.28 - (h - 0.5) * 0.18;
		float rear_zone = past(chev, 0.66 + o);
		float mid_band = band(chev, 0.56 + o, 0.63 + o);
		float front_pin = band(chev, 0.50 + o, 0.535 + o);
		float rocker_bar = side * band(h, 0.20, 0.30) * band(t, 0.10, 0.90);
		col = lay(col, pat_a, rear_zone);
		col = lay(col, pat_b, clamp(mid_band + rocker_bar, 0.0, 1.0));
		col = lay(col, pat_c, front_pin);
	}
	return col;
}

vec3 apply_livery(vec3 base_col, vec3 p, vec3 n) {
	vec3 col = pattern > 0 ? apply_pattern(base_col, p, n) : base_col;
	bool up_face = n.y > 0.35;
	bool side_face = abs(n.x) > 0.55;

	// The police cars in races keep the look they always had
	if (police_look == 1) {
		float white_mask = (p.z > -0.78 && p.z < 0.72) ? 1.0 : 0.0;
		if (side_face && p.y < 0.36) {
			white_mask = 0.0;
		}
		col = mix(vec3(0.055, 0.06, 0.072), vec3(0.92, 0.93, 0.95), white_mask);
		if (side_face && abs(p.y - 0.58) < 0.025 && p.z > -1.35 && p.z < 1.35) {
			col = mix(col, vec3(0.78, 0.64, 0.22), 0.85);
		}
	} else if (police_look == 2) {
		col = vec3(0.07, 0.08, 0.10);
		if (side_face) {
			float diag = p.y - 0.52 - (p.z + 0.1) * 0.14;
			float slash = step(-0.08, diag) * (1.0 - step(0.04, diag)) * step(-1.2, p.z) * (1.0 - step(1.2, p.z));
			col = mix(col, vec3(0.84, 0.87, 0.92), slash);
			float accent = step(0.045, diag) * (1.0 - step(0.075, diag)) * step(-1.1, p.z) * (1.0 - step(1.1, p.z));
			col = mix(col, vec3(0.18, 0.52, 0.98), accent);
		}
	}

	if (stripe_enabled) {   // as wide as the stripe mesh it replaces: 14% of the body
		col = mix(col, stripe_color.rgb, smoothstep(0.30, 0.40, n.y) * (1.0 - past(abs(p.x) / car_dims.z, 0.14)));
	}
	return col;
}

void fragment() {
	if (cam_fade.y > 0.0 && fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.0671106, 0.0058372)))) > smoothstep(cam_fade.x, cam_fade.y, length(VERTEX))) {
		discard;
	}
	vec3 base = apply_livery(albedo_color.rgb, v_local_pos, FRONT_FACING ? v_local_nrm : -v_local_nrm);

	// Crash damage: creased metal, scratches through the paint, primer and bare steel where it is worst
	float hurt = dent_count > 0 ? dent_hurt(v_local_pos) : 0.0;
	float raw = 0.0;
	if (hurt > 0.01) {
		vec4 m = dent_marks(v_local_pos, v_local_nrm);
		NORMAL = dent_bump(VERTEX, NORMAL, m.b * hurt * 0.045);
		float chip = smoothstep(0.98 - hurt * 0.62, 1.04 - hurt * 0.62, m.g);
		float edge = smoothstep(0.90 - hurt * 0.62, 0.98 - hurt * 0.62, m.g) * (1.0 - chip);
		base *= mix(1.0, 0.74, hurt);
		base = mix(base, vec3(0.52, 0.51, 0.49), edge * 0.55);                       // primer
		base = mix(base, mix(vec3(0.17, 0.16, 0.15), vec3(0.30, 0.29, 0.28), m.b), chip);
		float cut = m.r * smoothstep(0.08, 0.45, hurt);
		float light = dot(base, vec3(0.3, 0.6, 0.1));
		base = mix(base, light > 0.45 ? vec3(0.16) : vec3(0.66), cut * 0.8);
		raw = clamp(hurt * 0.5 + chip * 0.6 + cut * 0.3, 0.0, 1.0);
	}

	// Procedural micro-flake sparkle for metallic finishes
	float flake = 0.0;
	if (flake_strength > 0.001) {
		flake = (hash31(floor(v_local_pos * 180.0)) - 0.5) * flake_strength * 0.12;
	}

	// Fresnel + 3-stop procedural studio reflection ramp (zero-texture Forward Mobile gloss)
	vec3 V = normalize(VIEW);
	vec3 N = normalize(NORMAL);
	float ndotv = clamp(dot(N, V), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.0);

	vec3 R = reflect(-V, N);
	vec3 world_r = normalize((INV_VIEW_MATRIX * vec4(R, 0.0)).xyz);
	float ry = world_r.y;
	vec3 env_ground = vec3(0.09, 0.10, 0.13);
	vec3 env_horizon = vec3(0.76, 0.80, 0.88);
	vec3 env_zenith = vec3(0.28, 0.42, 0.64);
	vec3 studio_ref = mix(env_ground, env_horizon, smoothstep(-0.35, 0.08, ry));
	studio_ref = mix(studio_ref, env_zenith, smoothstep(0.08, 0.65, ry));
	float horizon_band = exp(-pow((ry - 0.14) * 7.0, 2.0));
	studio_ref += vec3(0.32, 0.34, 0.38) * horizon_band;

	// Pearl shift along grazing angles
	if (pearl_tint.a > 0.001) {
		base = mix(base, pearl_tint.rgb, fresnel * pearl_tint.a * 0.55);
	}

	// Subtle grounding AO and damage scuff darkening
	float ao = v_ao;
	base = clamp(base + flake, 0.0, 1.0) * ao;
	base = mix(base, base * vec3(0.45, 0.42, 0.40), damage_amount * 0.55);

	ALBEDO = mix(base, vec3(1.0), flash_amount * 0.72);
	METALLIC = metallic_val;
	ROUGHNESS = clamp(roughness_val + damage_amount * 0.35 + raw * 0.5, 0.04, 1.0);
	SPECULAR = mix(0.55, 0.88, clearcoat_val);

	float coat_ref = clearcoat_val * (0.04 + 0.30 * fresnel) * (1.0 - clearcoat_rough * 0.9);
	float body_ref = metallic_val * 0.14 * (1.0 - roughness_val * 0.6);
	EMISSION = studio_ref * (coat_ref + body_ref * 0.5) * ao * (1.0 - raw * 0.75) + vec3(flash_amount * 0.45);
}
