extends "architecture.gd"

const NAVY := 0x102D81
const STEEL := 0x99A6AF
const APRON := 0x24243B
const WHITE := 0xFFF9EE
var _wheel := Node3D.new()
var _staff: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _takeaway := Node3D.new()
var _lamps: Array[OmniLight3D] = []
var _return_time := 0.0
var _sign_font := SystemFont.new()
var _leaves := StandardMaterial3D.new()

func _site(place:Dictionary) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(place.x,0,place.z)
	root.rotation.y = place.get("a",0)
	return root

func _label(p:Node3D,words:String,x:float,y:float,z:float,h:float,c:int) -> void:
	var text := Label3D.new()
	text.text=words
	text.font=_sign_font
	text.font_size=84
	text.pixel_size=h/84.0
	text.modulate=Color.hex((c<<8)|255)
	text.outline_size=0
	text.double_sided=false
	text.position=Vector3(x,y,z)
	text.alpha_cut=Label3D.ALPHA_CUT_DISCARD
	p.add_child(text)

func _lamp(p:Node3D,x:float,y:float,z:float,r:float) -> void:
	var light := OmniLight3D.new()
	light.position=Vector3(x,y,z)
	light.light_color=Color("ffbf76")
	light.omni_range=r
	light.light_energy=2.1
	light.visible=false
	_lamps.append(light)
	p.add_child(light)

func build(town:Dictionary) -> Dictionary:
	if DisplayServer.get_name()!="headless":
		_sign_font.font_names=PackedStringArray(["PingFang SC","Microsoft YaHei","Noto Sans CJK SC","WenQuanYi Micro Hei","Arial"])
		_sign_font.font_weight=750
	var sites := {}
	for id in 6:
		var place:Dictionary = town.spots[id]
		var p := _site(place)
		sites[id]=p
		if id==0:
			_mill(p)
		elif id==3:
			_field(p)
		else:
			_house(p,id)
	var villa := _site(town.villa)
	sites[25]=villa
	_house(villa,25)
	var coffee := _site(town.kiosk)
	sites[50]=coffee
	_coffee(coffee)
	_fences(town.rails)
	return sites

func change(night:bool,season:String) -> void:
	super.change(night,season)
	for lamp in _lamps:
		lamp.visible=night
	_leaves.albedo_color=Color({"winter":"e1f0fb","autumn":"edab29","summer":"92b93f"}.get(season,"afd755"))

func _fences(rails:Array) -> void:
	for rail in rails:
		var length:float=rail[3]
		_frame=Transform3D(Basis(Vector3.UP,rail[2]),Vector3(rail[0],0,rail[1]))
		var n := ceili(length/2.1)
		for j in range(n+1):
			var x := -length/2+j*length/n
			_box(OAK,x,0.51,0,0.165,1.04,0.165)
			_box(HONEY,x,1.039,0,0.22,0.134,0.22)
			_box(SNOW,x,1.121,0,0.224,0.072,0.222)
		for y in [0.34,0.83]:
			_box(HONEY,0,y,0,length,0.157,0.12)
		_box(SNOW,0,0.95,0,length,0.083,0.14)
	_finish(self)

func _entry(z:float,accent:int) -> void:
	_box(DARK,0,1.575,z,1.861,3.15,0.161)
	_box(accent,0,1.526,z+0.095,1.61,2.958,0.107)
	for j in range(-2,3):
		_box(OAK,j*0.263,0.694,z+0.157,0.028,1.192,0.029)
	_window(0,2.053,z+0.151,0.857,0.968,CREAM)
	_oval(GOLD,0.623,1.26,z+0.203,0.101,0.101,0.088)
	_box(HONEY,0,0.064,z+0.24,2.074,0.139,0.694)

func _planter(x:float,y:float,z:float,w:float) -> void:
	_box(HONEY,x,y,z,w,0.301,0.47)
	_box(OAK,x,y+0.134,z,w+0.085,0.082,0.526)
	for j in 10:
		var u := x+w*(j-4.5)*0.092
		_oval(LEAF,u,y+0.276,z,0.19,0.171,0.181)
		_flower(u,y+0.372+0.063*sin(j*3),z+0.139,0.116,[CREAM,ROSE,GOLD][j%3])
	_box(SNOW,x,y+0.436,z,w,0.123,0.471)

