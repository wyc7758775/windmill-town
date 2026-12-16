shader_type canvas_item;
// 高速动态模糊：从画面中心向外的径向模糊，中心（角色）保持清晰，
// 越靠边缘拖影越长，再压一点暗角，速度感集中在四周。
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.;
void fragment(){
	vec2 c = vec2(.5,.56);
	vec2 d = SCREEN_UV-c;
	float k = strength*smoothstep(.1,.62,length(d*vec2(1.25,1.)));
	vec3 acc = vec3(0.);
	for (int i = 0; i < 12; i++) {
		float t = float(i)/11.;
		acc += texture(screen,c+d*(1.-k*.075*t)).rgb;
	}
	vec3 col = acc/12.;
	col *= 1.-.22*strength*smoothstep(.35,.8,length(d));
	COLOR = vec4(col,1.);
}
