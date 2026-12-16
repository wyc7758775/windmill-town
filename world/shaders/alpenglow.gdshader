shader_type sky;
render_mode disable_fog;
// 暮雪星愿的远景（KM 天球）：一张 102° 的写实夕照雪山全景贴在南向正面，
// 两侧用同一张图的右半段镜像接成对面山脉，上方接深蓝天顶；
// 再叠太阳光晕、慢移的高空薄纱和星点。dusk/sundown 控制蓝调时刻与入夜。
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float dusk = 0.;
uniform float sundown = 0.;
uniform float lit = 0.;
uniform vec3 sun_dir = vec3(-.39, .216, -1.);

float rnd(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * .1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 sun = normalize(sun_dir);
	float h = asin(clamp(d.y, -1., 1.));
	float theta = atan(d.x, -d.z);
	float m = length(d - sun);
	float time = TIME;
	vec2 uv = vec2((theta + .372) / 1.78 + .196, (h - .063) / .704);
	float room = smoothstep(0., .075, uv.x) * (1. - smoothstep(.94, 1., uv.x));
	// 其余方向按贴图原生比例（横竖每弧度像素相同）用右半段雪山来回镜像平铺，
	// 不做横向拉伸；和窗口宽高比无关，因为取样只依赖视线角度。
	float around = uv.x < 0. ? uv.x + 6.283185 / 1.78 : uv.x;
	float swing = abs(mod(around - 1. + .5, 1.) - .5);
	// 远山隔着几十公里的雪雾，不该像照片一样锐利：取较低一级 mip 让轮廓虚一些
	float soft = 1.6 * (1. - smoothstep(.05, .45, uv.y));
	vec3 side = textureLod(atlas, vec2(1. - swing, 1. - clamp(uv.y + .015, 0., 1.)), soft).rgb;
	vec3 scene = mix(side, textureLod(atlas, vec2(clamp(uv.x, 0., 1.), 1. - clamp(uv.y, 0., 1.)), soft).rgb, room);
	vec3 high = vec3(.051, .162, .311);
	vec3 col = mix(scene, high, smoothstep(.73, 1.03, uv.y));
	col = mix(vec3(.334, .275, .286), col, smoothstep(-.05, .11, h));
	float warm = smoothstep(.42, .95, col.r);
	col *= .88 + .46 * warm;
	col += vec3(.61, .275, .072) * exp(-m * 8.);
	// 雪雾：地平线附近叠一层带暖意的灰紫雾，越低越浓，远山只剩剪影层次
	vec3 mist = mix(vec3(.62, .55, .58), vec3(.86, .66, .52), exp(-m * 2.2));
	col = mix(col, mist, .7 * (1. - smoothstep(-.02, .34, h)));
	// 整体压暗，留出暮色氛围，不让天空比雪地还亮
	col *= .78;
	float blue_hour = clamp(.16 + .54 * dusk + .07 * lit, 0., 1.);
	float sun_k = 1. - smoothstep(.24, .78, blue_hour);
	float zenith = smoothstep(.16, .78, h);
	col *= mix(vec3(1.), mix(vec3(.61, .58, .89), vec3(.19, .34, .67), zenith), blue_hour);
	float afterglow = 1. - smoothstep(.09, .81, m);
	col *= mix(vec3(1.), mix(vec3(.333, .62, .768), vec3(.68, .61, .586), afterglow), sundown * .89);
	col += vec3(.056, .016, .007) * sundown * afterglow;
	vec3 twilight = mix(vec3(.215, .257, .39), vec3(.043, .132, .197), smoothstep(.086, .46, h));
	col = mix(col, twilight, sundown * (.21 + .13 * smoothstep(.31, .6, h)) * (1. - .87 * afterglow));
	vec2 v = d.xz / max(.13, h + .04);
	float w = sin(v.x * 6.31 + .018 * time + 1.38 * cos(v.y * 5.43 - .023 * time));
	float strands = sin(17. * v.y + 5. * v.x + .043 * time + w * 2.7);
	col += vec3(.037, .023, .013) * max(0., strands) * max(0., w) * smoothstep(.28, .82, h);
	vec2 st = vec2(theta, h) * 149.;
	float seed = rnd(floor(st));
	float dust = exp(-length(fract(st) - .5) * 14.);
	col += vec3(.92, .89, 1.) * step(.931, seed) * dust * (.84 + .15 * sin(2.7 * time + seed * 36.))
		* smoothstep(.18, .48, h) * (.29 + .92 * blue_hour);
	col += vec3(1., .51, .16) * sun_k * (2.4 * exp(-m * 32.) + 11. * (1. - smoothstep(.011, .014, m)));
	COLOR = max(col, vec3(0.));
}