func _house(root:Node3D,id:int) -> void:
	var villa := id==25
	var roof:int = {1:0xb64531,2:0xcb622a,4:0x31736b,5:0x425f85,25:0xb14c33}[id]
	var walls:int = {1:0xffdcac,2:0xffebc1,4:0xffe1b4,5:0xffdb94,25:0xffe0bc}[id]
	var paint:int = {1:RED,2:TEAL,4:0x21625e,5:BLUE,25:0x236f5d}[id]
	var w := 5.03 if villa else 4.14
	var d := 3.53 if villa else 3.45
	var high := 7.82 if villa else 5.23
	var rise := 3.16 if villa else 3.63
	var ridge := high+rise
	var span := Vector2(w,rise).length()
	_box(walls,0,high/2,0,w*2,high,d*2)
	_box(0xaa6247,0,0.251,0,w*2+0.067,0.512,d*2+0.07)
	for j in range(-24,25):
		var y := rise*(1-absf(j)/25)
		_box(walls,w*j/24.5,high+y/2-0.029,0,w/24.5,y+0.065,d*2)
	for s:float in SIDES:
		_frame=Transform3D(Basis(Vector3.BACK,-s*atan2(rise,w)),Vector3(s*w/2,high+rise/2,0))
		_box(roof,0,0.041,0,span+1.065,0.293,d*2+1.25)
		_box(SNOW,0,0.26,0,span+1.078,0.199,d*2+1.263)
		for j in range(-8,9):
			_box(roof,0,0.207,j*0.47,span+1.066,0.102,0.101)
		for j in 9:
			_box(roof,(j-4)*span/8,0.2,0,0.091,0.074,d*2+1.24)
		_box(OAK,0,0.028,d+0.632,span+1.09,0.26,0.144)
		_box(CREAM,0,-0.087,d+0.703,span+1.075,0.069,0.042)
		_frame=Transform3D(Basis(Vector3.UP,s*PI/2),Vector3(s*w,0,0))
		for j in SIDES:
			_window(j*1.651,2.125,0,1.64,1.809,paint)
			if villa:
				_window(j*1.651,5.85,0,1.64,1.809,paint)
		_frame=Transform3D.IDENTITY
		for j in SIDES:
			_box(OAK,s*(w-0.087),high/2,j*(d-0.081),0.261,high,0.245)
		var x := s*w*0.624
		_window(x,2.214,d,1.896,1.752,OAK)
		if not (id==1 and s>0 or id==2 and s<0):
			_planter(x,1.073,d+0.267,2.094)
		else:
			_box(OAK,x,0.557,d+0.58,2.248,1.112,1.06)
			for j in 4:
				for k in 2:
					var fruit:int = HONEY if id==1 else [RED,LEAF,GOLD][(j+k)%3]
					_oval(fruit,x-0.791+j*0.527,1.218,d+0.312+k*0.494,0.248,0.225,0.223)
		if villa:
			_window(x,5.846,d,1.893,1.89,paint)
			_planter(x,4.752,d+0.271,2.101)
			for j in SIDES:
				_box(paint,x+1.215*j,2.204,d+0.084,0.416,2.014,0.105)
		else:
			_box(OAK,1.164*s,2.619,d+0.025,0.167,5.238,0.155)
			_box(paint,1.234*s,6.464,d+0.144,0.526,1.693,0.142)
	_box(OAK,0,high-0.117,d,2*w,0.238,0.194)
	_box(roof,0,ridge+0.145,0,0.341,0.325,2*d+1.41)
	_box(SNOW,0,ridge+0.323,0,0.359,0.147,2*d+1.416)
	_box(0xc88058,-2.306,ridge-0.677,-1.574,0.879,2.723,0.928)
	_box(OAK,-2.306,ridge+0.71,-1.574,1.119,0.241,1.143)
	_box(SNOW,-2.306,ridge+0.873,-1.574,1.142,0.12,1.167)
	_entry(d+0.023,paint)
	if villa:
		_garden(d)
	else:
		_window(0,6.512,d,1.421,1.653,OAK)
		_storefront(root,id,paint,d)
	_lamp(root,0,3.144,d+1.145,5.4)
	_finish(root)

