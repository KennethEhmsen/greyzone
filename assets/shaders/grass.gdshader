shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_disabled;
// Meadow grass blades for GrassField. Each instance is a clump of blades;
// UV.y is 0 at the root and 1 at the tip. INSTANCE_CUSTOM.x is how dry the
// ground under it is (0 green, 1 straw), .y a random 0..1 per clump.
// Blades bend in gusts of wind that roll across the field, shrink away with
// distance (so the field ends softly, not at a hard line) and let sunlight
// shine through from behind.

uniform vec3 root_color : source_color = vec3(0.10, 0.15, 0.04);
uniform vec3 tip_green : source_color = vec3(0.40, 0.53, 0.17);
uniform vec3 tip_dry : source_color = vec3(0.72, 0.64, 0.36);
uniform vec3 tip_fresh : source_color = vec3(0.36, 0.52, 0.16);
uniform float wind_strength = 0.22;
uniform float wind_speed = 1.3;
uniform vec2 wind_direction = vec2(0.8, 0.6);
uniform float fade_start = 26.0;
uniform float fade_end = 40.0;

varying float v_height;
varying vec3 v_tip;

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

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	v_height = h;

	// Shrink clumps toward nothing between fade_start and fade_end metres.
	float dist = length(origin - CAMERA_POSITION_WORLD);
	float shrink = 1.0 - smoothstep(fade_start, fade_end, dist);
	VERTEX.y *= shrink;

	// Gusts: big slow noise that rolls along the wind, plus a quick flutter.
	vec2 wdir = normalize(wind_direction);
	vec2 gp = world.xz * 0.06 - wdir * TIME * wind_speed * 0.35;
	float gust = vnoise(gp) * 0.8 + 0.2;
	float flutter = sin(TIME * 4.0 + world.x * 1.7 + world.z * 1.3 + INSTANCE_CUSTOM.y * 6.28) * 0.15;
	float bend = (gust + flutter) * wind_strength * h * h;
	vec3 push = vec3(wdir.x, 0.0, wdir.y) * bend;
	// Push is in world space; turn it into the clump's own space (clumps are only
	// turned and evenly scaled, so the transpose over scale squared undoes it).
	mat3 m = mat3(MODEL_MATRIX);
	VERTEX += (transpose(m) * push) / dot(m[0], m[0]) * shrink;
	VERTEX.y -= bend * 0.3 * h;

	float dry = INSTANCE_CUSTOM.x;
	vec3 tip = mix(mix(tip_fresh, tip_green, INSTANCE_CUSTOM.y), tip_dry, dry);
	v_tip = tip * (0.85 + gust * 0.25);
	// Blades face up-ish so they light like the ground under them, not like flat cards.
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.6));
}

void fragment() {
	vec3 col = mix(root_color, v_tip, smoothstep(0.0, 0.9, v_height));
	ALBEDO = col;
	ROUGHNESS = 0.85;
	BACKLIGHT = col * 0.6 * v_height;
	AO = mix(0.35, 1.0, v_height);
	AO_LIGHT_AFFECT = 0.4;
}
