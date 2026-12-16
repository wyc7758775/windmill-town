extends Node3D

# Group equal shapes and finishes into a single draw. The same geometry
# survives weather transitions, including the riverbed and the three islands.
enum {BOX, BALL, POLE, PEAK, STONE, LEAF}
enum {SOLID, BUDS, CROWN, FIR, LAMP, SNOW, BLOOM, GRASS, RIDGE, HIGH, ICING}
const PALETTES := { # field, road, flowering trees, shade trees, pine, grass, foothills, highlands, peaks
	"spring":["a9d665","efd097","ffb1cc","7cbe53","3c8e67","639f3e","53a474","93af91","e1f0ed"],
	"summer":["89cd5b","eec88e","a4cd50","5cb24b","267e5c","449449","399166","68a380","94bbb0"],
	"autumn":["dfb65e","f8d192","e86a33","f7ad40","618a58","bd8037","a36543","b1815f","d1b8a3"],
	"winter":["e7f2f7","c5d9e5","f7faff","dbeef6","55878d","a4c6d1","598197","91afc4","fafbff"]
}
const SIDES := [-1.,1.]
const PHASES := [0.,-.91,PI/2,-PI/2,2.24,-2.24,.91]
const LAKE := Vector2(10.7,-54)
const ISLANDS := [Vector3(0,-53,3.4),Vector3(24,-60,4.5),Vector3(16,-43,2.7)]
const MAP_CENTER := Vector2(64,48)
const RESOLUTION := 12
const SUN := Vector3(-.52,.61,.47)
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
var _lights: Array[OmniLight3D] = []
var _fish: Array[MultiMesh] = []
var _mask: Image
var _night := false
var _last_light_check := Vector3.INF
var _grain := ImageTexture.create_from_image(preload("res://assets/grain.res"))

func build(town:Dictionary, homes:Array) -> void:
	_rng.seed = 82459
	_shapes_and_colors()
	_weather()
	_ground_cover(town.paths,homes)
	_hills()
	_trees(town.trees)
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

func change(season:String,night:bool,snowfall:String,phase:int) -> void:
	var p: Array = PALETTES.get(season,PALETTES.spring)
	var frost := season == "winter"
	var snowing := frost and snowfall not in ["","none","off","clear"]
	var heavy := snowing and snowfall != "light"
	_night = night
	_last_light_check = Vector3.INF
	_snow.visible = frost
	_flowers.visible = not frost
	_halos.visible = night
	_snowfall.visible = snowing
	_snowfall.multimesh.visible_instance_count = 5900 if heavy else 1340
	_flakes.set_shader_parameter("wind",.84 if heavy else .31)
	_flakes.set_shader_parameter("tint",Color("b9d4ed" if night else "ffffff"))
	_ground.set_shader_parameter("winter",frost)
	_ground.set_shader_parameter("grass",Color(p[0]))
	_ground.set_shader_parameter("track",Color(p[1]))
	_surface.set_shader_parameter("winter",frost)
	_surface.set_shader_parameter("night",night)
	for i in 7:
		_colors[[BUDS,CROWN,FIR,GRASS,RIDGE,HIGH,ICING][i]].albedo_color = Color(p[i+2])
	_colors[LAMP].albedo_color = Color("fff7c3" if night else "ffeac0")
	_colors[LAMP].emission_energy_multiplier = 1.32 if night else .07
	for lamp in _lights:
		lamp.visible = night
		lamp.light_energy = 0.
	var angle:float = PHASES[clampi(phase,0,6)]
	var flux := .5+.5*cos(angle)
	_screen.set_shader_parameter("night",night)
	_screen.set_shader_parameter("phase",angle)
	_screen.set_shader_parameter("haze",.95 if heavy else (.41 if snowing else 0.))
	_sun.basis = Basis.looking_at(-(MOON if night else SUN).normalized(),Vector3.UP)
	_sun.light_color = Color("9cbbf3" if night else ("fffbf4" if frost else "fff2d9"))
	# 保留真实方向光和阴影，压低白天总曝光，避免天空和地面一起发白。
	_sun.light_energy = (.21+.21*flux) if night else (.76 if snowing else .88)
	_env.ambient_light_color = Color("718fcb" if night else "daedff")
	_env.ambient_light_energy = (.20+.12*flux) if night else .42
	_env.fog_light_color = Color("14213c" if night else ("cadde6" if frost else "ece4c8"))
	_env.fog_density = .015 if heavy else (.008 if snowing else .0048)

