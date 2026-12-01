shader_type canvas_item;

uniform vec2 light_uv = vec2(0.5, 0.5);
uniform float radius = 0.18;
uniform float softness = 0.08;
uniform vec2 viewport_size = vec2(1152.0, 648.0);

void fragment() {
	vec2 aspect = vec2(viewport_size.x / max(viewport_size.y, 1.0), 1.0);
	vec2 diff = (SCREEN_UV - light_uv) * aspect;
	float d = length(diff);
	float darkness = smoothstep(radius, radius + softness, d) * 0.94;
	COLOR = vec4(0.02, 0.02, 0.05, darkness);
}
