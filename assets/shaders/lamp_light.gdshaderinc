// ENV-11: shared by lamp_pool.gdshader and lamp_bulb.gdshader.
uniform vec3 warm : source_color = vec3(1.0, 0.76, 0.48);
uniform float pool_strength : hint_range(0.0, 1.0) = 0.3;
uniform float bulb_strength : hint_range(0.0, 1.0) = 0.9;
uniform float on_amount : hint_range(0.0, 1.0) = 0.0;   // 0 = all lamps off, 1 = all on

varying float light;

void vertex() {
	float lit = smoothstep(COLOR.g * 0.9, COLOR.g * 0.9 + 0.1, on_amount);
	light = COLOR.r * lit * mix(pool_strength, bulb_strength, COLOR.b);
}

void fragment() {
	ALBEDO = warm;
	ALPHA = light;
}
