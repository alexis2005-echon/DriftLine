// Fast procedural shipping container shader for Ironhook Port.
// Draws individual stacked container seams, per-container colour variation, corner frames,
// and vertical corrugated steel ribs on merged plain boxes — zero texture fetches, zero LOD swapping.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float snow : hint_range(0.0, 1.0) = 0.0;
uniform float glow : hint_range(0.0, 4.0) = 0.0;

// Must match PortBuilder::SIZE = (12.2, 2.6, 2.44)
const vec3 CSIZE = vec3(12.2, 2.6, 2.44);

varying vec3 v_mpos;      // local position scaled into metres
varying vec3 v_lnrm;      // local normal
varying vec3 v_inst;      // instance world origin
varying float v_up;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 palette_pick(float h) {
	// Matches PortBuilder::UNDER_COLOURS in linear space
	if (h < 0.166) return vec3(0.258, 0.068, 0.028);       // rust brown  #8B4A2F
	if (h < 0.333) return vec3(0.028, 0.159, 0.451);       // sea blue    #2F6FB3
	if (h < 0.500) return vec3(0.027, 0.258, 0.125);       // port green  #2E8B63
	if (h < 0.666) return vec3(0.578, 0.060, 0.028);       // oxide red   #C8452F
	if (h < 0.833) return vec3(0.014, 0.275, 0.351);       // teal        #1F8FA0
	return vec3(0.687, 0.305, 0.027);                      // ochre       #D8962E
}

void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_mpos = VERTEX * sc;
	v_lnrm = NORMAL;
	v_inst = MODEL_MATRIX[3].xyz;
	v_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	// Shift from centred box to container-unit grid
	vec3 p = v_mpos + CSIZE * 0.5;
	vec3 cid = floor(p / CSIZE);
	vec3 loc = fract(p / CSIZE);

	// Per-container colour variation so merged stacks read as individual containers
	float h = hash21(cid.xy * 1.7 + cid.z * 3.1 + v_inst.xz * 0.071);
	vec3 base = COLOR.rgb;
	vec3 pal = palette_pick(h);
	vec3 col = mix(base, pal, 0.72);

	vec3 an = abs(v_lnrm);
	float rib = 1.0;
	float edge = 1.0;
	if (an.y > 0.6) {
		// Container roof: lengthwise corrugation + rim border
		float r = sin(loc.x * 6.283185 * 22.0);
		rib = 0.94 + 0.06 * r;
		float bx = min(loc.x, 1.0 - loc.x);
		float bz = min(loc.z, 1.0 - loc.z);
		edge = mix(0.62, 1.0, smoothstep(0.0, 0.05, min(bx, bz)));
	} else if (an.z > 0.6) {
		// Long side: crisp vertical corrugated steel ribs + corner rails
		float r = sin(loc.x * 6.283185 * 28.0);
		rib = 0.86 + 0.14 * r;
		float bx = min(loc.x, 1.0 - loc.x);
		float by = min(loc.y, 1.0 - loc.y);
		float frame = min(smoothstep(0.015, 0.055, bx), smoothstep(0.03, 0.09, by));
		rib = mix(0.70, rib, frame);
		edge = mix(0.45, 1.0, smoothstep(0.0, 0.035, min(bx, by)));
	} else {
		// Short end doors: vertical door split + locking bars + frame
		float door = abs(loc.z - 0.5);
		float bar = min(abs(loc.z - 0.38), abs(loc.z - 0.62));
		float split = mix(0.38, 1.0, smoothstep(0.0, 0.025, door));
		float lock = mix(1.22, 1.0, smoothstep(0.0, 0.025, bar));
		float bz = min(loc.z, 1.0 - loc.z);
		float by = min(loc.y, 1.0 - loc.y);
		edge = mix(0.48, 1.0, smoothstep(0.0, 0.05, min(bz, by))) * split * lock;
	}

	// Subtle per-container brightness jitter and slight seam AO between stacked rows
	float jit = 0.90 + 0.20 * hash21(cid.xy * 5.3 + v_inst.zx * 0.13);
	float seam_ao = mix(0.76, 1.0, smoothstep(0.0, 0.14, loc.y));
	vec3 lin = col * rib * edge * jit * seam_ao;

	// Snow on upward faces (ENV-16 season support)
	lin = mix(lin, vec3(0.84, 0.90, 0.96), snow * smoothstep(0.35, 0.75, v_up));

	ALBEDO = lin;
	ROUGHNESS = 1.0;
}
