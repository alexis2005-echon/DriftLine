// ENV-13: the headlamp faces of a car. `amount` fades them on and off; bright enough to pass the glow threshold.
shader_type spatial;
render_mode unshaded;

uniform vec3 warm : source_color = vec3(1.0, 0.96, 0.82);
instance uniform float amount = 1.0;

void fragment() {
	ALBEDO = warm * mix(0.12, 2.2, amount);
}
