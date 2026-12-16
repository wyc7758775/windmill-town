"""风车小镇角色骨骼、蒙皮肢体与动作片段生成器（Blender 5.x，可无界面运行）。

用法（在仓库根目录）：
    /Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/build_rigs.py

产物：
    assets/rigs/folk.glb     居民通用骨骼 + 蒙皮肢体 + Walk/SeniorWalk/Run/Hover
    assets/rigs/orange.glb   小橘骨骼 + 蒙皮肢体 + Walk/Run + 溜冰 SkateBack/SkateSwing/SkateGlide
    tools/blender/rigs.blend 可在 Blender 里继续手工修改的源文件
    tools/cascadeur/*.fbx    交给 Cascadeur 精修动作的骨骼与动作
    assets/rigs/clips.json   每个片段若干帧的关节旋转真值，供 Godot 校验导入是否一致

约定：所有坐标与旋转先在 Godot 空间（Y 向上、角色面朝 +Z、+X 为角色左侧）里计算，
再统一换算到 Blender（Z 向上）。关节旋转使用与 actors/folk.gd 相同的语义：
静止时所有关节旋转为零，手臂和腿竖直向下，旋转是相对父关节的局部欧拉角（YXZ）。
"""
import bpy
import bmesh
import json
import math
import os
from mathutils import Euler, Matrix, Quaternion, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
RIGS = os.path.join(ROOT, "assets", "rigs")
CASCADEUR = os.path.join(ROOT, "tools", "cascadeur")
FPS = 30
CYCLE = 30  # 每个循环 30 帧 = 1 秒，Godot 按归一化相位采样

# Godot -> Blender 坐标轴
G2B = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
G2B_Q = G2B.to_quaternion()


def g2b(v):
    return G2B @ Vector(v)


def euler_q(e):
    """Godot 默认 YXZ 欧拉角 -> Godot 空间四元数（basis = Y * X * Z）。"""
    x, y, z = e
    return Quaternion((0, 1, 0), y) @ Quaternion((1, 0, 0), x) @ Quaternion((0, 0, 1), z)


# ---------------------------------------------------------------- 骨骼布局
# 每个关节：父关节、Godot 空间静止位置（相对角色原点）、骨尾方向
def folk_layout():
    j = {
        "Hips": (None, (0, 0, 0), (0, .83, 0)),
        "Spine": ("Hips", (0, .832, 0), None),
        "Neck": ("Spine", (0, 1.54, -.009), (0, .28, .02)),
    }
    for s, n in ((1, "L"), (-1, "R")):
        j["Arm" + n] = ("Spine", (s * .227, 1.312, 0), None)
        j["Elbow" + n] = ("Arm" + n, (s * .227, 1.005, 0), None)
        j["Hand" + n] = ("Elbow" + n, (s * .227, .68, 0), (0, -.09, 0))
        j["Thigh" + n] = ("Hips", (s * .112, .829, 0), None)
        j["Knee" + n] = ("Thigh" + n, (s * .112, .451, 0), None)
        j["Foot" + n] = ("Knee" + n, (s * .112, .083, 0), (0, -.03, .13))
        j["Wing" + n] = ("Spine", (s * .16, 1.227, -.166), (s * .3, .1, -.05))
    return j


def orange_layout():
    j = {
        "Hips": (None, (0, 0, 0), (0, .81, 0)),
        "Spine": ("Hips", (0, .856, 0), None),
        "Neck": ("Spine", (0, 1.421, -.009), (0, .26, .02)),
    }
    for s, n in ((1, "L"), (-1, "R")):
        j["Arm" + n] = ("Spine", (s * .211, 1.261, 0), None)
        j["Elbow" + n] = ("Arm" + n, (s * .211, .967, 0), None)
        j["Hand" + n] = ("Elbow" + n, (s * .211, .674, 0), (0, -.08, 0))
        j["Thigh" + n] = ("Hips", (s * .104, .81, 0), None)
        j["Knee" + n] = ("Thigh" + n, (s * .104, .439, 0), None)
        j["Foot" + n] = ("Knee" + n, (s * .104, .076, 0), (0, -.03, .12))
    return j


