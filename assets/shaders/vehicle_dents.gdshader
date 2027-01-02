shader_type spatial;
// Stands in for the StandardMaterial3D of vehicles that are not roster cars (traffic, police, trucks) and for every car's
// tail lamps, so that they dent too. Same look: vertex colours, or one colour that glows.
render_mode cull_disabled, specular_schlick_ggx;

#include "res://assets/shaders/car_dents.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform bool from_vertices = true;
uniform float rough = 1.0;
uniform vec4 glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float power = 0.0;
uniform float rim_light = 0.0;
instance uniform vec2 cam_fade = vec2(0.0);   // near and far of the camera fade, 0 = off (CarController.set_camera_fade)

varying vec3 v_rest;
varying vec3 v_rest_n;
varying vec3 v_col;

void vertex() {
	v_rest = VERTEX;
	v_rest_n = NORMAL;
	v_col = from_vertices ? mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045))) : vec3(1.0);
	if (dent_count > 0) {
		push_dents(VERTEX, NORMAL);
	}
}

void fragment() {
	if (cam_fade.y > 0.0 && fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.0671106, 0.0058372)))) > smoothstep(cam_fade.x, cam_fade.y, length(VERTEX))) {
		discard;
	}
	vec3 col = tint.rgb * v_col;
	float on = 1.0;
	float hurt = dent_count > 0 ? dent_hurt(v_rest) : 0.0;
	if (hurt > 0.01) {
		vec4 m = dent_marks(v_rest, v_rest_n);
		NORMAL = dent_bump(VERTEX, NORMAL, m.b * hurt * 0.045);
		float chip = smoothstep(1.02 - hurt * 0.52, 1.09 - hurt * 0.52, m.g);
		col = mix(col * mix(1.0, 0.72, hurt), vec3(0.16, 0.155, 0.15), chip);
		col = mix(col, vec3(0.55), m.r * smoothstep(0.1, 0.5, hurt) * 0.75);
		on = 1.0 - smoothstep(0.45, 0.62, hurt) * (1.0 - m.a * 0.4);   // a smashed lamp goes dark
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	RIM = rim_light;
	RIM_TINT = 0.5;
	EMISSION = glow.rgb * power * on;
}
