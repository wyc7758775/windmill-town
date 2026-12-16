class_name Grade
extends RefCounted
# 暮雪星愿的画面参数：灯光、色调映射、辉光、雾和全屏后期，一处配置，小镇与对比工具共用。

static func post(camera:Camera3D, metres_per_unit:float) -> MeshInstance3D:
	var quad := MeshInstance3D.new()
	quad.name = "Grade"
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2,2)
	quad.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/shaders/grade.gdshader")
	var noise := NoiseTexture2D.new()
	noise.width = 256; noise.height = 256; noise.seamless = true
	var fnl := FastNoiseLite.new(); fnl.frequency = .02; fnl.fractal_octaves = 4
	noise.noise = fnl
	mat.set_shader_parameter("wind_map",noise)
	mat.set_shader_parameter("metres_per_unit",metres_per_unit)
	mat.render_priority = 127
	quad.material_override = mat
	quad.extra_cull_margin = 16384.
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(quad)
	quad.position = Vector3(0,0,-.5)
	return quad

# 原版灯光：主光 3.5、半球 0.9、冷侧补 0.28、暖正面补 0.49（Three 的强度 ÷π 换算成 Godot 能量）
static func lights(parent:Node) -> Array[DirectionalLight3D]:
	var out: Array[DirectionalLight3D] = []
	for spec in [[Vector3(12,8,-16),Color("749ad9"),.28],[Vector3(-12,6,18),Color("ffe4ca"),.49]]:
		var l := DirectionalLight3D.new()
		l.name = "Fill"
		l.basis = Basis.looking_at(-(spec[0] as Vector3).normalized(),Vector3.UP)
		l.light_color = spec[1]
		l.light_energy = float(spec[2])/PI
		l.shadow_enabled = false
		l.light_specular = 0.
		parent.add_child(l)
		out.append(l)
	return out

static func environment(env:Environment, metres_per_unit:float) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .94
	env.tonemap_white = 6.
	env.glow_enabled = true
	env.glow_hdr_threshold = .881
	env.glow_intensity = .22
	env.glow_strength = .8
	env.glow_bloom = .0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# 半球光：天顶 #adcdf4、地面 #eec5ac 的平均，强度 0.9/π，再加 0.38 的环境反射
	env.ambient_light_color = Color("cdc8d0")
	env.ambient_light_energy = .9/PI+.12
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("d9aeb1")
	env.fog_depth_begin = 64./metres_per_unit
	env.fog_depth_end = 290./metres_per_unit
	env.fog_depth_curve = 1.
	env.fog_sky_affect = 0.
	env.fog_density = 1.
	env.fog_sun_scatter = 0.
	env.fog_aerial_perspective = 0.
	env.volumetric_fog_enabled = false
	env.ssao_enabled = true
	env.ssao_radius = .5/metres_per_unit
	env.ssao_intensity = 1.4
	env.adjustment_enabled = false

static func sun(light:DirectionalLight3D) -> void:
	light.basis = Basis.looking_at(-Vector3(-.39,.216,-1.).normalized(),Vector3.UP)
	light.light_color = Color("ffc382")
	light.light_energy = 3.5/PI
	light.shadow_enabled = true
	light.light_specular = .5