def children(layout, name):
    return [k for k, v in layout.items() if v[0] == name]


# ---------------------------------------------------------------- 蒙皮肢体
# 截面轮廓：(沿肢体的距离, 半径左右, 半径前后)。距离从肢体顶端开始向下计。
# 比例参考真实人体：三角肌饱满、上臂中段略收、肘部最细、小臂上段鼓起、手腕收窄；
# 大腿根部最粗、膝盖收窄、小腿肚在膝下三分之一处、脚踝最细。
FOLK_ARM = [(-.075, .0, .0), (-.06, .052, .05), (-.035, .078, .074), (0, .092, .088),
            (.05, .09, .086), (.12, .081, .078), (.2, .075, .072), (.27, .068, .066),
            (.307, .064, .062), (.34, .068, .067), (.4, .072, .07), (.46, .066, .062),
            (.53, .058, .052), (.6, .05, .044), (.63, .048, .042), (.66, .03, .028), (.67, .0, .0)]
FOLK_LEG = [(-.07, .0, .0), (-.055, .07, .07), (-.03, .105, .11), (0, .118, .122), (.08, .11, .114),
            (.18, .098, .1), (.28, .086, .088), (.35, .078, .08), (.378, .074, .077),
            (.41, .077, .08), (.48, .088, .095), (.54, .082, .088), (.62, .068, .07),
            (.69, .056, .056), (.73, .052, .052), (.76, .03, .03), (.77, .0, .0)]
ORANGE_ARM = [(-.07, .0, .0), (-.055, .045, .044), (-.03, .068, .066), (0, .08, .077),
              (.05, .078, .075), (.12, .07, .067), (.2, .064, .061), (.26, .058, .056),
              (.294, .055, .053), (.33, .06, .058), (.39, .063, .06), (.45, .057, .053),
              (.52, .049, .045), (.57, .043, .039), (.59, .028, .026), (.6, .0, .0)]
ORANGE_LEG = [(-.07, .0, .0), (-.055, .06, .06), (-.03, .086, .09), (0, .094, .098), (.08, .089, .092),
              (.18, .08, .082), (.28, .071, .073), (.345, .064, .066), (.371, .062, .064),
              (.4, .064, .067), (.46, .074, .079), (.52, .07, .074), (.6, .058, .06),
              (.67, .048, .048), (.71, .045, .045), (.74, .028, .028), (.75, .0, .0)]
FOLK_NECK = [(1.43, .0, .0), (1.44, .07, .068), (1.47, .1, .094), (1.52, .086, .082), (1.58, .078, .076),
             (1.66, .08, .078), (1.74, .09, .085), (1.80, .06, .058), (1.82, .0, .0)]
ORANGE_NECK = [(1.32, .0, .0), (1.33, .062, .06), (1.36, .085, .08), (1.41, .072, .07), (1.47, .066, .064),
               (1.54, .07, .068), (1.6, .072, .068), (1.65, .05, .048), (1.67, .0, .0)]
SEGMENTS = 18


def tube(bm, rings, centre, axis_down, material, groups, deform, split=None, split_material=None):
    """沿竖直轴生成一根封口的管状肢体。rings 的距离沿 axis_down 方向。
    groups(d) -> {骨骼名: 权重}；split 处把截面复制一份分成两个材质面。"""
    layer = bm.verts.layers.deform.verify()
    prev = None
    first = True
    loops = []
    for i, (d, rx, rz) in enumerate(rings):
        ring_sets = [(material, d)]
        if split is not None and i > 0 and rings[i - 1][0] < split <= d:
            pass
        loops.append((d, rx, rz))
    # 生成顶点环
    all_rings = []
    for d, rx, rz in loops:
        p = Vector(centre) + Vector(axis_down) * d
        verts = []
        if rx == 0:
            v = bm.verts.new(g2b(p))
            verts = [v] * SEGMENTS
        else:
            for k in range(SEGMENTS):
                a = 2 * math.pi * k / SEGMENTS
                q = p + Vector((math.sin(a) * rx, 0, math.cos(a) * rz))
                verts.append(bm.verts.new(g2b(q)))
        for v in set(verts):
            for bone, w in groups(d).items():
                if w > 0:
                    v[layer][deform[bone]] = w
        all_rings.append((d, verts))
    for i in range(1, len(all_rings)):
        d0, a = all_rings[i - 1]
        d1, b = all_rings[i]
        mat = material
        if split is not None and (d0 + d1) * .5 > split:
            mat = split_material
        for k in range(SEGMENTS):
            k2 = (k + 1) % SEGMENTS
            quad = [a[k], a[k2], b[k2], b[k]]
            uniq = []
            for v in quad:
                if v not in uniq:
                    uniq.append(v)
            if len(uniq) < 3:
                continue
            try:
                f = bm.faces.new(uniq)
                f.material_index = mat
                f.smooth = True
            except ValueError:
                pass


