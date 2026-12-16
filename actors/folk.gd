extends Node3D

# All dimensions are in local metres, facing +Z. The head and work tools
# are reusable painted ArrayMeshes. Clothing and limbs are cut at the joints.
const SKIN := [0xffccb1,0xe7ac80,0xffcbb2,0xc5885c,0xeab089,0xf8b795,0xf1bd97,0xe2ac87,0xffded8]
const TRIM := [0xd93e49,0x853c29,0xe44534,0xf6a722,0xa0654e,0xff8480,0xebae6a,0xa46a38,0xc22b53]
const PANTS := [0x324058,0x58443c,0x3f374a,0x343955,0x433d36,0x484745,0x39323b,0x403344,0x1f1933]
const BOOTS := [0x652d2b,0x713d28,0x632538,0x504236,0x634337,0x8d4a28,0x663a34,0x402c23,0x44213d]
const CLOTH := [
	[0x3975ac,0x80bdc5,0x245784,0x233b71,0x213360],
	[0xf3d5a0,0xfff1cb,0xb56d3d,0x8f4130,0x6e3933],
	[0x408c84,0x97cabc,0xbd5260,0x773b60,0x65314d],
	[0x26607a,0x99c6bf,0x956035,0x2a4b60,0x233344],
	[0x65747c,0xa49a7f,0x7d644f,0x405765,0x39485b],
	[0x81a76b,0xf5cc7e,0xae6434,0x4a7a55,0x3f5e40],
	[0x307b6d,0x95bcb0,0x6e6374,0x386c74,0x314454],
	[0x695043,0x94826a,0x543732,0x564144,0x402e37],
	[0x49265c,0x702e58,0x511d51,0x301b4d,0x341839]
]
const IVORY := 0xfff4de
const GOLD := 0xebb13c
const INK := 0x321f25
const SIDES := [-1.0,1.0]
const TOOLS := [1,2,4,5,6,7]
const SKIRTS := [0,2,5,6]
const Rig = preload("res://actors/rig.gd")
const RIG_PATH := "res://assets/rigs/folk.glb"
const STRIDE := {"Walk":1.25,"SeniorWalk":.98,"Run":2.3}
static var _mesh_cache: Dictionary = {}
static var _paint_cache: Dictionary = {}
var _id: int
var _height: float
var _width: float
var _winter: float
var _night: bool
var _senior: bool
var _style := -1
var _pace := 0.0
var _run := 0.0
var _phase := 0.0
var _age := 0.0
var _chat := 0.0
var _hips: Node3D
var _chest: Node3D
var _neck: Node3D
var _mouth: Node3D
var _eyes: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _thighs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _sleeves: Array[MeshInstance3D] = []
var _cuffs: Array[Node3D] = []
var _wings: Array[Node3D] = []
var _hands: Array[Node3D] = []
## 摔跤进度 0~1（<0 表示没在摔），由 town 每帧写入
var tumble := -1.0
var _rig
var _use_rig := false
var _tool: Node3D
var _pendant: Node3D
var _shirt: MeshInstance3D
var _hem: MeshInstance3D
var _collar: Node3D
var _scarf: Node3D
var _wool: Node3D
var _jacket: Node3D
var _show_time := 10.0
var _shop := -1
var _customer := false
var _uniform := -1
var _sit := 0.0

# Owner and visitor rigs use the same joint cuts as residents, but receive
# fresh colourways and job-specific hats, aprons and lapel pins on entry.
const OWNER_COAT := [0x607584,0xea8872,0x705585,0x6e7443,0x224d92,0x297572]
const GUEST_COAT := [0xd45544,0x245d89,0x279884,0x508648,0x426f98,0x895277]
const OWNER_HAIR := [0xa48b78,0x834b32,0x9d9696,0xdfd3b4,0x2d2328,0x483333]
const GUEST_HAIR := [0xbd6433,0xe6c694,0x35425c,0xa65236,0xd99d5e,0x322f58]
const HAIR := [0x5a312a,0x4b2f2c,0x9f462c,0x292333,0x314365,0x7e3d23,0xebe8de,0xbcc4c5,0x281833]

func _enter_tree() -> void:
	add_to_group("actor")

