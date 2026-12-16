extends Node3D

# Group equal shapes and finishes into a single draw. The same geometry
# survives weather transitions, including the riverbed and the three islands.
enum {BOX, BALL, POLE, PEAK, STONE, LEAF, FACET, TRUNK}
enum {SOLID, BUDS, CROWN, FIR, LAMP, SNOW, BLOOM, GRASS, RIDGE, HIGH, ICING, BUDS2, CROWN2}
# field, road, flowering trees, shade trees, pine, grass, foothills, highlands, peaks,
# deep field, deep shade trees, pale flowering trees（取自旧版 Three.js 的季节色）
const PALETTES := {
	"spring":["b2d959","f5d293","ff9aa7","9dcf41","2f7d5b","5fa43a","5aa35a","6f9e95","9ab6cc","65ac3a","4c9437","ffced8"],
	"summer":["97d85b","f0cd8c","70b943","88cb38","236f50","449449","4a9850","5f9488","8eaac4","499f45","34894a","bbdd54"],
	"autumn":["e6b458","f8d192","ff8434","e9a436","4f7a4c","bd8037","a8763f","8f7d68","a3a9bf","c98535","c7541b","ffce4d"],
	"winter":["f2efee","dcd5d2","d5ecff","dfebed","4f7f86","a4c6d1","598197","91afc4","fafbff","e9e7ec","749da6","fffafa"]
}
const GRASS_TINT := {"spring":Color(1,1,1),"summer":Color(.86,1.,.8),"autumn":Color(1.28,.9,.5),"winter":Color(1,1,1)}
const WHEAT_TINT := {"spring":Color(.62,1.05,.42),"summer":Color(.95,1.,.62),"autumn":Color(1,1,1),"winter":Color(1,1,1)}
const BLADES := [0xbcd93e,0x84ba32,0x98d13c,0xc6d847,0x6eac34]
const HEADS := [0xffc32e,0xffb520,0xffe263,0xffd54e,0xffba24]
const DAISIES := [0xfff9e2,0xfffdf1,0xffd137,0xff7659,0xf7a3ce,0xffbd22]
const FIELD := Rect2(10.21,13.2,15.58,13.6)
const SIDES := [-1.,1.]
const PHASES := [0.,-.91,PI/2,-PI/2,2.24,-2.24,.91]
const LAKE := Vector2(10.7,-54)
const ISLANDS := [Vector3(0,-53,3.4),Vector3(24,-60,4.5),Vector3(16,-43,2.7)]
const MAP_CENTER := Vector2(64,48)
const RESOLUTION := 12
# 太阳与暮雪星愿一致：低悬在南面雪山之上，镜头朝北看时正好逆光。
## 世界单位换算成米：小橘约 2 单位高≈真实 1.25 米的孩子，所以 1 单位 = 0.625 米；
## 暮雪星愿的资产按 1/0.625 = 1.6 倍导入。
const METRES_PER_UNIT := .625
const XMAS_SCALE := 1.6
var grade: MeshInstance3D
var _fills: Array[DirectionalLight3D] = []
## 只做冬季时跳过只属于其他季节的低多边形点缀
const WINTER_ONLY := true
const SUN := Vector3(-.39,.216,-1.)
const MOON := Vector3(.222,.291,-1)
const WOOD := 0x894831
const DARK := 0x3c3735
const LIT := 0xffdc94
const WHITE := 0xffffff
const TEAL := 0x2e5354
var _rng := RandomNumberGenerator.new()
var _shapes: Array[Mesh] = []
var _colors: Array[StandardMaterial3D] = []
var _groups: Dictionary = {}
var _snow := Node3D.new()
var _flowers := Node3D.new()
var _halos := Node3D.new()
var _env := Environment.new()
var _world := WorldEnvironment.new()
var _sun := DirectionalLight3D.new()
var _screen := ShaderMaterial.new()
var _ground := ShaderMaterial.new()
var _surface := ShaderMaterial.new()
var _flakes := ShaderMaterial.new()
var _snowfall := MultiMeshInstance3D.new()
var _lamps: Array[Vector3] = []
var _lamps_on := false
var _lights: Array[OmniLight3D] = []
var _fish: Array[MultiMesh] = []
var _mask: Image
var _night := false
var _last_light_check := Vector3.INF
var _clear := Callable()
var _blades := ShaderMaterial.new()
var _wheat := ShaderMaterial.new()
var _sky_life := Node3D.new()
var _petals := MultiMeshInstance3D.new()
var _firs: Array = []
var _drift := ShaderMaterial.new()
var _cloud := ShaderMaterial.new()
var _grain := ImageTexture.create_from_image(preload("res://assets/grain.res"))

func build(town:Dictionary, homes:Array, clear:=Callable()) -> void:
	_rng.seed = 82459
	_clear = clear
	_shapes_and_colors()
	_weather()
	_ground_cover(town.paths,homes)
	# _hills()  远山改由全景贴图提供
	_valley()
	_trees(town.trees)
	_plant_firs()
	_vegetation()
	_waterfront(town.bridgeX,town.bridgeZ)
	_illumination(town.lamps)
	_flush()
	_mask = null
	_shoal()
	change("spring",false,"off",0)

func set_outdoors(enabled:bool) -> void:
	visible = enabled
	_world.environment = _env if enabled else null
	if grade: grade.visible = enabled

