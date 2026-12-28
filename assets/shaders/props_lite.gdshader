// LOW quality (env_detail off): the original prop shader, kept as the fallback for props.gdshader.
// ENV-03 / ENV-04: one vertex-colour material for every prop kit. A part whose colour alpha is below 1 is emissive
// (street lamps, neon, garden lights, steam vent glow): its strength is (1 - alpha) x glow, and glow comes from the map's
// time of day (0 by day, on at dusk, brighter at night). Instance colour tints the whole kit (parked cars).
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float glow : hint_range(0.0, 4.0) = 0.0;
uniform float snow : hint_range(0.0, 1.0) = 0.0;                       // ENV-16: white on what faces up
uniform vec3 green_tint : source_color = vec3(0.5, 0.6, 0.4);          // and the season's colour on green parts
uniform float green_amount : hint_range(0.0, 1.0) = 0.0;
varying float season_up;

void vertex() {
	season_up = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	vec3 lin = pow(COLOR.rgb, vec3(2.2));   // vertex colours are authored as sRGB
	float lf = clamp((lin.g - max(lin.r, lin.b)) * 14.0, 0.0, 1.0) * step(0.99, COLOR.a);
	lin = mix(lin, green_tint * (0.45 + 1.4 * lin.g), lf * green_amount);
	lin = mix(lin, vec3(0.84, 0.90, 0.96), snow * smoothstep(0.35, 0.75, season_up) * step(0.99, COLOR.a));
	ALBEDO = lin;
	ROUGHNESS = 1.0;
	EMISSION = lin * (1.0 - COLOR.a) * glow * 3.0;
}
