extends SceneTree
# 溜冰测试：冬天冻湖上穿冰刀，模拟按住 W（巡航）和 W+Shift（冲刺），
# 截图 /tmp/wt_skate_*.png 并打印速度，验证惯性、加速与动态模糊。
var town:Node
func _key(code:int,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)
func _initialize():
	await process_frame
	town=load("res://scenes/town.tscn").instantiate()
	root.add_child(town)
	for k in 20:await process_frame
	town.season="winter";town.snow="light";town.light="day";town._change(false)
	town.p=Vector2(10.7,-40.)
	town.cam.yaw=0.
	for k in 10:await process_frame
	town.command("equip")
	_key(KEY_W,true)
	await process_frame
	_key(KEY_W,true)
	for k in 240:await process_frame
	print("SKATE cruise ride=",town.ride," v=%.2f w=%.2f pressed=%s"%[town.velocity.length(),town.hero.skate_w,Input.is_key_pressed(KEY_W)])
	root.get_viewport().get_texture().get_image().save_png("/tmp/wt_skate_cruise.png")
	_key(KEY_SHIFT,true)
	for k in 300:await process_frame
	print("SKATE sprint v=%.2f blur=%.2f"%[town.velocity.length(),town.cam._blur_now])
	root.get_viewport().get_texture().get_image().save_png("/tmp/wt_skate_sprint.png")
	_key(KEY_SHIFT,false)
	_key(KEY_W,false)
	for k in 60:await process_frame
	print("SKATE coast v=%.2f"%town.velocity.length())
	root.get_viewport().get_texture().get_image().save_png("/tmp/wt_skate_glide.png")
	quit()
