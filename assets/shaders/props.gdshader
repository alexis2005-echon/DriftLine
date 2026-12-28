// ENV detail pass: one vertex-colour material for every prop kit (ENV-03 / ENV-04), plus surface detail. A part whose colour alpha is
// below 1 is emissive (street lamps, neon, garden lights, steam vent glow): its strength is (1 - alpha) x glow, and glow comes from the
// map's time of day. Instance colour tints the whole kit (parked cars). New: a gradient-map tint (shadows cool, lights warm), a
// per-instance and world-space noise tint so repeated props do not look cloned, and per-family touches from prop_detail.png (one
// sample): 1 wood grain, 2 banding (barrels), 3 straw streaks, 4 speckle (boulders), 5 leaf clumps (hedges). Vertex AO is baked
// into the mesh colours (MeshBuilder.commit). Detail stays within about +-15%. LOW quality uses props_lite.gdshader.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform float glow : hint_range(0.0, 4.0) = 0.0;
uniform float snow : hint_range(0.0, 1.0) = 0.0;                       // ENV-16: white on what faces up
uniform vec3 green_tint : source_color = vec3(0.5, 0.6, 0.4);          // and the season's colour on green parts
uniform float green_amount : hint_range(0.0, 1.0) = 0.0;
varying float season_up;
uniform int family : hint_range(0, 5) = 0;
uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;
uniform float tint_amount : hint_range(0.0, 0.4) = 0.14;
uniform vec3 shade_tint : source_color = vec3(0.45, 0.52, 0.80);
uniform vec3 light_tint : source_color = vec3(1.0, 0.90, 0.74);

varying vec3 lpos;
varying vec3 wpos;
varying vec3 inst;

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
	season_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
	lpos = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	inst = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec3 lin = pow(COLOR.rgb, vec3(2.2));   // vertex colours are authored as sRGB
	float lf = clamp((lin.g - max(lin.r, lin.b)) * 14.0, 0.0, 1.0) * step(0.99, COLOR.a);
	lin = mix(lin, green_tint * (0.45 + 1.4 * lin.g), lf * green_amount);
	lin = mix(lin, vec3(0.84, 0.90, 0.96), snow * smoothstep(0.35, 0.75, season_up) * step(0.99, COLOR.a));
	float solid = step(0.99, COLOR.a);      // emissive parts (alpha < 1) keep their colour
	float d = detail_strength * solid;

	// gradient map: tint by luminance, keeping the brightness
	float l = dot(lin, vec3(0.2126, 0.7152, 0.0722));
	vec3 gm = mix(shade_tint, light_tint, smoothstep(0.02, 0.55, l));
	gm = gm / max(dot(gm, vec3(0.2126, 0.7152, 0.0722)), 0.001);
	lin = mix(lin, lin * gm, tint_amount * d);

	// per-instance and world-space tint so repeated props differ
	float h = hash21(inst.xz * 0.37 + 3.1);
	float w = value_noise(wpos.xz * 0.35);
	float tone = 1.0 + d * ((h - 0.5) * 0.09 + (w - 0.5) * 0.07);

	vec2 uv;
	if (family == 1) {                                         // wood grain: streaks run up the planks
		uv = vec2((lpos.x + lpos.z) * 1.7, lpos.y * 0.35);
	} else if (family == 2) {                                  // barrel banding
		uv = vec2((lpos.x + lpos.z) * 0.3, lpos.y * 0.9);
	} else if (family == 3) {                                  // straw streaks, slightly diagonal
		uv = vec2(lpos.x * 1.3 + lpos.y * 0.6, lpos.z * 0.8 + lpos.y * 0.2);
	} else if (family == 4) {                                  // boulder speckle
		uv = (lpos.xz + vec2(lpos.y)) * 1.4;
	} else {                                                   // hedge leaf clumps (and the default)
		uv = lpos.xz * 0.9 + vec2(lpos.y * 0.7, lpos.y * 0.4);
	}
	vec4 t = texture(detail, uv);
	float k = 0.5;
	float amp = 0.0;
	if (family == 1) { k = t.r; amp = 0.22; }
	else if (family == 2) { k = t.g; amp = 0.20; }
	else if (family == 3) { k = t.r; amp = 0.20; }
	else if (family == 4) { k = t.b; amp = 0.24; }
	else if (family == 5) { k = t.a; amp = 0.22; }
	tone += d * (k - 0.5) * amp;
	lin *= pow(max(tone, 0.2), 2.2);          // sRGB-space tone, so +-15% reads the same on dark and light props

	ALBEDO = lin;
	ROUGHNESS = 1.0;
	EMISSION = lin * (1.0 - COLOR.a) * glow * 3.0;
}
