// ENV-13: the actual headlight bulb lenses of a vehicle. `amount` fades them from reflective glass (0) to warm glowing bulbs (1).
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

#include "res://assets/shaders/car_dents.gdshaderinc"

uniform vec3 warm : source_color = vec3(1.0, 0.96, 0.82);
uniform vec3 off_tint : source_color = vec3(0.72, 0.75, 0.80);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
instance uniform vec2 cam_fade = vec2(0.0);

varying vec3 v_rest;

void vertex() {
	v_rest = VERTEX;
	if (dent_count > 0) {
		push_dents(VERTEX, NORMAL);
	}
}

void fragment() {
	if (cam_fade.y > 0.0 && fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.0671106, 0.0058372)))) > smoothstep(cam_fade.x, cam_fade.y, length(VERTEX))) {
		discard;
	}
	ALBEDO = mix(off_tint, warm, amount);
	METALLIC = mix(0.18, 0.0, amount);
	ROUGHNESS = 0.10;
	SPECULAR = 0.90;
	EMISSION = warm * (2.4 * amount);
	if (dent_count > 0) {   // a smashed bulb is dark
		float dead = smoothstep(0.45, 0.62, dent_hurt(v_rest));
		EMISSION *= 1.0 - dead;
		ALBEDO = mix(ALBEDO, vec3(0.20, 0.21, 0.22), dead);
	}
}