func change(season:String,night:bool,snowfall:String,phase:int) -> void:
	var p: Array = PALETTES.get(season,PALETTES.spring)
	var frost := season == "winter"
	var snowing := frost and snowfall not in ["","none","off","clear"]
	var heavy := snowing and snowfall != "light"
	_night = night
	_last_light_check = Vector3.INF
	_snow.visible = frost
	_flowers.visible = not frost
	# 冬天的小镇一直是暮色：路灯常亮（原版开场的灯笼和灯串就是夕照下亮着的）
	_lamps_on = night or frost
	_halos.visible = _lamps_on
	_snowfall.visible = snowing
	_snowfall.multimesh.visible_instance_count = 5900 if heavy else 1340
	_flakes.set_shader_parameter("wind",.84 if heavy else .31)
	_flakes.set_shader_parameter("tint",Color("b9d4ed" if night else "ffffff"))
	_ground.set_shader_parameter("winter",frost)
	Fir.material().set_shader_parameter("frost",frost)
	_ground.set_shader_parameter("grass",Color(p[0]))
	_ground.set_shader_parameter("track",Color(p[1]))
	_surface.set_shader_parameter("winter",frost)
	_surface.set_shader_parameter("night",night)
	for i in 7:
		_colors[[BUDS,CROWN,FIR,GRASS,RIDGE,HIGH,ICING][i]].albedo_color = Color(p[i+2])
	_ground.set_shader_parameter("lush",Color(p[9]))
	_colors[CROWN2].albedo_color = Color(p[10])
	_colors[BUDS2].albedo_color = Color(p[11])
	_blades.set_shader_parameter("tint",GRASS_TINT.get(season,Color.WHITE))
	_wheat.set_shader_parameter("tint",WHEAT_TINT.get(season,Color.WHITE))
	_blades.set_shader_parameter("breeze",.34 if heavy else .18)
	_wheat.set_shader_parameter("breeze",.34 if heavy else .18)
	_sky_life.visible = false  # 云已在全景贴图里
	_petals.visible = season in ["spring","autumn"] and not snowing
	_drift.set_shader_parameter("tint",Color("ffc1d0" if season == "spring" else "f29a3e"))
	_colors[LAMP].albedo_color = Color("fff7c3" if _lamps_on else "ffeac0")
	_colors[LAMP].emission_energy_multiplier = (1.32 if night else 2.4) if _lamps_on else .07
	for lamp in _lights:
		lamp.visible = _lamps_on
		lamp.light_energy = 0.
	var angle:float = PHASES[clampi(phase,0,6)]
	var flux := .5+.5*cos(angle)
	_screen.set_shader_parameter("dusk",.75 if night else (.35 if snowing else 0.))
	_screen.set_shader_parameter("sundown",1. if night else 0.)
	_screen.set_shader_parameter("lit",1. if night else 0.)
	# 白天的灯光、雾、色调完全采用暮雪星愿的参数（world/grade.gd）；夜里再压暗转冷。
	Grade.environment(_env,METRES_PER_UNIT)
	Grade.sun(_sun)
	for f in _fills: f.visible = not night
	if night:
		_sun.basis = Basis.looking_at(-MOON.normalized(),Vector3.UP)
		_sun.light_color = Color("9cbbf3")
		_sun.light_energy = .21+.21*flux
		_env.ambient_light_color = Color("718fcb")
		_env.ambient_light_energy = .2+.12*flux
		_env.fog_light_color = Color("14213c")
	elif heavy:
		# 原版开场也在下小雪，夕阳照样满强度；只有大雪才压暗、拉近雾
		_sun.light_energy *= .72
		_env.fog_depth_begin = 10./METRES_PER_UNIT
		_env.fog_depth_end = 80./METRES_PER_UNIT
	_cloud.set_shader_parameter("dim",.86 if snowing else 1.)
	if grade:
		grade.material_override.set_shader_parameter("dusk",.8 if night else (.35 if heavy else 0.))
		grade.material_override.set_shader_parameter("mist",1.5 if heavy else 1.)

func advance(t:float,dt:float,hero:Vector3,camera:Camera3D) -> void:
	if not visible:
		return
	if _snowfall.visible:
		_flakes.set_shader_parameter("focus",hero.lerp(camera.position,.28) if camera != null else hero)
	if _petals.visible:
		_drift.set_shader_parameter("focus",hero.lerp(camera.position,.28) if camera != null else hero)
	if _lamps_on:
		# Fade out departing lamps before reusing the light for a new one.
		if _last_light_check.distance_squared_to(hero) > 1.:
			_last_light_check = hero
			_lamps.sort_custom(func(a:Vector3,b:Vector3) -> bool: return a.distance_squared_to(hero)<b.distance_squared_to(hero))
		for i in _lights.size():
			var lamp := _lights[i]
			var target := _lamps[i]
			lamp.position = target
			var power := (4.2 if _night else 2.6)*(1.-smoothstep(10.,17.,hero.distance_to(target)))
			lamp.light_energy = lerpf(lamp.light_energy,power,1.-exp(-dt*7.5))
	if hero.z < 7.:
		_swim(t,hero)

func _rand(low:float,high:float) -> float:
	return _rng.randf_range(low,high)

func _shapes_and_colors() -> void:
	var cube := BoxMesh.new()
	var ball := SphereMesh.new()
	ball.radial_segments = 10
	ball.rings = 5
	var post := CylinderMesh.new()
	post.height = 1
	post.radial_segments = 10
	var cone := CylinderMesh.new()
	cone.height = 1
	cone.top_radius = .015
	cone.radial_segments = 7
	cone.rings = 1
	var blade := PrismMesh.new()
	blade.size = Vector3.ONE
	var trunk := CylinderMesh.new()
	trunk.height = 1
	trunk.bottom_radius = .5
	trunk.top_radius = .26
	trunk.radial_segments = 8
	trunk.rings = 1
	# 树冠、花头和石块用平面着色的二十面体：低多边形的块面在阳光下有明暗，
	# 这是旧版画面最有味道的地方。
	_shapes.assign([cube,ball,post,_flat(cone),_facet(0,.5),blade,_facet(1,1.),trunk])
	for i in CROWN2+1:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .91
		mat.metallic_specular = 0.
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_colors.append(mat)
	_colors[LAMP].emission_enabled = true
	_colors[LAMP].emission = Color("ffc467")
	for n in [_snow,_flowers,_halos,_sky_life]:
		add_child(n)

static func _flat(source:Mesh) -> Mesh:
	var st := SurfaceTool.new()
	st.create_from(source,0)
	st.deindex()
	st.generate_normals()
	return st.commit()

