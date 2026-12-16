extends SceneTree
# 主角近景截图：/tmp/wt_hero.png（正面）与 /tmp/wt_hero_side.png（侧面）。
var town:Node
func _initialize():
	await process_frame
	town=load("res://scenes/town.tscn").instantiate()
	root.add_child(town)
	for k in 20:await process_frame
	town.season="spring";town.light="day";town.phase=2;town._change(false)
	town.p=Vector2(0,14)
	town.cam.yaw=0.
	town.cam._range=3.2
	town.cam._angle=.2
	for k in 360:await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/wt_hero.png")
	town.cam.yaw=1.2
	for k in 40:await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/wt_hero_side.png")
	print("CAPTURE hero")
	quit()
