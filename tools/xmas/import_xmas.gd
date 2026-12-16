extends SceneTree
# 把 tools/xmas/cdp_dump.mjs + xmas_split.py 导出的暮雪星愿场景组装成 Godot 场景。
# 用法（必须带窗口运行：headless 的空渲染器不保存 MultiMesh 实例）：Godot --path . --script tools/xmas/import_xmas.gd -- <导出目录> <输出.scn> [节点id,节点id...]
# 只给节点 id 时，只导入这些节点及其子树（世界坐标保持不变）。
# 区域模式：第三个参数写 box:x0,y0,z0,x1,y1,z1[,ox,oy,oz]，只保留该世界范围内可见的物体/实例，
# 大网格（地形）按三角形裁切；结果平铺为世界坐标并整体减去 (ox,oy,oz)。
# 区域模式可再跟第四个参数 skip:id,id…，排除这些节点的整棵子树（例如狐狸单独做伙伴）。
var dir:String
var meta:Dictionary
var nodes:Array
var built := {}
var textures := {}
var materials := {}
var meshes := {}

func _initialize():
	var args := OS.get_cmdline_user_args()
	dir = args[0]
	var out:String = args[1]
	var only := []
	var region := ""
	if args.size() > 2 and args[2].begins_with("box:"):
		region = args[2].substr(4)
		if args.size() > 3 and args[3].begins_with("skip:"):
			for x in args[3].substr(5).split(","): _skip[int(x)] = true
	elif args.size() > 2 and not args[2].is_empty():
		for s in args[2].split(","): only.append(int(s))
	meta = JSON.parse_string(FileAccess.get_file_as_string(dir+"/meta.json"))
	nodes = meta.nodes
	var root := Node3D.new()
	root.name = "XmasValley"
	if not region.is_empty():
		var v := region.split_floats(",")
		_box = AABB(Vector3(v[0],v[1],v[2]),Vector3(v[3]-v[0],v[4]-v[1],v[5]-v[2]))
		if v.size() >= 9: _shift = Vector3(v[6],v[7],v[8])
		_region(root)
	elif only.is_empty():
		for n in nodes:
			if n.parent < 0: _build(n,root)
	else:
		for id in only:
			var n:Dictionary = nodes[id]
			var holder := _build(n,root)
			if holder:
				holder.transform = _world(n)
				holder.visible = true
	_own(root,root)
	var packed := PackedScene.new()
	packed.pack(root)
	var err := ResourceSaver.save(packed,out,ResourceSaver.FLAG_COMPRESS)
	print("XMAS_IMPORT nodes=%d meshes=%d mats=%d -> %s err=%d" % [built.size(),meshes.size(),materials.size(),out,err])
	quit()

var _skip := {}
var _box := AABB()
var _shift := Vector3.ZERO

func _visible_chain(n:Dictionary) -> bool:
	var p := n
	while true:
		if not p.visible or _skip.has(int(p.id)): return false
		if int(p.parent) < 0: return true
		p = nodes[int(p.parent)]
	return true

