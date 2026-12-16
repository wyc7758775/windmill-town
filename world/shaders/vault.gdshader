shader_type sky;
render_mode disable_fog;

// Lunar texture projected from NASA SVS CGI Moon Kit 4720.
// Credit: NASA/GSFC, Arizona State University (LRO/LROC).
uniform sampler2D disc : repeat_disable, filter_linear_mipmap;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool night = false;
uniform float haze = 0.0;
uniform float phase = 0.0;

float stars(vec3 ray) {
	// A three-dimensional cell hash avoids a seam along the azimuth.
	vec3 grid = ray * 126.0;
	vec3 h = fract(floor(grid) * vec3(.1031, .11369, .13787));
	h += dot(h, h.yzx + 19.19);
	float k = fract((h.x + h.y) * h.z);
	float d = length(fract(grid) - .5);
	return smoothstep(.84,1.,k) * (1.0-smoothstep(.015,.175,d));
}
void sky() {
	vec3 ray = EYEDIR;
	float h = smoothstep(-.035,.52,ray.y);
	vec3 sun_dir = normalize(vec3(-.52,.61,.47));
	float sun = max(0.,dot(ray,sun_dir));
	// 吉卜力式天空：天顶深钴蓝 → 中段天青 → 地平线一条发亮的暖白雾带。
	vec3 zenith = vec3(.03,.26,.72);
	vec3 middle = vec3(.2,.56,.93);
	vec3 horizon = vec3(.82,.93,.97);
	vec3 day = mix(horizon,middle,smoothstep(0.,.22,ray.y));
	day = mix(day,zenith,smoothstep(.2,.95,ray.y));
	day = mix(day,vec3(1.,.93,.8),(1.-smoothstep(0.,.09,abs(ray.y)))*.55);
	day = mix(vec3(.93,.9,.82),day,smoothstep(-.06,.0,ray.y));
	// 太阳一侧的天空更亮更暖，背光一侧更深，给画面明确的光向。
	day = mix(day,day*vec3(1.12,1.06,.95)+vec3(.06,.05,.02),pow(sun,3.)*.6);
	vec3 base = mix(day,vec3(.75,.82,.88),haze * .82);
	if (!night) {
		vec2 uv = ray.xz / (max(ray.y, .0)+.125) * .085;
		// 高空卷云：拉长的纹理，只在中高天空出现，很淡。
		float wisp = texture(grain, uv*vec2(.6,2.4)+vec2(TIME*.002,0.)).r*.7 + texture(grain, uv*3.2).r*.3;
		base = mix(base, vec3(1.,.99,.97), smoothstep(.6,.82,wisp)*smoothstep(.12,.4,ray.y)*.42*(1.-haze));
		base += vec3(1.,.9,.62) * (pow(sun,9.)*.22+pow(sun,64.)*.35) * (1.-haze*.7);
		base += vec3(1.,.98,.9) * smoothstep(.9991,.99945,sun);
	} else {
		base = mix(vec3(.114,.165,.268),vec3(.009,.018,.065),sqrt(h));
		vec3 moon = normalize(vec3(.222,.291,-1.));
		float alignment = dot(ray,moon);
		base += vec3(.81,.88,1.)*stars(ray)*smoothstep(.002,.18,ray.y)*(1.-.75*haze)*(1.-smoothstep(.996,.999,alignment));
		vec3 right = normalize(cross(moon,vec3(0.,1.,0.)));
		vec2 p = vec2(dot(ray,right),dot(ray,cross(right,moon)))/.039;
		float r = length(p);
		float aa = max(.005, fwidth(r)*.7);
		if (alignment > .9) {
			float d = length(p - vec2(.46,.1)*sin(phase));
			float halo = .042*exp(-.052*d*d)+.099*exp(-.51*d*d);
			base += vec3(.47,.71,1.)*halo*(.58+.42*cos(phase))*(1.+.52*haze);
			float z = sqrt(max(0.,1.-dot(p,p)));
			float mu = dot(vec3(p,z),vec3(vec2(.978,.209)*sin(phase),cos(phase)));
			float albedo = texture(disc,.5+.496*vec2(p.x,-p.y)).r;
			float tone = clamp(pow(albedo*1.245,1.1),.26,1.06);
			float light = pow(max(0.,mu),.23)*smoothstep(-.012,.05,mu);
			// The unlit hemisphere never masks the background.
			base += vec3(.92,.951,1.)*tone*light*(.78+.22*smoothstep(.0,.52,z))*(1.-smoothstep(1.-aa,1.+aa,r));
		}
	}
	COLOR = base;
}