static func _facet(detail:int,radius:float) -> Mesh:
	var t := (1.+sqrt(5.))*.5
	var v := [Vector3(-1,t,0),Vector3(1,t,0),Vector3(-1,-t,0),Vector3(1,-t,0),Vector3(0,-1,t),Vector3(0,1,t),
		Vector3(0,-1,-t),Vector3(0,1,-t),Vector3(t,0,-1),Vector3(t,0,1),Vector3(-t,0,-1),Vector3(-t,0,1)]
	var faces := [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],
		[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]
	var tris := []
	for f:Array in faces:
		tris.append([v[f[0]].normalized(),v[f[1]].normalized(),v[f[2]].normalized()])
	for d in detail:
		var next := []
		for tri:Array in tris:
			var ab:Vector3 = (tri[0]+tri[1]).normalized()
			var bc:Vector3 = (tri[1]+tri[2]).normalized()
			var ca:Vector3 = (tri[2]+tri[0]).normalized()
			next.append_array([[tri[0],ab,ca],[ab,tri[1],bc],[ca,bc,tri[2]],[ab,bc,ca]])
		tris = next
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri:Array in tris:
		var a:Vector3 = tri[0]
		var b:Vector3 = tri[1]
		var c:Vector3 = tri[2]
		var n := (b-a).cross(c-a)
		if n.dot(a+b+c) > 0.:
			# Godot 以顺时针为正面，外侧必须是正面，否则双面材质会把法线翻向内侧。
			var swap := b
			b = c
			c = swap
		n = -(b-a).cross(c-a).normalized()
		for q:Vector3 in [a,b,c]:
			st.set_normal(n)
			st.add_vertex(q*radius)
	return st.commit()

func _add(shape:int,finish:int,rgb:int,pos:Vector3,size:Vector3,angles:=Vector3.ZERO) -> void:
	var key := finish*10+shape
	if not _groups.has(key):
		_groups[key] = []
	var trans := Transform3D(Basis.from_euler(angles)*Basis.from_scale(size),pos)
	_groups[key].append([trans,Color.hex((rgb<<8)|255)])

func _beam(a:Vector3,b:Vector3,r:float,rgb:int) -> void:
	var dir := b-a
	var key := POLE
	if not _groups.has(key):
		_groups[key] = []
	var frame := Basis(Quaternion(Vector3.UP,dir.normalized()))*Basis.from_scale(Vector3(r*2,dir.length(),r*2))
	_groups[key].append([Transform3D(frame,(a+b)*.5),Color.hex((rgb<<8)|255)])

func _flush() -> void:
	for key:int in _groups:
		var finish := floori(key/10.)
		var pieces:Array = _groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _shapes[key%10]
		mm.use_colors = true
		mm.instance_count = pieces.size()
		for i in pieces.size():
			mm.set_instance_transform(i,pieces[i][0])
			mm.set_instance_color(i,pieces[i][1])
		var node := MultiMeshInstance3D.new()
		node.material_override = _colors[finish]
		node.multimesh = mm
		if finish in [BLOOM,GRASS,LAMP] or key%10 == STONE:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if finish == SNOW:
			_snow.add_child(node)
		elif finish in [BLOOM,GRASS]:
			_flowers.add_child(node)
		else:
			add_child(node)
	_groups.clear()

func _weather() -> void:
	# 远景是暮雪星愿的写实夕照雪山全景贴图，不再用程序天空和低多边形远山。
	_screen.shader = preload("res://world/shaders/alpenglow.gdshader")
	_screen.set_shader_parameter("atlas",preload("res://assets/textures/alpenglow.png"))
	_screen.set_shader_parameter("sun_dir",SUN)
	var sky := Sky.new()
	sky.sky_material = _screen
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	_env.sky = sky
	_env.background_mode = Environment.BG_SKY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# 灯光、色调映射、辉光、雾都按暮雪星愿原版参数（world/grade.gd）
	Grade.environment(_env,METRES_PER_UNIT)
	_fills = Grade.lights(self)
	_world.environment = _env
	add_child(_world)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 40.
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.shadow_bias = .055
	_sun.shadow_normal_bias = 1.35
	_sun.shadow_opacity = .8
	add_child(_sun)
	_flakes.shader = preload("res://world/shaders/flurry.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 5900
	for i in mm.instance_count:
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(_rand(-17,17),_rand(0,14),_rand(-17,17))))
		mm.set_instance_custom_data(i,Color(_rng.randf(),_rng.randf(),_rng.randf(),_rng.randf()))
	_snowfall.multimesh = mm
	_snowfall.material_override = _flakes
	_snowfall.custom_aabb = AABB(Vector3(-72,-1,-101),Vector3(144,17,158))
	_snowfall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_snowfall)
	# 春秋飘落的花瓣/落叶：复用雪花的漂移着色器，数量少、颜色随季节。
	_drift.shader = _flakes.shader
	_drift.set_shader_parameter("wind",.42)
	var drift := MultiMesh.new()
	drift.transform_format = MultiMesh.TRANSFORM_3D
	drift.use_custom_data = true
	drift.mesh = QuadMesh.new()
	drift.instance_count = 150
	for i in drift.instance_count:
		drift.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(_rand(-17,17),_rand(0,14),_rand(-17,17))))
		drift.set_instance_custom_data(i,Color(_rng.randf(),_rng.randf(),_rng.randf(),.55+.45*_rng.randf()))
	_petals.multimesh = drift
	_petals.material_override = _drift
	_petals.custom_aabb = _snowfall.custom_aabb
	_petals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_petals)
	# 唯美积云：远处一圈高耸的平底积云，天上再散几朵小云；不受雾影响。
	var puff := SphereMesh.new()
	puff.radius = 1.
	puff.height = 2.
	puff.radial_segments = 18
	puff.rings = 9
	_cloud.shader = preload("res://world/shaders/cumulus.gdshader")
	var pieces := []
	for i in 26:
		var far := i < 18
		var a := i*2.39996+.4
		var r := _rand(140.,195.) if far else _rand(75.,110.)
		var floor_y := _rand(16.,30.) if far else _rand(38.,52.)
		var center := Vector3(sin(a)*r,floor_y,cos(a)*r-21.)
		var size := _rand(1.,1.9) if far else _rand(.45,.8)
		var frame := Basis(Vector3.UP,a+PI*.5)
		var width := _rand(14.,24.)*size
		var tall := _rand(8.,17.)*size if far else 4.*size
		var count := 22 if far else 9
		for j in count:
			var f := float(j)/count
			var x := _rand(-.5,.5)*width*(1.-.55*f)
			var y := tall*f*_rand(.6,1.)
			var rad := (_rand(3.,6.)*size)*(1.-.35*f)+(1.5*size if j < 5 else 0.)
			var pos := center+frame*Vector3(x,y,_rand(-.25,.25)*width*.4)
			# 底层的云团压扁，形成柔和的平底。
			var squash := .55 if j < 6 else 1.
			pieces.append([Transform3D(frame*Basis.from_scale(Vector3(rad*1.25,rad*squash,rad)),pos),Color(floor_y,floor_y+tall+4.*size,0,0)])
	var clouds := MultiMesh.new()
	clouds.transform_format = MultiMesh.TRANSFORM_3D
	clouds.use_custom_data = true
	clouds.mesh = puff
	clouds.instance_count = pieces.size()
	for i in pieces.size():
		clouds.set_instance_transform(i,pieces[i][0])
		clouds.set_instance_custom_data(i,pieces[i][1])
	var sky_node := MultiMeshInstance3D.new()
	sky_node.multimesh = clouds
	sky_node.material_override = _cloud
	sky_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky_node.custom_aabb = AABB(Vector3(-260,0,-280),Vector3(520,140,520))
	_sky_life.add_child(sky_node)