func _garden(d:float) -> void:
	_box(CREAM,0,4.08,d,10.168,0.244,0.19)
	_window(0,5.907,d,1.923,2.777,TEAL)
	_box(OAK,0,4.105,d+0.647,3.214,0.165,1.422)
	for i in range(-7,8):
		_box(TEAL,i*0.212,4.607,d+1.277,0.088,0.96,0.113)
	for y in [4.184,5.072]:
		_box(TEAL,0,y,d+1.277,3.24,0.126,0.134)
	for s in SIDES:
		_box(TEAL,1.503*s,4.997,d+0.656,0.122,0.139,1.392)
		_box(OAK,1.49*s,1.815,d+1.224,0.141,3.639,0.159)
		_planter(3.832*s,0.313,8.577,3.69)
		for i in 9:
			_oval(LEAF,1.49*s,0.41+i*0.36,d+1.228,0.224,0.255,0.21)
			if i%2:
				_flower(1.49*s,0.41+i*0.36,d+1.425,0.164,ROSE)
	for j in 15:
		var a := j*PI/14
		_oval(LEAF,1.48*cos(a),3.307+0.466*sin(a),d+1.229,0.242,0.214,0.245)
		_flower(1.48*cos(a),3.329+0.466*sin(a),d+1.408,0.127,ROSE if j%2 else CREAM)
	_round(TEAL,0,8.849,d+0.13,0.759,0.183,PI/2)
	_round(GLASS,0,8.849,d+0.237,0.612,0.099,PI/2)
	for i in 2:
		_box(CREAM,0,8.849,d+0.311,1.33,0.091,0.096,i*PI/2)

func _storefront(p:Node3D,id:int,paint:int,d:float) -> void:
	match id:
		1:
			_oval(DARK,0,4.49,d+0.28,2.58,0.711,0.235)
			_oval(GOLD,0,4.49,d+0.373,2.49,0.644,0.18)
			_label(p,"麦香面包店",0,4.49,d+0.584,0.661,DARK)
			_awning(0,3.604,d+0.621,7.671,1.516,RED,true)
		2:
			_box(DARK,3.708,3.016,d+0.42,1.057,4.124,0.191)
			_box(paint,3.708,3.016,d+0.531,0.896,3.964,0.077)
			_label(p,"四\n季\n杂\n货\n铺",3.708,3.016,d+0.599,0.577,CREAM)
			for i in range(-2,3):
				_box(TEAL,i*0.471,3.389,d+0.368,0.441,1.087,0.081)
				_oval(CREAM,i*0.471,3.43,d+0.427,0.094,0.094,0.021)
		4:
			_box(OAK,0,4.347,d+0.187,4.817,1.163,0.256)
			_box(CREAM,0,4.347,d+0.344,4.608,1.012,0.066)
			_label(p,"云朵咖啡馆",0,4.347,d+0.413,0.668,paint)
			for s in SIDES:
				_oval(RED,s*3.613,3.41,d+0.447,0.343,0.641,0.337)
				for j in SIDES:
					_round(DARK,s*3.613,3.41+0.609*j,d+0.447,0.197,0.134)
		5:
			_awning(0,3.339,d+0.54,3.264,1.29,BLUE)
			_box(DARK,0,4.25,d+0.283,5.63,1.063,0.232)
			_box(RED,0,4.25,d+0.438,5.451,0.914,0.089)
			_envelope(-1.961,4.25,d+0.541,1.107)
			_label(p,"星光邮局",0.623,4.25,d+0.569,0.682,CREAM)

