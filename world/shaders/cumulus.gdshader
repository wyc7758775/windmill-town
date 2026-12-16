shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
// 唯美积云：迎光面暖白、背光面和云底偏蓝灰，边缘一圈亮边；
// INSTANCE_CUSTOM.xy 是这朵云的底和顶，越靠云底越暗越蓝。
uniform vec3 sun_dir = vec3(-.52,.61,.47);
uniform vec3 lit : source_color = vec3(1.,.985,.95);
uniform vec3 shade : source_color = vec3(.74,.8,.93);
uniform float dim = 1.;
varying vec3 world;
varying vec3 wn;
varying vec2 span;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn = normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);
	span = INSTANCE_CUSTOM.xy;
}
void fragment(){
	vec3 n = normalize(wn);
	float light = clamp(dot(n,normalize(sun_dir))*.5+.5,0.,1.);
	float vert = smoothstep(span.x,span.y,world.y);
	float k = clamp(light*.62+vert*.55-.08,0.,1.);
	k = smoothstep(.05,.95,k);
	vec3 v = normalize(CAMERA_POSITION_WORLD-world);
	float rim = pow(1.-clamp(dot(n,v),0.,1.),3.);
	vec3 c = mix(shade,lit,k)+vec3(1.,.95,.85)*rim*.22*light;
	ALBEDO = c*dim;
}
