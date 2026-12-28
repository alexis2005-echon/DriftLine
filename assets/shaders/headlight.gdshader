// ENV-07 / ENV-13: the haze in a headlight beam and the glow it leaves on the road. Unshaded and additive (zero shadow cost).
// The light that really lights the road is a SpotLight3D (CarController); this only shows the air in front of the lamps, and
// stands in for the light on cars that have none. UV.x above 1.5 marks the glow on the road.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 beam_color : source_color = vec3(1.0, 0.94, 0.74);
uniform vec3 core_color : source_color = vec3(1.0, 0.99, 0.92);
uniform float strength : hint_range(0.0, 1.0) = 0.28;
instance uniform float amount = 1.0;   // the lamps fading on and off
instance uniform float haze = 1.0;
instance uniform float pool = 1.0;
// A car less than near_from m in front of the camera (behind or beside it) shows no beam; past near_to it is full.
uniform float near_from = 7.0;
uniform float near_to = 11.0;

varying float v_car;

void vertex() {
	float depth = -(VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).z;   // of the car, not of this part of its beam
	v_car = smoothstep(near_from, near_to, depth);
}

void fragment() {
	float along = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.35);
	float nv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float outer = pow(nv, 1.2);
	float core = pow(nv, 3.8) * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.8);
	vec3 col = mix(beam_color, core_color, clamp(core * 1.4, 0.0, 1.0));
	ALBEDO = col;
	// and no part of any beam washes over the lens
	ALPHA = ((along * outer * strength) + (core * strength * 0.85)) * v_car * smoothstep(3.0, 8.0, length(VERTEX)) * amount * (UV.x > 1.5 ? pool : haze);
}
