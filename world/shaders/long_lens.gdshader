shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Only enabled for wide outdoor shots. Keep the plane of the path sharp.
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float strength = 0.0;
void fragment() {
	float far_band = 1.0 - smoothstep(0.0, 0.34, SCREEN_UV.y);
	float near_band = smoothstep(0.77, 1.0, SCREEN_UV.y);
	float level = strength * (2.28 * far_band + 1.64 * near_band);
	COLOR = vec4(textureLod(scene, SCREEN_UV, level).rgb, 1.0);
}
