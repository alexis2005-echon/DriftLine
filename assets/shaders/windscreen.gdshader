// GDM-34: drops (or flakes) on the windscreen of the cockpit view. No textures.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float t = 0.0;
uniform float slide = 0.15;                 // rain runs, snow sits
uniform vec3 tint : source_color = vec3(0.8, 0.9, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float a = 0.0;
	for (int k = 0; k < 2; k++) {
		float s = k == 0 ? 11.0 : 19.0;
		vec2 q = vec2(UV.x * s, UV.y * s * 0.62);
		float col = floor(q.x);
		q.y -= t * slide * (0.4 + hash(vec2(col, 3.0)));
		vec2 id = floor(q);
		float live = fract(hash(id + 7.0) + t * 0.23);
		vec2 c = vec2(0.25 + 0.5 * hash(id), 0.25 + 0.5 * hash(id + 2.0));
		float d = length((fract(q) - c) * vec2(1.0, 0.75));
		a = max(a, step(hash(id + 5.0), amount * 0.7) * smoothstep(0.17, 0.08, d) * (1.0 - live));
	}
	ALBEDO = tint;
	ALPHA = a * 0.5;
}
