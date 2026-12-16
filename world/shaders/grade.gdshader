shader_type spatial;
// 暮雪星愿的后期（xB 合成 pass）移植：景深、沿视线积分的高度雾（冷暗空气 + 太阳方向的 mie 暖光）、
// 屋后低洼处的冷雾带、贴地雪雾、暗部去饱和与冷暖分离、暗角、胶片颗粒。
// 在色调映射之前运行（与原版相同），全屏四边形挂在相机前。
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D wind_map : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(-.39, .216, -1.);
uniform vec3 haze = vec3(.694, .423, .44);
uniform float dusk = 0.;
uniform float focus = 3.;
uniform float aperture = .0026;
// 世界单位换算成米（原版参数都是米）
uniform float metres_per_unit = 1.;
uniform float ground_y = 0.;
uniform float mist = 1.;
uniform float strength = 1.;
// 低洼雾带强度：原版开场在山谷里取 1；小镇是平地，雾带会铺满全镇，调低
uniform float bank = 1.;
uniform float near_blur = 1.;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2., 1., 1.);
}

float hash(vec2 q) { return fract(52.982 * fract(dot(q, vec2(.06711056, .00583715)))); }

vec3 view_at(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2. - 1., d, 1.);
	return v.xyz / v.w;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dd = uv - .5;
	float raw = texture(depth_tex, uv).r;
	bool sky = raw <= 1e-6;
	vec3 rel = view_at(uv, INV_PROJECTION_MATRIX);
	float z = sky ? 420. : -rel.z * metres_per_unit;
	float noise = hash(FRAGCOORD.xy);
	vec3 dir = normalize((INV_VIEW_MATRIX * vec4(rel, 0.)).xyz);
	vec3 origin = INV_VIEW_MATRIX[3].xyz * metres_per_unit;
	origin.y -= ground_y * metres_per_unit;
	float dist = sky ? 210. : min(length(rel) * metres_per_unit, 210.);
	vec3 world = origin + dir * dist;
	float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;

	// 景深：对焦距离外按距离虚化（远山因此不再像照片一样锐利）
	vec3 c = texture(screen_tex, uv).rgb;
	// near_blur=1 时焦点前方也虚化（原版第一人称）；跟随视角只虚化焦点后方
	float r = min(.018, aperture * max(1. - focus / z, near_blur * (focus / z - 1.)));
	if (r > .00042) {
		float total = 1.;
		vec2 arm = vec2(cos(6.28 * noise), sin(6.28 * noise));
		for (int i = 0; i < 14; i++) {
			arm = mat2(vec2(-.73737, .67549), vec2(-.67549, -.73737)) * arm;
			float k = sqrt((float(i) + .6) / 14.);
			vec2 p = uv + arm * vec2(1. / aspect, 1.) * r * k;
			vec3 s = texture(screen_tex, p).rgb;
			float pz = -view_at(p, INV_PROJECTION_MATRIX).z * metres_per_unit;
			if (texture(depth_tex, p).r <= 1e-6) pz = 420.;
			float w = mix(.065, 1., smoothstep(.7, 1., pz / min(z, focus))) * (1. + min(.82, s.r * .39));
			// 前景物体的像素不往背景里渗，避免轮廓出现细线
			w *= smoothstep(.35, .8, pz / z);
			c += s * w;
			total += w;
		}
		c /= total;
	}
	vec3 graded = c;
	if (!sky) {
		float falloff = .19;
		float x = dir.y * dist * falloff;
		float integral = abs(x) < .001 ? 1. : (1. - exp(-x)) / x;
		vec3 pm = origin + dir * dist * .55;
		float wisps = .81 + .145 * sin(pm.x * .27 + pm.z * .21 + TIME * .116 + sin(pm.z * .51)) + .08 * sin(pm.x * .77 - TIME * .21);
		float tau = dist * (.00142 + .0135 * exp(-max(-2., origin.y) * falloff) * integral * wisps);
		float mie = pow(max(dot(dir, normalize(sun_dir)), 0.), 13.);
		vec3 shaded = mix(vec3(.219, .265, .383), vec3(.112, .171, .25), dusk);
		vec3 air = mix(shaded, haze * .79, smoothstep(0., .79, mie));
		float shaft = .62;
		float bank_w = bank * smoothstep(19., 67., dist) * (1. - smoothstep(7.5, 25., world.y));
		tau += bank_w * (.194 + .134 * dusk) * wisps;
		air = mix(air, mix(vec3(.304, .255, .286), vec3(.267, .207, .235), dusk), bank_w * .67);
		float trans = exp(-max(tau, 0.));
		air *= .54 + shaft * .68;
		air = mix(air, vec3(.097, .119, .175), smoothstep(40., 97., dist) * .32);
		graded = mix(graded, air, clamp(1. - trans, 0., .95));
		graded += vec3(.582, .257, .089) * shaft * (.033 + .64 * mie) * (1. - exp(-.056 * dist)) * (1. - .81 * dusk);
		// 贴地雪雾：沿视线在 -0.74~4.26 米的薄层里取样风场噪声
		float lo = 0., hi = min(dist, 62.);
		if (abs(dir.y) > .0001) {
			float a = (-.74 - origin.y) / dir.y, b = (4.26 - origin.y) / dir.y;
			lo = clamp(min(a, b), 0., hi);
			hi = clamp(max(a, b), lo, hi);
		}
		float eddy = 0.;
		if (hi - lo > .22) {
			float stride = (hi - lo) / 5.;
			float total = 0.;
			for (int i = 0; i < 5; i++) {
				float t = lo + (float(i) + noise) * stride;
				vec3 p = origin + dir * t;
				vec2 q = p.xz + vec2(-.156, .052) * TIME;
				float ta = texture(wind_map, q * vec2(.015, .029) + vec2(.371, .125) + p.y * vec2(.0082, .052)).r;
				float tb = texture(wind_map, vec2(q.x + .28 * q.y, q.y - .11 * q.x) * vec2(.026, .046) + vec2(-.003 * TIME, .051 * p.y) + ta * .031).r;
				float density = smoothstep(.283, .82, .67 * ta + .33 * tb);
				float silva = p.y - .31 - 1.46 * tb;
				total += density * .036 * exp(-.57 * silva * silva) * smoothstep(2., 8., t);
			}
			eddy = min(.81, stride * total) * mist;
		}
		vec3 fog_light = mix(vec3(.387, .417, .501), vec3(.627, .374, .233), mie * .67);
		fog_light *= (.655 + .561 * shaft) * (.949 - .193 * dusk);
		graded = mix(graded, fog_light, (1. - exp(-eddy)) * .935);
	}
	// 雪与暖光保留一点银盐感：暗部去饱和，亮部偏暖、暗部偏冷
	float y = dot(graded, vec3(.2126, .7152, .0722));
	graded = mix(vec3(y), graded, mix(.81, 1.029, smoothstep(.007, .16, y)));
	graded *= mix(vec3(.978, .997, 1.04), vec3(1.034, 1.011, .985), smoothstep(.12, .65, graded.r));
	graded *= 1. - .284 * smoothstep(.049, .52, dot(dd, dd));
	graded = max(vec3(0.), graded * .98 + vec3(.001, .0016, .0021));
	float grain = hash(FRAGCOORD.xy + fract(TIME * 3.12) * 129.) - .5;
	graded += grain * min(.006, .021 * sqrt(max(0., y)));
	ALBEDO = mix(c, graded, strength);
}
