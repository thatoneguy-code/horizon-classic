shader_type canvas_item;
// Rounded-square mask for app icons and the circular profile picture.
uniform float radius = 0.24;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 q = abs(UV - vec2(0.5)) - vec2(0.5 - radius);
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	c.a *= 1.0 - smoothstep(-0.01, 0.012, d);
	COLOR = c;
}
