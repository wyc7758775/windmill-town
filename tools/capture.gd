extends SceneTree
# 画面截图：加载小镇，在几个机位截图到 /tmp/wt_*.png，用于和旧版画面对比。
# 用法（需要窗口渲染，不能 headless）：
#   Godot --path . --resolution 1600x1000 --script $PWD/tools/capture.gd
const SHOTS := [
	["street", Vector2(0, 14), 0.0, "winter"],
	["square", Vector2(-6, 4), 0.6, "winter"],
	["meadow", Vector2(9, 20), -0.8, "winter"],
	["autumn", Vector2(0, 10), 0.3, "winter"],
	["vista", Vector2(10, -6), 3.14, "winter"],
	["north", Vector2(4, 30), 0.0, "winter"],
]
var town:Node
func _initialize():
	await process_frame
	town=load("res://scenes/town.tscn").instantiate()
	root.add_child(town)
	for k in 20:await process_frame
	town.minute=480.
	# WT_SHOT=street 只拍一个机位；WT_SNOW 覆盖雪况（默认 light）
	var only := OS.get_environment("WT_SHOT")
	var snow := OS.get_environment("WT_SNOW")
	if snow.is_empty(): snow = "light"
	for s in SHOTS:
		if not only.is_empty() and s[0] != only: continue
		town.season=s[3];town.phase=2;town.light="day";town.snow=snow
		town._change(false)
		town.p=s[1]
		town.cam.yaw=s[2]
		town.hero.global_position=Vector3(s[1].x,0,s[1].y)
		for k in 45:await process_frame
		var img:=root.get_viewport().get_texture().get_image()
		img.save_png("/tmp/wt_%s.png"%s[0])
		# 过曝统计：跳过顶部 HUD 区域，统计三通道都接近纯白的像素占比。
		var white:=0
		var total:=0
		for y in range(img.get_height()/8,img.get_height(),4):
			for x in range(0,img.get_width(),4):
				var c:=img.get_pixel(x,y)
				total+=1
				if minf(c.r,minf(c.g,c.b))>.93:white+=1
		print("CAPTURE ",s[0]," white=%.4f"%(float(white)/total))
	if not only.is_empty(): quit(); return
	# 背包界面
	for n in ["栗子面包","栗子面包","果蔬篮","生椰拿铁","邮戳明信片","月翼胸针","花种","花种","小齿轮","第一杯咖啡的香气，留给路过的小橘。"]:
		town.bag.add(n)
	town.command("bag")
	for k in 20:await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/wt_bag.png")
	print("CAPTURE bag")
	quit()
