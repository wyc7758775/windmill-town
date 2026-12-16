extends SceneTree
# 运行时检查：居民与小橘在站立/走/跑/悬浮下逐帧驱动，蒙皮骨骼必须与关节节点重合，且无脚下穿地。
const Folk = preload("res://actors/folk.gd")
const Orange = preload("res://actors/orange.gd")
var worst := 0.0
var lowest := 9.0
var frames := 0
func _check(owner:Node3D,rig):
	var sk:Skeleton3D = rig.skeleton
	for i in rig._bones.size():
		var bone_pos := sk.global_transform*sk.get_bone_global_pose(rig._bones[i]).origin
		worst = maxf(worst,bone_pos.distance_to(rig._nodes[i].global_position))
		var name := sk.get_bone_name(rig._bones[i])
		if name.begins_with("Foot"):
			lowest = minf(lowest,rig._nodes[i].global_position.y)
func _initialize():
	await process_frame
	var stage := Node3D.new()
	root.add_child(stage)
	print("in tree ",stage.is_inside_tree())
	var errors := 0
	for id in 9:
		var f:Node3D = Folk.new()
		stage.add_child(f)
		f.build(id)
		if f._rig == null:
			errors += 1
			continue
		for speed in [0.0,1.4,3.6]:
			if id in [6,7] and speed>3.:continue
			for k in 120:
				f.pose(k/60.,1/60.,speed,"散步",false)
				frames += 1
				if id != 8:_check(f,f._rig)
	var o:Node3D = Orange.new()
	stage.add_child(o)
	if o.rig == null: errors += 1
	else:
		for speed in [0.0,1.7,4.6]:
			for k in 120:
				o.pose(k/60.,1/60.,speed,"walk",Vector3(1,0,1),0.,0.,false)
				frames += 1
				_check(o,o.rig)
	print("RIG_RUNTIME frames=%d bone_offset=%.4f lowest_ankle=%.3f missing=%d %s"%[frames,worst,lowest,errors,"OK" if worst<.002 and errors==0 and lowest>0.03 else "FAIL"])
	quit()
