shader_type spatial;
render_mode diffuse_lambert,specular_disabled,blend_mix,depth_draw_never;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool winter = false;
uniform bool night = false;
varying vec2 point;
void vertex(){
	point = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment(){
	float t = winter ? 0. : TIME*.29;
	vec2 shift = vec2(t*.036,-t*.023);
	vec3 n = texture(grain,point/13.+shift).rgb;
	vec2 chop = texture(grain,point/4.8-shift*1.6).rg;
	vec2 waves = vec2(sin(point.y*7.+t*5.1+n.x*19.),cos(point.x*3.+point.y*5.5+t*3.1+chop.x*12.));
	vec2 slope = ((vec2(n.x,chop.x)-.5)*.29+waves*.039)*(winter?.19:1.);
	vec3 up = normalize(vec3(slope.x,1.,slope.y));
	NORMAL = normalize((VIEW_MATRIX*vec4(up,0.)).xyz);
	float fresnel = pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.5);
	vec3 reflection = reflect(-(INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz,up);
	vec3 light = night ? normalize(vec3(.222,.291,-1.)) : normalize(vec3(-.52,.61,.47));
	float glint = pow(max(0.,dot(reflection,light)),135.);
	float veins = winter ? n.b : smoothstep(1.88,2.,waves.x+waves.y)*.24;
	vec3 water = winter ? vec3(.48,.82,.875) : vec3(.15,.68,.716);
	ALBEDO = mix(water,vec3(.969,1.,1.),clamp(veins+.37*fresnel,0.,1.));
	ROUGHNESS = winter?.18:.23;
	SPECULAR = 0.;
	EMISSION = (vec3(.48,.78,.99)*fresnel*.54 + vec3(.97,.94,.85)*glint)*(night?.25:.85);
	ALPHA = clamp((winter?.36:.24)+.11*n.r+.6*fresnel+.69*veins+.35*glint,0.,.97);
}