def smooth_blend(d, at, width):
    """at 处 ±width 范围内从 0 平滑过渡到 1。"""
    x = (d - (at - width)) / (2 * width)
    x = min(1, max(0, x))
    return x * x * (3 - 2 * x)


def build_body(name, layout, arm, leg, neck, materials, arm_len, leg_len, rig):
    mesh = bpy.data.meshes.new(name + "Body")
    obj = bpy.data.objects.new(name + "Body", mesh)
    bpy.context.collection.objects.link(obj)
    for m in materials:
        mat = bpy.data.materials.get(m) or bpy.data.materials.new(m)
        mat.diffuse_color = {"Skin": (1, .78, .67, 1), "Sleeve": (.95, .93, .87, 1), "Fore": (.95, .93, .87, 1),
                             "Pants": (.2, .23, .33, 1), "Leg": (1, .78, .67, 1)}[m]
        obj.data.materials.append(mat)
    deform = {}
    for bone in layout:
        obj.vertex_groups.new(name=bone)
        deform[bone] = obj.vertex_groups[bone].index
    bm = bmesh.new()
    idx = {m: i for i, m in enumerate(materials)}
    upper_arm = arm_len[0]
    thigh = leg_len[0]
    for s, n in ((1, "L"), (-1, "R")):
        shoulder = Vector(layout["Arm" + n][1])

        def arm_groups(d, n=n):
            elbow = smooth_blend(d, upper_arm, .045)
            torso = 1 - smooth_blend(d, .0, .05)
            w = {"Arm" + n: (1 - elbow) * (1 - .55 * torso), "Elbow" + n: elbow, "Spine": .55 * torso * (1 - elbow)}
            return w
        tube(bm, arm, shoulder, (0, -1, 0), idx["Sleeve"], arm_groups, deform,
             split=upper_arm, split_material=idx["Fore"])
        hip = Vector(layout["Thigh" + n][1])

        def leg_groups(d, n=n):
            knee = smooth_blend(d, thigh, .05)
            pelvis = 1 - smooth_blend(d, .0, .06)
            return {"Thigh" + n: (1 - knee) * (1 - .5 * pelvis), "Knee" + n: knee, "Hips": .5 * pelvis * (1 - knee)}
        tube(bm, leg, hip, (0, -1, 0), idx["Pants" if "Pants" in idx else "Leg"], leg_groups, deform)
    neck_base = Vector(layout["Neck"][1])

    def neck_groups(h):
        w = smooth_blend(h, neck_base.y + .02, .09)
        return {"Spine": 1 - w, "Neck": w}
    # 颈部沿 +Y 向上，环的“距离”就是绝对高度
    tube(bm, [(h, rx, rz) for h, rx, rz in neck], (0, 0, -.009), (0, 1, 0), idx["Skin"], neck_groups, deform)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    obj.parent = rig
    return obj


