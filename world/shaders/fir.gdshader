shader_type spatial;
// 暮雪星愿的云杉材质（hh + wk）：针叶图集镂空、枝梢随风轻摆、
// 每棵树枝条长短与积雪随位置起伏；逆光时针叶边缘透出暖光，雪面带一点暖色反弹。
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D branches : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 sun_dir = vec3(-.39, .18, -1.);
uniform float bounce = .287;
uniform bool frost = true;
// 直接导入的暮雪星愿网格沿用 Three.js 的 UV（v 轴朝上），需要翻转
uniform bool flip_v = false;
uniform float tint_mix = 0.;
uniform vec3 tint : source_color = vec3(1.);

varying float bend;

void vertex() {
	bend = CUSTOM0.x;
	vec3 pivot = MODEL_MATRIX[3].xyz;
	float phase = dot(pivot.xz, vec2(.91, 1.3));
	float load = sin(phase + VERTEX.y * 7. + dot(VERTEX.xz, vec2(2.1, 3.7)));
	VERTEX.xz *= 1. + .17 * load;
	VERTEX.y += .058 * bend * load;
	float drift = dot(pivot.xz, vec2(.31, .59)) + VERTEX.y * .71;
	float gust = sin(TIME * .78 + drift) + .48 * sin(TIME * 1.93 + drift * .57);
	float sway = bend * (.006 * gust + .0014 * sin(VERTEX.x * 8. + TIME * 3.35 + drift));
	VERTEX += vec3(sway, sway * .62, sway * .4);
}

void fragment() {
	vec2 uv = UV;
	if (flip_v) uv.y = 1. - uv.y;
	// 非冬季不用带雪的那排图块
	if (!frost && uv.y >= .5) uv.y -= .5;
	vec4 tex = texture(branches, uv);
	// 贴近镜头的枝叶按抖动图案淡出，避免镜头钻进树里一片绿
	float near = smoothstep(.6, 2.2, length(VERTEX));
	float dither = fract(dot(floor(FRAGCOORD.xy), vec2(.5, .25)) + .125 * mod(floor(FRAGCOORD.y), 2.));
	if (near < dither) discard;
	vec3 albedo = tex.rgb * COLOR.rgb;
	albedo = mix(albedo, albedo * tint, tint_mix);
	ALBEDO = albedo;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = .36;
	float frosty = smoothstep(.12, .53, albedo.b);
	vec3 sunlight = normalize((VIEW_MATRIX * vec4(normalize(sun_dir), 0.)).xyz);
	float transmission = pow(max(0., dot(-VIEW, sunlight)), 9.);
	float fringe = 1. - smoothstep(.49, .97, tex.a);
	EMISSION = albedo * vec3(.94, 1., .94) * bounce * (.63 + frosty * .38)
		+ vec3(.066, .052, .016) * fringe * transmission
		+ vec3(.34, .229, .123) * frosty * transmission * (.24 + .76 * fringe)
		+ vec3(1., .71, .28) * transmission * (.008 + albedo.g * .31) * (1. - frosty * .55);
}
