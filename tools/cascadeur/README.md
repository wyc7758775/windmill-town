# Cascadeur 精修动作

游戏角色的骨骼、蒙皮肢体和基础动作由 `tools/blender/build_rigs.py` 在 Blender 里生成。
本目录的 FBX 就是给 Cascadeur 用的起点。

| 文件 | 骨骼 | 片段 |
| --- | --- | --- |
| `folk_rig.fbx` | 居民通用（含暮暮的翅膀骨骼 WingL/WingR） | Walk、SeniorWalk、Run、Hover |
| `orange_rig.fbx` | 小橘 | Walk、Run |

## 流程

1. Cascadeur 中 **File → Import → FBX**，导入 `folk_rig.fbx` 或 `orange_rig.fbx`。
2. 用 **Quick Rigging Tool** 把骨骼映射到 Cascadeur 控制器：Hips→Pelvis，Spine→Chest，Neck→Head，
   ArmL/ElbowL/HandL→左臂，ThighL/KneeL/FootL→左腿，右侧同理。**不要改骨骼名和静止姿态。**
   注意 Hips 骨骼的头在脚下地面处（与游戏关节一致），不要移动它。
3. 选中要精修的片段（每个片段 30 帧 = 一个完整循环），用 AutoPosing / AutoPhysics 调整。
   - 保持**原地循环**：角色不要向前位移，游戏按步幅自己移动。首尾两帧姿态要一致。
   - 步幅保持不变（一个循环前进距离，按身高 1 计）：Walk 1.25，SeniorWalk 0.98，Run 2.3，否则脚会打滑。
4. **File → Export → FBX**，每个片段单独导出一个文件。
5. 回到仓库根目录运行：

   ```sh
   /Applications/Blender.app/Contents/MacOS/Blender -b tools/blender/rigs.blend \
     -P tools/blender/import_cascadeur.py -- folk Walk ~/Desktop/folk_walk.fbx
   ```

6. 打开 Godot，编辑器会自动重新导入 `assets/rigs/folk.glb`，运行即可看到新动作。

导入过 Cascadeur 动作后不要再运行 `build_rigs.py`，它会重新生成并覆盖全部动作。
