shader_type canvas_item;
// The hall behind the boss, one for each level, with a floor that rushes toward you.
// Everything moves with the song beat, so the room itself keeps time.
// Colours here are in linear light: 0.01 is already a visible dark grey.

uniform int hall : hint_range(0, 2) = 0;                    // 0 cathedral, 1 fairground, 2 storm (Chart.HALLS)
uniform float beat = 0.0;
uniform float pulse = 0.0;                                  // 1 on the beat, fading to 0
uniform vec2 jolt = vec2(0.0);                              // the room shakes with the boss
uniform float flash : hint_range(0.0, 1.0) = 1.0;            // Settings.flash_scale(): how bright lightning may get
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

// A thunderstorm over towers that jump like the bars of an equaliser.
vec3 storm(vec2 p, vec3 mood) {
	float cloud = noise(vec2(p.x * 2.6 + beat * 0.05, p.y * 7.0)) * noise(vec2(p.x * 6.0 - beat * 0.07, p.y * 15.0 + 3.0));
	vec3 light = (vec3(0.012, 0.015, 0.026) + mood * 0.05 * (0.3 + energy)) * cloud * smoothstep(HORIZON, 0.05, p.y) * 2.0;
	// Lightning: once every eight beats, somewhere else each time.
	float number = floor(beat / 8.0);
	float glow = exp(-fract(beat / 8.0) * 14.0) * (0.25 + 0.75 * energy) * flash;
	float path = (hash(vec2(number, 3.0)) - 0.5) * 1.5 + (noise(vec2(p.y * 13.0, number * 7.0)) - 0.5) * 0.17 + (noise(vec2(p.y * 47.0, number)) - 0.5) * 0.04;
	float bolt = abs(p.x - path);
	light += mix(mood, vec3(0.75, 0.85, 1.0), 0.6) * glow * (smoothstep(0.0045, 0.0015, bolt) * 0.9 + 0.0022 / (bolt + 0.02));
	// Three rows of towers, from the back to the front.
	for (int row = 0; row < 3; row++) {
		float scale = 17.0 - float(row) * 4.0;
		float x = p.x * scale + float(row) * 0.37;
		float tower = floor(x);
		float jump = hash(vec2(tower, floor(beat * 2.0) + float(row))) * (1.0 - fract(beat * 2.0) * 0.6) * flash;
		float tall = 0.10 + 0.17 * hash(vec2(tower, float(row) * 5.0)) + (0.05 + 0.13 * energy) * jump - 0.035 * float(row);
		float y = HORIZON - p.y;
		float inside = step(abs(fract(x) - 0.5), 0.41) * step(y, tall);
		float block = step(0.28, fract(y * 52.0));
		float near = 0.4 + 0.3 * float(row);
		vec3 wall = vec3(0.0030, 0.0036, 0.0070) * near + mood * block * near * (0.007 + (0.010 + 0.030 * energy * pulse) * smoothstep(tall - 0.10, tall, y));
		light = mix(light, wall, inside);
	}
	// Rain, slanted.
	float lane = (p.x + p.y * 0.18) * 70.0;
	float drop = fract(p.y * 1.7 - beat * 0.9 + hash(vec2(floor(lane), 1.0)) * 9.0);
	light += vec3(0.010, 0.012, 0.018) * smoothstep(0.16, 0.0, abs(fract(lane) - 0.5)) * smoothstep(0.90, 1.0, drop);
	return light;
}

void fragment() {
	vec2 uv = UV - jolt;
	vec2 p = vec2((uv.x - 0.5) * ASPECT, uv.y);
	vec3 side = mix(left_color, right_color, smoothstep(-0.35, 0.35, p.x));
	vec3 mood = mix(side, gold, window_open * 0.65);
	mood = mix(mood, violet, resonance * 0.55);
	mood = mix(mood, red, danger * 0.6);

	vec3 color = mix(vec3(0.0012, 0.0014, 0.0036), vec3(0.0060, 0.0072, 0.0170), smoothstep(1.0, 0.1, uv.y));

	if (uv.y < HORIZON) {
		if (hall == 0) {
			color += cathedral(p, mood);
		} else if (hall == 1) {
			color += fairground(p, mood);
		} else {
			color += storm(p, mood);
		}
	} else {
		// Floor grid in perspective. It moves one tile per beat.
		float depth = 0.075 / (uv.y - HORIZON + 0.006);
		float across = p.x * depth * 5.0;
		float along = depth * 3.0 + beat * 0.5;
		float lines = smoothstep(0.06, 0.0, abs(fract(across) - 0.5) * 0.55 / max(depth, 0.3))
				+ smoothstep(0.10, 0.0, abs(fract(along) - 0.5));
		float near = smoothstep(HORIZON, 1.0, uv.y);
		if (hall == 1) {  // chequered boards instead of a grid
			lines = lines * 0.3 + mod(floor(across + 0.5) + floor(along + 0.5), 2.0) * smoothstep(0.02, 0.3, uv.y - HORIZON);
		}
		color += mood * lines * near * (0.022 + 0.060 * energy * pulse);
		color += mood * 0.022 * smoothstep(0.10, 0.0, uv.y - HORIZON) * (0.6 + 0.4 * pulse);
	}

	float dust = noise(p * 5.0 + vec2(beat * 0.05, -beat * 0.12)) * noise(p * 11.0 - vec2(beat * 0.04, beat * 0.2));
	color += mood * dust * 0.022 * (0.4 + energy);
	color *= 1.0 - 0.45 * dot(p * vec2(0.62, 0.0), p * vec2(0.62, 0.0)) * 2.0;
	COLOR = vec4(max(color, vec3(0.0)), 1.0);
}
