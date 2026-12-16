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
	// 旧版的饱和天蓝：地平线淡青、天顶深蓝，地平线以下偏暖。
	vec3 day = mix(vec3(.76,.955,1.),vec3(.02,.337,.839),pow(h,.62));
	day = mix(vec3(.98,.9,.78),day,smoothstep(-.06,.02,ray.y));
	vec3 base = mix(day,vec3(.75,.82,.88),haze * .82);
	if (!night) {
		vec2 uv = ray.xz / (max(ray.y, .0)+.125) * .085;
		float cloud = texture(grain, uv).r * .76 + texture(grain, uv*3.2).r * .24;
		base = mix(base, vec3(1.,.991,.959), smoothstep(.56,.76,cloud)*smoothstep(-.03,.19,ray.y)*.7);
		float sun = max(0.,dot(ray,normalize(vec3(-.52,.61,.47))));
		base += vec3(1.,.95,.68) * (pow(sun,22.)*.27+smoothstep(.9991,.99945,sun));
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
