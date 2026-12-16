extends SceneTree
# 画面截图：加载小镇，在几个机位截图到 /tmp/wt_*.png，用于和旧版画面对比。
# 用法（需要窗口渲染，不能 headless）：
#   Godot --path . --resolution 1600x1000 --script $PWD/tools/capture.gd
const SHOTS := [
	["street", Vector2(0, 14), 0.0, "spring"],
	["square", Vector2(-6, 4), 0.6, "spring"],
	["meadow", Vector2(9, 20), -0.8, "summer"],
	["autumn", Vector2(0, 10), 0.3, "autumn"],
]
var town:Node
func _initialize():
	await process_frame
	town=load("res://scenes/town.tscn").instantiate()
	root.add_child(town)
	for k in 20:await process_frame
	town.minute=480.
	for s in SHOTS:
		town.season=s[3];town.phase=2;town.light="day";town.snow="off"
		town._change(false)
		town.p=s[1]
		town.cam.yaw=s[2]
		town.hero.global_position=Vector3(s[1].x,0,s[1].y)
		for k in 45:await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/wt_%s.png"%s[0])
		print("CAPTURE ",s[0])
	quit()