# ---------------------------------------------------------------- 骨架
def build_armature(name, layout):
    arm = bpy.data.armatures.new(name + "Rig")
    rig = bpy.data.objects.new(name, arm)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for bone, (parent, pos, tail) in layout.items():
        eb = arm.edit_bones.new(bone)
        eb.head = g2b(pos)
        kids = children(layout, bone)
        kids = [k for k in kids if not k.startswith("Wing") and not k.startswith("Thigh")] or kids
        if tail is not None:
            eb.tail = g2b(Vector(pos) + Vector(tail))
        elif kids:
            eb.tail = g2b(layout[kids[0]][1])
        else:
            eb.tail = g2b(Vector(pos) + Vector((0, -.1, 0)))
        eb.roll = 0
    for bone, (parent, pos, tail) in layout.items():
        if parent:
            arm.edit_bones[bone].parent = arm.edit_bones[parent]
            arm.edit_bones[bone].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


# ---------------------------------------------------------------- 步态
def ease(u):
    return u * u * (3 - 2 * u)


def foot_track(f, g):
    """单腿在相位 f ∈ [-0.5, 0.5) 的踝关节目标 (z 前后, 抬高, 脚掌俯仰)。f=0 为支撑中期。"""
    d, S = g["duty"], g["stride"]
    if abs(f) <= d:
        z = -f * S
        k = f / d  # -1 脚跟着地 → 1 脚尖离地
        pitch = g["toe_off"] * ease(max(0, (k - .35) / .65)) - g["heel"] * ease(max(0, (-k - .55) / .45))
        lift = 0.0
    else:
        u = (f - d) % 1.0 / (1 - 2 * d)
        travel = ease(min(1, max(0, (u - g["kick"]) / (1 - g["kick"]))))
        z = -d * S + 2 * d * S * travel - g["reach"] * math.sin(math.pi * u) * (1 - travel)
        lift = g["lift"] * math.sin(math.pi * min(1, u / g["peak"] * .5 if u < g["peak"] else .5 + (u - g["peak"]) / (1 - g["peak"]) * .5)) ** .9
        pitch = g["toe_off"] * (1 - ease(min(1, u / .35))) - g["heel"] * ease(max(0, (u - .6) / .4)) + .12 * math.sin(math.pi * u)
    rise = .11 * max(0, pitch) + .05 * max(0, -pitch)
    return z, lift + rise, pitch


def leg_ik(hip, ankle, l1, l2):
    d = Vector(ankle) - Vector(hip)
    dist = min(max(d.length, .1), l1 + l2 - 1e-4)
    alpha = math.acos(max(-1, min(1, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist))))
    knee = math.pi - math.acos(max(-1, min(1, (l1 * l1 + l2 * l2 - dist * dist) / (2 * l1 * l2))))
    pitch = -math.atan2(d.z, -d.y) - alpha
    roll = math.atan2(d.x, -d.y)
    return pitch, knee, roll


def gait_pose(t, g, layout):
    """归一化时间 t ∈ [0,1) 的整套关节旋转（Godot YXZ 欧拉）与 Hips 位移。"""
    pose = {k: (0.0, 0.0, 0.0) for k in layout}
    w = 2 * math.pi * t
    if g["run"]:
        bob = -g["bob"] * math.cos(2 * w)  # 支撑中期压低、腾空最高
    else:
        bob = g["bob"] * math.cos(2 * w)   # 支撑中期最高
    hips = Vector((g["sway"] * math.sin(w), g["drop"] + bob, 0))
    yaw = g["pelvis"] * math.sin(w + .4)
    pose["Hips"] = (0.0, yaw, 0.0)
    l1 = layout["ThighL"][1][1] - layout["KneeL"][1][1]
    l2 = layout["KneeL"][1][1] - layout["FootL"][1][1]
    ankle_h = layout["FootL"][1][1]
    zs = {}
    for s, n, off in ((1, "L", 0.0), (-1, "R", .5)):
        f = (t + off + .5) % 1.0 - .5
        z, lift, toe = foot_track(f, g)
        zs[n] = z
        hip = Vector(layout["Thigh" + n][1]) + hips
        # 骨盆扭转带动髋关节前后，脚落在略内收的步线上
        hip.z += math.sin(yaw) * hip.x
        ankle = Vector((s * g["track"], ankle_h + lift, z))
        p, k, r = leg_ik(hip, ankle, l1, l2)
        pose["Thigh" + n] = (p, -yaw * .6, r)
        pose["Knee" + n] = (k, 0.0, 0.0)
        pose["Foot" + n] = (toe - p - k, s * .05, -r)
    # 手臂与对侧腿同步，略有滞后
    for s, n, other in ((1, "L", "R"), (-1, "R", "L")):
        f = (t + (.5 if other == "R" else 0) - g["arm_lag"] + .5) % 1.0 - .5
        z, _, _ = foot_track(f, g)
        fwd = z / (g["duty"] * g["stride"])
        pose["Arm" + n] = (-g["arm"] * fwd + g["arm_bias"], 0.0, s * g["spread"])
        pose["Elbow" + n] = (-(g["elbow"] + g["elbow_swing"] * max(0, fwd)), 0.0, 0.0)
        pose["Hand" + n] = (.1 * fwd * g["arm"], 0.0, 0.0)
    pose["Spine"] = (g["lean"] + .3 * g["bob"] * math.cos(2 * w), -g["chest"] * math.sin(w + .4), -.6 * g["sway"] * math.sin(w))
    pose["Neck"] = (-.6 * g["lean"] - .3 * g["bob"] * math.cos(2 * w), g["chest"] * .7 * math.sin(w + .4) - yaw * .5, .4 * g["sway"] * math.sin(w))
    return pose, hips


