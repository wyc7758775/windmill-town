class_name Matte
# 哑光：全场景关闭镜面高光与菲涅尔反光。配合 landscape 里“阳光 + 环境光 ≤ 1”
# 的能量预算，任何表面最亮只到它自身的颜色，不会出现死白过曝。
static func apply(root:Node) -> void:
	if root is GeometryInstance3D:
		var g := root as GeometryInstance3D
		_fix(g.material_override)
		if root is MeshInstance3D:
			var m := root as MeshInstance3D
			for i in m.get_surface_override_material_count():
				_fix(m.get_surface_override_material(i))
			if m.mesh:
				for i in m.mesh.get_surface_count():
					_fix(m.mesh.surface_get_material(i))
		elif root is MultiMeshInstance3D:
			var mm := (root as MultiMeshInstance3D).multimesh
			if mm and mm.mesh:
				for i in mm.mesh.get_surface_count():
					_fix(mm.mesh.surface_get_material(i))
	for child in root.get_children():
		apply(child)

static func _fix(mat:Material) -> void:
	if mat is BaseMaterial3D:
		var b := mat as BaseMaterial3D
		if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			return
		b.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		b.metallic = 0.
		b.metallic_specular = 0.
		b.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	if mat and mat.next_pass:
		_fix(mat.next_pass)