func _path(a:Vector2,b:Vector2,w:float,v:float) -> void:
	# Paint the connected road network only once. One continuous surface keeps
	# paths flush with the meadow at junctions and drives the planting mask.
	var count := maxi(1,ceili(a.distance_to(b)*4.))
	for i in count+1:
		var f := float(i)/count
		var p := Vector2i(((a.lerp(b,f)+MAP_CENTER)*RESOLUTION).round())
		var r := roundi(lerpf(w,v,f)*.5*RESOLUTION)
		for y in range(-r,r+1):
			var x := roundi(sqrt(r*r-y*y))
			_mask.fill_rect(Rect2i(p.x-x,p.y+y,2*x+1,1),Color.WHITE)

func _plain(label:String,pos:Vector3,size:Vector2,spacing:float,mat:ShaderMaterial) -> void:
	var patch := PlaneMesh.new()
	patch.size = size
	if spacing > 0:
		patch.subdivide_width = ceili(size.x/spacing)-1
		patch.subdivide_depth = ceili(size.y/spacing)-1
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = patch
	node.material_override = mat
	node.position = pos
	node.extra_cull_margin = 1.3
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _ground_cover(paths:Array,homes:Array) -> void:
	_mask = Image.create(128*RESOLUTION,96*RESOLUTION,false,Image.FORMAT_L8)
	for path:Array in paths:
		for j in range(1,path.size()):
			var a:Array = path[j-1]
			var b:Array = path[j]
			_path(Vector2(a[0],a[1]),Vector2(b[0],b[1]),a[2],b[2])
	for home:Dictionary in homes:
		var g := Vector2(home.goal[0],home.goal[1])
		if home.street:
			_path(g,Vector2(0,g.y),1.5,1.8)
		else:
			_path(g,Vector2(g.x,7.65),2.71,3.1)
			_path(g,Vector2(home.x,home.z),1.96,1.54)
	_mask.generate_mipmaps()
	_ground.shader = preload("res://world/shaders/meadow.gdshader")
	_ground.set_shader_parameter("paths",ImageTexture.create_from_image(_mask))
	_ground.set_shader_parameter("grain",_grain)
	_surface.shader = preload("res://world/shaders/stream.gdshader")
	_surface.set_shader_parameter("grain",_grain)
	_plain("南岸",Vector3(0,0,31),Vector2(172,82),.75,_ground)
	_plain("锦鱼河床",Vector3(0,0,-15),Vector2(172,10),.19,_ground)
	_plain("北岸",Vector3(0,0,-68),Vector2(172,96),.42,_ground)
	_plain("锦鱼河",Vector3(38.75,-.05,-14.65),Vector2(93.5,8),0,_surface)
	_plain("风车湖",Vector3(10.7,-.05,-54),Vector2(65,53),0,_surface)

# ---- 雪谷：小镇可走范围保持平地，外圈起伏抬升成长满云杉的雪坡（暮雪星愿的山谷构图）
var _relief := FastNoiseLite.new()
var _snowmat := ShaderMaterial.new()
const LAKE_RX := 40.
const LAKE_RZ := 33.

func _outside(x:float,z:float) -> float:
	# 到平地区域的距离（米）：主镇矩形 ∪ 北面风车湖椭圆
	var box := maxf(maxf(absf(x)-53.,z-38.),-25.-z)
	var e := Vector2((x-LAKE.x)/LAKE_RX,(z-LAKE.y)/LAKE_RZ)
	var oval := (e.length()-1.)*minf(LAKE_RX,LAKE_RZ)
	return maxf(0.,minf(box,oval))

func height_at(x:float,z:float) -> float:
	var d := _outside(x,z)
	if d <= 0.:
		return -.35
	var n := _relief.get_noise_2d(x,z)
	var ramp := smoothstep(0.,34.,d)
	return -.35+ramp*(5.+d*.16+9.*(.5+.5*n))+smoothstep(0.,6.,d)*1.6*_relief.get_noise_2d(x*3.1,z*3.1)

func _valley() -> void:
	_relief.seed = 7391
	_relief.frequency = .018
	_relief.fractal_octaves = 3
	_snowmat.shader = preload("res://world/shaders/snow.gdshader")
	_snowmat.set_shader_parameter("grain",_grain)
	_snowmat.set_shader_parameter("sun_dir",SUN)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEP := 2.5
	const X0 := -190.
	const Z0 := -215.
	const N := 156
	for j in N+1:
		for i in N+1:
			var x := X0+i*STEP
			var z := Z0+j*STEP
			st.add_vertex(Vector3(x,height_at(x,z),z))
	for j in N:
		for i in N:
			var a := j*(N+1)+i
			st.add_index(a); st.add_index(a+1); st.add_index(a+N+1)
			st.add_index(a+1); st.add_index(a+N+2); st.add_index(a+N+1)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.name = "雪谷"
	node.mesh = st.commit()
	node.material_override = _snowmat
	add_child(node)
	# 雪坡上的密林：近坡用完整云杉，远坡用简化版
	for i in 1500:
		var x := _rand(-185.,185.)
		var z := _rand(-210.,155.)
		var d := _outside(x,z)
		if d < 2.5 or d > 120.:
			continue
		var y := height_at(x,z)
		_firs.append([Vector3(x,y,z),_rand(1.2,3.6),0 if d < 22. else (1 if d < 60. else 2)])
	# 镇里空地上的雪堆：扁圆、表面微微起伏
	var drift := SphereMesh.new()
	drift.radial_segments = 20
	drift.rings = 8
	drift.is_hemisphere = true
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = drift
	var spots: Array[Transform3D] = []
	for i in 900:
		if spots.size() >= 170: break
		var x := _rand(-48.,48.)
		var z := _rand(-22.,34.)
		if not _ground_free(x,z,1.6) or absf(z-_river(x)) < 6.: continue
		var r := _rand(.45,1.4)
		var b := Basis(Vector3.UP,_rand(0,TAU)).scaled(Vector3(r,r*_rand(.1,.18),r*_rand(.6,1.)))
		spots.append(Transform3D(b,Vector3(x,-.04,z)))
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i,spots[i])
	var drifts := MultiMeshInstance3D.new()
	drifts.name = "雪堆"
	drifts.multimesh = mm
	drifts.material_override = _snowmat
	_snow.add_child(drifts)

