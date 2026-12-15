shader_type canvas_item;
// Colour-blind filter (daltonisation): works out what a viewer with the
// chosen colour deficiency loses and moves that difference into colours
// they can tell apart. mode 1 protanopia, 2 deuteranopia, 3 tritanopia.

uniform int mode = 0;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

const mat3 RGB_TO_LMS = mat3(
	vec3(17.8824, 3.45565, 0.0299566),
	vec3(43.5161, 27.1554, 0.184309),
	vec3(4.11935, 3.86714, 1.46709));
const mat3 LMS_TO_RGB = mat3(
	vec3(0.0809444479, -0.0102485335, -0.000365296938),
	vec3(-0.130504409, 0.0540193266, -0.00412161469),
	vec3(0.116721066, -0.113614708, 0.693511405));

void fragment() {
	vec3 c = texture(screen_texture, SCREEN_UV).rgb;
	vec3 lms = RGB_TO_LMS * c;
	vec3 s = lms;
	if (mode == 1) {
		s = vec3(2.02344 * lms.y - 2.52581 * lms.z, lms.y, lms.z);
	} else if (mode == 2) {
		s = vec3(lms.x, 0.494207 * lms.x + 1.24827 * lms.z, lms.z);
	} else if (mode == 3) {
		s = vec3(lms.x, lms.y, -0.395913 * lms.x + 0.801109 * lms.y);
	}
	vec3 sim = LMS_TO_RGB * s;
	vec3 err = c - sim;
	vec3 shift = vec3(0.0, 0.7 * err.r + err.g, 0.7 * err.r + err.b);
	COLOR = vec4(clamp(c + shift, 0.0, 1.0), 1.0);
}
