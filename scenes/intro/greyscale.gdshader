shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
void fragment() {
	vec3 rgb = texture(screen_tex, SCREEN_UV).rgb;
	float luminance = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(vec3(luminance), 1.0);
}
