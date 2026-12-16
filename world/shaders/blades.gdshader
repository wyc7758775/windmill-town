shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// 草叶和麦穗：顶点色自带根暗梢亮，UV.x 是摆动权重，风从同一方向成片吹过。
uniform float breeze = .18;
uniform vec3 tint : source_color = vec3(1.);
void vertex(){
	vec3 w = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float s = UV.x;
	float gust = .42+.58*sin(TIME*2.4+w.z*1.5+w.x*.85);
	VERTEX.x += s*s*(.06+breeze*gust);
	VERTEX.z += s*s*breeze*.35*sin(TIME*1.7+w.x*1.1);
	NORMAL = vec3(0.,1.,0.);
}
void fragment(){
	ALBEDO = COLOR.rgb*tint;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
