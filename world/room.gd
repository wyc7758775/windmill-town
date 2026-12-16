extends Node3D

# 只在进屋时创建。固定陈设按几何类型合批，活动物件单独保留枢轴。
const Folk = preload("../actors/folk.gd")
const Architecture = preload("architecture.gd")
const OAK := 0x7f4830
const INK := 0x412728
const HONEY := 0xc78143
const GOLD := 0xf4b341
const CREAM := 0xffeed0
const BLUE := 0x468b9a
const TEAL := 0x307772
const LEAF := 0x659749
const ROSE := 0xd54c46
const COLORS := [0x946038,0xc65341,0x44816b,0x90a54d,0x2a7973,0x355992]
const FLOORS := [0xb87a4c,0xd59b60,0xba8259,0xb7875c,0xa16a50,0xb18b6a]
const ART := [0xeab965,0xe67d65,0x61a779,0x86ae47,0x4c9896,0x4d8bbf]
const PRODUCT := [
	{0:"flour",2:"flour",4:"flour"},
	{0:"bread"},
	{0:"apple",2:"pumpkin",4:"tin"},
	{0:"watering",3:"seedling"},
	{0:"cup"},
	{0:"card"}
]
var hero: Node3D
var keeper: Node3D
var guest: Node3D
var _builder := Architecture.new()
var _id := -1
var _lights: Array[OmniLight3D] = []
var _items: Dictionary = {}
var _jobs: Array = []
var _stream: Node3D
var _stamp: Node3D
var _leaves: Node3D
var _tint: int
var _night := false
## 店主外观：{"id":居民编号} 用居民本人的模型，{"shop":i} 用店铺制服造型
var keeper_look: Dictionary = {}

func build(id: int, town: Dictionary) -> void:
	_id = id
	add_child(_builder)
	_tint = COLORS[id] if id<6 else int([0x336b86,0xa34c38,0x237775,0xb45372,0x447257,0x594570,0x4f6a52,0x8a5a3c,0x3f6f8f][id-60]) if id>=60 else 0x28675c
	_light(Vector3(-2.36,3.8,-1.46),Color("ffdeaa"),10.2)
	_light(Vector3(2.83,3.31,1.39),Color("fff2d3"),8.7)
	if id==25 or id==26:
		var villa := MeshInstance3D.new()
		villa.mesh = load("res://assets/models/villa%d.res" % id)
		var finish := StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo = true
		finish.vertex_color_is_srgb = true
		finish.cull_mode = BaseMaterial3D.CULL_DISABLED
		finish.roughness = 0.86
		villa.material_override = finish
		add_child(villa)
		return
	_shell()
	if id<6:
		_jobs = JSON.parse_string(FileAccess.get_file_as_string("res://assets/jobs.json")).orders[id]
		_shop()
	_builder._finish(self)
	if id<6:
		keeper = Folk.new()
		guest = Folk.new()
		add_child(keeper)
		add_child(guest)
		keeper.position = Vector3(0,0,-2.65)
		guest.position = Vector3(2.21,0,2.78)
		guest.rotation.y = -1.64
		if keeper_look.has("id"):
			keeper.build(int(keeper_look.id))
		else:
			keeper.build_shop(int(keeper_look.get("shop",id)),false)
		guest.build_shop(id,true)
		for step in PRODUCT[id]:
			var item := _make(PRODUCT[id][step])
			item.position = _source(step)
			_items[step] = item
		if id in [3,4]:
			_builder._round(0x7fceea if id==3 else 0x733218,0,-0.5,0,0.015,1)
			_stream = _group("细流")
			_stream.visible = false
		elif id == 5:
			_builder._round(INK,0,0.04,0,0.115,0.08)
			_builder._round(HONEY,0,0.155,0,0.043,0.18)
			_builder._oval(ROSE,0,0.254,0,0.108,0.085,0.108)
			_stamp = _group("邮戳")
			_stamp.position = Vector3(-1.94,1.12,-1.39)