func build_shop(index:int,customer:bool) -> void:
	_shop = clampi(index,0,5)
	_customer = customer
	_uniform = (GUEST_COAT if customer else OWNER_COAT)[_shop]
	var base:int = ([1,0,3,5,2,3] if customer else [7,2,6,7,0,3])[_shop]
	build(base)
	var tab := _joint(_chest,Vector3.ZERO,"Uniform")
	if not customer and _shop in [0,1,3,4]:
		var apron:int = [0x764632,IVORY,0,0x875938,0x1c3055,0][_shop]
		_ell(tab,apron,Vector3(0,.146,.179),Vector3(.206,.31,.061))
		for s in SIDES:
			_box(tab,apron,Vector3(s*.124,.431,.15),Vector3(.044,.235,.035)).rotation.x = -.485
		_box(tab,_uniform,Vector3(0,.142,.239),Vector3(.196,.116,.022))
		_box(tab,IVORY,Vector3(0,.187,.253),Vector3(.194,.028,.015))
	else:
		for j in 3:
			_ell(tab,GOLD,Vector3(0,.297-j*.091,.203),Vector3(.019,.019,.017))
	if not customer:
		_box(tab,IVORY,Vector3(.102,.365,.197),Vector3(.114,.072,.023)).rotation.y = .32
		_ell(tab,GOLD,Vector3(.086,.367,.216),Vector3(.019,.019,.012))
		if _shop == 1:
			for i in 8:
				var a := TAU*i/8.
				_ell(_neck,IVORY,Vector3(.222*sin(a),.71,.208*cos(a)),Vector3(.158,.169,.158))
			_ell(_neck,IVORY,Vector3(0,.746,0),Vector3(.273,.164,.261))
		elif _shop == 3:
			_ell(_neck,0xdbad68,Vector3(0,.512,0),Vector3(.502,.043,.476))
			_ell(_neck,0xfad487,Vector3(0,.621,0),Vector3(.376,.166,.371))
	else:
		_box(tab,_uniform,Vector3(.228,.132,-.085),Vector3(.061,.54,.084)).rotation.z = -.19
		_ell(tab,0x874e38,Vector3(.269,-.017,.04),Vector3(.093,.145,.183))

func _shop_head(source:Mesh) -> Mesh:
	var key := "visitor" if _customer else "owner"
	key += str(_shop)
	if not _mesh_cache.has(key):
		var data := source.surface_get_arrays(0)
		var colors:PackedColorArray = data[Mesh.ARRAY_COLOR]
		var hair:int = (GUEST_HAIR if _customer else OWNER_HAIR)[_shop]
		var recolor := {HAIR[_id]:hair,0x245387:_uniform,0xe49533:_uniform,0xbe3444:_uniform,0x715544:_uniform,0x18395d:0x15233c}
		for i in colors.size():
			var hex:int = colors[i].to_rgba32()>>8
			if recolor.has(hex):
				colors[i] = Color.hex((recolor[hex]<<8)|255)
		data[Mesh.ARRAY_COLOR] = colors
		var copy := ArrayMesh.new()
		copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		_mesh_cache[key] = copy
	return _mesh_cache[key]

static func _paint(rgb: int) -> StandardMaterial3D:
	if not _paint_cache.has(rgb):
		var mat := StandardMaterial3D.new()
		mat.roughness = 0.84
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if rgb == -1:
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
		else:
			mat.albedo_color = Color.hex((rgb << 8) | 255)
		_paint_cache[rgb] = mat
	return _paint_cache[rgb]

static func _joint(parent: Node3D, pos: Vector3, label: String) -> Node3D:
	var o := Node3D.new()
	o.name = label
	o.position = pos
	parent.add_child(o)
	return o

