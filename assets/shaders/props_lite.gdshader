// LOW quality (env_detail off): the original prop shader, kept as the fallback for props.gdshader.
// ENV-03 / ENV-04: one vertex-colour material for every prop kit. A part whose colour alpha is below 1 is emissive
// (street lamps, neon, garden lights, steam vent glow): its strength is (1 - alpha) x glow, and glow comes from the map's
// time of day (0 by day, on at dusk, brighter at night). Instance colour tints the whole kit (parked cars).
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float glow : hint_range(0.0, 4.0) = 0.0;

void fragment() {
	vec3 lin = pow(COLOR.rgb, vec3(2.2));   // vertex colours are authored as sRGB
	ALBEDO = lin;
	ROUGHNESS = 1.0;
	EMISSION = lin * (1.0 - COLOR.a) * glow * 3.0;
}