func _region(root:Node3D) -> void:
	var kept := 0
	for n in nodes:
		if n.type != "Mesh" or not n.has("geo") or not _visible_chain(n): continue
		var skip := false
		for mi in n.mat:
			if String(meta.mats[int(mi)].type) in ["ShaderMaterial","RawShaderMaterial"]: skip = true
		if skip: continue
		var w := _world(n)
		if n.has("inst"):
			var keep: Array[Transform3D] = []
			var cols: Array[Color] = []
			var f:Array = n.inst
			for i in int(n.get("count",0)):
				var t := w*_xf(f.slice(i*16,i*16+16))
				if _box.has_point(t.origin):
					keep.append(Transform3D(t.basis,t.origin-_shift))
					if n.has("instColor"):
						var c:Array = n.instColor
						cols.append(Color(c[i*3],c[i*3+1],c[i*3+2]))
			if keep.is_empty(): continue
			var mesh := _mesh(int(n.geo),n.mat)
			if mesh == null: continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = not cols.is_empty()
			mm.mesh = mesh
			mm.instance_count = keep.size()
			for i in keep.size():
				mm.set_instance_transform(i,keep[i])
				if mm.use_colors: mm.set_instance_color(i,cols[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Inst_%d" % n.id
			mmi.multimesh = mm
			if not n.get("cast",false): mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)
			kept += keep.size()
			continue
		var mesh := _mesh(int(n.geo),n.mat)
		if mesh == null: continue
		var bb := w*mesh.get_aabb()
		if not bb.intersects(_box): continue
		if bb.size.length() > _box.size.length()*1.2:
			mesh = _crop(mesh,w)
			if mesh == null: continue
			w = Transform3D()
		elif not _box.has_point(bb.get_center()):
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Mesh_%d" % n.id
		mi.mesh = mesh
		mi.transform = Transform3D(w.basis,w.origin-_shift)
		if not n.get("cast",false): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		kept += 1
	print("XMAS_REGION kept=%d box=%s" % [kept,_box])

# 大网格按三角形裁到区域内（世界坐标烘进顶点）
func _crop(mesh:ArrayMesh,w:Transform3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	var grow := _box.grow(1.5)
	for si in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(si)
		var v:PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nrm = a[Mesh.ARRAY_NORMAL]
		var idx:PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var remap := {}
		var nv := PackedVector3Array(); var nn := PackedVector3Array(); var nuv := PackedVector2Array(); var nc := PackedColorArray()
		var ncu := PackedFloat32Array()
		var ni := PackedInt32Array()
		var uv = a[Mesh.ARRAY_TEX_UV]; var col = a[Mesh.ARRAY_COLOR]; var cu = a[Mesh.ARRAY_CUSTOM0]
		for t in range(0,idx.size(),3):
			var inside := false
			for k in 3:
				if grow.has_point(w*v[idx[t+k]]): inside = true
			if not inside: continue
			for k in 3:
				var o := idx[t+k]
				if not remap.has(o):
					remap[o] = nv.size()
					nv.append(w*v[o]-_shift)
					if nrm != null: nn.append((w.basis*nrm[o]).normalized())
					if uv != null: nuv.append(uv[o])
					if col != null: nc.append(col[o])
					if cu != null: ncu.append_array([cu[o*4],cu[o*4+1],cu[o*4+2],cu[o*4+3]])
				ni.append(remap[o])
		if ni.is_empty(): continue
		var b := []; b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = nv
		if nrm != null: b[Mesh.ARRAY_NORMAL] = nn
		if uv != null: b[Mesh.ARRAY_TEX_UV] = nuv
		if col != null: b[Mesh.ARRAY_COLOR] = nc
		var fmt := 0
		if cu != null:
			b[Mesh.ARRAY_CUSTOM0] = ncu
			fmt = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		b[Mesh.ARRAY_INDEX] = ni
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,b,[],{},fmt)
		out.surface_set_material(out.get_surface_count()-1,mesh.surface_get_material(si))
	return out if out.get_surface_count() > 0 else null

func _own(n:Node,root:Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c,root)

static func _xf(m:Array) -> Transform3D:
	return Transform3D(Basis(Vector3(m[0],m[1],m[2]),Vector3(m[4],m[5],m[6]),Vector3(m[8],m[9],m[10])),Vector3(m[12],m[13],m[14]))

func _world(n:Dictionary) -> Transform3D:
	var t := _xf(n.matrix)
	var p:int = n.parent
	while p >= 0:
		t = _xf(nodes[p].matrix)*t
		p = nodes[p].parent
	return t

func _build(n:Dictionary,parent:Node3D) -> Node3D:
	var node:Node3D
	match n.type:
		"Mesh":
			node = _mesh_node(n)
		"Scene","Group","Object3D","Bone":
			node = Node3D.new()
		_:
			return null
	if node == null:
		return null
	node.name = "%s_%d" % [n.type,n.id]
	node.transform = _xf(n.matrix)
	node.visible = n.visible
	parent.add_child(node)
	built[n.id] = node
	for c in nodes:
		if c.parent == n.id: _build(c,node)
	return node

func _mesh_node(n:Dictionary) -> Node3D:
	# 原版的天球、雾片、光柱等是自定义 ShaderMaterial 特效，Godot 侧用自己的天空/雾代替
	for mi in n.mat:
		if String(meta.mats[int(mi)].type) in ["ShaderMaterial","RawShaderMaterial"]:
			return Node3D.new()
	var mesh := _mesh(int(n.geo),n.mat)
	if mesh == null:
		return Node3D.new()
	if n.has("inst"):
		var count:int = n.get("count",0)
		if count <= 0: return Node3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = n.has("instColor")
		mm.mesh = mesh
		mm.instance_count = count
		var f:Array = n.inst
		for i in count:
			mm.set_instance_transform(i,_xf(f.slice(i*16,i*16+16)))
			if mm.use_colors:
				var c:Array = n.instColor
				mm.set_instance_color(i,Color(c[i*3],c[i*3+1],c[i*3+2]))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if not n.get("cast",false): mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mmi
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if not n.get("cast",false): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _read(f:FileAccess,entry:Array) -> PackedFloat32Array:
	f.seek(int(entry[0]))
	return f.get_buffer(int(entry[1])*4).to_float32_array()

func _mesh(gi:int,mats:Array) -> ArrayMesh:
	var key := "%d:%s" % [gi,str(mats)]
	if meshes.has(key): return meshes[key]
	var g:Dictionary = meta.geoms[gi]
	var lay:Dictionary = g.layout
	if not lay.has("position"): return null
	var f := FileAccess.open("%s/geo/%d.bin" % [dir,gi],FileAccess.READ)
	var pos := _read(f,lay.position)
	var vcount := pos.size()/3
	var verts := PackedVector3Array(); verts.resize(vcount)
	for i in vcount: verts[i] = Vector3(pos[i*3],pos[i*3+1],pos[i*3+2])
	var arrays := []; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	if lay.has("normal"):
		var nr := _read(f,lay.normal)
		var normals := PackedVector3Array(); normals.resize(vcount)
		for i in vcount: normals[i] = Vector3(nr[i*3],nr[i*3+1],nr[i*3+2])
		arrays[Mesh.ARRAY_NORMAL] = normals
	if lay.has("uv"):
		var u := _read(f,lay.uv)
		var uvs := PackedVector2Array(); uvs.resize(vcount)
		for i in vcount: uvs[i] = Vector2(u[i*2],u[i*2+1])
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if lay.has("color"):
		var c := _read(f,lay.color)
		var k:int = int(lay.color[2])
		var cols := PackedColorArray(); cols.resize(vcount)
		for i in vcount: cols[i] = Color(c[i*k],c[i*k+1],c[i*k+2],c[i*k+3] if k == 4 else 1.)
		arrays[Mesh.ARRAY_COLOR] = cols
	var format := 0
	if lay.has("bend"):
		var b := _read(f,lay.bend)
		var custom := PackedFloat32Array(); custom.resize(vcount*4)
		for i in vcount: custom[i*4] = b[i]
		arrays[Mesh.ARRAY_CUSTOM0] = custom
		format = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var index := PackedInt32Array()
	if lay.has("__index"):
		f.seek(int(lay.__index[0]))
		index = f.get_buffer(int(lay.__index[1])*4).to_int32_array()
	else:
		index.resize(vcount)
		for i in vcount: index[i] = i
	var groups:Array = g.groups
	if groups.is_empty(): groups = [{"start":0,"count":index.size(),"materialIndex":0}]
	var mesh := ArrayMesh.new()
	for gr in groups:
		var start:int = int(gr.start)
		var count:int = mini(int(gr.count) if gr.count != null and float(gr.count) < 1e15 else index.size(),index.size()-start)
		count -= count%3
		if count <= 0: continue
		var tri := PackedInt32Array(); tri.resize(count)
		for t in range(0,count,3):
			# Three.js 逆时针为正面，Godot 顺时针为正面
			tri[t] = index[start+t]; tri[t+1] = index[start+t+2]; tri[t+2] = index[start+t+1]
		var a := arrays.duplicate()
		a[Mesh.ARRAY_INDEX] = tri
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},format)
		var mi:int = int(gr.get("materialIndex",0))
		mesh.surface_set_material(mesh.get_surface_count()-1,_material(int(mats[mini(mi,mats.size()-1)]),lay.has("color")))
	meshes[key] = mesh
	return mesh

