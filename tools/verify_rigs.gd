extends SceneTree
# 校验 glb 动画换算回关节语义后，与 Blender 端写下的真值一致（tools/blender/build_rigs.py 输出的 clips.json）。
# 用法：Godot --headless --path . --script res://tools/verify_rigs.gd  （tools/ 有 .gdignore，需用绝对路径调用）
const Rig = preload("res://actors/rig.gd")
func _init():
	var meta:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/rigs/clips.json"))
	var worst := 0.0
	var checks := 0
	for rig_name in meta.truth:
		var holder := Node3D.new()
		root.add_child(holder)
		var rig = Rig.create("res://assets/rigs/%s.glb"%rig_name,holder,{})
		for clip in meta.truth[rig_name]:
			for t in meta.truth[rig_name][clip]:
				var s:Dictionary = rig.sample(clip,float(t))
				var want:Dictionary = meta.truth[rig_name][clip][t]
				for bone in want.joints:
					var e:Array = want.joints[bone]
					var q := Quaternion.from_euler(Vector3(e[0],e[1],e[2]))
					var got:Quaternion = s.rot.get(bone,Quaternion.IDENTITY)
					worst = maxf(worst,got.angle_to(q))
					checks += 1
				var h:Array = want.hips
				worst = maxf(worst,(s.hips-Vector3(h[0],h[1],h[2])).length())
	print("RIG_CLIPS checks=%d worst=%.5f %s"%[checks,worst,"OK" if worst<0.01 else "MISMATCH"])
	quit()
