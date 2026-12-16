"""把 Cascadeur 精修后的动作导回游戏。

用法：
    /Applications/Blender.app/Contents/MacOS/Blender -b tools/blender/rigs.blend \
        -P tools/blender/import_cascadeur.py -- <folk|orange> <片段名> <Cascadeur导出的.fbx>

片段名：Walk / SeniorWalk / Run / Hover（居民），Walk / Run（小橘）。
FBX 必须基于 tools/cascadeur/<rig>_rig.fbx 的同一套骨骼（骨骼名不变），一个循环、原地踏步（不要根运动前移）。
脚本会替换 rigs.blend 里同名 NLA 轨道，重新导出 assets/rigs/<rig>.glb，并保存 rigs.blend。
注意：之后不要再运行 build_rigs.py，它会用程序生成的动作覆盖掉 Cascadeur 的版本。
"""
import bpy, json, os, sys

argv = sys.argv[sys.argv.index("--") + 1:]
rig_name, clip, fbx = argv
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
rig = bpy.data.objects[rig_name]
before = set(bpy.data.objects)
bpy.ops.import_scene.fbx(filepath=os.path.abspath(fbx), automatic_bone_orientation=False, use_anim=True)
imported = [o for o in bpy.data.objects if o not in before]
source = next(o for o in imported if o.type == "ARMATURE")
action = source.animation_data.action
missing = [b.name for b in rig.data.bones if not any(fc.data_path.startswith('pose.bones["%s"]' % b.name) for fc in action.fcurves)]
if missing:
    print("WARNING 这些骨骼在 FBX 动作里没有关键帧：", missing)
action.name = clip + "_cascadeur"
for track in list(rig.animation_data.nla_tracks):
    if track.name == clip:
        rig.animation_data.nla_tracks.remove(track)
track = rig.animation_data.nla_tracks.new()
track.name = clip
start, end = action.frame_range
track.strips.new(clip, int(start), action)
for o in imported:
    bpy.data.objects.remove(o, do_unlink=True)
body = bpy.data.objects[rig_name + "Body"]
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
body.select_set(True)
bpy.context.view_layer.objects.active = rig
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets", "rigs", rig_name + ".glb"), export_format="GLB",
                          use_selection=True, export_animations=True, export_animation_mode="NLA_TRACKS",
                          export_skins=True, export_yup=True, export_force_sampling=True)
meta_path = os.path.join(ROOT, "assets", "rigs", "clips.json")
meta = json.load(open(meta_path))
meta["truth"].get(rig_name, {}).pop(clip, None)  # 手工动作没有程序真值，校验时跳过
meta.setdefault("cascadeur", {}).setdefault(rig_name, []).append(clip)
json.dump(meta, open(meta_path, "w"), ensure_ascii=False, indent=1)
bpy.ops.wm.save_mainfile()
print("CASCADEUR_IMPORTED", rig_name, clip, "frames", start, end)
