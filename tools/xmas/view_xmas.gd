extends SceneTree
# 用暮雪星愿的开场镜头渲染导入的场景，截图到 /tmp/wt_xmas_view.png，用来和原版对比。
# 用法：Godot --path . --resolution 1600x920 --script tools/xmas/view_xmas.gd -- <场景.scn> [meta.json]
func _initialize():
	var args := OS.get_cmdline_user_args()
	var scene:Node3D = load(args[0]).instantiate()
	root.add_child(scene)
	var meta:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	var c:Dictionary = meta.camera
	var m:Array = c.matrix
	var cam := Camera3D.new()
	cam.transform = Transform3D(Basis(Vector3(m[0],m[1],m[2]),Vector3(m[4],m[5],m[6]),Vector3(m[8],m[9],m[10])),Vector3(m[12],m[13],m[14]))
	cam.fov = c.fov
	cam.near = .07
	cam.far = 420.
	root.add_child(cam)
	cam.current = true
	var env := Environment.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://world/shaders/alpenglow.gdshader")
	sky_mat.set_shader_parameter("atlas",load("res://assets/textures/alpenglow.png"))
	var sky := Sky.new(); sky.sky_material = sky_mat
	env.sky = sky; env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a7b2c9"); env.ambient_light_energy = .5
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("b7a9b4"); env.fog_depth_begin = 18.; env.fog_depth_end = 110.; env.fog_sun_scatter = .55
	env.glow_enabled = true
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.basis = Basis.looking_at(-Vector3(-.39,.216,-1.).normalized(),Vector3.UP)
	sun.light_color = Color("ffc68f"); sun.light_energy = 1.75; sun.shadow_enabled = true
	root.add_child(sun)
	for k in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/wt_xmas_view.png")
	print("VIEW saved")
	quit()
