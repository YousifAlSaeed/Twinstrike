shader_type canvas_item;
// The hall behind the boss, one for each level, with a floor that rushes toward you.
// Everything moves with the song beat, so the room itself keeps time.
// Colours here are in linear light: 0.01 is already a visible dark grey.

uniform int hall : hint_range(0, 2) = 0;                    // 0 cathedral, 1 fairground, 2 storm (Chart.HALLS)
uniform float beat = 0.0;
uniform float pulse = 0.0;                                  // 1 on the beat, fading to 0
uniform float energy : hint_range(0.0, 1.0) = 0.3;          // rises through the song
uniform float window_open : hint_range(0.0, 1.0) = 0.0;
uniform float danger : hint_range(0.0, 1.0) = 0.0;
uniform float resonance : hint_range(0.0, 1.0) = 0.0;
uniform vec3 left_color : source_color = vec3(1.0, 0.46, 0.12);
uniform vec3 right_color : source_color = vec3(0.16, 0.70, 1.0);
uniform vec3 gold : source_color = vec3(1.0, 0.82, 0.26);
uniform vec3 violet : source_color = vec3(0.72, 0.52, 1.0);
uniform vec3 red : source_color = vec3(1.0, 0.16, 0.30);

const float HORIZON = 0.60;
const float ASPECT = 1.7778;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// A church: rows of arches, and light falling from the roof behind the boss.
vec3 cathedral(vec2 p, vec3 mood) {
	vec3 light = vec3(0.0);
	for (int row = 0; row < 3; row++) {  // further ones are smaller and darker
		float scale = 1.6 + float(row) * 1.1;
		vec2 q = vec2(p.x * scale, (HORIZON - p.y) * scale);
		float cell = fract(q.x + 0.5) - 0.5;
		float arch = 0.62 + sqrt(max(0.0, 0.15 - cell * cell)) * 0.9;
		float inside = step(abs(cell), 0.36) * step(q.y, arch);
		float rim = smoothstep(0.022, 0.0, abs(abs(cell) - 0.37)) * step(q.y, 0.95);
		float dim = 1.0 / (1.0 + float(row) * 1.3);
		light += vec3(0.0040, 0.0050, 0.0110) * inside * dim;
		light += mood * rim * dim * (0.016 + 0.040 * pulse * energy);
	}
	vec2 from_roof = p - vec2(0.0, -0.25);
	float angle = atan(from_roof.x, from_roof.y);
	float shafts = noise(vec2(angle * 9.0, beat * 0.10)) * noise(vec2(angle * 23.0 + 5.0, beat * 0.06));
	light += mood * shafts * (0.05 + 0.15 * energy) * smoothstep(0.95, 0.0, p.y) * (0.75 + 0.5 * pulse);
	return light;
}

// A circus tent: striped cloth that meets above the boss, and strings of bulbs that chase the beat.
vec3 fairground(vec2 p, vec3 mood) {
	vec2 from_top = p - vec2(0.0, -0.16);
	float fold = atan(from_top.x, from_top.y) * 5.0 + 0.05 * sin(beat * 0.35 + from_top.y * 5.0);
	float stripe = smoothstep(0.44, 0.56, abs(fract(fold) - 0.5) * 2.0);
	float shade = 0.65 + 0.35 * cos(fold * 12.566) - 0.25 * p.y;
	vec3 light = mix(vec3(0.0016, 0.0010, 0.0040), vec3(0.0150, 0.0085, 0.0170), stripe) * shade;
	light += mood * stripe * shade * (0.006 + 0.022 * energy * pulse);
	for (int i = 0; i < 3; i++) {
		float span = 0.74 - 0.13 * float(i);
		float height = 0.07 + 0.14 * float(i);
		float x = p.x / span + 0.5 * float(i);
		float cell = fract(x) - 0.5;
		light += vec3(0.010) * smoothstep(0.0022, 0.0008, abs(p.y - height - 0.11 * (1.0 - 4.0 * cell * cell)));
		float number = floor(x * 9.0);
		float at = (number + 0.5) / 9.0;
		float hang = fract(at) - 0.5;
		float far = length(vec2((x - at) * span, p.y - height - 0.11 * (1.0 - 4.0 * hang * hang) - 0.008));
		float lit = step(mod(number + floor(beat), 3.0), 0.5) * (0.35 + 0.65 * pulse);
		vec3 bulb = mix(mood, vec3(1.0, 0.75, 0.55), 0.45) / (1.0 + 0.7 * float(i));
		light += bulb * (smoothstep(0.0085, 0.0050, far) * (0.05 + 0.75 * lit) + lit * 0.05 * smoothstep(0.05, 0.0, far));
	}
	return light;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * ASPECT, UV.y);
	vec3 side = mix(left_color, right_color, smoothstep(-0.35, 0.35, p.x));
	vec3 mood = mix(side, gold, window_open * 0.65);
	mood = mix(mood, violet, resonance * 0.55);
	mood = mix(mood, red, danger * 0.6);

	vec3 color = mix(vec3(0.0012, 0.0014, 0.0036), vec3(0.0060, 0.0072, 0.0170), smoothstep(1.0, 0.1, UV.y));

	if (UV.y < HORIZON) {
		color += hall == 1 ? fairground(p, mood) : cathedral(p, mood);
	} else {
		// Floor grid in perspective. It moves one tile per beat.
		float depth = 0.075 / (UV.y - HORIZON + 0.006);
		float across = p.x * depth * 5.0;
		float along = depth * 3.0 + beat * 0.5;
		float lines = smoothstep(0.06, 0.0, abs(fract(across) - 0.5) * 0.55 / max(depth, 0.3))
				+ smoothstep(0.10, 0.0, abs(fract(along) - 0.5));
		float near = smoothstep(HORIZON, 1.0, UV.y);
		if (hall == 1) {  // chequered boards instead of a grid
			lines = lines * 0.3 + mod(floor(across + 0.5) + floor(along + 0.5), 2.0) * smoothstep(0.02, 0.3, UV.y - HORIZON);
		}
		color += mood * lines * near * (0.022 + 0.060 * energy * pulse);
		color += mood * 0.022 * smoothstep(0.10, 0.0, UV.y - HORIZON) * (0.6 + 0.4 * pulse);
	}

	float dust = noise(p * 5.0 + vec2(beat * 0.05, -beat * 0.12)) * noise(p * 11.0 - vec2(beat * 0.04, beat * 0.2));
	color += mood * dust * 0.022 * (0.4 + energy);
	color *= 1.0 - 0.45 * dot(p * vec2(0.62, 0.0), p * vec2(0.62, 0.0)) * 2.0;
	COLOR = vec4(max(color, vec3(0.0)), 1.0);
}