func _hills() -> void:
	# Each ridge undulates in three dimensions. The jagged snow line follows
	# the folds, leaving the saddle below the moon open to the night sky.
	for layer in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := 11
		var segments := 256
		for i in segments+1:
			var a := TAU*i/segments
			# 近处一层是圆润起伏的绿丘，越远越高越陡，最后是带雪的远山。
			var rough := .35+.65*layer*.5
			var profile := 9.+7.6*layer+(3.4+2.*layer)*sin(a*7.+layer*2.34)+4.4*cos(a*11.+layer*3.2)+rough*(3.5*sin(19.*a+layer)+1.6*cos(47.*a)+1.1*sin(89.*a))
			profile *= 1.-.56*exp(-18.*(1.+cos(a+.22)))
			for j in rows+1:
				var v := float(j)/rows
				var angle := a+.022*sin(17.*a+v*3.)*(1.-v)
				var fold := (sin(a*33.+v*3.2+layer)+.44*sin(95.*a+v*1.9)+.23*cos(177.*a+v*6.))*rough
				var r := 63.+layer*21.+24.*v+fold*(2.+2.*v)
				var y := -7.+(maxf(profile,4.)+7.)*v+2.3*fold*v*(1.-v)
				var tone := clampf(.84+.113*cos(a*27.+v*2.)+.102*fold,.57,1.)
				st.set_color(Color(tone,tone,tone))
				st.add_vertex(Vector3(sin(angle)*r,y,-21.+cos(angle)*r*1.12))
				if i and j:
					var k := i*(rows+1)+j
					var m := k-rows-1
					for idx in [m-1,k-1,k,m-1,k,m]:
						st.add_index(idx)
		st.generate_normals()
		var ridge := MeshInstance3D.new()
		ridge.mesh = st.commit()
		ridge.material_override = _colors[RIDGE+layer]
		ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ridge)

func _fir(base:Vector3,s:float,distant:=false) -> void:
	# 写实云杉（暮雪星愿同款），先记下位置，最后按种子分批做成 MultiMesh。
	_firs.append([base,s,1 if distant else 0])

func _plant_firs() -> void:
	var batches := {}
	for f:Array in _firs:
		var key:int = _rng.randi_range(0,Fir.SEEDS.size()-1)*4+f[2]
		if not batches.has(key):
			batches[key] = []
		var base:Vector3 = f[0]
		var s:float = f[1]
		var rot := _rand(0,TAU)
		var basis := Basis.from_euler(Vector3(.054*cos(rot+base.x),rot,.044*sin(rot-base.z)),EULER_ORDER_YXZ)
		var c := .85+.125*cos(base.x+rot)
		basis = basis*Basis.from_scale(Vector3(s*c,s*(.94+_rng.randf()*.42),s*c*(1.+.16*sin(base.z*.52))))
		batches[key].append(Transform3D(basis,base-Vector3(0,.078,0)))
	for key:int in batches:
		var list:Array = batches[key]
		for part in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = Fir.mesh(Fir.SEEDS[key/4],key%4) if part == 0 else Fir.trunk()
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i,list[i])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = Fir.material() if part == 0 else Fir.bark()
			# 影子用简化版云杉代投（形状看不出差别，阴影通道省掉大量插片）
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			if key%4 == 0:
				var proxy := MultiMeshInstance3D.new()
				var pm := MultiMesh.new()
				pm.transform_format = MultiMesh.TRANSFORM_3D
				pm.mesh = Fir.mesh(Fir.SEEDS[key/4],1) if part == 0 else Fir.trunk()
				pm.instance_count = list.size()
				for i in list.size():
					pm.set_instance_transform(i,list[i])
				proxy.multimesh = pm
				proxy.material_override = node.material_override
				proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				add_child(proxy)
	Fir.material().set_shader_parameter("sun_dir",SUN)
	_firs.clear()

func _limb(a:Vector3,b:Vector3,r:float,rgb:int) -> void:
	# 锥形枝干：底端粗、末端细，从 a 指向 b。
	var dir := b-a
	var frame := Basis(Quaternion(Vector3.UP,dir.normalized()))*Basis.from_scale(Vector3(r*2,dir.length(),r*2))
	if not _groups.has(SOLID*10+TRUNK):
		_groups[SOLID*10+TRUNK] = []
	_groups[SOLID*10+TRUNK].append([Transform3D(frame,(a+b)*.5),Color.hex((rgb<<8)|255)])

func _tree(origin:Vector3,s:float,pink:bool,simple:=false) -> void:
	# 旧版的树：粗短树干分出五根枝，枝头按黄金角盘出一簇块面叶团，
	# 每团再挂几颗小叶块和果子；两种叶色随季节换。
	var bark:int = [0x88512f,0x814834,0x8a4c2c][_rng.randi_range(0,2)]
	var up := Vector3.UP
	_add(TRUNK,SOLID,bark,origin+up*1.5*s,Vector3(.664,3.36,.664)*s)
	for j in 5:
		var a := j*TAU/5.+1.
		var k := _rand(.72,1.22)
		_limb(origin+up*(1.5+j*.14)*s,origin+Vector3(k*cos(a),3.2,k*sin(a))*s,.152*s,bark)
		if not simple:
			_limb(origin+up*.54*s,origin+Vector3(.56*cos(a),.02,.56*sin(a))*s,.146*s,bark)
	var count := 7 if simple else 19
	for j in count:
		var a := j*2.3995
		var h := float(j)/count
		var r := 1.45*(1.-h)+_rand(-.15,.31)
		var dy := 3.11+2.*h+_rand(-.34,.34)
		var center := origin+Vector3(r*sin(a),dy,r*cos(a))*s
		var w := _rand(.85,1.47)
		var second := dy > 4.01 or _rng.randf() < .25
		var finish := (BUDS2 if second else BUDS) if pink else (CROWN2 if second else CROWN)
		var shade:int = [WHITE,0xf2f6ee,0xe8efe4][j%3]
		_add(FACET,finish,shade,center,Vector3(w,w*.924,w)*s,Vector3(_rand(-.3,.3),a,_rand(-.3,.3)))
		if simple:
			continue
		for i in 4:
			var b := _rand(0,TAU)
			_add(STONE,finish,shade,center+Vector3(cos(b)*w,_rand(-.45,.47),sin(b)*w)*s,Vector3(.64,.68,.72)*s,Vector3(_rand(0,3),b,0))
		if not pink and j < 11:
			_add(FACET,BLOOM,0xc74729,center+Vector3(.83*sin(a),-.61,.83*cos(a))*s,Vector3(.137,.149,.14)*s)

