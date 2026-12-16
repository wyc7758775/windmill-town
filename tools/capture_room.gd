extends SceneTree
# 室内截图：几间屋子的白天/夜晚 → /tmp/wt_room_*.png，附过曝像素占比。
var town:Node
func _shot(name:String):
	for k in 50:await process_frame
	var img:=root.get_viewport().get_texture().get_image()
	img.save_png("/tmp/wt_room_%s.png"%name)
	var white:=0
	var total:=0
	for y in range(img.get_height()/8,img.get_height(),4):
		for x in range(0,img.get_width(),4):
			var c:=img.get_pixel(x,y)
			total+=1
			if minf(c.r,minf(c.g,c.b))>.93:white+=1
	print("CAPTURE room ",name," white=%.4f"%(float(white)/total))
func _initialize():
	await process_frame
	town=load("res://scenes/town.tscn").instantiate()
	root.add_child(town)
	for k in 20:await process_frame
	for spec in [[1,"bakery",false],[61,"home",false],[61,"home_night",true],[3,"cafe",false]]:
		town.minute=600.
		town.light="night" if spec[2] else "day"
		town._change(false)
		town._enter(spec[0],Vector2(0,2.48))
		town._change(false)
		await _shot(spec[1])
		if spec[1]=="home":
			town.cam.orbit(Vector2(-180,60))
			await _shot("home_turn")
		town._leave()
	quit()
