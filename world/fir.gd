class_name Fir
extends RefCounted
# 暮雪星愿里的写实云杉，逐行移植自它的 NS() 生成器：
# 每层轮生若干主枝，主枝两侧再出侧枝，枝条是贴针叶图集的弯曲插片；
# 顶部再补一圈短枝把树冠收尖。随机数与原版同一个 LCG，种子相同则形状完全一致。
# detail: 0 近景, 1 中景, 2 远景, 3 塔形（原版的 t=false/true/2/3）。

const SEEDS := [225,781,947,598,459,2059,768,441,925]
const HEIGHT := 2.9

static var _cache := {}
static var _material: ShaderMaterial
static var _bark: StandardMaterial3D

static func mesh(seed:int, detail:=0) -> ArrayMesh:
	var key := seed*4+detail
	if not _cache.has(key):
		_cache[key] = _build(seed,detail)
	return _cache[key]

static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://world/shaders/fir.gdshader")
		_material.set_shader_parameter("branches",preload("res://assets/textures/fir_branch.png"))
	return _material

static func bark() -> StandardMaterial3D:
	if _bark == null:
		_bark = StandardMaterial3D.new()
		_bark.albedo_color = Color8(0x51,0x3a,0x2d)
		_bark.roughness = .91
		_bark.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_bark.vertex_color_use_as_albedo = true
	return _bark

# 原版 cM()：底部外扩成板根、表面有棱纹的细长树干。
static func trunk() -> ArrayMesh:
	if _cache.has(-1):
		return _cache[-1]
	var cyl := CylinderMesh.new()
	cyl.top_radius = .006
	cyl.bottom_radius = .074
	cyl.height = 2.91
	cyl.radial_segments = 11
	cyl.rings = 14
	var arrays := cyl.get_mesh_arrays()
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	for i in pos.size():
		var v := pos[i]+Vector3(0,1.382,0)
		var q := 1.+.07*sin(5.*atan2(v.x,v.z)+v.y)+.48*exp(-maxf(v.y,0.)*10.)
		pos[i] = Vector3(q*v.x+.013*sin(v.y*3.),v.y,q*v.z+.008*sin(v.y*4.))
		var g := .75+.25*sin(atan2(v.x,v.z)*7.+v.y*13.)
		colors.append(Color(g,g,g))
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_NORMAL] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	st.create_from(raw,0)
	st.generate_normals()
	var out := st.commit()
	_cache[-1] = out
	return out

class _Lcg:
	var s: int
	func _init(seed:int) -> void:
		s = seed & 0xFFFFFFFF
	func next() -> float:
		s = (s*1664525+1013904223) & 0xFFFFFFFF
		return s/4294967296.

