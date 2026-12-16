# 把暮雪星愿地形（PlaneGeometry，x/z 方向各自不等距的规则网格）重采样成等距高度图，
# 供小镇地面和主角高度贴合导入的开场雪地。坐标是原版米制世界坐标。
# 用法：python3 -I tools/xmas/bake_height.py <导出目录> <out.bin> x0 z0 x1 z1 step
# 输出：float32 头 [x0,z0,step,nx,nz] + nx*nz 个高度（行优先，z 为行）。
import bisect, json, struct, sys
src, out = sys.argv[1], sys.argv[2]
x0, z0, x1, z1, step = map(float, sys.argv[3:8])
meta = json.load(open(src + "/meta.json"))
node = meta["nodes"][28]
geo = meta["geoms"][node["geo"]]
off, count, _ = geo["layout"]["position"]
raw = open("%s/geo/%d.bin" % (src, node["geo"]), "rb").read()
p = struct.unpack_from("<%df" % count, raw, off)
n = len(p) // 3
xs = sorted(set(round(p[i * 3], 4) for i in range(n)))
zs = sorted(set(round(p[i * 3 + 2], 4) for i in range(n)))
h = {}
for i in range(n):
    h[(round(p[i * 3], 4), round(p[i * 3 + 2], 4))] = p[i * 3 + 1]
def sample(x, z):
    i = min(max(bisect.bisect_right(xs, x) - 1, 0), len(xs) - 2)
    j = min(max(bisect.bisect_right(zs, z) - 1, 0), len(zs) - 2)
    u = (x - xs[i]) / (xs[i + 1] - xs[i]); v = (z - zs[j]) / (zs[j + 1] - zs[j])
    a, b = h[(xs[i], zs[j])], h[(xs[i + 1], zs[j])]
    c, d = h[(xs[i], zs[j + 1])], h[(xs[i + 1], zs[j + 1])]
    return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
nx = int(round((x1 - x0) / step)) + 1
nz = int(round((z1 - z0) / step)) + 1
vals = [sample(x0 + i * step, z0 + j * step) for j in range(nz) for i in range(nx)]
with open(out, "wb") as f:
    f.write(struct.pack("<5f", x0, z0, step, nx, nz))
    f.write(struct.pack("<%df" % len(vals), *vals))
print("BAKE", nx, nz, min(vals), max(vals))
