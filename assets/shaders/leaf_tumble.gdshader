shader_type spatial;
// Falling leaves: every particle turns about an axis of its own.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float tumble = 9.0;   // radians per second

void vertex() {
	float n = float(INSTANCE_ID);
	float a = TIME * tumble * (0.6 + fract(n * 0.37)) + n * 2.4;
	vec3 axis = normalize(vec3(sin(n * 1.7), 0.6, cos(n * 2.3)));
	VERTEX = VERTEX * cos(a) + cross(axis, VERTEX) * sin(a) + axis * dot(axis, VERTEX) * (1.0 - cos(a));
}

void fragment() {
	ALBEDO = tint.rgb;
}