func boxes(id: int) -> Array:
	if id<0 or id>5:
		return []
	return [Rect2(-2.33,-2.11,4.66,0.89), Rect2(-4.23,0.48,1.58,1.48),
		Rect2(2.65,0.48,1.58,1.48),Rect2(1.92,2.53,0.58,0.50)]

func _light(p: Vector3, shade: Color, distance: float) -> void:
	var lamp := OmniLight3D.new()
	add_child(lamp)
	lamp.position = p
	lamp.light_color = shade
	lamp.light_energy = 1.06
	lamp.omni_range = distance
	_lights.append(lamp)

func change(season: String,snowfall: String,night: bool) -> void:
	_night = night
	_builder.change(night,season)
	for lamp in _lights:
		lamp.light_energy = 2.22 if night else 1.06
		lamp.light_color = Color("ffce94") if night else Color("ffebcb")
	if keeper:
		keeper.dress(season,snowfall,night)
		guest.dress(season,snowfall,night)

func _group(title: String) -> Node3D:
	var group := Node3D.new()
	group.name = title
	add_child(group)
	_builder._finish(group)
	return group

func _shell() -> void:
	var g := _builder
	var timber: int = FLOORS[_id] if _id<6 else 0xcf9863
	for i in 23:
		var z := (i-11)*0.391
		g._box(timber if i%3 else timber-0x060502,0,-0.089,z,10.14,0.178,0.385)
		for j in [-1,0,1]:
			g._box(OAK,j*3.65+sin(i*1.8)*1.23,0,z,0.009,0.003,0.38)
	g._box(CREAM,0,2.18,-4.53,10.32,4.36,0.17)
	for s in [-1,1]:
		var x: float = 5.04*s
		g._box(0xf6d5a4,x,1.9,-2.16,0.18,3.8,4.67)
		g._box(CREAM,x,0.69,2.29,0.18,1.38,4.38)
		for z in [-4.4,0.13,4.43]:
			var h := 4.13 if z<1 else 1.57
			g._box(OAK,x,h*0.5,z,0.23,h,0.19)
		for y in [0.21,1.32]:
			g._box(OAK,x-0.05*s,y,0,0.145,0.09,8.95)
			g._box(OAK,0,y,-4.4,10.1,0.09,0.125)
		g._box(_tint,x,3.81,-2.17,0.24,0.13,4.63)
		g._box(_tint,x,1.39,2.29,0.23,0.091,4.38)
		g._window(s*2.96,2.65,-4.42,2.03,1.83,_tint)
		g._box(OAK,s*2.96,3.78,-4.26,2.49,0.07,0.11)
		for j in 6:
			g._box(_tint if j%2 else CREAM,s*(3.68+j*.084),2.71,-4.225,0.093,2.07,0.145)
		g._box(OAK,s*4.35,2.84,-4.41,0.13,2.98,0.145)
	g._box(_tint,0,4.28,-4.45,10.25,0.18,0.24)
	g._clock(0,3.31,-4.268,0.45,CREAM)
	# Woven mat and brass door sill on the open camera side.
	g._box(_tint,0,0.018,3.941,2.23,0.034,0.96)
	for s in [-1,1]:
		g._box(CREAM,0,0.036,3.93+0.335*s,2.14,0.006,0.063)
		g._box(CREAM,0.979*s,0.036,3.93,0.066,0.006,0.72)
		g._box(GOLD,0.112*s,0.044,3.93,0.33,0.009,0.076,0.0,0.0)
	g._box(HONEY,0,0.012,4.48,2.72,0.025,0.111)