func advance(t:float,dt:float,hero:Vector3,camera:Camera3D) -> void:
	if not visible:
		return
	if _snowfall.visible:
		_flakes.set_shader_parameter("focus",hero.lerp(camera.position,.28) if camera != null else hero)
	if _night:
		# Fade out departing lamps before reusing the light for a new one.
		if _last_light_check.distance_squared_to(hero) > 1.:
			_last_light_check = hero
			_lamps.sort_custom(func(a:Vector3,b:Vector3) -> bool: return a.distance_squared_to(hero)<b.distance_squared_to(hero))
		for i in _lights.size():
			var lamp := _lights[i]
			var target := _lamps[i]
			lamp.position = target
			var power := 4.2*(1.-smoothstep(10.,17.,hero.distance_to(target)))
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
	cone.radial_segments = 9
	var rock := SphereMesh.new()
	rock.radial_segments = 7
	rock.rings = 3
	var blade := PrismMesh.new()
	blade.size = Vector3.ONE
	_shapes.assign([cube,ball,post,cone,rock,blade])
	for i in ICING+1:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .91
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_colors.append(mat)
	_colors[LAMP].emission_enabled = true
	_colors[LAMP].emission = Color("ffc467")
	for n in [_snow,_flowers,_halos]:
		add_child(n)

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
	_screen.shader = preload("res://world/shaders/vault.gdshader")
	_screen.set_shader_parameter("grain",_grain)
	_screen.set_shader_parameter("disc",ImageTexture.create_from_image(preload("res://assets/lunar.res")))
	var sky := Sky.new()
	sky.sky_material = _screen
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	_env.sky = sky
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.
	_world.environment = _env
	add_child(_world)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 54.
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
			var profile := 13.+8.8*layer+(4.+1.9*layer)*sin(a*7.+layer*2.34)+4.4*cos(a*11.+layer*3.2)+3.5*sin(19.*a+layer)+1.6*cos(47.*a)+1.1*sin(89.*a)
			profile *= 1.-.56*exp(-18.*(1.+cos(a+.22)))
			for j in rows+1:
				var v := float(j)/rows
				var angle := a+.022*sin(17.*a+v*3.)*(1.-v)
				var fold := sin(a*33.+v*3.2+layer)+.44*sin(95.*a+v*1.9)+.23*cos(177.*a+v*6.)
				var r := 63.+layer*21.+24.*v+fold*(2.+2.*v)
				var y := -7.+(maxf(profile,4.)+7.)*v+2.3*fold*v*(1.-v)
				var tone := clampf(.84+.113*cos(a*27.+v*2.)+.102*fold,.57,1.)
				st.set_color(Color(tone,tone,tone))
				st.set_normal(Vector3(-sin(angle),1.45,-cos(angle)).normalized())
				st.add_vertex(Vector3(sin(angle)*r,y,-21.+cos(angle)*r*1.12))
				if i and j:
					var k := i*(rows+1)+j
					var m := k-rows-1
					for idx in [m-1,k-1,k,m-1,k,m]:
						st.add_index(idx)
		var ridge := MeshInstance3D.new()
		ridge.mesh = st.commit()
		ridge.material_override = _colors[RIDGE+layer]
		ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ridge)

func _fir(base:Vector3,s:float,distant:=false) -> void:
	_add(POLE,SOLID,WOOD,base+Vector3.UP*.84*s,Vector3(.41,2.1,.41)*s)
	var count := 2 if distant else 3
	for j in count:
		var r := 2.92-.51*j
		var center := base+Vector3.UP*(1.82+j*1.04)*s
		_add(PEAK,FIR,[0xc3ded2,0xd5ebe4,WHITE][j],center,Vector3(r,2.6,r)*s)
		_add(PEAK,SNOW,0xecf7ff,center+Vector3.UP*.29*s,Vector3(r*.93,2.28,r*.93)*s)

