extends SceneTree
# 冒烟测试：加载整个小镇场景跑帧，覆盖对话、进店、回家、打烊、滑雪与摔跤路径。
# 用法：Godot --headless --path . --script $PWD/tools/smoke_town.gd
var town:Node
func _initialize():
	await process_frame
	town=load("res://scenes/town.tscn").instantiate()
	root.add_child(town)
	for k in 30:await process_frame
	var steps:=[
		func():town.minute=725.,
		func():
			for i in town.residents.size():
				if town._guest_here(i):town._talk(i)
				town.hud.close(),
		func():town._arrive(1),
		func():town.hud.close();town.minute=560.,
		func():town._arrive(0),
		func():town._leave();town.minute=730.,
		func():town._enter(61,Vector2(0,2.48)),
		func():
			for i in [1,2]:town._talk(i)
			town.hud.close(),
		func():town._leave();town.minute=1259.,
		func():town._coffee(50),
		func():town.hud.close();town.minute=1262.,
		func():town._weather("winter","heavy"),
		func():town._hero_fall("测试摔跤"),
		func():town.command("equip");town.glide=6.,
		func():town.command("equip"),
		func():town.command("settings"),
		func():town.hud.close();town.command("bag"),
		func():town.bag.sort();town._use_item("热牛奶",town.hud._modal) if town.bag.has("热牛奶") else null;town.hud.close();town.command("roster"),
		func():town.hud.close();town._profile(9);town._profile(12),
		func():town.hud.close();town._new_day(),
	]
	for s in steps:
		s.call()
		for k in 30:await process_frame
	print("SMOKE frames ok minute=",town.minute," health=",town.health," open bakery=",town.society.is_open(1,int(town.minute)))
	quit()
