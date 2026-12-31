shader_type canvas_item;
// Sits on top of everything: colour split and torn lines for glitches, a red edge for danger,
// and a slow fade to grey when the Link is severed. Costs nothing visible when all values are 0.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
uniform float split : hint_range(0.0, 1.0) = 0.0;
uniform float danger : hint_range(0.0, 1.0) = 0.0;
uniform float grey : hint_range(0.0, 1.0) = 0.0;
uniform float white : hint_range(0.0, 1.0) = 0.0;
uniform float time = 0.0;
uniform vec3 danger_color : source_color = vec3(1.0, 0.10, 0.25);

float hash(float n) {
	return fract(sin(n * 91.17) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float tick = floor(time * 24.0);
	float band = floor(uv.y * 26.0);
	float torn = step(1.0 - glitch * 0.45, hash(band + tick * 7.0));
	uv.x += torn * (hash(band * 3.1 + tick) - 0.5) * 0.045 * glitch;

	float amount = (split * 0.0022 + glitch * 0.004) * (0.4 + length(uv - 0.5));
	vec3 color;
	color.r = texture(screen, uv + vec2(amount, 0.0)).r;
	color.g = texture(screen, uv).g;
	color.b = texture(screen, uv - vec2(amount, 0.0)).b;

	vec2 edge = abs(SCREEN_UV - 0.5) * 2.0;
	float vignette = smoothstep(0.72, 1.18, length(edge * vec2(0.86, 0.92)));
	color = mix(color, danger_color * 0.9, vignette * danger);
	color = mix(color, vec3(dot(color, vec3(0.3, 0.59, 0.11))) * 0.6, grey);
	color = mix(color, vec3(1.6), white);
	COLOR = vec4(color, 1.0);
}