func _shop() -> void:
	var g := _builder
	g._box(_tint,0,0.52,-1.655,4.6,1.04,0.81)
	g._box(OAK,0,1.058,-1.655,4.73,0.125,0.9)
	for x in [-1.92,-0.79,0.79,1.92]:
		g._box(HONEY,x,0.535,-1.241,0.078,0.98,0.074)
	for y in [0.125,0.932]:
		g._box(HONEY,0,y,-1.226,4.62,0.071,0.057)
	# Register with a little brass bell.
	g._box(INK,1.67,1.256,-1.712,.48,.27,.384)
	g._box(_tint,1.67,1.454,-1.72,.506,.218,.142)
	g._box(CREAM,1.67,1.454,-1.637,.423,.146,.021)
	g._round(INK,.992,1.162,-1.45,.157,.08)
	g._oval(GOLD,.992,1.235,-1.45,.13,.099,.13)
	g._round(INK,.992,1.34,-1.45,.027,.072)
	for s in [-1,1]:
		var x: float = 3.44*s
		var top := 1.14 if _id==0 else .94
		for u in [-1,1]:
			for v in [-1,1]:
				g._box(OAK,x+u*.664,top*.5,1.22+v*.6,.14,top,.14)
		g._box(HONEY,x,top-.065,1.22,1.58,.13,1.48)
		g._box(_tint,x,top*.37,1.22,1.5,.118,1.42)
		for j in 5:
			g._box(CREAM if j%2 else ART[_id],x-.52+j*.26,top*.37+.171,1.27,.241,.224,.47)
		# Display shelves, each filled with goods from the shop.
		for u in [-1,1]:
			g._box(OAK,x+u*1.066,1.22,-3.667,.097,2.44,.55)
		for shelf in 3:
			var y := .518+shelf*.72
			g._box(HONEY,x,y-.044,-3.67,2.23,.088,.608)
			for j in 4:
				var a: float = x-.77+j*.508
				var shade: int = [ART[_id],CREAM,GOLD,_tint][(j+shelf)%4]
				match _id:
					0:_sack(a,y,-3.63,.65)
					1:_loaf(a,y,-3.63,.72)
					2:_tin(a,y,-3.63,shade)
					3:_plant(a,y,-3.63,.66)
					4:_cup(a,y,-3.63,shade)
					5:g._envelope(a,y+.216,-3.58,.41)
	match _id:
		0:
			for s in [-1,1]:
				g._round(0xaaa197,s*3.75,1.224,1.297,.32,.163)
				g._round(0x817e74,s*3.75,1.414,1.297,.32,.181)
				g._round(OAK,s*3.75+.173,1.61,1.297,.038,.235)
		1:
			_loaf(-3.65,.946,1.14,1.12)
			_loaf(-3.42,.946,1.614,1.04)
			g._box(CREAM,3.246,.95,1.22,.88,.019,.746)
			g._round(ROSE,3.866,1.114,1.514,.146,.312)
			g._round(CREAM,3.866,1.114,1.514,.153,.051)
		2:
			for j in 9:
				_apple(-3.43-.25*(j%3),.941,.77+int(j/3.0)*.39,.84)
			_squash(3.71,.943,1.106,1.09)
		3:
			_plant(3.72,.945,1.31,.92)
			g._round(TEAL,-1.88,1.469,-1.485,.09,.69)
			g._box(TEAL,-1.62,1.783,-1.485,.594,.088,.133)
			g._round(TEAL,-1.38,1.725,-1.485,.063,.12)
			g._box(OAK,-1.94,1.916,-1.485,.52,.06,.078,-.51)
		4:
			for j in 4:
				_cup(-3.77+j*.184,.94,1.54,CREAM)
			g._box(_tint,3.586,1.464,1.24,.57,1.049,.94)
			g._box(INK,3.279,1.89,1.24,1.002,.296,.95)
			g._box(HONEY,3.279,1.89,1.729,.95,.141,.04)
			g._round(INK,2.94,1.697,1.22,.069,.119)
			for j in 6:
				g._box(0xbfc9cb,3.034,.958,.884+j*.131,.581,.031,.062)
			for s in [-1,1]:
				g._round(CREAM,3.28+.291*s,1.89,1.76,.055,.031,PI/2)
		5:
			g._box(ROSE,-1.453,1.139,-1.415,.574,.03,.326)
			for j in 4:
				g._envelope(-3.831+j*.344,1.105,1.18,.29)
				g._box(0xf2d094,3.717,1.061+j*.25,1.273,.68,.235,.615)
				g._box(ROSE,3.717,1.061+j*.25,1.273,.063,.24,.625)

