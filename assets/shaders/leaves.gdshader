shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Leaf cards for the broadleaf trees (TreeBuilder). The card normals point
// out from the middle of the crown, so the whole crown shades like one soft
// ball of leaves instead of a pile of flat cards. COLOR.r is how far out on a
// branch the vertex is (0 at the trunk, 1 at the tips): the tips move most in
// the wind. Each tree gets a slightly different green from its position.

uniform sampler2D leaf_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint_a : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 tint_b : source_color = vec3(1.15, 1.08, 0.78);
uniform float alpha_cut = 0.5;
uniform float wind_strength = 0.12;
uniform float wind_speed = 1.1;
uniform vec2 wind_direction = vec2(0.8, 0.6);

varying vec3 v_tint;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float seed = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	v_tint = mix(tint_a, tint_b, seed * 0.7);
	float flex = COLOR.r;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wind_speed + seed * 6.28;
	float sway = sin(t * 0.7 + world.x * 0.05) * 0.6 + sin(t * 1.9 + world.z * 0.3) * 0.25;
	float rustle = sin(t * 6.0 + world.x * 2.1 + world.y * 1.7) * 0.06;
	vec2 wdir = normalize(wind_direction);
	vec3 push = vec3(wdir.x, 0.0, wdir.y) * (sway * wind_strength * flex) + vec3(rustle) * flex;
	mat3 m = mat3(MODEL_MATRIX);
	VERTEX += (transpose(m) * push) / dot(m[0], m[0]);
}

void fragment() {
	vec4 tex = texture(leaf_texture, UV);
	if (tex.a < alpha_cut) {
		discard;
	}
	ALBEDO = tex.rgb * v_tint;
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = tex.rgb * 0.45;
	AO = 0.9;
}
