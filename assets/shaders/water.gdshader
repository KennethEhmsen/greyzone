shader_type spatial;
// Slow, murky river water: two scrolling noise normal maps, a dark green-brown
// body that lets a little of the bed through, and a bright sky reflection.

uniform vec4 deep_color : source_color = vec4(0.12, 0.16, 0.12, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.3, 0.33, 0.24, 1.0);
uniform sampler2D ripples : hint_normal;
uniform float flow_speed = 0.04;
uniform vec2 flow_dir = vec2(1.0, 0.15);
uniform float alpha = 0.88;

void fragment() {
	vec2 uv = UV;
	vec2 a = uv * 0.08 + flow_dir * TIME * flow_speed;
	vec2 b = uv * 0.13 - flow_dir.yx * TIME * flow_speed * 0.7;
	vec3 n1 = texture(ripples, a).rgb;
	vec3 n2 = texture(ripples, b).rgb;
	NORMAL_MAP = normalize(mix(n1, n2, 0.5));
	NORMAL_MAP_DEPTH = 0.6;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep_color.rgb, shallow_color.rgb, 0.35);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = mix(alpha, 1.0, fres);
}
