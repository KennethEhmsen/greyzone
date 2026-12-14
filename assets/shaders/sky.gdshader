shader_type sky;
// A summer sky over the steppe: a blue gradient that pales and warms toward
// the horizon, a sun disc with a soft glow, and slowly drifting cumulus clouds
// lit from the sun's side. The ground half fades into a hazy brown so the far
// edge of the terrain melts into it.

uniform vec3 zenith_color : source_color = vec3(0.24, 0.42, 0.68);
uniform vec3 horizon_color : source_color = vec3(0.70, 0.78, 0.84);
uniform vec3 ground_color : source_color = vec3(0.36, 0.36, 0.32);
uniform float sun_size = 0.9997;
uniform float sun_glow = 0.25;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.48;
uniform float cloud_softness : hint_range(0.01, 0.5) = 0.18;
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.98, 0.94);
uniform vec3 cloud_shade : source_color = vec3(0.55, 0.6, 0.68);
uniform float cloud_scale = 0.9;
uniform vec2 wind = vec2(0.006, 0.002);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 6; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.03 + 3.1;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;
	vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(0.5, 0.5, 0.6));
	float sun_dot = max(dot(dir, sun_dir), 0.0);

	// Sky gradient: deep blue overhead, pale and slightly warm at the horizon.
	float t = pow(clamp(up, 0.0, 1.0), 0.45);
	vec3 col = mix(horizon_color, zenith_color, t);
	col += vec3(1.0, 0.85, 0.6) * pow(sun_dot, 8.0) * sun_glow;          // glow round the sun
	col += vec3(1.0, 0.9, 0.75) * pow(sun_dot, 2.0) * 0.06 * (1.0 - t);  // warmer near it
	if (up < 0.0) {
		col = mix(horizon_color, ground_color, smoothstep(0.0, 0.25, -up));
	}

	// Sun disc (not in the reflection / ambient cubemap: it would be far too bright there).
	if (!AT_CUBEMAP_PASS && LIGHT0_ENABLED) {
		float disc = smoothstep(sun_size - 0.00008, sun_size, sun_dot);
		col = mix(col, vec3(1.0, 0.97, 0.9) * 6.0, disc);
	}

	// Clouds on a flat layer overhead.
	if (up > 0.0) {
		vec2 uv = dir.xz / (up + 0.12) * cloud_scale;
		uv += wind * TIME;
		float n = fbm(uv * 1.6);
		float detail = fbm(uv * 5.0 + 7.0);
		float density = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + cloud_softness, n * 0.8 + detail * 0.25);
		// Thicker parts are darker underneath; the side toward the sun is bright.
		float thick = smoothstep(0.45, 0.85, n);
		vec3 ccol = mix(cloud_lit, cloud_shade, thick * 0.75);
		ccol += vec3(1.0, 0.92, 0.8) * pow(sun_dot, 6.0) * 0.5 * (1.0 - thick);
		float fade = smoothstep(0.0, 0.18, up);   // thin out toward the horizon haze
		col = mix(col, ccol * LIGHT0_ENERGY * 0.9 + col * 0.1, density * fade * 0.95);
	}

	COLOR = col;
}
