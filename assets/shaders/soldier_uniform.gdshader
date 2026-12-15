shader_type spatial;
// Blake's blue shirt dyed to an olive field shirt, so the enemies read as
// soldiers rather than hikers. Everything that isn't clearly blue (skin,
// hair, trousers, boots) keeps its original colour.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform vec3 shirt_color : source_color = vec3(0.30, 0.33, 0.21);
uniform vec3 trouser_tint : source_color = vec3(0.72, 0.74, 0.58);

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	// Pick the colours out in (roughly) sRGB, where the thresholds were set;
	// the texture arrives linear.
	vec3 s = sqrt(c);
	float lum = dot(s, vec3(0.3, 0.59, 0.11));
	float blue = smoothstep(0.02, 0.10, s.b - max(s.r, s.g * 0.92));
	// The khaki trousers: yellow-brown and fairly bright, unlike skin.
	float khaki = smoothstep(0.05, 0.15, s.g - s.b) * smoothstep(0.30, 0.45, lum) * (1.0 - smoothstep(0.10, 0.22, s.r - s.g));
	vec3 col = mix(c, shirt_color * (0.35 + lum * 1.3), blue);
	col = mix(col, c * trouser_tint, khaki * 0.8);
	ALBEDO = col;
	vec3 orm = texture(orm_tex, UV).rgb;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
}