func _texture(ti:int) -> Texture2D:
	if ti < 0: return null
	if textures.has(ti): return textures[ti]
	var path := "%s/tex/%d.png" % [dir,ti]
	var tex:Texture2D = null
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	textures[ti] = tex
	return tex

func _srgb(c) -> Color:
	if c == null: return Color.WHITE
	return Color(c[0],c[1],c[2]).linear_to_srgb()

func _material(mi:int,has_colors:bool) -> Material:
	var key := "%d:%s" % [mi,has_colors]
	if materials.has(key): return materials[key]
	var m:Dictionary = meta.mats[mi]
	var out:Material
	if str(m.get("patch","")).contains("wk(t)") or str(m.get("key","")) == "fir_bounced":
		var fir := ShaderMaterial.new()
		fir.shader = preload("res://world/shaders/fir.gdshader")
		fir.set_shader_parameter("branches",_texture(int(m.get("map",-1))))
		fir.set_shader_parameter("flip_v",true)
		out = fir
	else:
		var s := StandardMaterial3D.new()
		s.albedo_color = _srgb(m.get("color"))
		s.roughness = m.get("roughness") if m.get("roughness") != null else 1.
		s.metallic = m.get("metalness") if m.get("metalness") != null else 0.
		if m.get("type") in ["MeshLambertMaterial","MeshBasicMaterial"]:
			s.metallic = 0.; s.roughness = 1.
			s.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		if m.get("type") == "MeshBasicMaterial":
			s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		s.vertex_color_use_as_albedo = m.get("vertexColors",false) == true and has_colors
		var tex := _texture(int(m.get("map",-1)))
		if tex:
			s.albedo_texture = tex
			var t:Dictionary = meta.textures[int(m.get("map",-1))]
			var rep := Vector2(t.repeat[0],t.repeat[1])
			var off := Vector2(t.offset[0],t.offset[1])
			if t.flipY:
				s.uv1_scale = Vector3(rep.x,-rep.y,1); s.uv1_offset = Vector3(off.x,1.-off.y,0)
			else:
				s.uv1_scale = Vector3(rep.x,rep.y,1); s.uv1_offset = Vector3(off.x,off.y,0)
			s.texture_repeat = int(t.wrapS) == 1000
		var nt := _texture(int(m.get("normalMap",-1)))
		if nt:
			s.normal_enabled = true; s.normal_texture = nt
		var em = m.get("emissive")
		if em != null and (em[0]+em[1]+em[2]) > .001:
			s.emission_enabled = true
			s.emission = _srgb(em)
			s.emission_energy_multiplier = m.get("emissiveIntensity") if m.get("emissiveIntensity") != null else 1.
			var et := _texture(int(m.get("emissiveMap",-1)))
			if et: s.emission_texture = et
		if float(m.get("alphaTest",0.)) > 0.:
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			s.alpha_scissor_threshold = m.get("alphaTest")
		elif m.get("transparent",false):
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.albedo_color.a = float(m.get("opacity",1.))
			if int(m.get("blending",1)) == 2: s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		match int(m.get("side",0)):
			1: s.cull_mode = BaseMaterial3D.CULL_FRONT
			2: s.cull_mode = BaseMaterial3D.CULL_DISABLED
		if float(m.get("sheen",0.)) > 0.:
			s.rim_enabled = true; s.rim = .5*float(m.get("sheen")); s.rim_tint = .7
		out = s
	materials[key] = out
	return out
