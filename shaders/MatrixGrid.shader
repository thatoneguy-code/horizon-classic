shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;

varying vec3 local_pos;

uniform vec4 line_color : hint_color = vec4(0.0, 1.0, 0.2, 1.0);
uniform vec4 bg_color : hint_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float grid_scale = 0.5;
uniform float line_width = 0.02;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	// Soft edges via smoothstep (GLES2-friendly AA; avoids hard 1px stair-steps)
	vec3 g = abs(fract(local_pos * grid_scale - 0.5) - 0.5);
	float soft = max(line_width * 1.75, 0.001);
	float line_x = 1.0 - smoothstep(line_width * 0.35, soft, g.x);
	float line_y = 1.0 - smoothstep(line_width * 0.35, soft, g.y);
	float line_z = 1.0 - smoothstep(line_width * 0.35, soft, g.z);

	float edge = max(max(line_x, line_y), line_z);
	edge = clamp(edge, 0.0, 1.0);

	ALBEDO = mix(bg_color.rgb, line_color.rgb, edge);
}
