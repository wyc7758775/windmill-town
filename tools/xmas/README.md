# 暮雪星愿场景导入管线

1. `node tools/xmas/cdp_dump.mjs file:///…/dump2.html /tmp/wt_x/scene.json 25000 /tmp/wt_x/cover.png`
   dump2.html = 原版 HTML，在 `this.render=function(X,BA){` 后注入记录场景的钩子，并在 `</body>` 前插入 `exporter.js`。
   CDP 驱动无头 Edge 跑完程序生成，再分块取回整个 Three.js 场景（节点层级、几何、材质、贴图 PNG、开场相机）。
2. `python3 -I tools/xmas/xmas_split.py /tmp/wt_x/scene.json /tmp/wt_x/out` 拆成 meta.json + geo/*.bin + tex/*.png。
3. `Godot --path . --script tools/xmas/import_xmas.gd -- /tmp/wt_x/out <输出.scn> [节点id,…]`（必须带窗口）。
4. `tools/xmas/view_xmas.gd` 用原版开场镜头渲染对比；`tools/xmas/thumb.gd` 单独渲染部件。

已知节点：400 狐狸，508 星星挂饰，7/14/21 地面提灯，192 村庄（木屋/圣诞树/拱门），284 山顶钟楼，563 绿衣女孩（隐藏），377 第一人称双手。
