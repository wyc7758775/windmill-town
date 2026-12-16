extends SceneTree
# 单独渲染导入的部件：自动按包围盒取景，存 /tmp/wt_thumb_<名字>.png
# 用法：Godot --path . --resolution 900x900 --script tools/xmas/thumb.gd -- <场景.scn> <名字> [方位角]
func _aabb(n:Node, acc:Array) -> void:
	if n is VisualInstance3D and n.is_visible_in_tree():
		var b:AABB = n.global_transform*n.get_aabb()
		if b.size.length() > 0.: acc.append(b)
	for c in n.get_children(): _aabb(c,acc)
func _initialize():
	var a := OS.get_cmdline_user_args()
	var s:Node3D = load(a[0]).instantiate()
	root.add_child(s)
	await process_frame
	var boxes := []
	_aabb(s,boxes)
	var box:AABB = boxes[0]
	for b in boxes: box = box.merge(b)
	var yaw := float(a[2]) if a.size() > 2 else .5
	var c := box.get_center()
	var r := box.size.length()*.62
	var cam := Camera3D.new(); cam.fov = 40
	root.add_child(cam)
	cam.look_at_from_position(c+Vector3(sin(yaw),.35,cos(yaw))*r*1.6,c)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("8d97a6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("c8d0dc"); env.ambient_light_energy = .6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_energy = 1.4; sun.rotation = Vector3(-.8,.6,0); root.add_child(sun)
	for k in 12: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/wt_thumb_%s.png" % a[1])
	print("THUMB ",a[1]," box=",box)
	quit()