GAITS = {
    "Walk": dict(run=False, stride=1.25, duty=.31, lift=.1, peak=.42, kick=.08, reach=.0, toe_off=.42, heel=.22,
                 bob=.018, drop=-.03, sway=.022, pelvis=.11, chest=.12, lean=.05, track=.085,
                 arm=.34, arm_bias=.02, arm_lag=.04, spread=.12, elbow=.22, elbow_swing=.28),
    "SeniorWalk": dict(run=False, stride=.98, duty=.34, lift=.065, peak=.45, kick=.05, reach=.0, toe_off=.25, heel=.12,
                       bob=.01, drop=-.04, sway=.03, pelvis=.07, chest=.06, lean=.12, track=.1,
                       arm=.16, arm_bias=-.05, arm_lag=.06, spread=.16, elbow=.38, elbow_swing=.12),
    "Run": dict(run=True, stride=2.3, duty=.17, lift=.27, peak=.4, kick=.32, reach=.05, toe_off=.6, heel=.08,
                bob=.04, drop=-.06, sway=.012, pelvis=.17, chest=.2, lean=.2, track=.055,
                arm=.62, arm_bias=-.12, arm_lag=.02, spread=.14, elbow=1.25, elbow_swing=.25),
}


def hover_pose(t, layout):
    """暮暮悬浮：蝙蝠翼慢拍下扇托起身体，双腿下垂，手臂前探如披风。"""
    pose = {k: (0.0, 0.0, 0.0) for k in layout}
    w = 2 * math.pi * t
    beat = math.sin(w)
    hips = Vector((.02 * math.sin(w * .5), .34 + .09 * beat, 0))
    for s, n in ((1, "L"), (-1, "R")):
        sway = .07 * math.sin(w + (0 if s > 0 else 1.2))
        pose["Thigh" + n] = (-.12 + sway, 0.0, s * .05)
        pose["Knee" + n] = (.24 - .6 * sway, 0.0, 0.0)
        pose["Foot" + n] = (.62, s * .05, 0.0)
        pose["Arm" + n] = (-.35 - .08 * beat, 0.0, s * .42)
        pose["Elbow" + n] = (-.75 + .1 * beat, 0.0, 0.0)
        pose["Hand" + n] = (-.2, 0.0, s * .15)
        pose["Wing" + n] = (-.18 * beat, s * (.38 + .62 * (beat * .5 + .5)), 0.0)
    pose["Spine"] = (.16 + .04 * beat, 0.0, 0.0)
    pose["Neck"] = (.12 - .04 * beat, 0.0, 0.0)
    return pose, hips