func _mill(p:Node3D) -> void:
	var mill := CylinderMesh.new()
	mill.height=11.12
	mill.bottom_radius=3.61
	mill.top_radius=2.464
	mill.radial_segments=32
	var m := MeshInstance3D.new()
	m.mesh=mill
	var wall := StandardMaterial3D.new()
	wall.albedo_color=Color("ffe7bc")
	m.material_override=wall
	m.position.y=5.56
	p.add_child(m)
	_round(OAK,0,0.366,0,3.625,0.744)
	_round(OAK,0,10.918,0,2.684,0.47)
	_add(3,RED,Vector3(0,12.71,0),Vector3(6.01,3.52,6.01))
	_add(3,SNOW,Vector3(0,12.887,0),Vector3(6.025,3.573,6.025))
	_entry(3.548,RED)
	_box(OAK,0,3.671,3.509,3.581,0.834,0.368)
	_label(p,"山风磨坊",0,3.671,3.731,0.52,CREAM)
	_lamp(p,0,2.744,4.031,5.034)
	for j in 8:
		_frame=Transform3D(Basis(Vector3.UP,TAU*j/8),Vector3.ZERO)
		_window(0,6.17,3.042,1.318,1.746,OAK)
	_finish(p)
	p.add_child(_wheel)
	_wheel.position=Vector3(0,10.54,4.139)
	for j in 4:
		_frame=Transform3D(Basis(Vector3.BACK,j*PI/2),Vector3.ZERO)
		_box(OAK,0,3.966,0,0.215,7.93,0.242)
		_box(CREAM,0.694,4.996,-0.07,1.322,5.834,0.101)
		_box(HONEY,1.342,4.995,0.043,0.102,5.854,0.098)
		for i in 8:
			_box(HONEY,0.667,2.174+i*0.816,0.033,1.389,0.092,0.076)
	_frame=Transform3D.IDENTITY
	_round(DARK,0,0,-0.836,0.652,2.341,PI/2)
	_round(GOLD,0,0,0.371,0.357,0.131,PI/2)
	_finish(_wheel)

func _field(p:Node3D) -> void:
	var wheat := RandomNumberGenerator.new()
	wheat.seed=19761
	for i in 1260:
		var x := wheat.randf_range(-2.06,13.62)
		var z := wheat.randf_range(-4.62,9.01)
		if z > -1.342 and z < 1.331:
			continue
		var y := wheat.randf_range(0.571,1.07)
		var a := wheat.randf_range(-0.25,0.25)
		_box(0xbc8e2e,x,y*0.5,z,0.023,y,0.023)
		_oval(GOLD if i%2 else 0xf8c444,x,y,z,0.061,0.208,0.063,a)
		_oval(SNOW,x,y+0.134,z,0.072,0.084,0.071)
	_round(OAK,0,1.018,0,0.084,2.036)
	_box(HONEY,0,1.29,0,1.794,0.097,0.113)
	_box(BLUE,0,1.074,0,0.664,0.749,0.392)
	_oval(CREAM,0,1.755,0,0.458,0.445,0.442)
	_round(HONEY,0,2.069,0,0.623,0.109)
	_oval(GOLD,0,2.119,0,0.384,0.276,0.376)
	for s in SIDES:
		_oval(DARK,s*0.14,1.764,0.41,0.038,0.044,0.034)
		_box(RED,s*0.519,1.243,0,0.381,0.29,0.33)
	_box(HONEY,-0.056,1.706,0.439,0.172,0.067,0.084)
	_finish(p)

func _drink(x:float,y:float,z:float,c:int) -> void:
	_round(c,x,y+0.163,z,0.121,0.321)
	_round(APRON,x,y+0.332,z,0.134,0.042)
	_oval(WHITE,x,y+0.184,z+0.119,0.049,0.049,0.01)