func _trees(trees:Array) -> void:
	for i in trees.size():
		var a:Array = trees[i]
		var origin := Vector3(a[0],0.,a[1])
		_fir(origin,a[2]*_rand(1.3,1.7))
	# 外圈：云杉和简化阔叶树混种，远看有高低和色块变化。
	for i in 178:
		var angle := TAU*i/178.
		var point := Vector3(sin(angle)*_rand(52.,67.),0.,cos(angle)*_rand(66.,80.)-21.)
		if point.x>0 and absf(point.z+14.65)<4.: continue
		point.y = height_at(point.x,point.z)
		_fir(point,_rand(1.4,3.4),true)
	for i in 76:
		var angle := TAU*i/76.
		var p := LAKE+Vector2(cos(angle)*_rand(34.,39.),sin(angle)*_rand(28.,31.))
		if p.y< -24. and absf(p.x-10.7)>3.4:
			_fir(Vector3(p.x,0,p.y),_rand(1.1,2.6))
	for island:Vector3 in ISLANDS:
		for i in 4:
			var point := Vector3(island.x+cos(1.82*i)*island.z*.48,0,island.y+sin(1.82*i)*island.z*.51)
			_fir(point,_rand(.9,2.))

func _river(x:float) -> float:
	return -14.65+.49*sin(.29*x)

func _road(x:float,z:float,margin:=0.) -> bool:
	for o:Vector2 in [Vector2.ZERO,Vector2(margin,0),Vector2(-margin,0),Vector2(0,margin),Vector2(0,-margin)]:
		var uv := Vector2i(((Vector2(x,z)+o+MAP_CENTER)*RESOLUTION).floor())
		if uv.x<0 or uv.y<0 or uv.x>=_mask.get_width() or uv.y>=_mask.get_height(): continue
		if _mask.get_pixelv(uv).r > .1: return true
		if margin == 0.: break
	return false

func _ground_free(x:float,z:float,margin:=0.) -> bool:
	if x> -7.6 and absf(z-_river(x))<3.12: return false
	if _road(x,z,margin): return false
	return not _clear.is_valid() or _clear.call(Vector2(x,z))

func _vegetation() -> void:
	_meadow()
	# 小灌木丛（低多边形占位，写实化后先停用）
	for i in (0 if WINTER_ONLY else 260):
		var x := _rand(-44.,44.)
		var z := _rand(-22.,34.)
		var sz := _rand(.18,.66)
		if FIELD.grow(.6).has_point(Vector2(x,z)) or not _ground_free(x,z,.95): continue
		for j in 4:
			var pos := Vector3(x+_rand(-.5,.5),sz*.53,z+_rand(-.34,.34))
			_add(STONE,CROWN if j%2 == 0 else CROWN2,[WHITE,0xeef3e8][j%2],pos,Vector3(sz,sz*.887,sz)*2.,Vector3(_rand(0,3),_rand(0,3),0))
	# 野花：雏菊和虞美人成簇长在路边，主街两侧最密。
	for i in 620:
		var x := _rand(-44.,44.)
		var z := _rand(-20.,34.)
		if i < 130:
			x = _rand(-6.,6.)
			z = _rand(6.5,22.)
		if FIELD.grow(.3).has_point(Vector2(x,z)) or not _ground_free(x,z,.19): continue
		var c:int = DAISIES[_rng.randi_range(0,DAISIES.size()-1)]
		var fancy := z > 5. and absf(x) < 9.
		for j in 4:
			var u := x+_rand(-.43,.43)
			var v := z+_rand(-.36,.36)
			var h := _rand(.19,.45)
			if _road(u,v): continue
			_add(POLE,BLOOM,0x508632,Vector3(u,h*.5,v),Vector3(.026,h,.026))
			if fancy:
				for k in 6:
					var b := k*TAU/6.
					_add(STONE,BLOOM,c,Vector3(u+sin(b)*.067,h+cos(b)*.05,v-cos(b)*.042),Vector3(.102,.094,.102))
				_add(STONE,BLOOM,0xffb51e,Vector3(u,h+.026,v+.046),Vector3(.102,.094,.08))
			else:
				_add(STONE,BLOOM,c,Vector3(u,h,v),Vector3(.164,.114,.138),Vector3(0,_rand(0,3),0))
	# 路面上的扁平碎石（写实雪地不需要）
	for i in (0 if WINTER_ONLY else 2600):
		var x := _rand(-44.,44.)
		var z := _rand(-22.,34.)
		if not _road(x,z) or _rng.randf() < .28: continue
		var r := _rand(.033,.194)
		_add(STONE,SOLID,[0xe9ad68,0xffdea0,0xffedb9,0xdcaa73][_rng.randi_range(0,3)],Vector3(x,.006,z),Vector3(r*2,r*.23,r*2*_rand(.54,1.)),Vector3(0,_rand(0,3),0))