SKATES = {
    # 巡航：背手、身体前倾、长而稳的侧蹬，职业选手放松滑行的样子
    "SkateBack": dict(drop=-.1, lean=.42, out=.2, back=.34, lift=.06, sway=.05, track=.07, arms="back", amp=0.),
    # 冲刺（Shift）：深蹲、大幅侧蹬，双臂左右大摆
    "SkateSwing": dict(drop=-.15, lean=.56, out=.27, back=.42, lift=.09, sway=.07, track=.065, arms="swing", amp=.95),
    # 惯性滑行：双脚收在身下，手臂张开保持平衡
    "SkateGlide": dict(drop=-.06, lean=.2, out=.03, back=.07, lift=0., sway=.02, track=.08, arms="balance", amp=.08),
}


def skate_pose(t, layout, g):
    """溜冰一个循环 = 左脚蹬冰 + 右脚蹬冰。蹬冰脚贴着冰面向侧后方推出（内刃），
    收腿时抬起，回到身下滑行；重心压在滑行脚一侧。"""
    pose = {k: (0.0, 0.0, 0.0) for k in layout}
    w = 2 * math.pi * t
    hips = Vector((-g["sway"] * math.sin(w), g["drop"] + .012 * math.cos(2 * w), 0))
    yaw = .1 * math.sin(w) * (g["out"] / .27)
    # 前倾分给骨盆和上身，裙子跟着骨盆一起倾，不会在腰后露出缝隙
    tilt = .5 * g["lean"]
    pose["Hips"] = (tilt, yaw, 0.0)
    l1 = layout["ThighL"][1][1] - layout["KneeL"][1][1]
    l2 = layout["KneeL"][1][1] - layout["FootL"][1][1]
    ankle_h = layout["FootL"][1][1]
    for s, n, off in ((1, "L", 0.0), (-1, "R", .5)):
        f = (t + off) % 1.0
        edge = 0.0
        if f < .45:
            u = ease(f / .45)
            x, z, y = s * (g["track"] + g["out"] * u), -g["back"] * u, 0.0
            edge = s * .3 * math.sin(math.pi * f / .45) * (g["out"] / .27)
        elif f < .68:
            u = (f - .45) / .23
            e = ease(u)
            x = s * (g["track"] + g["out"] * (1 - e))
            z = -g["back"] * (1 - e) + .05 * math.sin(math.pi * u)
            y = g["lift"] * math.sin(math.pi * u)
        else:
            u = (f - .68) / .32
            x, z, y = s * g["track"], .05 * math.sin(math.pi * u) * (g["out"] / .27), 0.0
        hip = Vector(layout["Thigh" + n][1]) + hips
        p, k, r = leg_ik(hip, Vector((x, ankle_h + y, z)), l1, l2)
        pose["Thigh" + n] = (p - tilt, -yaw * .5, r)
        pose["Knee" + n] = (k, 0.0, 0.0)
        pose["Foot" + n] = (-p - k, 0.0, -r + edge)
        if g["arms"] == "swing":
            # 蹬左脚时右臂向前斜摆过身体、左臂后摆，反之亦然
            a = g["amp"] * math.sin(w) * s
            fwd = max(0.0, -a)
            pose["Arm" + n] = (a, -s * .25 * fwd, s * (.18 + .25 * max(0.0, a)))
            pose["Elbow" + n] = (-(.35 + .5 * fwd), 0.0, 0.0)
            pose["Hand" + n] = (-.1 * fwd, 0.0, 0.0)
        elif g["arms"] == "back":
            # 背手：上臂后摆，前臂向内折到腰后
            pose["Arm" + n] = (.48, 0.0, -s * .1)
            pose["Elbow" + n] = (-1.45, -s * 1.3, 0.0)
            pose["Hand" + n] = (0.0, 0.0, s * .2)
        else:
            wob = g["amp"] * math.sin(w + (0 if s > 0 else 1.3))
            pose["Arm" + n] = (-.15 + wob, 0.0, s * (.78 + .5 * wob))
            pose["Elbow" + n] = (-.28, 0.0, 0.0)
            pose["Hand" + n] = (0.0, 0.0, s * .25)
    pose["Spine"] = (g["lean"] - tilt, -.6 * yaw, .5 * g["sway"] * math.sin(w))
    pose["Neck"] = (-.75 * g["lean"], .4 * yaw, -.3 * g["sway"] * math.sin(w))
    return pose, hips