func _coffee(p:Node3D) -> void:
	_box(WHITE,0,0.064,0,7.44,0.176,4.83)
	_box(WHITE,0,1.662,-2.207,7.08,3.144,0.162)
	_box(CREAM,0,0.647,-1.656,6.69,1.027,0.909)
	_box(APRON,0,1.174,-1.666,6.86,0.103,0.962)
	_box(NAVY,0,0.663,1.946,6.844,1.128,0.625)
	_box(WHITE,0,1.27,1.992,7.133,0.153,0.894)
	_box(NAVY,0,4.13,0,7.25,1.894,4.691)
	_box(SNOW,0,5.113,0,7.311,0.145,4.733)
	for j in range(-36,37):
		_box(0x26479a,j*0.092,0.68,2.272,0.038,1.085,0.054)
		_box(0x26479a,j*0.097,4.094,2.361,0.038,1.777,0.052)
	_label(p,"luckin coffee",0.587,4.08,2.438,0.871,WHITE)
	_round(WHITE,-2.744,4.08,2.421,0.63,0.069,PI/2)
	_round(NAVY,-2.744,4.08,2.469,0.548,0.046,PI/2)
	_box(WHITE,-2.744,4.04,2.51,0.486,0.433,0.088)
	_box(WHITE,-2.408,4.04,2.51,0.183,0.24,0.048)
	_box(WHITE,-2.744,3.76,2.513,0.682,0.067,0.057)
	_round(WHITE,-2.376,5.501,1.614,0.356,0.827)
	_round(OAK,-2.376,5.936,1.614,0.391,0.069)
	for s in SIDES:
		_oval(NAVY,-2.376+s*0.123,5.577,1.951,0.037,0.043,0.023)
		for z in [-2.17,0,2.172]:
			_box(STEEL,s*3.48,1.71,z,0.073,3.23,0.073)
		var x:float = s*1.98
		_box(STEEL,x,1.743,-1.806,1.043,1.062,0.531)
		_box(STEEL,x,2.153,-1.592,1.084,0.383,0.934)
		_box(APRON,x,2.153,-1.076,0.943,0.289,0.08)
		for j in range(4):
			_box(GLASS,x-0.298+j*0.196,2.168,-1.027,0.092,0.119,0.011)
		_round(APRON,x,1.932,-1.382,0.147,0.099)
		_box(STEEL,x,1.375,-1.592,1.073,0.268,0.947)
		_box(WHITE,0.183*s,1.575,2.016,0.326,0.439,0.052)
		for j in range(5):
			_box(NAVY,s*0.183,1.708-j*0.063,2.054,0.229,0.021,0.019)
	for j in range(-4,5):
		_box(STEEL,j*0.905,3.057,2.989,0.042,0.074,1.523,0,0.179)
	_box(GLASS,0,2.931,3.74,7.29,0.055,0.062)
	_box(APRON,-1.02,1.588,2,0.497,0.438,0.076)
	_box(WHITE,-1.02,1.602,2.046,0.434,0.305,0.028)
	_label(p,"luckin",-1.02,1.613,2.067,0.098,NAVY)
	_drink(2.25,1.352,2.03,NAVY)
	_drink(2.69,1.352,2.03,OAK)
	_round(NAVY,4.93,0.883,2.09,0.363,1.656)
	_oval(0x1d4b9a,4.93,1.728,2.09,0.429,0.174,0.429)
	_box(WHITE,4.93,1.11,2.439,0.337,0.38,0.039)
	_box(APRON,4.93,1.19,2.474,0.269,0.055,0.021)
	_label(p,"POST",4.93,1.057,2.484,0.098,NAVY)
	_planter(4.86,0.359,1.079,1.69)
	_lamp(p,0,2.812,1.856,6.4)
	_lamp(p,4.653,2.651,2.564,4.7)
	_terrace(p)
	_finish(p)
	var glazing := StandardMaterial3D.new()
	glazing.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glazing.albedo_color=Color("cceeff25")
	for s in [-1,0,1]:
		var panel := MeshInstance3D.new()
		panel.mesh=_forms[0]
		panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panel.material_override=glazing
		if s==0:
			panel.scale=Vector3(7.23,0.029,1.482)
			panel.position=Vector3(0,3.059,2.992)
			panel.rotation.x=0.179
		else:
			panel.scale=Vector3(0.026,3.117,4.33)
			panel.position=Vector3(3.48*s,1.703,0)
		p.add_child(panel)
	p.add_child(_takeaway)
	_drink(0,0,0,NAVY)
	_finish(_takeaway)
	_takeaway.visible=false
	for s in SIDES:
		_worker(p,s)