func _meadow() -> void:
	# MultiMesh 草地：一簇三片草叶、一株麦子各做成一个小网格，按 12 米分块
	# 实例化，视锥外整块剔除。顶点色是“根暗梢亮”的明度，实例色给出草色，
	# UV.x 写摆动权重，风在着色器里成片吹过。
	_blades.shader = preload("res://world/shaders/blades.gdshader")
	_wheat.shader = _blades.shader
	var clump := _clump()
	var stalk := _stalk()
	var chunks := {}
	var field := {}
	for i in 52000:
		var x := _rand(-48.,48.)
		var z := _rand(-22.5,35.)
		if FIELD.has_point(Vector2(x,z)) or not _ground_free(x,z,.02): continue
		var key := Vector2i(floori(x/12.),floori(z/12.))
		if not chunks.has(key): chunks[key] = []
		var h := _rand(.75,1.45)
		var w := _rand(.85,1.2)
		var t := Transform3D(Basis(Vector3.UP,_rand(0,TAU))*Basis.from_scale(Vector3(w,h,w)),Vector3(x,-.018,z))
		chunks[key].append([t,Color.hex((BLADES[_rng.randi_range(0,4)]<<8)|255).srgb_to_linear()*_rand(.9,1.08)])
	for i in 4600:
		var x := _rand(FIELD.position.x,FIELD.end.x)
		var z := _rand(FIELD.position.y,FIELD.end.y)
		var key := Vector2i(floori(x/12.),floori(z/12.))
		if not field.has(key): field[key] = []
		var h := _rand(.59,1.16)
		var t := Transform3D(Basis(Vector3.UP,_rand(0,TAU))*Basis.from_scale(Vector3(1,h,1)),Vector3(x,-.02,z))
		field[key].append([t,Color.hex((HEADS[_rng.randi_range(0,4)]<<8)|255).srgb_to_linear()])
	for pair in [[chunks,_blades,clump,82.],[field,_wheat,stalk,95.]]:
		for key:Vector2i in pair[0]:
			var list:Array = pair[0][key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = pair[2]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i,list[i][0])
				mm.set_instance_color(i,list[i][1])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = pair[1]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = pair[3]
			node.visibility_range_end_margin = 8.
			node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			_flowers.add_child(node)

func _clump() -> ArrayMesh:
	# 三片草叶绕中心 120° 错开、梢头外倾，高度约 0.26 米（实例再缩放）。
	var out := [[],[],[]]
	var a := 0.
	for k in 3:
		a += 2.09
		var u := cos(a)
		var v := sin(a)
		var h:float = .26*[1.,.78,1.14][k]
		_blade(out,Vector3(.052*u,0,.052*v),h,.025,Vector2(-v,u),[1.,.92,1.06][k],0.,h,Vector2(.102*u,.102*v))
	return _commit(out)

func _stalk() -> ArrayMesh:
	# 一株麦子：两片叶子加四片麦穗，单位高度 1，实例沿 Y 缩放。
	var out := [[],[],[]]
	_blade(out,Vector3(0,0,0),1.,.046,Vector2(1,0),.92,0.,1.,Vector2(.055,0))
	_blade(out,Vector3(0,.02,0),1.,.046,Vector2(0,1),.88,0.,1.,Vector2(.055,0))
	for k in 4:
		var b := k*PI*.5
		_blade(out,Vector3(.036,.78+k*.041,0),.182,.061,Vector2(sin(b),cos(b)),1.08,.73,1.06,Vector2(.084+sin(b)*.048,.057*cos(b)))
	return _commit(out)