static func _piece(parent: Node3D, form: Mesh, rgb: int, pos := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = form
	o.position = pos
	o.scale = size
	o.material_override = _paint(rgb)
	parent.add_child(o)
	return o

static func _ell(parent: Node3D, rgb: int, pos: Vector3, size: Vector3) -> MeshInstance3D:
	if not _mesh_cache.has("oval"):
		var shape := SphereMesh.new()
		shape.radial_segments = 14
		shape.rings = 8
		shape.height = 2.0
		shape.radius = 1.0
		_mesh_cache.oval = shape
	return _piece(parent,_mesh_cache.oval,rgb,pos,size)

static func _box(parent: Node3D, rgb: int, pos: Vector3, size: Vector3) -> MeshInstance3D:
	if not _mesh_cache.has("box"):
		_mesh_cache.box = BoxMesh.new()
	return _piece(parent,_mesh_cache.box,rgb,pos,size)

# A turned section is shared between all nine rigs. The first coordinate
# is height and the second is radius. Smooth across the back seam.
static func _section(parent: Node3D, key: String, rgb: int, profile: Array, depth := 1.0) -> MeshInstance3D:
	if not _mesh_cache.has(key):
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var indices := PackedInt32Array()
		const N := 20
		for j in profile.size():
			var before: Array = profile[maxi(0,j-1)]
			var after: Array = profile[mini(j+1,profile.size()-1)]
			for k in N:
				var a := TAU*k/N
				points.append(Vector3(profile[j][1]*sin(a),profile[j][0],profile[j][1]*cos(a)))
				var h: float = after[0]-before[0]
				normals.append(Vector3(h*sin(a),before[1]-after[1],h*cos(a)).normalized())
				if j:
					var v := j*N+k
					var w := j*N+(k+1)%N
					indices.append_array([v-N,v,w-N,w-N,v,w])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		var geo := ArrayMesh.new()
		geo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		_mesh_cache[key] = geo
	return _piece(parent,_mesh_cache[key],rgb,Vector3.ZERO,Vector3(1,1,depth))

func _painted(parent: Node3D, key: String) -> MeshInstance3D:
	var asset := "res://assets/folk/%s%d.res" % [key,_id]
	if not _mesh_cache.has(asset):
		_mesh_cache[asset] = load(asset)
	var form:Mesh = _mesh_cache[asset]
	if _shop>=0 and key=="head":
		form = _shop_head(form)
	var part := _piece(parent,form,-1)
	part.name = key.capitalize()
	return part

func build(index: int) -> void:
	if is_instance_valid(_hips):
		return
	_id = clampi(index,0,8)
	_use_rig = ResourceLoader.exists(RIG_PATH)
	_senior = _id in [6,7]
	_height = [1.0,1.072,.978,1.092,.844,.959,.95,1.026,.856][_id]
	_width = [.953,1.13,.94,1.064,.915,.922,1.075,1.0,.928][_id]
	var body := _joint(self,Vector3.ZERO,"Body")
	body.scale = Vector3.ONE*_height
	_hips = _joint(body,Vector3.ZERO,"Hips")
	_chest = _joint(_hips,Vector3(0,.832,0),"Spine")
	_neck = _joint(_chest,Vector3(0,.708,-.009),"Neck")
	_face()
	_clothes()
	for side in SIDES:
		_limbs(side)
	if _id == 8:
		_bat()
	if _use_rig:
		# Blender 蒙皮肢体替换分段的脖子、袖子和裤腿，关节节点继续驱动骨骼。
		var joints := {"Hips":_hips,"Spine":_chest,"Neck":_neck}
		for j in 2:
			var n := "R" if j==0 else "L"
			joints["Arm"+n] = _shoulders[j]
			joints["Elbow"+n] = _elbows[j]
			joints["Hand"+n] = _hands[j]
			joints["Thigh"+n] = _thighs[j]
			joints["Knee"+n] = _knees[j]
			joints["Foot"+n] = _feet[j]
			if _wings.size()==2:
				joints["Wing"+n] = _wings[j]
		_rig = Rig.create(RIG_PATH,body,joints)
	if _id == 4:
		_pendant = _joint(_chest,Vector3(0,.337,.25),"BrassStar")
		_ell(_pendant,GOLD,Vector3.ZERO,Vector3(.041,.041,.018))
		for k in 5:
			var a := k*TAU/5
			var ray := _ell(_pendant,GOLD,Vector3(.033*sin(a),.033*cos(a),0),Vector3(.019,.046,.012))
			ray.rotation.z = -a
	dress("spring","light",false)
	pose(0,0,0,"",false)

func _face() -> void:
	var face := _joint(_neck,Vector3(0,.305,.024),"Face")
	var s: float = [.81,.79,.81,.766,.867,.83,.79,.76,.89][_id]
	face.scale = Vector3(s*(1.05 if _id==1 else 1.0),s*(1.02 if _senior else 1.07),s)
	_painted(face,"head")
	for d in SIDES:
		var eye := _joint(face,Vector3(.149*d,-.024,.359),"EyeL" if d>0 else "EyeR")
		eye.rotation.y = d*.34
		var iris := _joint(eye,Vector3.ZERO,"Iris")
		var size := .04 if _senior else (.055 if _id in SKIRTS else .05)
		eye.scale = Vector3.ONE*size
		_ell(eye,0xfff4ec,Vector3.ZERO,Vector3(1.1,1.21,.49))
		_ell(iris,0x603926,Vector3(0,-.053,.25),Vector3(.94,1.168,.39))
		_ell(iris,0x251c25,Vector3(0,.123,.386),Vector3(.755,.887,.34))
		_ell(iris,0xfff9ec,Vector3(-.31,.47,.717),Vector3.ONE*.239)
		_ell(iris,0xffedd1,Vector3(.38,-.346,.681),Vector3.ONE*.098)
		if _id in SKIRTS:
			_ell(eye,INK,Vector3(d*.42,1.011,.299),Vector3(.955,.156,.164)).rotation.z = d*.142
		_eyes.append(eye)
		_pupils.append(iris)
	_mouth = _joint(face,Vector3(0,-.225,.359) if _id==7 else Vector3(0,-.2,.365),"Smile")
	_ell(_mouth,0x852e31,Vector3.ZERO,Vector3(.059,.011,.012))
	for d in SIDES:
		_ell(_mouth,0x852e31,Vector3(d*.044,.008,-.002),Vector3(.026,.007,.009)).rotation.z = d*.48

func _clothes() -> void:
	var coat := _joint(_chest,Vector3.ZERO,"Clothes")
	coat.scale.x = _width
	if not _use_rig:
		_section(coat,"neck",SKIN[_id],[[.52,.128],[.59,.096],[.658,.085],[.74,.12],[.811,.083]],.94)
	_shirt = _section(coat,"shirt",IVORY,[[-.075,.209],[-.069,.241],[.038,.235],[.166,.216],[.254,.22],[.392,.248],[.488,.243],[.534,.206],[.562,.144],[.574,.092],[.579,.001]],.808)
	_hem = _section(coat,"skirt",IVORY,[[-.28,.33],[-.276,.34],[-.158,.299],[.019,.233]],.88)
	if _shop<0:
		_painted(coat,"trade")
	_collar = _joint(coat,Vector3.ZERO,"Lapel")
	_jacket = _joint(coat,Vector3.ZERO,"Jacket")
	_scarf = _joint(coat,Vector3.ZERO,"Scarf")
	_wool = _joint(coat,Vector3.ZERO,"Fleece")
	for d in SIDES:
		_ell(_collar,IVORY,Vector3(d*.075,.51,.14),Vector3(.071,.112,.037)).rotation = Vector3(-.5,0,-d*.66)
		_box(_jacket,TRIM[_id],Vector3(d*.156,.088,.152),Vector3(.111,.027,.035)).rotation.y = d*.66
		_ell(_scarf,TRIM[_id],Vector3(0,.567+.027*d,.013),Vector3(.221,.083,.204)).rotation.z = .112*d
	_ell(_collar,TRIM[_id],Vector3(0,.451,.199),Vector3(.047,.043,.022))
	_box(_scarf,TRIM[_id],Vector3(-.126,.413,.217),Vector3(.101,.29,.042)).rotation.z = -.18
	for n in 4:
		_box(_scarf,IVORY,Vector3(-.179+n*.022,.262,.219),Vector3(.011,.055,.025))
	for k in 14:
		var a := TAU*k/14
		_ell(_wool,IVORY,Vector3(.181*sin(a),.636,.161*cos(a)),Vector3(.062,.047,.059))

func _limbs(side: float) -> void:
	var suffix := "L" if side>0 else "R"
	var arm := _joint(_chest,Vector3(side*.227*_width,.48,0),"Arm"+suffix)
	var elbow := _joint(arm,Vector3(0,-.307,0),"Elbow"+suffix)
	var hand := _joint(elbow,Vector3(0,-.325,0),"Hand"+suffix)
	_shoulders.append(arm)
	_elbows.append(elbow)
	_hands.append(hand)
	if not _use_rig:
		_sleeves.append(_section(arm,"sleeve",IVORY,[[-.33,.072],[-.304,.079],[-.23,.078],[-.091,.092],[0,.092],[.043,.08],[.076,.045],[.083,0]]))
	if not _use_rig:
		_sleeves.append(_section(elbow,"fore",IVORY,[[-.301,.057],[-.293,.066],[-.244,.071],[-.122,.078],[-.055,.075],[0,.078],[.052,.069],[.071,0]]))
	_cuffs.append(_section(elbow,"cuff",IVORY,[[-.299,.06],[-.289,.07],[-.249,.073],[-.245,.066]]))
	_ell(hand,SKIN[_id],Vector3(0,-.011,0),Vector3(.058,.092,.065))
	_ell(hand,SKIN[_id],Vector3(-side*.042,-.011,.046),Vector3(.032,.049,.027))
	if side < 0 and _id!=8 and _shop<0:
		_tool = _joint(hand,Vector3(0,.037,.004),"Prop")
		if _id in TOOLS:
			_painted(_tool,"prop")
		elif _id==0:
			_box(_tool,IVORY,Vector3(0,.064,.018),Vector3(.266,.164,.016))
			for sign_x in SIDES:
				_box(_tool,0xb47a53,Vector3(sign_x*.061,.098,.027),Vector3(.148,.011,.007)).rotation.z = sign_x*.59
			_ell(_tool,0xd3342a,Vector3(0,.057,.029),Vector3(.019,.019,.007))
		elif _id==3:
			# A little brass spyglass carried at the waist between sightings.
			for band in [[.0,.151,.061,0x804b31],[.117,.114,.055,0xca903c],[.194,.063,.059,0x463a38]]:
				_section(_tool,"lens"+str(band[0]),band[3],[[-band[1]*.5,band[2]],[band[1]*.5,band[2]]]).rotation.x = PI*.5
				_tool.get_child(-1).position.z = band[0]
			_ell(_tool,0x70cace,Vector3(0,.0,.224),Vector3(.053,.053,.013))
	var hip := _joint(_hips,Vector3(side*.112,.829,0),"Thigh"+suffix)
	var knee := _joint(hip,Vector3(0,-.378,0),"Knee"+suffix)
	var foot := _joint(knee,Vector3(0,-.368,0),"Foot"+suffix)
	_thighs.append(hip)
	_knees.append(knee)
	_feet.append(foot)
	if not _use_rig:
		_section(hip,"thigh",PANTS[_id],[[-.43,0],[-.401,.076],[-.375,.082],[-.302,.086],[-.21,.103],[-.089,.114],[0,.106],[.05,.084]])
	if not _use_rig:
		_section(knee,"calf",PANTS[_id],[[-.356,.061],[-.33,.082],[-.288,.083],[-.251,.078],[-.12,.09],[-.057,.083],[0,.083],[.065,.055],[.071,0]])
	_ell(foot,BOOTS[_id],Vector3(0,.012,.044),Vector3(.098,.082,.164))
	_ell(foot,0x2b2129,Vector3(0,-.054,.044),Vector3(.101,.037,.17))
	for j in 2:
		_box(foot,0xdcbd9b,Vector3(0,.091-.006*j,.057+.026*j),Vector3(.111,.009,.013))

func _bat() -> void:
	# 暮暮保留小体型，但用深色翼膜、猩红眼和獠牙拉开与普通居民的气质。
	for eye in _eyes:
		_ell(eye,0x5d102b,Vector3(0,-.005,.396),Vector3(1.22,1.12,.36))
	for pupil in _pupils:
		_ell(pupil,0xf34a58,Vector3(0,-.005,.418),Vector3(.68,1.35,.21))
		_ell(pupil,0x170912,Vector3(0,.008,.431),Vector3(.16,1.05,.09))
	for side in SIDES:
		var fang:=_ell(_mouth,0xffead3,Vector3(side*.038,-.025,.018),Vector3(.018,.073,.014))
		fang.rotation.z=-side*.13
	var shape := PackedVector2Array([Vector2(0,.07),Vector2(.2,.31),Vector2(.43,.412),Vector2(.65,.42),Vector2(.56,.274),Vector2(.64,.018),Vector2(.49,.046),Vector2(.39,-.165),Vector2(.266,-.085),Vector2(.18,-.238),Vector2(0,-.154)])
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for p in shape:
		vertices.append(Vector3(p.x,p.y,0))
		normals.append(Vector3.BACK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(shape)
	var wing := ArrayMesh.new()
	wing.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	for side in SIDES:
		var w := _joint(_chest,Vector3(side*.16,.395,-.166),"WingL" if side>0 else "WingR")
		_piece(w,wing,0x241126,Vector3.ZERO,Vector3(side,1,1))
		_piece(w,wing,0x7e234d,Vector3(0,.005,.008),Vector3(side*.86,.86,.86))
		_wings.append(w)

func dress(season: String, snowfall: String, night: bool) -> void:
	_night = night
	var k := 0
	match season:
		"summer","夏","夏日": k = 1
		"autumn","fall","秋","秋日": k = 2
		"winter","冬","雪季": k = 3 if snowfall in ["light","小雪"] else 4
	if k == _style:
		return
	_style = k
	_winter = 1.0 if k==4 else (.4 if k==3 else 0.0)
	var uniform:int = CLOTH[_id][k]
	if _shop>=0:
		var base := Color.hex((_uniform<<8)|255)
		var mix_color := Color("fffddd") if k==1 else Color("171831")
		uniform = base.lerp(mix_color,[0.,.23,.09,.17,.24][k]).to_rgba32()>>8
	var cloth := _paint(uniform)
	var width: float = [1.0,.97,1.04,1.07,1.09][k]
	_shirt.material_override = cloth
	_shirt.scale = Vector3(width,1,.808*width)
	_hem.material_override = cloth
	_hem.visible = _id in SKIRTS or k>=2
	_hem.scale.y = (.82 if k==1 else 1.0) if _id in SKIRTS else .54
	_hem.scale.x = width if _id in SKIRTS else .88
	_jacket.visible = k>=2
	_collar.visible = k!=1 and k<3
	_scarf.visible = k>=3
	_wool.visible = k==4
	for j in _sleeves.size():
		var sleeve := _sleeves[j]
		sleeve.material_override = _paint(SKIN[_id]) if k==1 and j%2 else cloth
		sleeve.scale = Vector3(width,1,width)
	if _rig:
		_rig.paint("Skin",_paint(SKIN[_id]))
		_rig.paint("Sleeve",cloth)
		_rig.paint("Fore",_paint(SKIN[_id]) if k==1 else cloth)
		_rig.paint("Pants",_paint(PANTS[_id]))
	for c in _cuffs:
		c.position.y = .229 if k==1 else 0.0
		c.scale = Vector3(width,1,width)

func show_star() -> void:
	_show_time = 0.0

## 雪地滑倒：脚下打滑后仰 → 坐在雪里双手撑地 → 前倾撑起身站起来。
## k 为 0~1 的进度，叠加在当前姿态之上，居民和小橘共用。
static func fall_overlay(k:float,hips:Node3D,chest:Node3D,neck:Node3D,shoulders:Array,elbows:Array,thighs:Array,knees:Array,feet:Array) -> void:
	var down := smoothstep(0.03,0.22,k)*(1.0-smoothstep(0.62,0.94,k))
	var rise := smoothstep(0.55,0.75,k)*(1.0-smoothstep(0.82,1.0,k))
	var slip := smoothstep(0.0,0.08,k)*(1.0-smoothstep(0.12,0.3,k))
	hips.position.y -= 0.66*down
	hips.position.z -= 0.12*down
	var w := maxf(down,rise)
	var blend := func(node:Node3D,target:Vector3,amount:float):
		node.quaternion = node.quaternion.slerp(Quaternion.from_euler(target),clampf(amount,0.,1.))
	blend.call(chest,Vector3(-0.32*down+0.62*rise-0.25*slip,0,0),w+slip)
	blend.call(neck,Vector3(0.3*down-0.2*rise+0.25*slip,0,0),w+slip)
	for j in 2:
		var side := -1.0 if j==0 else 1.0
		blend.call(thighs[j],Vector3(-1.42+0.9*rise-0.6*slip,0,side*0.12),w+slip)
		blend.call(knees[j],Vector3(0.32+1.25*rise,0,0),w)
		blend.call(feet[j],Vector3(-0.25,0,0),w)
		blend.call(shoulders[j],Vector3(0.75*down-0.5*rise-0.9*slip,0,side*(0.38+0.5*slip)),w+slip)
		blend.call(elbows[j],Vector3(-0.15-0.5*rise,0,0),w)

static func _pulse(t: float, length: float) -> float:
	return smoothstep(0,.57,t)*(1.0-smoothstep(length-.68,length,t))

# Distance-based gait. The supporting foot moves back by the distance
# travelled. In recovery the foot arcs forward and the knee bends.
func _leg(j: int, stride: float) -> void:
	var f := fposmod(_phase+(.5 if j else 0.0)+.5,1.0)-.5
	var support := lerpf(.265,.16,_run)
	var u := clampf((fposmod(f,1.0)-support)/(1.0-2*support),0,1)
	var stance := absf(f)<=support
	var z := -f*stride if stance else stride*support*(2*smoothstep(0,1,u)-1)-.052*sin(TAU*u)
	z *= _pace
	var pitch := .38*smoothstep(.115,support,f)-.13*smoothstep(.162,support,-f) if stance else lerpf(.38,-.13,u)+.217*sin(TAU*u)
	pitch *= _pace
	var rise := maxf(0,pitch)*.137+maxf(0,-pitch)*.079
	if not stance:
		rise += (.099+.17*_run)*pow(sin(PI*u),1.35)*_pace
	var drop := .738+_hips.position.y-rise
	if _id==8:
		drop = .692
	var lateral := -_hips.position.x
	var distance := clampf(Vector3(lateral,drop,z).length(),.15,.7458)
	var bend := acos(clampf((distance*distance-.378*.378-.368*.368)/(.756*.368),-1,1))
	var hip := -atan2(z,drop)-acos(clampf((.378*.378+distance*distance-.368*.368)/(.756*distance),-1,1))
	_thighs[j].rotation = Vector3(hip,0,atan2(lateral,drop))
	_knees[j].rotation.x = bend
	_feet[j].rotation = Vector3(pitch-hip-bend+(.24 if _id==8 else 0.0),.056*SIDES[j],-_thighs[j].rotation.z)
	if _id==8:
		# 悬空时双腿自然下垂、脚尖朝下，随身体起伏轻微摆动，不做踏步。
		var sway := .06*sin(_show_time*1.7+j*1.3)
		_thighs[j].rotation = Vector3(-.1+sway,0,SIDES[j]*.04)
		_knees[j].rotation.x = .2-sway*.6
		_feet[j].rotation = Vector3(.62,.05*SIDES[j],0)

func pose(t: float, dt: float, speed: float, activity: String, talking: bool) -> void:
	var u := t + _id*1.27
	# 暮暮在空中悬停：传入的速度只代表“正在飞”，不能驱动踏步，否则双腿会原地狂蹬。
	var airborne := _id==8 and speed>.1
	if _id==8:
		speed = 0.0
	_run += (smoothstep(2.3,3.1,speed)-_run)*(1-exp(-dt*5))
	var breath := sin(u*(1.77 if _senior else 2.21))
	var stride := (.91 if _senior else 1.038)+.32*clampf(speed/1.73,0,1)+.5*_run
	if _rig:
		stride = lerpf(STRIDE["SeniorWalk" if _senior else "Walk"],STRIDE.Run,_run)
	_phase = fposmod(_phase+speed*dt/(_height*stride),1.0)
	# Blender 动作片段：走/跑按步幅相位采样，暮暮按扇翼节奏悬浮。
	var gait := {}
	if _rig:
		if _id==8:
			_phase = fposmod(_phase+dt*(.62 if airborne else .42),1.0)
			gait = _rig.sample("Hover",_phase)
		elif _pace>.001:
			var cycle:Dictionary = _rig.sample("SeniorWalk" if _senior else "Walk",_phase)
			if _run>.001:
				cycle = Rig.mix(cycle,_rig.sample("Run",_phase),_run)
			gait = Rig.mix({},cycle,_pace)
	# 有动作片段时，程序化公式只保留职业动作，步态部分交给片段。
	var gp := 0.0 if _rig else _pace
	var gr := 0.0 if _rig else _run
	_pace += (smoothstep(.04,.49,speed)-_pace)*(1-exp(-dt*12))
	_chat += ((1.0 if talking else 0.0)-_chat)*(1-exp(-dt*6))
	_age = 0.0 if speed>.04 else _age+dt
	_show_time += dt
	var settled := _id==4 and activity.contains("长椅歇脚")
	_sit = move_toward(_sit,1. if settled else 0.,dt*(.63 if settled else 2.8))
	var sit := smoothstep(.46,1.,_sit)
	var step := sin(_phase*TAU)*gp
	var sway := cos(_phase*TAU)*gp
	var hem_step := sin(_phase*TAU)*_pace
	var hem_sway := cos(_phase*TAU)*_pace
	var still := 1-_pace
	var lift := _pulse(_show_time,3.12) if _id==4 else 0.0
	var work := still*_pulse(fposmod(_age+_id*.39,5.8+.21*_id),3.05)*(1-.74*_chat)*(1-lift)
	var greet := _chat*_pulse(fposmod(u,7.9),2.09)*(1-lift)
	var bend := (.262 if _id==5 else .115 if _id in [4,7] else .033)*work
	var sky := work if activity.contains("星") or (_night and _id==3) else 0.0
	var sight := sky if _id==3 else 0.
	var serving := work if _id==6 and activity.contains("茶") else 0.
	var polishing := work if _id==7 and (activity.contains("修") or activity.contains("打磨")) else 0.
	var mail := work if _id==0 else 0.
	var stamp := mail*maxf(0.,sin(7.2*t)) if activity.contains("戳") else 0.
	var tap := .63*sin(7.4*t)*work if _id==4 and activity.contains("擦") else 0.
	var nod := _chat*.047*sin(t*5.7)
	var stoop := .087 if _senior else (.067 if _id==4 else 0.0)
	var shiver := _winter*still*.006*sin(t*16)
	_hips.position = Vector3(.037*sway+.016*still*sin(u),-.045*gp+.038*cos(_phase*TAU*2)*gp-(.014 if _senior else 0.0),0)
	if _id==4:
		# The navigation target lies in front of the bench, and its plank is
		# at y=.578. Step back under the awning, then settle onto the seat.
		_hips.position.z = -1.98*smoothstep(.19,.92,_sit)
		_hips.position.y -= .044*sit
	# 跑步：骨盆随腾空期上下起伏更大。
	_hips.position.y += .05*gr*absf(sin(_phase*TAU))
	if _rig:
		_hips.position += gait.get("hips",Vector3.ZERO)
		_hips.quaternion = gait.get("rot",{}).get("Hips",Quaternion.IDENTITY)
		for j in _wings.size():
			_wings[j].quaternion = gait.get("rot",{}).get("Wing"+("R" if j==0 else "L"),Quaternion.IDENTITY)
	if _id==8 and not _rig:
		# 蝙蝠式扇翼：慢而有力的下扇把身体托高，上收时身体微沉。
		var flap := 3.4 if airborne else 2.2
		var beat := sin(t*flap*TAU*.5)
		_hips.position.y += .34+.09*beat+.02*sin(u*.7)
		_hips.position.x += .03*sin(u*.45)
		for j in 2:
			_wings[j].rotation.y = SIDES[j]*(.38+.62*(beat*.5+.5))
			_wings[j].rotation.x = -.18*beat
	_chest.position.y = .832+.008*breath
	_chest.rotation = Vector3(.045*gp+.2*gr+(.16 if _id==8 and not _rig else 0.)+bend+stoop+.03*_winter-.054*sky,-.108*step+.022*still*sin(u),.026*sway+.041*greet+shiver)
	Rig.apply(_chest,gait,"Spine")
	_neck.rotation = Vector3((.14 if _id==8 and not _rig else 0.)-.69*stoop-.043*_chat+.018*sin(u*1.23)+nod+.162*work-.29*sky+.167*lift,.079*step+.091*sin(u*.84)-.174*work-.226*lift,-.022*sway-.046*greet+.03*sin(u*1.19)+shiver)
	Rig.apply(_neck,gait,"Neck")
	_hem.rotation = Vector3(-.059*_pace-.5*bend,.117*hem_step,-.033*hem_sway)
	_hem.scale.z = .87+.149*_pace
	_mouth.scale.y = 1+.42*greet+_chat*1.65*absf(sin(12.6*t))
	var blink := maxf(0,1-absf(fposmod(u+.52,3.2+.147*_id)-.138)*10)
	var doze := sit*(1.-_chat)*smoothstep(-.23,.33,cos(t*.62))
	_chest.rotation.x += .148*sit
	_neck.rotation.x += .29*doze
	blink = maxf(blink,doze)
	for j in 2:
		_eyes[j].scale.y = _eyes[j].scale.x*(1-.92*blink)
		_pupils[j].position.x = .07*sin(.93*u)-.19*_neck.rotation.y
		var n := "R" if j==0 else "L"
		if _rig:
			_thighs[j].rotation = Vector3.ZERO
			_knees[j].rotation = Vector3.ZERO
			_feet[j].rotation = Vector3.ZERO
			_hands[j].quaternion = gait.get("rot",{}).get("Hand"+n,Quaternion.IDENTITY)
		else:
			_leg(j,stride)
		if sit>0:
			_thighs[j].rotation.x = lerpf(_thighs[j].rotation.x,-1.51,sit)
			_knees[j].rotation.x = lerpf(_knees[j].rotation.x,1.612+.113*sin(u*2.+j),sit)
			_feet[j].rotation.x = lerpf(_feet[j].rotation.x,.154,sit)
		Rig.apply(_thighs[j],gait,"Thigh"+n)
		Rig.apply(_knees[j],gait,"Knee"+n)
		Rig.apply(_feet[j],gait,"Foot"+n)
		var side: float = SIDES[j]
		var swing := side*gp*sin(_phase*TAU-.25)*(1+.7*gr)
		var salute := greet if j else 0.0
		var carry := j==0 and is_instance_valid(_tool)
		var extend := .15*work
		if _id==3:
			extend = .658*sight
		elif _id==0:
			extend = .209*mail
		elif _id==4:
			extend = .44*_chat+.35*lift+(.43*work if activity.contains("乞讨") or activity.contains("零钱") else 0.0)
		elif _id==2:
			extend = work*(.21+.13*sin(5.9*t))
		elif _id in [6,7]:
			extend = .31*work
		var reach := work if not _tool and j else maxf(mail,polishing) if j else 0.0
		if _id==0 and j==1:
			reach *= .82+.18*sin(6.1*t)
		var upper := -.243-.094*swing-extend if carry else .067-.361*swing
		if _shop>=0:
			upper -= (.251+.115*sin(u*2.83))*work
		upper -= .255*sit
		if j==1:
			upper -= .51*reach+.22*stamp+.43*absf(tap)
		_shoulders[j].rotation = Vector3(upper-.15*salute-.317*reach,.286+.27*sight if carry else -.44*reach+tap, side*(.176+.022*breath+1.174*salute+.061*work-.19*reach))
		Rig.apply(_shoulders[j],gait,"Arm"+n)
		var fore := -1.186-.303*work-.081*breath if carry else -.237-.13*gp-1.15*gr-.03*breath-.712*reach-.32*salute
		if carry:
			fore -= .451*sight
		else:
			fore += .093*polishing*sin(t*8.1)
		_elbows[j].rotation = Vector3(fore,0,side*(salute*(1.073+.26*sin(t*10))-.46*reach))
		Rig.apply(_elbows[j],gait,"Elbow"+n)
		if carry:
			_tool.basis = (_chest.basis*_shoulders[j].basis*_elbows[j].basis).inverse()
			if _id==3:
				_tool.rotate_x(-.28*sight)
			elif _id==6:
				_tool.rotate_z(.091*serving)
			elif _id==0:
				_tool.rotate_x(-.59*mail+.064*stamp)
			elif _id==2:
				_tool.rotate_z(-.29+.19*work*sin(3.71*u))
			elif _id==7:
				_tool.rotate_x(-.22*work)
	if tumble>=0.:
		fall_overlay(tumble,_hips,_chest,_neck,_shoulders,_elbows,_thighs,_knees,_feet)
	if _rig:
		_rig.sync()
	if _pendant:
		var target := _chest.to_local(_tool.to_global(Vector3(0,.29,.04))) if is_inside_tree() else Vector3(-.3,.39,.4)
		_pendant.position = Vector3(0,.337,.25).lerp(target,lift)
		_pendant.rotation.y = .41*sin(2*t)*lift