func _terrace(p:Node3D) -> void:
	for i in 19:
		_box(0x814d34 if i%2 else 0x94583b,-2.79,0.071,3.041+0.184*i,3.357,0.129,0.175)
	for k in 5:
		_box(0xc3844b,-2.968,0.579+0.164*k,3.272,2.567,0.122,0.112)
	_box(OAK,-2.962,0.584,3.532,2.599,0.101,0.544)
	for s:float in SIDES:
		_box(APRON,-2.961+s*1.109,0.731,3.217,0.063,1.16,0.059)
		var x := -2.8+s*1.08
		_round(OAK,x,0.574,5.37,0.306,0.057)
		_round(STEEL,x,0.36,5.37,0.037,0.463)
		_round(STEEL,x,0.169,5.37,0.227,0.039)
		_box(HONEY,x+0.244*s,0.829,5.37,0.076,0.486,0.513)
		_round(OAK,4.55*s,3,-1.789,0.172,6.12)
	var canopy := MultiMeshInstance3D.new()
	var crown := MultiMesh.new()
	crown.transform_format=MultiMesh.TRANSFORM_3D
	crown.mesh=_forms[1]
	crown.instance_count=16
	for j in 16:
		var side := -1 if j < 8 else 1
		var center := Vector3(4.55*side+1.152*sin(j*2.4),6.078+0.81*sin(j*1.3),-1.789+cos(j*2.4))
		crown.set_instance_transform(j,Transform3D(Basis.from_scale(Vector3(2.41,2.36,2.47)),center))
	canopy.multimesh=crown
	canopy.material_override=_leaves
	p.add_child(canopy)
	_round(APRON,-2.821,0.694,4.799,0.057,1.109)
	_round(HONEY,-2.821,1.235,4.799,0.752,0.092)
	_drink(-2.52,1.287,4.871,WHITE)
	_round(OAK,-2.821,1.93,4.799,0.034,2.416)
	_add(3,CREAM,Vector3(-2.821,2.964,4.799),Vector3(2.881,0.535,2.881))
	_box(APRON,-0.83,0.81,5.27,0.739,1.279,0.096)
	_box(NAVY,-0.83,0.81,5.322,0.659,1.161,0.026)
	_label(p,"生椰拿铁",-0.83,1.19,5.353,0.134,CREAM)
	_round(GOLD,-0.83,0.722,5.353,0.247,0.024,PI/2)
	_box(WHITE,-0.83,0.722,5.379,0.201,0.353,0.019,0.23)
	# Yellow bicycle.
	for s in SIDES:
		for j in 20:
			var a := j*PI/10
			_box(APRON,3.82+s*0.589+sin(a)*0.366,0.379+cos(a)*0.366,4.86,0.138,0.048,0.051,-a)
			if j%2:
				_box(STEEL,3.82+s*0.589+sin(a)*0.176,0.379+cos(a)*0.176,4.86,0.013,0.363,0.012,-a)
	_box(GOLD,3.531,0.381,4.86,0.616,0.063,0.051)
	_box(GOLD,4.301,0.738,4.86,0.059,0.821,0.052,0.271)
	_box(GOLD,3.941,0.572,4.86,0.643,0.057,0.069,0.617)
	_box(GOLD,3.687,0.653,4.86,0.056,0.606,0.052,0.231)
	_box(APRON,3.629,0.949,4.86,0.284,0.091,0.172)
	_box(APRON,4.19,1.124,4.86,0.086,0.082,0.368)

