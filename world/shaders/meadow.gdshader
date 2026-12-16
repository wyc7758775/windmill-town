shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D paths : repeat_disable, filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 grass : source_color;
uniform vec3 track : source_color;
uniform bool winter = false;
varying vec2 point;
varying float edge;
void vertex(){
	point = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
	float x = max(-4.4,point.x);
	float river = length(point-vec2(x,-14.65+.49*sin(.29*x)))-2.88;
	float lake = 26.*(length((point-vec2(10.7,-54.))/vec2(32.,26.))-1.);
	lake = max(lake,3.4-length(point-vec2(0.,-53.)));
	lake = max(lake,4.5-length(point-vec2(24.,-60.)));
	lake = max(lake,2.7-length(point-vec2(16.,-43.)));
	edge = min(lake,river);
	float outer = smoothstep(.0,9.,max(abs(point.x)-49.,max(point.y-35.,-point.y-24.)));
	VERTEX.y = -1.18*smoothstep(.0,1.,-edge) + outer*smoothstep(.0,.82,edge)*(.46+.24*sin(.64*point.x)*cos(.75*point.y));
}
void fragment(){
	vec3 grain_sample = texture(grain,point/15.).rgb-.5;
	float brush = texture(grain,point/5.).g-.5;
	vec2 uv = (point+vec2(64.,48.)+vec2(grain_sample.g,brush)*.13)/vec2(128.,96.);
	float road = texture(paths,uv).r;
	vec3 turf = grass*(1.+.15*grain_sample.r+.12*grain_sample.g+.1*brush);
	vec3 dirt = track*(1.+.084*grain_sample.r+.16*brush+.12*grain_sample.g);
	vec3 base = mix(turf,dirt,smoothstep(.03,.94,road));
	float ripple = sin(point.x*4.6+sin(point.y*4.1+TIME*.8))*sin(point.y*4.1+sin(point.x*5.+TIME));
	vec3 deep = vec3(.071,.282,.352);
	vec3 bed = mix(deep,vec3(.245,.598,.61),smoothstep(-3.4,0.,edge+grain_sample.r));
	bed += vec3(.12,.17,.16)*smoothstep(.54,1.,ripple)*(.67+grain_sample.r);
	vec3 shore = winter ? vec3(.73,.854,.897) : vec3(.79,.708,.53);
	vec3 bank = mix(bed,shore,smoothstep(-.58,.07,edge));
	ALBEDO = mix(bank,base,smoothstep(-.04,.32,edge+.18*grain_sample.g));
	ROUGHNESS = .94;
}
