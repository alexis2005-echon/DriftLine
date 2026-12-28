shader_type spatial;
// Sparks: a flat quad stretched along the particle's flight (its Y axis) and turned to face the camera.
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 along = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 side = cross(along, centre);
	side *= length(along) / max(length(side), 0.00001);
	VERTEX = centre + side * VERTEX.x + along * VERTEX.y;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	ALBEDO = tint.rgb;
}