static func _build(seed:int, t:int) -> ArrayMesh:
	var I := _Lcg.new(seed)
	var C: Array[Vector3] = []
	var uv: Array[Vector2] = []
	var col: Array[Color] = []
	var bend: Array[float] = []
	var idx: Array[int] = []
	var i := seed%5
	var B: float = [.32,.43,.53,.28,.37][i]
	var e := t == 2
	var a := t == 3
	var mid := t != 0
	var k := 9 if e else (16 if a else (12 if mid else 18))
	var J := HEIGHT
	var r := .95
	var G: float = [.56,.74,.47,.7,.66][i]
	var h := B
	var Y := seed%9*.7
	var n: float = [.62,.49,.71,.6,.73][i]
	for m in k:
		var p := float(m)/k
		var M := 2.39996*m+.72*I.next()
		var R := int(floor((6.8 if e else (7.6 if mid else 9.6))*(1.-.32*p)+1.6*I.next()))
		var o := h+(J-h)*p
		for w in R:
			var U := M+TAU*(w+.72*I.next())/R
			var b := cos(U)
			var Z := sin(U)
			var K := cos(U-Y)
			var F := (.78+.38*I.next())*(1.-.11*K+.085*sin(m*1.2+seed))
			var L := r*pow(1.-p,G)*F
			var V := L*(.23+.22*I.next())*pow(1.-p,.92)
			var O := L*(.11*I.next()+.32*pow(p,4))
			var x := o+.79*V+(J-h)*I.next()/k
			var j := (I.next()-.5)*.26*L
			var W := n+.11*K+.23*p+.27*(I.next()-.5)
			var c := .75+.39*I.next()
			# 一根插片：start/span 沿主枝的位置，lat 横向偏移，droop 下垂，
			# width 宽度，twist 扭转，load 积雪程度（决定用哪块图集），segs 分段。
			var card := func(start:float,span:float,lat:float,droop:float,width:float,twist:float,load:float,segs:int,main:bool) -> void:
				var base := C.size()
				var tile := clampi(int(floor(7.*load+3.2*(I.next()-.5))),0,7)
				var cols := 2 if main else 1
				for g in segs+1:
					var s := float(g)/segs
					var along := start+span*s
					var reach := L*along
					var y := x-V*along*(1.6-.61*along)+O*pow(along,3)-droop*pow(s,1.5)
					var half := width*(.59+.54*minf(1.,s*4.))*(1.-.29*pow(s,3))
					for z in cols+1:
						var d := float(z)/cols
						var q := d*2.-1.
						var side := j*along*along+lat*s+q*half*cos(twist)
						var lift := half*(q*sin(twist)+(.55*q*q if main else 0.))
						var out := reach-q*half*(lat/L)*.87
						C.append(Vector3(b*out-Z*side,y-lift,Z*out+b*side))
						uv.append(Vector2((tile%4+s)*.25,(floor(tile/4.)+d)*.5))
						var v := c*(.46+.61*along+.16*p)*(1.-.105*q*q)*(1. if main else .97)
						col.append(Color(v*.98,v,v*.96))
						bend.append(along*along*(.51+.58*p))
						if g > 0 and z > 0:
							var at := base+g*(cols+1)+z
							idx.append_array([at-cols-2,at-cols-1,at,at-cols-2,at,at-1])
			var tw := I.next()-.5
			card.call(0.,1.,0.,0.,L*(.44 if e else (.39 if mid else .27)),tw,W,1 if e else (2 if mid else 4),true)
			var q := 2 if e else (4 if a else (3 if mid else 6))
			for N in q:
				var y := .06+.71*(N+.52*I.next())/q
				var dir := 1. if N%2 else -1.
				var f := L*(1.-.54*y)*(.79+.36*I.next())
				var P := f*(.134+.24*I.next())*(1.-.42*p)
				var wid := f*(.288 if e else (.245 if mid else .181))
				var span := minf(1.08-y,.23+.21*I.next())
				var lat := dir*f*(.11+.21*I.next())
				var twist := (I.next()*.81+.19)*dir
				var load := W-.17+.32*(I.next()-.5)
				card.call(y,span,lat,P,wid,twist,load,1 if mid else 2,false)
	# 树冠顶部的一圈短枝
	var tops := 10 if e else (47 if a else (17 if mid else 41))
	for p in tops:
		var M := (p+.41*I.next())/tops
		var R := J*(.626+.345*M)
		var o := p*2.4+.56*I.next()+seed
		var w := cos(o)
		var U := sin(o)
		var b := (.414+.22*I.next())*(1.-.815*M)
		var Z := (.65+.48*I.next())*b
		var K := C.size()
		var F := int(floor(2+6*I.next()))
		var L := b*(.39+.33*I.next())
		var V := .073+.057*I.next()+pow(M,5)*.13
		for O in 3:
			var x := O*.5
			var j := Z*x
			var W := R+V*x*x-.17*b*sin(PI*x)
			for c in [-1.,1.]:
				var u: float = c*L*(.78+.32*sin(PI*x))
				C.append(Vector3(w*j-U*u,W-.21*u,U*j+w*u))
				uv.append(Vector2((F%4+x)*.25,(floor(F/4.)+(c+1.)*.5)*.5))
				var v := .63+.48*x+.18*M
				col.append(Color(v*.98,v,v*.96))
				bend.append(x*x*.81)
			if O > 0:
				var at := K+2*O
				idx.append_array([at-2,at-1,at+1,at-2,at+1,at])
	# Three.js 的 computeVertexNormals，再把绕序翻成 Godot 的顺时针正面。
	var normals: Array[Vector3] = []
	normals.resize(C.size())
	normals.fill(Vector3.ZERO)
	for f in range(0,idx.size(),3):
		var va := C[idx[f]]
		var vb := C[idx[f+1]]
		var vc := C[idx[f+2]]
		var nrm := (vc-vb).cross(va-vb)
		for v in 3:
			normals[idx[f+v]] += nrm
	var flipped := PackedInt32Array()
	flipped.resize(idx.size())
	for f in range(0,idx.size(),3):
		flipped[f] = idx[f]
		flipped[f+1] = idx[f+2]
		flipped[f+2] = idx[f+1]
	var custom := PackedFloat32Array()
	custom.resize(C.size()*4)
	for v in C.size():
		normals[v] = normals[v].normalized() if normals[v].length_squared() > 0. else Vector3.UP
		custom[v*4] = bend[v]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(C)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(normals)
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(uv)
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(col)
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = flipped
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out
