// ENV-09: every moving part of the flare gates (ground glow, light strip, smoke, halo, flame, sparks) in one material,
// so all gates on a track cost one draw call. No textures, no particles: the GPU moves each quad from TIME.
// Premultiplied blending: ALPHA is how much a pixel covers, ALBEDO what it adds, so smoke and light share one pass.
// Instance: X axis = away from the road, Y = up, Z = along the road. COLOR = flare colour.
// INSTANCE_CUSTOM: r = kind, g = random phase 0..1, b = burst 0..1 (a car just passed), a = size.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;

uniform float smoke_height = 7.5;
uniform float smoke_drift = 3.4;       // metres blown away from the road at the top
uniform float smoke_life = 2.8;
uniform float smoke_alpha : hint_range(0.0, 1.0) = 0.70;
uniform float light : hint_range(0.0, 2.0) = 1.0;   // lower by day, higher at night

const int GLOW = 0;
const int STRIP = 1;
const int SMOKE = 2;
const int HALO = 3;
const int FLAME = 4;
const int SPARKS = 5;
const float TIP = 1.45;                // height of the burning tip in metres at size 1

varying flat int v_kind;
varying flat float v_phase;
varying flat float v_burst;
varying float v_age;
varying float v_far;                   // the road line and ground glow are toned down when the camera is close

float flicker(float seed) {
	return 0.86 + 0.09 * sin(TIME * 23.0 + seed * 40.0) + 0.05 * sin(TIME * 41.0 + seed * 91.0);
}

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void vertex() {
	v_kind = int(INSTANCE_CUSTOM.r + 0.5);
	v_phase = INSTANCE_CUSTOM.g;
	v_burst = INSTANCE_CUSTOM.b;
	v_age = 0.0;
	float size = INSTANCE_CUSTOM.a;
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 outward = normalize(MODEL_MATRIX[0].xyz);
	vec3 along = normalize(MODEL_MATRIX[2].xyz);
	vec2 q = UV * 2.0 - 1.0;           // -1..1 across the quad, y down
	vec3 view_pos;
	if (v_kind == GLOW || v_kind == STRIP) {
		view_pos = (VIEW_MATRIX * MODEL_MATRIX * vec4(q.x, 0.0, q.y, 1.0)).xyz;   // flat on the road, sized by the transform
		view_pos *= 1.0 - 1.3 / max(length(view_pos), 2.0);   // slide towards the camera: same place on screen, never cut by a slope
		v_far = smoothstep(10.0, 45.0, length(view_pos));
	} else if (v_kind == SMOKE) {
		float age = fract(TIME / smoke_life + v_phase);
		v_age = age;
		float lift = pow(age, 0.85) * smoke_height * (1.0 + 0.35 * v_burst);
		vec3 p = base + vec3(0.0, TIP * size + lift * size, 0.0);
		p += outward * (smoke_drift * age * age + 0.35 * sin(v_phase * 60.0) * age) * size;
		p += along * (sin(TIME * 0.7 + v_phase * 50.0) * 0.6 * age) * size;
		float r = mix(0.42, 2.1, pow(age, 0.75)) * size * (1.0 + 0.3 * v_burst);
		view_pos = (VIEW_MATRIX * vec4(p, 1.0)).xyz + vec3(q.x, -q.y, 0.0) * r;
	} else if (v_kind == FLAME) {
		// turns to the camera but stays upright
		vec3 right = normalize(vec3(VIEW_MATRIX[0].x, 0.0, VIEW_MATRIX[2].x) + vec3(0.0001, 0.0, 0.0));
		float h = 2.1 * size * flicker(v_phase) * (1.0 + 0.8 * v_burst);
		vec3 p = base + vec3(0.0, (TIP - 0.15) * size + (0.5 - q.y * 0.5) * h, 0.0) + right * q.x * 0.55 * size;
		view_pos = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	} else {
		float r = (v_kind == HALO ? 2.1 : 1.9) * size * (1.0 + 0.5 * v_burst);
		view_pos = (VIEW_MATRIX * vec4(base + vec3(0.0, TIP * size + 0.35, 0.0), 1.0)).xyz + vec3(q.x, -q.y, 0.0) * r;
	}
	VERTEX = view_pos;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec3 tint = COLOR.rgb;
	vec3 add = vec3(0.0);
	float cover = 0.0;
	float power = light * flicker(v_phase) * (1.0 + 1.2 * v_burst);
	if (v_kind == GLOW) {
		float d = clamp(1.0 - length(q), 0.0, 1.0);
		add = tint * d * d * 0.85 * power * mix(0.45, 1.0, v_far);
	} else if (v_kind == STRIP) {
		float edge = pow(clamp(1.0 - abs(q.y), 0.0, 1.0), 1.8);
		add = tint * edge * mix(0.30, 1.0, q.x * q.x) * 0.75 * power * mix(0.3, 1.0, v_far);   // brightest beside the flares
	} else if (v_kind == SMOKE) {
		float a = atan(q.y, q.x);
		float lump = 0.88 + 0.06 * sin(a * 3.0 + v_phase * 40.0 + TIME * 0.6) + 0.04 * sin(a * 5.0 - v_phase * 70.0);
		float body = 1.0 - smoothstep(lump - 0.62, lump, length(q));
		float fade = smoothstep(0.0, 0.08, v_age) * pow(1.0 - v_age, 1.1);
		cover = body * fade * smoke_alpha;
		float lit = smoothstep(0.7, -0.7, q.y + q.x * 0.35);   // brighter on top
		vec3 col = tint * mix(0.62, 1.0, lit);
		col = mix(col, vec3(1.0), (0.10 + 0.22 * lit) * v_age);
		col += tint * (1.0 - v_age) * (1.0 - v_age) * 0.5 * power;   // lit from below by the flare
		add = col * cover;
	} else if (v_kind == HALO) {
		float d = clamp(1.0 - length(q), 0.0, 1.0);
		add = tint * pow(d, 2.4) * 0.9 * power;
	} else if (v_kind == FLAME) {
		float up = 1.0 - UV.y;
		float sway = sin(TIME * 17.0 + up * 6.0 + v_phase * 30.0) * 0.16 * up;
		float w = mix(0.75, 0.0, pow(up, 1.3)) * smoothstep(0.0, 0.10, up);
		float d = abs(q.x + sway) / max(w, 0.001);
		float outer = 1.0 - smoothstep(0.65, 1.0, d);
		float inner = 1.0 - smoothstep(0.25, 0.60, d + up * 0.45);
		cover = max(outer * 0.75, inner);
		add = mix(tint * 1.5, vec3(1.8), inner) * cover;
	} else {
		for (int i = 0; i < 6; i++) {
			float n = float(i) + v_phase * 13.0;
			float t = fract(TIME * (0.9 + 0.5 * hash(n)) + hash(n + 3.0));
			vec2 dir = vec2(hash(n + 7.0) * 2.0 - 1.0, -0.6 - 0.7 * hash(n + 11.0));
			vec2 p = vec2(dir.x * t * 0.85, dir.y * t + 1.5 * t * t);
			float s = 1.0 - smoothstep(0.02, 0.055, length(q - p));
			add += mix(vec3(1.6), tint * 1.6, t) * s * (1.0 - t);
		}
	}
	ALBEDO = add;
	ALPHA = cover;
}
