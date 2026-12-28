// ENV-11: shared by lamp_pool.gdshader and lamp_bulb.gdshader.
uniform vec3 warm : source_color = vec3(1.0, 0.76, 0.48);
uniform float pool_strength : hint_range(0.0, 1.0) = 0.3;
uniform float bulb_strength : hint_range(0.0, 1.0) = 0.9;
uniform float on_amount : hint_range(0.0, 1.0) = 0.0;   // 0 = all lamps off, 1 = all on
uniform vec4 dead[16];              // knocked down lamps: x, z, radius of what goes dark
uniform int dead_count = 0;

varying float light;

void vertex() {
	float lit = smoothstep(COLOR.g * 0.9, COLOR.g * 0.9 + 0.1, on_amount);
	light = COLOR.r * lit * mix(pool_strength, bulb_strength, COLOR.b);
	if (dead_count > 0) {
		vec2 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
		for (int i = 0; i < dead_count; i++) {
			light *= smoothstep(dead[i].z * 0.6, dead[i].z, distance(at, dead[i].xy));
		}
	}
}

void fragment() {
	ALBEDO = warm;
	ALPHA = light;
}