# ---------------------------------------------------------------- 写入动作
def bake_action(rig, clip, sampler, layout, truth):
    action = bpy.data.actions.new(clip)
    rig.animation_data_create()
    rig.animation_data.action = action
    rest = {b.name: b.matrix_local.to_quaternion() for b in rig.data.bones}
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    samples = {}
    for frame in range(CYCLE + 1):
        t = (frame % CYCLE) / CYCLE
        pose, hips = sampler(t)
        for name, e in pose.items():
            pb = rig.pose.bones[name]
            q_bl = G2B_Q @ euler_q(e) @ G2B_Q.inverted()
            rb = rest[name]
            pb.rotation_quaternion = rb.inverted() @ q_bl @ rb
            pb.keyframe_insert("rotation_quaternion", frame=frame)
        hb = rig.pose.bones["Hips"]
        hb.location = rest["Hips"].inverted() @ g2b(hips)
        hb.keyframe_insert("location", frame=frame)
        if frame in (0, 7, 15, 22):
            samples[str(t)] = {"hips": list(hips), "joints": {k: list(v) for k, v in pose.items()}}
    truth[clip] = samples
    # 循环片段：首尾帧相同，线性外插保持速度连续
    track = rig.animation_data.nla_tracks.new()
    track.name = clip
    strip = track.strips.new(clip, 0, action)
    strip.action_frame_end = CYCLE
    rig.animation_data.action = None
    return action


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.fps = FPS
    s.frame_start = 0
    s.frame_end = CYCLE


def export(rig, body, path):
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    body.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_skins=True, export_yup=True, export_apply=False,
                              export_force_sampling=True, export_frame_step=1)


def main():
    clear_scene()
    os.makedirs(RIGS, exist_ok=True)
    os.makedirs(CASCADEUR, exist_ok=True)
    truth = {}
    built = []
    specs = [
        ("folk", folk_layout(), FOLK_ARM, FOLK_LEG, FOLK_NECK, ["Skin", "Sleeve", "Fore", "Pants"],
         (.307, .325), (.378, .368), ["Walk", "SeniorWalk", "Run", "Hover"]),
        ("orange", orange_layout(), ORANGE_ARM, ORANGE_LEG, ORANGE_NECK, ["Skin", "Sleeve", "Fore", "Leg"],
         (.294, .293), (.371, .363), ["Walk", "Run", "SkateBack", "SkateSwing", "SkateGlide"]),
    ]
    for name, layout, arm, leg, neck, mats, arm_len, leg_len, clips in specs:
        rig = build_armature(name, layout)
        body = build_body(name, layout, arm, leg, neck, mats, arm_len, leg_len, rig)
        truth[name] = {}
        for clip in clips:
            if clip == "Hover":
                sampler = lambda t, layout=layout: hover_pose(t, layout)
            elif clip in SKATES:
                sampler = lambda t, g=SKATES[clip], layout=layout: skate_pose(t, layout, g)
            else:
                sampler = lambda t, g=GAITS[clip], layout=layout: gait_pose(t, g, layout)
            bake_action(rig, clip, sampler, layout, truth[name])
        built.append((name, rig, body))
    for name, rig, body in built:
        export(rig, body, os.path.join(RIGS, name + ".glb"))
        bpy.ops.object.select_all(action="DESELECT")
        rig.select_set(True)
        body.select_set(True)
        bpy.ops.export_scene.fbx(filepath=os.path.join(CASCADEUR, name + "_rig.fbx"), use_selection=True,
                                 add_leaf_bones=False, bake_anim=True, bake_anim_use_nla_strips=True,
                                 bake_anim_use_all_actions=False, bake_anim_force_startend_keying=True,
                                 axis_forward="Z", axis_up="Y")
    meta = {"cycle_frames": CYCLE, "fps": FPS,
            "stride": {k: v["stride"] for k, v in GAITS.items()}, "truth": truth}
    with open(os.path.join(RIGS, "clips.json"), "w") as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "tools", "blender", "rigs.blend"))
    print("RIGS_OK", [b[0] for b in built])


main()