func _sack(x:float,y:float,z:float,s:float) -> void:
	var g := _builder
	g._oval(0xe9be82,x,y+.262*s,z,.256*s,.28*s,.205*s)
	g._oval(CREAM,x,y+.544*s,z,.14*s,.089*s,.105*s)
	g._round(ROSE,x,y+.478*s,z,.107*s,.048*s)
	g._box(CREAM,x,y+.26*s,z+.207*s,.21*s,.159*s,.031*s)
	for i in [-1,0,1]:
		g._oval(HONEY,x+.038*i*s,y+.26*s,z+.226*s,.022*s,.045*s,.014*s,-i*.4)

func _loaf(x:float,y:float,z:float,s:float) -> void:
	var g := _builder
	g._oval(0xd97d2c,x,y+.134*s,z,.277*s,.156*s,.159*s)
	for i in [-1,0,1]:
		g._oval(0xffce76,x+.114*i*s,y+.233*s,z+.014*s,.031*s,.053*s,.118*s,-.3)

func _tin(x:float,y:float,z:float,c:int) -> void:
	var g := _builder
	g._round(c,x,y+.172,z,.136,.331)
	for i in [-1,1]:
		g._round(0xcebd99,x,y+.172+.155*i,z,.144,.022)
	g._box(CREAM,x,y+.174,z+.136,.123,.125,.014)

func _apple(x:float,y:float,z:float,s:float) -> void:
	_builder._oval(ROSE,x,y+.149*s,z,.158*s,.159*s,.151*s)
	_builder._round(OAK,x,y+.322*s,z,.016*s,.082*s)
	_builder._oval(LEAF,x+.054*s,y+.329*s,z,.076*s,.031*s,.041*s,.46)

func _squash(x:float,y:float,z:float,s:float) -> void:
	for i in 8:
		_builder._oval(0xe98722,x+.116*s*sin(i*PI/4),y+.177*s,z+.114*s*cos(i*PI/4),.132*s,.184*s,.136*s)
	_builder._round(LEAF,x,y+.37*s,z,.04*s,.125*s)

func _cup(x:float,y:float,z:float,c:int) -> void:
	_builder._round(c,x,y+.144,z,.122,.266)
	_builder._round(0xccb293,x,y+.277,z,.107,.01)
	for i in 5:
		var a := i*.785
		_builder._oval(c,x+.111+.074*sin(a),y+.144+.071*cos(a),z,.036,.048,.034)

func _plant(x:float,y:float,z:float,s:float) -> void:
	_builder._round(0xb96644,x,y+.12*s,z,.163*s,.24*s)
	_builder._round(HONEY,x,y+.207*s,z,.192*s,.064*s)
	_builder._round(INK,x,y+.245*s,z,.142*s,.018*s)
	for j in [-1,0,1]:
		_builder._oval(LEAF,x+.074*s*j,y+.363*s,z,.041*s,.17*s,.036*s,-.41*j)

func _make(kind: String) -> Node3D:
	var g := _builder
	match kind:
		"flour": _sack(0,0,0,1.0)
		"bread": _loaf(0,0,0,1.0)
		"apple": _apple(0,0,0,1.0)
		"pumpkin": _squash(0,0,0,1.0)
		"tin": _tin(0,0,0,LEAF)
		"cup": _cup(0,0,0,CREAM)
		"seedling":
			for s in [-1,1]:
				g._oval(0x88bf52,.114*s,.521,0,.058,.206,.046,-.76*s)
			_leaves = _group("新叶")
			_plant(0,0,0,1.0)
		"watering":
			g._round(BLUE,0,.161,0,.174,.322)
			g._box(BLUE,.25,.207,0,.346,.091,.091,.62)
			g._oval(TEAL,.396,.318,0,.066,.091,.097,-.51)
			for j in 6:
				g._oval(BLUE,-.162-.116*sin(j*PI/5),.178+.117*cos(j*PI/5),0,.038,.064,.037)
		"card":
			g._box(CREAM,0,.024,0,.476,.043,.303)
			g._box(BLUE,-.087,.047,0,.259,.007,.266)
			g._box(ROSE,.156,.047,-.077,.071,.007,.086)
			for i in 3:
				g._box(OAK,.138,.047,.039+i*.037,.142,.007,.008)
	var node := _group(kind)
	if kind=="seedling":
		_leaves.reparent(node,false)
	if kind=="bread":
		g._box(0xe3ad70,0,.164,0,.604,.325,.347)
		g._box(ROSE,0,.164,0,.087,.337,.355)
		g._oval(CREAM,0,.329,0,.073,.044,.071)
	elif kind=="cup":
		g._round(INK,0,.281,0,.105,.009)
	elif kind=="card":
		g._round(ROSE,.124,.054,.036,.066,.006)
	if kind in ["bread","cup","card"]:
		var mark := _group("完成")
		mark.visible = false
		mark.reparent(node,false)
	return node

