shader_type spatial;
// cull_disabled: many GLB faces are wound the wrong way round (their normals follow the winding, so Godot's
// back-face flip lights them correctly).
render_mode cull_disabled, specular_schlick_ggx;

uniform vec4 albedo_color : source_color = vec4(0.8, 0.15, 0.15, 1.0);
uniform float metallic_val : hint_range(0.0, 1.0) = 0.35;
uniform float roughness_val : hint_range(0.04, 1.0) = 0.24;
uniform float clearcoat_val : hint_range(0.0, 1.0) = 0.85;
uniform float clearcoat_rough : hint_range(0.02, 0.5) = 0.08;
uniform float flake_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 pearl_tint : source_color = vec4(0.0, 0.0, 0.0, 0.0);

uniform int livery_id = 0;
uniform vec4 livery_color_a : source_color = vec4(0.95, 0.95, 0.95, 1.0);
uniform vec4 livery_color_b : source_color = vec4(0.12, 0.12, 0.14, 1.0);
uniform vec4 livery_color_c : source_color = vec4(0.95, 0.72, 0.12, 1.0);

uniform bool stripe_enabled = false;
uniform vec4 stripe_color : source_color = vec4(0.95, 0.95, 0.95, 1.0);
uniform int stripe_style = 0;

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
}

vec3 apply_livery(vec3 base_col, vec3 p, vec3 n) {
	vec3 col = base_col;
	float ax = abs(p.x);
	bool up_face = n.y > 0.35;
	bool side_face = abs(n.x) > 0.55;

	// Livery 1: Classic twin rally stripes
	if (livery_id == 1 && up_face) {
		float band = step(0.04, ax) * (1.0 - step(0.18, ax));
		col = mix(col, livery_color_a.rgb, band);
	}
	// Livery 2: Wide center hood/roof racing stripe with pinstripe border
	else if (livery_id == 2 && up_face) {
		float inner = 1.0 - step(0.19, ax);
		float border = step(0.21, ax) * (1.0 - step(0.245, ax));
		col = mix(col, livery_color_a.rgb, inner);
		col = mix(col, livery_color_b.rgb, border);
	}
	// Livery 3: Police black-and-white interceptor doors & roof
	else if (livery_id == 3) {
		bool mid_cabin = (p.z > -0.78 && p.z < 0.72);
		float white_mask = mid_cabin ? 1.0 : 0.0;
		// Side belt trim line & crisp door panel split
		if (side_face && p.y < 0.36) {
			white_mask = 0.0;
		}
		col = mix(vec3(0.055, 0.06, 0.072), vec3(0.92, 0.93, 0.95), white_mask);
		if (side_face && abs(p.y - 0.58) < 0.025 && p.z > -1.35 && p.z < 1.35) {
			col = mix(col, vec3(0.78, 0.64, 0.22), 0.85);
		}
	}
	// Livery 4: Police dark stealth highway interceptor (charcoal + silver flank slash)
	else if (livery_id == 4) {
		col = vec3(0.07, 0.08, 0.10);
		if (side_face) {
			float diag = p.y - 0.52 - (p.z + 0.1) * 0.14;
			float slash = step(-0.08, diag) * (1.0 - step(0.04, diag)) * step(-1.2, p.z) * (1.0 - step(1.2, p.z));
			col = mix(col, vec3(0.84, 0.87, 0.92), slash);
			float accent = step(0.045, diag) * (1.0 - step(0.075, diag)) * step(-1.1, p.z) * (1.0 - step(1.1, p.z));
			col = mix(col, vec3(0.18, 0.52, 0.98), accent);
		}
	}
	// Livery 5: Drift diagonal triple slash
	else if (livery_id == 5 && side_face) {
		float d = p.z * 0.55 + p.y * 1.15;
		float s1 = step(0.0, d) * (1.0 - step(0.18, d));
		float s2 = step(0.24, d) * (1.0 - step(0.36, d));
		float s3 = step(0.42, d) * (1.0 - step(0.48, d));
		col = mix(col, livery_color_a.rgb, s1);
		col = mix(col, livery_color_b.rgb, s2);
		col = mix(col, livery_color_c.rgb, s3);
	}
	// Livery 6: Two-tone classic lower rocker split
	else if (livery_id == 6 && p.y < 0.54) {
		col = mix(col, livery_color_b.rgb, 1.0);
		float line = step(0.515, p.y);
		col = mix(col, livery_color_c.rgb, line);
	}
	// Livery 7: Rising apex chevron over hood
	else if (livery_id == 7 && up_face && p.z < -0.35) {
		float chev = abs(ax * 1.8 - (p.z + 1.45) * 0.75);
		float m = 1.0 - step(0.11, chev);
		col = mix(col, livery_color_a.rgb, m);
	}
	// Livery 8: Checkerboard rear fade
	else if (livery_id == 8 && side_face && p.z > 0.25) {
		vec2 cell = floor(vec2(p.z, p.y) * 7.5);
		float chk = mod(cell.x + cell.y, 2.0);
		float fade = smoothstep(0.25, 1.35, p.z);
		col = mix(col, livery_color_a.rgb, chk * fade);
	}
	// Livery 9: Side racing door roundel
	else if (livery_id == 9 && side_face) {
		float r = length(vec2(p.z - 0.05, p.y - 0.62));
		col = mix(col, livery_color_b.rgb, 1.0 - step(0.32, r));
		col = mix(col, livery_color_a.rgb, 1.0 - step(0.28, r));
	}
	// Livery 10: Track wedge (nose + rear deck accent)
	else if (livery_id == 10 && up_face) {
		float nose_m = step(p.z, -1.25);
		float tail_m = step(1.15, p.z);
		col = mix(col, livery_color_a.rgb, max(nose_m, tail_m));
	}
	// Livery 11: Sunset gradient side bands
	else if (livery_id == 11 && side_face) {
		float b1 = smoothstep(0.40, 0.50, p.y) * (1.0 - smoothstep(0.50, 0.60, p.y));
		float b2 = smoothstep(0.52, 0.62, p.y) * (1.0 - smoothstep(0.62, 0.72, p.y));
		col = mix(col, livery_color_a.rgb, b1);
		col = mix(col, livery_color_c.rgb, b2);
	}
	// Livery 12: Aero carbon-style hood center panel
	else if (livery_id == 12 && up_face && p.z < -0.55) {
		float panel = 1.0 - step(0.42, ax);
		col = mix(col, vec3(0.08, 0.085, 0.095), panel * 0.92);
	}

	if (stripe_enabled && up_face) {
		float smask = 0.0;
		if (stripe_style == 0) {
			smask = 1.0 - step(0.14, ax);
		} else {
			smask = step(0.04, ax) * (1.0 - step(0.16, ax));
		}
		col = mix(col, stripe_color.rgb, smask);
	}
	return col;
}

void fragment() {
	vec3 base = apply_livery(albedo_color.rgb, v_local_pos, FRONT_FACING ? v_local_nrm : -v_local_nrm);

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
	ROUGHNESS = clamp(roughness_val + damage_amount * 0.35, 0.04, 1.0);
	SPECULAR = mix(0.55, 0.88, clearcoat_val);

	float coat_ref = clearcoat_val * (0.04 + 0.30 * fresnel) * (1.0 - clearcoat_rough * 0.9);
	float body_ref = metallic_val * 0.14 * (1.0 - roughness_val * 0.6);
	EMISSION = studio_ref * (coat_ref + body_ref * 0.5) * ao + vec3(flash_amount * 0.45);
}
