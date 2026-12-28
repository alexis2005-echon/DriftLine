// Big Rework page 3: scratches, and dents once the car is badly hit, laid over a car's paint. The marks are fixed to the
// body (object space), so they travel with it.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

uniform float dents = 0.0;

varying vec3 at;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	float scratch = step(0.93, hash(floor(vec3(at.x * 7.0, at.y * 45.0, at.z * 5.0))));
	float dent = dents * step(0.86, hash(floor(at * 3.0) + 7.0));
	float a = max(scratch * 0.55, dent * 0.6);
	if (a < 0.01) {
		discard;
	}
	ALBEDO = mix(vec3(0.75), vec3(0.02), step(0.01, dent));
	ALPHA = a;
}