func _trees(trees:Array) -> void:
	for i in trees.size():
		var a:Array = trees[i]
		var s:float = a[2]
		var origin := Vector3(a[0],0.,a[1])
		if i%5 == 2 or origin.z< -18.:
			_fir(origin,s)
			continue
		_add(PEAK,SOLID,0x764531,origin+Vector3.UP*1.95*s,Vector3(.67,4.02,.67)*s)
		for k in 5:
			var angle := k*TAU/5.+i
			var direction := Vector3(cos(angle),0,sin(angle))
			_beam(origin+Vector3.UP*.37*s,origin+direction*.49*s,.122*s,WOOD)
			var pos := origin+direction*_rand(.77,1.12)*s+Vector3.UP*_rand(2.59,3.08)*s
			_beam(origin+Vector3.UP*1.35*s,pos,.13*s,0x74422e)
			var shade:int = [0xe9f5ec,0xc8dbcc,WHITE,0xd8eddf][(k+i)%4]
			var crown := BUDS if i%3 != 1 else CROWN
			# 用三块错开的叶团代替一整颗规则球，保留卡通质感，同时让树冠有
			# 分枝、层次和自然的轮廓。材质仍由季节统一换色。
			for layer in 3:
				var side := -1. if layer==0 else (1. if layer==2 else 0.)
				var leaf_pos := pos + direction*(.16*side+_rand(-.09,.09))*s + Vector3.UP*((layer-1)*.39+_rand(-.08,.08))*s
				var leaf_size := (1.0-.09*absf(layer-1))*Vector3(1.43,1.24,1.36)*s
				_add(BALL,crown,shade if layer!=1 else WHITE,leaf_pos,leaf_size,Vector3(0,angle+.13*layer,.13*side))
			for n in 3:
				var blossom := pos+direction*.98*s+Vector3.UP*_rand(-.43,.48)*s
				_add(STONE,BLOOM,0xffe4cf if crown == BUDS else 0xff8743,blossom,Vector3.ONE*.17*s)
		_add(BALL,BUDS if i%3!=1 else CROWN,WHITE,origin+Vector3.UP*4.13*s,Vector3(1.78,1.35,1.96)*s)
	for i in 178:
		var angle := TAU*i/178.
		var point := Vector3(sin(angle)*_rand(52.,67.),0.,cos(angle)*_rand(66.,80.)-21.)
		if point.x>0 and absf(point.z+14.65)<4.: continue
		_fir(point,_rand(.85,1.89),true)
	for i in 76:
		var angle := TAU*i/76.
		var p := LAKE+Vector2(cos(angle)*_rand(34.,39.),sin(angle)*_rand(28.,31.))
		if p.y< -24. and absf(p.x-10.7)>3.4:
			_fir(Vector3(p.x,0,p.y),_rand(.73,1.41))
	for island:Vector3 in ISLANDS:
		for i in 4:
			var point := Vector3(island.x+cos(1.82*i)*island.z*.48,0,island.y+sin(1.82*i)*island.z*.51)
			_fir(point,_rand(.68,1.24))

func _river(x:float) -> float:
	return -14.65+.49*sin(.29*x)

func _vegetation() -> void:
	for i in 2400:
		var p := Vector3(_rand(-49.,49.),0,_rand(-22.5,35.))
		if p.x> -7.6 and absf(p.z-_river(p.x))<3.12:
			continue
		var uv := Vector2i((Vector2(p.x,p.z)+MAP_CENTER)*RESOLUTION)
		if _mask.get_pixelv(uv).r > .1: continue
		var s := _rand(.56,1.17)
		for j in 3:
			_add(LEAF,GRASS,WHITE if j else 0xd8ebba,p+Vector3(j-1,.71,0)*.085*s,Vector3(.074,.164,.027)*s,Vector3(_rand(-.6,.6),i*.13,(1.-j)*.7))
		if i%5 == 0:
			var c:int = [0xfff2e8,0xff626d,0xfeb42d,0xfc8e98,0xeab3f2][i%7%5]
			_add(LEAF,GRASS,WHITE,p+Vector3.UP*.13*s,Vector3(.037,.29,.034)*s)
			for j in 4:
				var angle := j*PI*.5+.14
				var center := p+Vector3(.061*cos(angle),.259,.061*sin(angle))*s
				_add(STONE,BLOOM,c,center,Vector3(.114,.077,.109)*s)
			_add(STONE,BLOOM,0xffb730,p+Vector3.UP*.278*s,Vector3(.082,.081,.082)*s)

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