func _commit(out:Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(out[0])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(out[1])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(out[2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _blade(out:Array,base:Vector3,h:float,w:float,side:Vector2,tone:float,sway:float,top:float,tip:Vector2) -> void:
	out[0].append_array([base-Vector3(side.x,0,side.y)*w,base+Vector3(side.x,0,side.y)*w,base+Vector3(tip.x,h,tip.y)])
	out[1].append_array([Color(.56,.53,.5)*tone,Color(.6,.65,.65)*tone,Color(1,1,1)*tone])
	out[2].append_array([Vector2(sway,0),Vector2(sway,0),Vector2(top,0)])

func _bank(pos:Vector3,inward:Vector3,scale_factor:float) -> void:
	var size := _rand(.24,.82)*scale_factor
	var ang := _rand(-1.,1.)
	var center := pos+Vector3.UP*_rand(-.16,.015)
	var color:int = [0x848384,0x7b8b87,0xb4ac90,0x9c958e,0x96a9a3][_rng.randi_range(0,4)]
	_add(STONE,SOLID,color,center,Vector3(size,size*.68,size*1.16),Vector3(.18,ang,.08))
	_add(STONE,SNOW,0xf9ffff,center+Vector3.UP*size*.204,Vector3(size*.96,size*.42,size*1.1),Vector3(.08,ang,.02))
	if _rng.randf() < .22:
		for i in 4:
			_add(LEAF,GRASS,0xe5db72,pos-inward*.31+Vector3.UP*.211,Vector3(.087,_rand(.54,.95),.06),Vector3(_rand(-.4,.4),ang,_rand(-.45,.45)))

func _waterfront(x:float,z:float) -> void:
	# Low-profile decking stays flush with both banks and the ice path.
	for spec:Vector3 in [Vector3(z,7.68,2.52),Vector3(-27.96,10.08,4.8)]:
		var count := roundi(spec.y/.32)
		for i in count:
			var mid := spec.x+(i+.5)*spec.y/count-spec.y*.5
			var shade:int = [0xad693e,0xb77444,0xc48754,0xb77b51][_rng.randi_range(0,3)]
			_add(BOX,SOLID,shade,Vector3(x,-.04,mid),Vector3(spec.z,.14,spec.y/count-.011))
			for side:float in SIDES:
				_add(POLE,SOLID,DARK,Vector3(x+side*(spec.z*.5-.27),.032,mid),Vector3(.051,.006,.051))
		for side:float in SIDES:
			var post_x := x+side*(spec.z*.5-.04)
			var pier := spec.z>3.
			for i in 7:
				var post_z := spec.x+spec.y*(float(i)/6.-.5)
				_add(POLE,SOLID,0x6e4633,Vector3(post_x,-.09,post_z),Vector3(.192,2.16,.192))
				_add(POLE,SOLID,0xb88754,Vector3(post_x,.93,post_z),Vector3(.235,.108,.235))
				_add(BALL,SNOW,WHITE,Vector3(post_x,1.,post_z),Vector3(.25,.11,.25))
			for h:float in [.43,.84]:
				_add(BOX,SOLID,WOOD,Vector3(post_x,h,spec.x),Vector3(.097,.112,spec.y))
			if pier:
				_add(BOX,SNOW,0xf6fdff,Vector3(post_x,.907,spec.x),Vector3(.127,.055,spec.y))
	for i in 165:
		var u := _rand(-4.4,62.)
		if absf(u-x)<1.64: continue
		for side:float in SIDES:
			_bank(Vector3(u,0,_river(u)+side*_rand(2.84,3.24)),Vector3(0,0,-side),.85)
	for i in 255:
		var a := TAU*i/255.
		var p := LAKE+Vector2(cos(a)*32.,sin(a)*26.)*_rand(1.,1.023)
		if p.y> -32. and absf(p.x-x)<2.89: continue
		_bank(Vector3(p.x,0,p.y),Vector3(-cos(a),0,-sin(a)),1.52)
	for island:Vector3 in ISLANDS:
		for i in 26:
			var a := TAU*i/26.
			var offset := Vector3(cos(a),0,sin(a))
			_bank(Vector3(island.x,0,island.y)+offset*island.z,-offset,.91)

func _illumination(points:Array) -> void:
	var glow := GradientTexture2D.new()
	glow.width = 96
	glow.height = 96
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5,.5)
	glow.fill_to = Vector2(.5,0)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0.,.17,.38,.64,1.])
	glow.gradient.colors = PackedColorArray([Color(1.,.93,.65,.89),Color(1.,.75,.29,.44),Color(1.,.55,.17,.17),Color(1.,.52,.21,.068),Color(1.,.49,.23,0.)])
	var sites := points.duplicate()
	sites.append_array([[8.12,-25.],[13.28,-25.],[8.12,-32.8],[13.28,-32.8],[-1.83,-50.98],[22.,-56.74],[15.26,-40.82]])
	for p:Array in sites:
		var base := Vector3(p[0],0.,p[1])
		for detail:Vector3 in [Vector3(.12,.24,.45),Vector3(.36,.26,.29),Vector3(1.59,2.45,.129),Vector3(2.46,.101,.212),Vector3(2.57,.1,.36),Vector3(2.66,.099,.532),Vector3(3.18,.084,.61)]:
			var color := 0xc79653 if detail.y<.11 else TEAL
			_add(POLE,SOLID,color,base+Vector3.UP*detail.x,Vector3(detail.z,detail.y,detail.z))
		_add(POLE,LAMP,WHITE,base+Vector3.UP*2.92,Vector3(.414,.47,.414))
		for j in 5:
			var a := j*TAU/5.
			_add(POLE,SOLID,DARK,base+Vector3(.216*cos(a),2.91,.216*sin(a)),Vector3(.032,.51,.032))
		_add(PEAK,SOLID,TEAL,base+Vector3.UP*3.36,Vector3(.8,.326,.8))
		_add(BALL,SOLID,0xdb9e54,base+Vector3.UP*3.535,Vector3(.13,.144,.13))
		_add(PEAK,SNOW,WHITE,base+Vector3.UP*3.406,Vector3(.77,.308,.77))
		var pos := base+Vector3.UP*2.925
		_lamps.append(pos)
		var halo := Sprite3D.new()
		halo.texture = glow
		halo.pixel_size = .03
		halo.position = pos
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_halos.add_child(halo)
	for i in mini(6,_lamps.size()):
		var light := OmniLight3D.new()
		light.position = _lamps[i]
		light.light_color = Color("ffb764")
		light.omni_range = 7.9
		light.omni_attenuation = 1.13
		light.shadow_enabled = false
		light.light_energy = 0.
		_lights.append(light)
		add_child(light)

func _shoal() -> void:
	# Four shared instance buffers carry body, markings, fins and eyes.
	for j in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _shapes[STONE]
		mm.use_colors = true
		mm.instance_count = 46*(2 if j>=2 else 1)
		for i in mm.instance_count:
			var rgb: int = [0xf66130,0xffbd38,0xffedde,0xf37928,0x233541][i%5]
			if j == 1:
				rgb = 0xe54629 if i%5 == 2 else 0xfffbda
			elif j == 2:
				rgb = 0xea812e
			elif j == 3:
				rgb = 0x181b24
			mm.set_instance_color(i,Color.hex((rgb<<8)|255))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = _colors[SOLID]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_fish.append(mm)
	_swim(0.,Vector3.ZERO)

func _swim(t:float,hero:Vector3) -> void:
	for i in 46:
		var a := t*(.21+.086*sin(i*5.)) + i*2.39
		var p := Vector3(0.,-.382+.083*sin(a*1.83),0.)
		var yaw: float
		if i < 20:
			p.x = .6+2.32*i+4.72*sin(a)
			p.z = _river(p.x)+1.12*cos(a)
			yaw = atan2(4.72*cos(a),-1.12*sin(a)+.67*cos(.29*p.x)*cos(a))
		else:
			var zone := Vector2(cos(i*2.4)*24.,sin(i*2.4)*18.)
			var point := LAKE+zone+Vector2(3.12*sin(a),1.48*cos(a))
			for island:Vector3 in ISLANDS:
				var center := Vector2(island.x,island.y)
				if point.distance_to(center)<island.z+1.4:
					point = center+point.direction_to(center)*(-island.z-1.4)
			p.x = point.x
			p.z = point.y
			yaw = atan2(3.12*cos(a),-1.48*sin(a))
		if hero.length_squared() > 0. and p.distance_squared_to(hero)>900.: continue
		var s := .93+.23*sin(i*1.43)
		var wiggle := .37*sin(t*7.36+i)
		var frame := Transform3D(Basis(Vector3.UP,yaw+.28*wiggle)*s,p)
		_fish[0].set_instance_transform(i,frame.scaled_local(Vector3(.189,.185,.578)))
		_fish[1].set_instance_transform(i,frame.translated_local(Vector3(.012,.043,.05)).scaled_local(Vector3(.163,.123,.186)))
		for j in 2:
			var side:float = SIDES[j]
			var tail := frame.translated_local(Vector3(0.,0.,-.207)).rotated_local(Vector3.UP,wiggle+side*.48)
			_fish[2].set_instance_transform(2*i+j,tail.translated_local(Vector3(0.,0.,-.104)).scaled_local(Vector3(.103,.049,.256)))
			_fish[3].set_instance_transform(2*i+j,frame.translated_local(Vector3(.061*side,.036,.178)).scaled_local(Vector3(.035,.036,.035)))