func _source(step: int) -> Vector3:
	var p: Array = _jobs[step].point
	return Vector3(p[0],p[1],p[2])

func _between(a: Vector3,b: Vector3,t: float) -> Vector3:
	return a.lerp(b,t)+Vector3.UP*(.15*sin(PI*t))

func _process_order(step: int, progress: float, hands: Vector3) -> void:
	if _stream:
		_stream.visible = false
	if _stamp:
		_stamp.position = Vector3(-1.94,1.12,-1.39)
	for source: int in _items:
		var item: Node3D = _items[source]
		item.visible = true
		item.position = _source(source)
		item.rotation = Vector3.ZERO
		var mark := item.get_node_or_null("完成")
		if mark:
			mark.visible = step>1 or (step==1 and progress>.63)
		if _leaves and source==3:
			_leaves.visible = step>2 or (step==2 and progress>.34)
			_leaves.scale.y = .59+.41*smoothstep(.34,.92,progress) if step==2 else 1.0
		if step<source:
			continue
		var given := (source+1 if _id in [0,2,3] else 2)
		if _id==3 and source==0:
			given=2
		if step>given or step>=_jobs.size():
			item.visible=false
			continue
		var u := smoothstep(0.05,.87,progress)
		var action: String = _jobs[step].type
		if action=="take":
			item.position = _between(item.position,hands,u)
		elif action=="give":
			item.position = _between(hands,Vector3(1.866,1.052,2.787),u)
			guest.rotation.y=lerpf(-1.64,-1.39,u)
		else:
			var work := _source(step)
			var contact := smoothstep(0.0,.25,progress)*(1.0-smoothstep(.79,1.0,progress))
			if action=="pour":
				work+=Vector3(-.42,.623,0)
				item.rotation.z=-.69*contact
			if action=="brew":
				work.y+=.042
			item.position=_between(hands,work,contact)
			if _stream and progress>.26 and progress<.78:
				_stream.visible=true
				if action=="brew":
					_stream.position=Vector3(2.94,1.655,1.22)
					_stream.scale.y=.398
				elif action=="fill":
					_stream.position=Vector3(-1.38,1.676,-1.474)
					_stream.scale.y=.262
				elif action=="pour":
					_stream.position=Vector3(3.025,1.536,1.22)
					_stream.scale.y=.35
			if action=="stamp":
				var press := smoothstep(.24,.52,progress)*(1.0-smoothstep(.64,.89,progress))
				_stamp.position = _between(_stamp.position,work+Vector3.UP*.055,press)
			if action=="pour" and progress>.8:
				# 放回洒水壶，腾出双手捧起麦苗。
				item.position=work.lerp(Vector3(3.465,.94,1.638),smoothstep(.8,1,progress))

func advance(t: float, dt: float, step: int, progress: float) -> void:
	if not keeper:
		return
	keeper.pose(t,dt,0.0,["磨粉","揉面","清点","育苗","冲煮","盖章"][_id],step<0)
	guest.pose(t+1.9,dt,0.0,"等候",progress>.57)
	guest.rotation.y = -1.64+.051*sin(1.51*t)
	var hands := Vector3(0,1.06,-.63)
	if is_instance_valid(hero):
		hands = to_local(hero.global_transform * Vector3(0,1.06,.47))
	_process_order(step,progress,hands)
