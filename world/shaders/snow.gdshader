shader_type spatial;
// 写实雪面：暖白底色，背光坡偏冷蓝，细碎的晶粒在逆光里闪；坡顶受光一侧略带暖金。
render_mode diffuse_lambert_wrap, specular_disabled;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(-.39, .216, -1.);
varying vec3 world;
varying vec3 wnormal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.)).xyz);
}

void fragment() {
	float g = texture(grain, world.xz * .07).r;
	float f = texture(grain, world.xz * .9).g;
	vec3 warm = vec3(.96, .94, .93);
	vec3 cool = vec3(.80, .85, .93);
	float facing = dot(wnormal, normalize(sun_dir));
	vec3 base = mix(cool, warm, smoothstep(-.25, .45, facing));
	base *= .94 + .08 * g + .04 * f;
	ALBEDO = base;
	ROUGHNESS = .9;
	vec3 sunv = normalize((VIEW_MATRIX * vec4(normalize(sun_dir), 0.)).xyz);
	float sparkle = pow(max(0., dot(reflect(-VIEW, NORMAL), sunv)), 59.) * step(.82, f);
	EMISSION = vec3(1., .83, .61) * sparkle * 1.6 + vec3(.093, .061, .031) * pow(1. - max(0., dot(VIEW, NORMAL)), 4.);
}
