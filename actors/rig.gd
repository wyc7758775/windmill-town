extends RefCounted
## Blender 生成的蒙皮肢体（assets/rigs/*.glb，源脚本 tools/blender/build_rigs.py）。
##
## 角色仍保留原有关节节点（Hips/Spine/Neck/Arm/Elbow/Hand/Thigh/Knee/Foot/Wing），
## 职业动作继续在这些节点上叠加；本类负责两件事：
## 1. sample()：从 glb 动画片段读出关节旋转（已换算成关节语义：静止为零旋转）。
## 2. sync()：每帧把关节节点的姿态写入 Skeleton3D，让一整块蒙皮网格平滑变形。
##
## Blender 骨骼的静止朝向沿骨骼方向，与关节节点的“零旋转”不同。
## 设骨骼全局静止朝向为 C，则 骨骼局部姿态 = C父⁻¹ · 关节旋转 · C自身。

const FRAMES := 30
static var _library := {}

var skeleton:Skeleton3D
var mesh:MeshInstance3D
var _bones:Array[int] = []
var _nodes:Array[Node3D] = []
var _to_bone:Array[Quaternion] = []
var _parent_inv:Array[Quaternion] = []
var _clips:Dictionary

static func create(path:String,parent:Node3D,joints:Dictionary):
	if not ResourceLoader.exists(path):
		return null
	var scene:PackedScene = load(path)
	if scene == null:
		return null
	var rig = new()
	var root:Node = scene.instantiate()
	rig.skeleton = root.find_children("*","Skeleton3D",true,false)[0]
	rig.mesh = rig.skeleton.find_children("*","MeshInstance3D",true,false)[0]
	# 只保留骨架和网格，去掉 glb 外壳与动画播放器
	rig.skeleton.get_parent().remove_child(rig.skeleton)
	root.free()
	rig.skeleton.name = "SkinnedLimbs"
	rig.skeleton.transform = Transform3D.IDENTITY
	parent.add_child(rig.skeleton)
	rig._clips = _bake(path,scene)
	var sk:Skeleton3D = rig.skeleton
	for name in joints:
		var b := sk.find_bone(name)
		if b < 0 or not is_instance_valid(joints[name]):
			continue
		var c := sk.get_bone_global_rest(b).basis.orthonormalized().get_rotation_quaternion()
		var p := sk.get_bone_parent(b)
		var cp := Quaternion.IDENTITY if p < 0 else sk.get_bone_global_rest(p).basis.orthonormalized().get_rotation_quaternion()
		rig._bones.append(b)
		rig._nodes.append(joints[name])
		rig._to_bone.append(c)
		rig._parent_inv.append(cp.inverse())
	rig.sync()
	return rig

## 把 glb 里的动画片段烘焙成每片段 FRAMES 帧的关节语义旋转，按文件缓存。
static func _bake(path:String,scene:PackedScene) -> Dictionary:
	if _library.has(path):
		return _library[path]
	var root:Node = scene.instantiate()
	var sk:Skeleton3D = root.find_children("*","Skeleton3D",true,false)[0]
	var player:AnimationPlayer = root.find_children("*","AnimationPlayer",true,false)[0]
	var rest := {}
	for b in sk.get_bone_count():
		rest[b] = sk.get_bone_global_rest(b).basis.orthonormalized().get_rotation_quaternion()
	var clips := {}
	for clip_name in player.get_animation_list():
		var anim := player.get_animation(clip_name)
		var frames:Array = []
		for f in FRAMES:
			frames.append({"rot":{},"hips":Vector3.ZERO})
		for track in anim.get_track_count():
			var bone_name := String(anim.track_get_path(track).get_concatenated_subnames())
			var b := sk.find_bone(bone_name)
			if b < 0:
				continue
			var p := sk.get_bone_parent(b)
			var cp:Quaternion = Quaternion.IDENTITY if p < 0 else rest[p]
			var kind := anim.track_get_type(track)
			for f in FRAMES:
				var time := anim.length*f/FRAMES
				if kind == Animation.TYPE_ROTATION_3D:
					var q := anim.rotation_track_interpolate(track,time)
					frames[f].rot[bone_name] = (cp*q*rest[b].inverse()).normalized()
				elif kind == Animation.TYPE_POSITION_3D and p < 0:
					frames[f].hips = cp*anim.position_track_interpolate(track,time)
		clips[String(clip_name)] = frames
	root.free()
	_library[path] = clips
	return clips

func has_clip(clip:String) -> bool:
	return _clips.has(clip)

## 归一化相位 t ∈ [0,1) 的关节旋转与 Hips 位移。
func sample(clip:String,t:float) -> Dictionary:
	var frames:Array = _clips.get(clip,[])
	if frames.is_empty():
		return {"rot":{},"hips":Vector3.ZERO}
	var x := fposmod(t,1.0)*FRAMES
	var i := int(x)%FRAMES
	var k := x-floorf(x)
	var a:Dictionary = frames[i]
	var b:Dictionary = frames[(i+1)%FRAMES]
	var rot := {}
	for bone in a.rot:
		rot[bone] = (a.rot[bone] as Quaternion).slerp(b.rot.get(bone,a.rot[bone]),k)
	return {"rot":rot,"hips":(a.hips as Vector3).lerp(b.hips,k)}

## 两个采样按权重混合；a 为空字典时代表静止姿态。
static func mix(a:Dictionary,b:Dictionary,w:float) -> Dictionary:
	if w <= 0.0:
		return a
	var rot := {}
	var ra:Dictionary = a.get("rot",{})
	var rb:Dictionary = b.get("rot",{})
	for bone in rb:
		rot[bone] = (ra.get(bone,Quaternion.IDENTITY) as Quaternion).slerp(rb[bone],w)
	for bone in ra:
		if not rot.has(bone):
			rot[bone] = (ra[bone] as Quaternion).slerp(Quaternion.IDENTITY,w)
	return {"rot":rot,"hips":(a.get("hips",Vector3.ZERO) as Vector3).lerp(b.hips,w)}

## 在关节已有的旋转（职业动作层）之前叠加片段旋转。
static func apply(node:Node3D,gait:Dictionary,bone:String) -> void:
	var q:Variant = gait.get("rot",{}).get(bone)
	if q != null:
		node.quaternion = (q as Quaternion)*node.quaternion

func sync() -> void:
	for i in _bones.size():
		var n := _nodes[i]
		skeleton.set_bone_pose_rotation(_bones[i],_parent_inv[i]*n.quaternion*_to_bone[i])
		skeleton.set_bone_pose_position(_bones[i],_parent_inv[i]*n.position)

## 按 Blender 材质名替换某一面的材质（Skin / Sleeve / Fore / Pants / Leg）。
func paint(surface:String,mat:Material) -> void:
	var m := mesh.mesh
	for i in m.get_surface_count():
		var current := m.surface_get_material(i)
		var label:String = current.resource_name if current else m.surface_get_name(i)
		if label == surface:
			mesh.set_surface_override_material(i,mat)