func _worker(p:Node3D,s:float) -> void:
	var worker := Node3D.new()
	p.add_child(worker)
	_staff.append(worker)
	_round(WHITE,0,1.096,0,0.271,0.449)
	_round(APRON,0,0.819,0,0.289,0.389)
	_box(APRON,0,1.101,0.189,0.367,0.375,0.179)
	_box(NAVY,0,1.104,0.296,0.148,0.102,0.024)
	_oval(0xffc7a0,0,1.591,0.056,0.316,0.331,0.307)
	_oval(DARK,0,1.684,-0.023,0.335,0.334,0.316)
	_oval(APRON,0,1.826,0.027,0.362,0.246,0.36)
	_oval(APRON,0,1.819,0.321,0.362,0.044,0.286)
	_oval(WHITE,0,1.911,0.364,0.052,0.054,0.016)
	if s>0:
		_oval(DARK,0,1.581,-0.298,0.126,0.283,0.132)
	for j in SIDES:
		_oval(APRON,j*0.122,1.552,0.338,0.031,0.041,0.021)
		_oval(ROSE,j*0.193,1.483,0.282,0.042,0.023,0.019)
		_box(APRON,j*0.139,1.249,0.171,0.051,0.271,0.079,0,0.71)
	_finish(worker)
	for j in SIDES:
		var arm := Node3D.new()
		worker.add_child(arm)
		_arms.append(arm)
		arm.position=Vector3(0.263*j,1.248,0)
		_oval(WHITE,0,-0.14,0,0.105,0.221,0.101)
		_oval(0xffc7a0,0,-0.373,0.067,0.075,0.172,0.081)
		_oval(BLUE,0,-0.494,0.109,0.089,0.107,0.091)
		_finish(arm)
		var foot := Node3D.new()
		worker.add_child(foot)
		_feet.append(foot)
		foot.position=Vector3(j*0.119,0.693,0)
		_round(APRON,0,-0.309,0,0.11,0.611)
		_oval(APRON,0,-0.591,0.057,0.112,0.102,0.178)
		_finish(foot)

## 在岗店员人数：0 全部离岗（打烊/吃饭），1 只留制作的那位，2 两人都在
func set_staff(count:int) -> void:
	for j in _staff.size():
		_staff[j].visible = count>=2 or (count==1 and j==1)

func advance(t:float,dt:float,order:float) -> void:
	_wheel.rotation.z=t*0.317
	var ready := 1.0-smoothstep(0.0,1.45,order)
	if order>0:
		_return_time=0.0
	else:
		_return_time+=dt
	var back := smoothstep(3.9,5.09,order)
	var carry := smoothstep(2.59,3.09,order)*(1-smoothstep(5.46,5.65,order))
	for j in 2:
		var worker := _staff[j]
		var f := t*(0.471 if j else 0.586)+j*3.17
		var loop := smoothstep(-0.77,0.77,cos(f))
		var x := lerpf(2.183,1.124,loop)*(1 if j else -1)
		var z := lerpf(-0.746,1.178,loop)
		var a := PI*(1-loop)
		var dest := Vector3(-1.204,0,1.192)
		var yaw := 0.117
		if j==1:
			dest = Vector3(lerpf(2.063,0.89,back),0,lerpf(-0.819,1.234,back))
			yaw = lerpf(PI,TAU-0.52,smoothstep(3.38,3.984,order))+0.52*smoothstep(4.997,5.301,order)
		var at := dest.lerp(Vector3(x,0,z),ready)
		var target_turn := lerp_angle(yaw,a,ready)
		if order<=0 and _return_time<1.5 and worker.position.y>0:
			var follow := 1-exp(-dt*(1.9+_return_time*6))
			at=worker.position.lerp(at,follow)
			target_turn=lerp_angle(worker.rotation.y,target_turn,follow)
		var movement := clampf(Vector2(at.x-worker.position.x,at.z-worker.position.z).length()/maxf(dt,0.001),0,1)
		at.y=0.15+0.033*movement*absf(sin(t*9))
		worker.position=at
		worker.rotation.y=target_turn
		for i in 2:
			var swing := movement*sin(t*9)*(1 if i else -1)
			var work := (1-movement)*(0.912+0.153*sin(t*6+i*3))
			_arms[2*j+i].rotation.x=lerpf(-0.279-work+0.405*swing,-1.461,carry*j)
			_arms[2*j+i].rotation.z=0.177*(1 if i==0 else -1)*carry*j
			_feet[2*j+i].rotation.x=-0.411*swing
	_takeaway.visible=order>0
	if order>0:
		var maker := _staff[1]
		var hand := maker.transform*Vector3(0,1.178,0.513)
		var serve := smoothstep(5.19,5.65,order)
		_takeaway.position=Vector3(1.98,1.518,-1.421).lerp(hand,smoothstep(3,3.41,order)).lerp(Vector3(0.891,1.351,2.182),serve)
