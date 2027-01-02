// Crash damage of one car (scripts/cars/car_damage.gd): up to 8 dents. The vertex part pushes the body in and buckles it,
// the pixel part lays scratches, bare metal and cracks round each dent. dent_count is 0 on a sound car, which then costs
// nothing. All of it is in the mesh's own space, so it rides with the body.

const int MAX_DENTS = 8;

uniform int dent_count = 0;
uniform vec4 dent_at[8];      // where, and how wide (metres)
uniform vec4 dent_push[8];    // which way and how far, and how raw the marks are (0 to 1)
uniform sampler2D damage_tex : filter_linear_mipmap, repeat_enable, hint_default_black;

void push_dents(inout vec3 p, inout vec3 n) {
	vec3 rest = p;
	vec3 move = vec3(0.0);
	vec3 turned = n;
	for (int i = 0; i < min(dent_count, MAX_DENTS); i++) {
		vec3 d = rest - dent_at[i].xyz;
		float r = dent_at[i].w;
		float q = dot(d, d) / (r * r);
		if (q >= 1.0) {
			continue;
		}
		float f = (1.0 - q) * (1.0 - q);
		vec3 push = dent_push[i].xyz;
		float deep = length(push);
		// a dish, with metal buckling up round it: never a smooth bowl, never a spike
		float fold = sin(q * 7.5 + rest.x * 9.0 + rest.z * 6.0 + float(i)) * f;
		move += push * f + n * fold * deep * 0.30;
		vec3 slope = -4.0 * (1.0 - q) * d / (r * r);
		turned -= slope * dot(push, n);
		turned += cross(n, vec3(fold, fold * 0.6, -fold)) * min(deep * 2.2, 0.45);
	}
	float far = length(move);
	p = rest + (far > 0.44 ? move * (0.44 / far) : move);
	n = normalize(turned);
}

// How badly this point is hit, 0 to 1.
float dent_hurt(vec3 rest) {
	float h = 0.0;
	for (int i = 0; i < min(dent_count, MAX_DENTS); i++) {
		vec3 d = rest - dent_at[i].xyz;
		float r = dent_at[i].w * 1.05;
		h = max(h, (1.0 - dot(d, d) / (r * r)) * dent_push[i].w);
	}
	return clamp(h, 0.0, 1.0);
}

// The marks at this point: scratches, chips, creases, cracks. The picture is laid from the side, above or the end.
vec4 dent_marks(vec3 rest, vec3 n) {
	vec3 a = abs(n);
	vec2 uv = a.x > a.y && a.x > a.z ? rest.zy : (a.y > a.z ? rest.zx : rest.xy);
	return texture(damage_tex, uv * 0.95);
}

// Creased metal: the view normal bent by the slope of a height (metres).
vec3 dent_bump(vec3 view_pos, vec3 n, float height) {
	vec3 px = dFdx(view_pos);
	vec3 py = dFdy(view_pos);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	vec3 slope = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	return normalize(abs(det) * n - slope + n * 1e-9);
}
