extends "architecture.gd"

func build(homes:Array) -> Array[Node3D]:
	var result: Array[Node3D] = []
	for h: Dictionary in homes:
		var house := Node3D.new()
		house.name = h.name
		house.position = Vector3(h.x,0,h.z)
		house.rotation.y = h.a
		add_child(house)
		result.append(house)
		if h.street:
			_station()
		else:
			_cottage(int(h.id),int(h.color),int(h.wall))
		_finish(house)
	return result

func _station() -> void:
	for s in SIDES:
		_box(TEAL,s*1.32,1.35,0,0.115,2.7,0.128)
		for z in [-0.16,0.285]:
			_box(OAK,s*1.035,0.26,z,0.132,0.52,0.131)
		_box(TEAL,s*1.04,0.91,-0.24,0.101,0.94,0.133)
	for j in 4:
		_box(HONEY,0,0.523,-0.19+j*0.156,2.69,0.11,0.136)
		_box(HONEY,0,0.711+0.172*j,-0.243,2.56,0.151,0.084)
	_box(TEAL,0,2.5,0,2.96,0.22,0.18)
	_awning(0,2.72,0,3.17,1.59,TEAL)
	for j in 3:
		var u := -0.83+j*0.25
		_round(OAK,u,2.3-0.04*j,0,0.013,0.33+0.08*j)
		_round(GOLD,u,2.075-0.081*j,0,0.09,0.158)
		_oval(GLASS,u,1.98-0.081*j,0,0.04,0.04,0.04)
	_clock(0.71,2.16,0.088,0.29,GLASS)

func _cottage(id:int,roof:int,wall:int) -> void:
	var high:float = EAVES[id-60]
	var rise:float = RISE[id-60]
	var ridge := high+rise
	var pitch := Vector2(3.48,rise).length()
	var angle := atan2(rise,3.48)
	_box(wall,0,high/2,0,6.94,high,5.42)
	_box(OAK,0,0.16,0,7,0.43,5.5)
	# Gable infill stops at the underside of the sloping tiles.
	for j in range(-21,22):
		var h := rise*(1-absf(j)/22)
		_box(wall,j*0.158,high+h/2-0.03,0,0.158,h+0.06,5.42)
	for s:float in SIDES:
		_frame=Transform3D(Basis(Vector3.UP,s*PI/2),Vector3(s*3.47,0,0))
		for j in SIDES:
			_window(1.27*j,1.97,0,1.18,1.44,roof)
		_frame=Transform3D(Basis(Vector3.BACK,-s*angle),Vector3(s*1.74,high+rise*0.5,0))
		_box(roof,0,0.046,0,pitch+0.64,0.229,6.22)
		_box(SNOW,0,0.23,0,pitch+0.67,0.173,6.24)
		for j in SIDES:
			_box(CREAM,0,-0.04,3.109*j,pitch+0.66,0.16,0.081)
		for j in range(-7,8):
			_box(roof,0,0.173,j*0.427,pitch+0.62,0.044,0.048)
		_frame=Transform3D.IDENTITY
		for j in SIDES:
			_box(OAK,s*3.39,high*0.5,j*2.65,0.184,high,0.186)
		var u := s*2.17
		_window(u,1.98,2.714,1.84 if id==64 else 1.5,1.56,roof)
		if id in [60,63]:
			_box(HONEY,u,1.084,2.903,1.77,0.29,0.416)
			for j in 8:
				_oval(LEAF,u-0.736+j*0.208,1.282,2.968,0.171,0.172,0.132)
				_flower(u-0.736+j*0.208,1.347+0.065*sin(j*2),3.091,0.097,[ROSE,CREAM,GOLD][j%3])
			_box(SNOW,u,1.426,2.939,1.8,0.092,0.37)
		elif id==61:
			_awning(u,2.994,2.967,1.94,0.77,RED,true)
		elif id==64:
			for j in range(-2,3):
				_box(OAK,u+0.303*j,1.964,2.893,0.049,1.65,0.065)
		else:
			for j in SIDES:
				_box(roof,u+j*0.978,1.948,2.76,0.321,1.68,0.091)
				for k in range(-2,3):
					_box(OAK,u+j*0.978,1.93+k*0.25,2.808,0.291,0.058,0.035)
	for y in [0.45,high-0.13]:
		_box(OAK,0,y,2.716,7.04,0.11,0.141)
	_box(roof,0,ridge+0.148,0,0.27,0.22,6.33)
	_box(SNOW,0,ridge+0.278,0,0.31,0.11,6.28)
	_box(OAK,0,1.567,2.744,1.795,3.11,0.149)
	_box(roof,0,1.526,2.84,1.507,2.898,0.071)
	for j in range(-2,3):
		_box(OAK,j*0.268,0.704,2.89,0.029,1.01,0.036)
	_window(0,2.064,2.862,0.95,1.02,CREAM)
	_oval(GOLD,0.588,1.26,2.937,0.091,0.091,0.091)
	_box(HONEY,0,0.048,2.934,2.03,0.153,0.55)
	_awning(0,3.23,2.912,2.051,0.913,roof)
	_front(id,roof,wall,high,ridge)

func _front(id:int,roof:int,wall:int,high:float,ridge:float) -> void:
	match id:
		67:
			for k in 3:
				_oval(CREAM,-1.0+k*0.9,0.28,-0.1,0.34,0.3,0.28)
				_oval(HONEY,-1.0+k*0.9,0.52,-0.1,0.2,0.08,0.18)
		68:
			_round(DARK,-0.6,0.32,-0.1,0.34,0.62)
			_round(GOLD,-0.6,0.66,-0.1,0.12,0.12)
			for k in 4:
				_round(HONEY,0.4+k*0.28,0.14,-0.15,0.1,0.26)
		60:
			_envelope(0,high+0.603,2.805,1.237)
			_box(RED,1.087,1.483,2.907,0.461,0.623,0.286)
			_box(DARK,1.087,1.598,3.064,0.365,0.062,0.02)
			_envelope(1.087,1.376,3.061,0.262)
		61:
			_box(RED,-2.144,high+1.126,-0.943,0.718,1.94,0.706)
			_box(CREAM,-2.144,high+2.08,-0.943,0.918,0.213,0.909)
			_box(SNOW,-2.144,high+2.21,-0.943,0.93,0.11,0.93)
			_oval(HONEY,0,high+0.514,2.804,0.873,0.331,0.144)
			for j in [-1,0,1]:
				_box(CREAM,j*0.337,high+0.57,2.942,0.074,0.339,0.074,-0.57)
		62:
			_round(wall,0.7,ridge+0.05,-0.292,1.429,1.02)
			_round(OAK,0.7,ridge+0.54,-0.292,1.518,0.174)
			_oval(roof,0.7,ridge+0.58,-0.292,1.466,1.184,1.466)
			_oval(SNOW,0.7,ridge+0.61,-0.292,1.502,1.235,1.502)
			_frame=Transform3D(Basis.from_euler(Vector3(1.124,-0.454,0)),Vector3(0.217,ridge+1.223,0.821))
			_round(BLUE,0,0,0,0.338,1.48)
			_round(GOLD,0,0.722,0,0.353,0.118)
			_round(GLASS,0,0.79,0,0.287,0.052)
			_frame=Transform3D.IDENTITY
			for j in range(-2,3):
				_oval(GOLD,j*0.394,high+0.29+0.17*cos(j*1.65),2.724,0.088,0.088,0.08)
		63:
			_flower(0,high+0.603,2.824,0.576,ROSE)
			for s in SIDES:
				for j in 10:
					var u:float = s*(3.312-0.109*sin(j*2))
					_oval(LEAF,u,0.51+j*0.311,2.866,0.229,0.255,0.148)
					if j%2:
						_flower(u,0.51+j*0.311,2.988,0.127,CREAM)
		64:
			_clock(0,high+0.366,2.845,0.516,GLASS)
			for s in SIDES:
				_round(OAK,s*3.037,high-0.42,3,0.036,0.89)
				_oval(RED,s*3.037,3.126,3,0.229,0.33,0.213)
				_box(GOLD,s*3.037,2.799,3,0.19,0.144,0.193)
		65:
			_moon(0,high+0.754,2.826,0.512)
			_round(wall,-2.654,high+0.26,-0.91,0.85,2.511)
			_add(3,roof,Vector3(-2.654,high+2.501,-0.91),Vector3(2.158,2.226,2.158))
			_add(3,SNOW,Vector3(-2.654,high+2.622,-0.91),Vector3(2.17,2.23,2.17))
			_oval(GOLD,-2.654,high+3.754,-0.91,0.146,0.146,0.146)

func _pot(x:float,y:float,z:float,c:int) -> void:
	_round(HONEY,x,y+0.141,z,0.212,0.282)
	_round(OAK,x,y+0.268,z,0.24,0.096)
	for j in range(-1,2):
		_box(LEAF,x+0.103*j,y+0.487,z,0.032,0.49,0.032,-0.35*j)
		_oval(LEAF,x+0.188*j,y+0.424,z,0.13,0.061,0.12,0.49*j)
		_flower(x+0.184*j,y+0.694-0.109*absf(j),z+0.044,0.123,c)

func _books(x:float,y:float,z:float,n:int) -> void:
	for j in n:
		var h := 0.32+0.051*(j%4)
		_box(BOOKS[j%7],x+j*0.129,y+h/2,z,0.122,h,0.276)
		_box(GOLD,x+j*0.129,y+h-0.093,z+0.141,0.113,0.034,0.012)

func _tea(x:float,y:float,z:float) -> void:
	_round(HONEY,x,y+0.025,z,0.624,0.048)
	_oval(TEAL,x,y+0.241,z,0.25,0.206,0.25)
	_round(GOLD,x,y+0.416,z,0.135,0.041)
	_oval(TEAL,x,y+0.482,z,0.061,0.051,0.061)
	_box(TEAL,x+0.233,y+0.318,z,0.096,0.31,0.11,-0.918)
	for j in SIDES:
		_round(CREAM,x+j*0.342,y+0.133,z+0.256,0.117,0.167)
		_round(OAK,x+j*0.342,y+0.221,z+0.256,0.099,0.014)

func _workbench(id:int) -> void:
	# All coordinates here are local to the rear work surface.
	match id:
		60:
			_box(OAK,0,0.931,-0.29,2.84,1.859,0.173)
			for j in range(-1,2):
				_box(HONEY,0,0.883+j*0.822,-0.044,2.82,0.083,0.577)
				for k in range(-2,3):
					_box(HONEY,k*0.565,0.93,-0.063,0.062,1.763,0.556)
					if k<2 and j<1:
						_envelope(k*0.565+0.282,1.181+j*0.822,0.065,0.413)
			for j in 4:
				_envelope(-1.77,0.18+j*0.099,0.16,0.483)
		61:
			_box(OAK,1.02,0.947,-0.244,0.127,2.012,0.141)
			_box(HONEY,1.02,0.392,0.047,1.614,0.116,0.364)
			_box(CREAM,1.02,1.138,-0.036,1.468,1.358,0.114)
			_box(0x9CCDDC,1.02,1.138,0.031,1.298,1.182,0.024)
			_oval(GOLD,1.28,1.391,0.053,0.179,0.179,0.026)
			_oval(LEAF,0.786,0.817,0.069,0.416,0.261,0.039)
			_oval(TEAL,1.28,0.778,0.071,0.399,0.222,0.043)
			_box(OAK,-0.995,0.097,0,1.597,0.144,0.83)
			for j in 3:
				var x := -1.476+0.491*j
				_oval(HONEY,x,0.391,0,0.239,0.222,0.272)
				for s in SIDES:
					_oval(HONEY,x+s*0.152,0.546,0,0.082,0.082,0.091)
					_oval(DARK,x+s*0.079,0.413,0.249,0.019,0.024,0.017)
				_oval(CREAM,x,0.326,0.262,0.069,0.052,0.029)
		62:
			_box(DARK,-0.77,1.24,-0.49,2.318,1.882,0.093)
			_box(0x283760,-0.77,1.24,-0.431,2.166,1.727,0.038)
			_moon(-0.94,1.274,-0.391,0.543)
			for j in 19:
				_oval(GOLD,-0.77+0.944*cos(j*14.67),1.24+0.717*sin(j*6.91),-0.39,0.032,0.032,0.021)
			for s in SIDES:
				_box(OAK,1.091+s*0.219,0.586,0,0.089,1.206,0.124,0.384*s)
			_frame = _frame.translated_local(Vector3(1.091,1.259,0))
			_box(BLUE,0,0,0,1.51,0.265,0.287,0.46)
			_box(GOLD,0.664,0.324,0,0.139,0.378,0.373,0.46)
		63:
			_box(HONEY,0,1.096,-0.233,3.582,0.133,0.484)
			for j in range(-2,3):
				_pot(j*0.69,0.018,0.17,BOOKS[(j+4)%7])
				_pot(j*0.68,1.165,-0.234,BOOKS[(j+8)%7])
		64:
			_tea(-0.739,0.024,0.104)
			_box(OAK,1.033,1.026,-0.249,1.124,2.043,0.519)
			_box(HONEY,1.033,2.022,-0.249,1.287,0.198,0.659)
			_clock(1.033,1.422,0.089,0.451,CREAM)
			_round(GOLD,1.033,0.713,0.101,0.026,0.523)
			_round(GOLD,1.033,0.416,0.101,0.174,0.116,PI/2)
		65:
			_books(-0.91,0.03,0.014,12)
			_moon(0,1.479,-0.194,0.784)
			for s in SIDES:
				for j in 3:
					var h := 0.37+0.224*j
					var x:float = s*(1.124+j*0.222)
					_round(CREAM,x,h/2,0.24,0.077,h)
					_oval(GLASS,x,h+0.091,0.24,0.046,0.109,0.046)
	_frame = Transform3D.IDENTITY

func furnish(parent:Node3D,id:int) -> void:
	if id < 60 or id > 69 or id == 66:
		return
	var accent:int = TILE[id-60]
	# The rug and stitched border are flush with the walkable floor.
	_box(accent,0,0.014,0.73,4.92,0.025,3.97)
	for s in SIDES:
		_box(CREAM,0,0.032,0.73+s*1.81,4.62,0.012,0.061)
		_box(CREAM,s*2.28,0.032,0.73,0.059,0.012,3.65)
		for j in 17:
			_box(CREAM,-2.168+j*0.271,0.021,0.73+s*2.04,0.071,0.011,0.116)
	_box(OAK,0,1.017,-3.768,4.311,0.152,1.248)
	for s in SIDES:
		for j in SIDES:
			_box(HONEY,1.904*s,0.51,-3.768+0.491*j,0.148,1.004,0.148)
	_frame = Transform3D(Basis.IDENTITY,Vector3(0,1.096,-3.768))
	_workbench(id)
	# Alcove bed and coloured quilt along the eastern wall.
	_box(OAK,3.761,0.302,-2.272,1.967,0.581,3.483)
	_box(CREAM,3.761,0.687,-2.272,1.965,0.231,3.483)
	_box(accent,3.761,0.796,-1.758,2.002,0.244,2.452)
	_box(HONEY,3.761,0.873,-4.056,2.093,1.727,0.178)
	_oval(CREAM,3.761,0.922,-3.47,0.761,0.181,0.397)
	for j in range(-2,3):
		_box(CREAM,3.761+0.381*j,0.923,-1.758,0.051,0.022,2.408)
		_box(CREAM,3.761,0.927,-1.758+0.471*j,1.996,0.019,0.061)
	_box(OAK,-3.88,1.47,-4.293,1.897,2.932,0.184)
	for j in 5:
		_box(HONEY,-3.88,0.28+j*0.62,-4.002,1.965,0.098,0.725)
		if j<4:
			_books(-4.621,0.33+0.62*j,-3.93,8+(j+id)%4)
	for s in SIDES:
		_box(OAK,-3.88+s*0.919,1.46,-4.009,0.092,2.91,0.737)
	_pot(-3.899,2.817,-3.941,ROSE)
	# Cushioned settee on the left, tea tray on the right.
	_box(OAK,-4.024,0.32,0.476,1.527,0.566,3.613)
	_box(accent,-4.59,0.928,0.476,0.466,1.451,3.617)
	for j in range(-1,2):
		_box(accent,-3.963,0.689,0.476+j*1.044,1.431,0.319,1.036)
		_oval(CREAM,-4.238,1.173,0.476+j*1.042,0.206,0.369,0.439)
	for s in SIDES:
		_box(accent,-3.972,0.719,0.476+s*1.662,1.615,0.781,0.252)
	_round(DARK,3.723,0.231,1.632,0.394,0.456)
	_round(HONEY,3.723,0.512,1.632,0.796,0.141)
	if id==64:
		_pot(3.723,0.584,1.632,ROSE)
	else:
		_tea(3.723,0.584,1.632)
	_kitchen(accent)
	_finish(parent)

# 每户东墙的小厨房：橱柜台面、双灶、水槽、吊柜和一口汤锅，居民饭点在这里做饭。
func _kitchen(accent:int) -> void:
	var x := 4.42
	_box(OAK,x,0.45,0.29,0.66,0.9,1.42)
	_box(CREAM,x,0.925,0.29,0.72,0.05,1.48)
	for z in [-0.12,0.7]:
		_box(accent,x-0.335,0.46,z,0.02,0.74,0.62)
		_round(GOLD,x-0.35,0.62,z,0.018,0.06)
	_box(DARK,x,0.955,-0.08,0.5,0.02,0.6)
	for z in [-0.23,0.07]:
		_round(DARK,x,0.968,z,0.11,0.012)
		_round(GOLD,x,0.97,z,0.065,0.01)
	_box(GLASS,x,0.94,0.73,0.4,0.03,0.42)
	_round(CREAM,x+0.2,1.06,0.73,0.016,0.22)
	_box(OAK,x+0.1,2.05,0.29,0.42,0.7,1.42)
	_box(accent,x-0.115,2.05,0.29,0.02,0.6,1.3)
	_round(ROSE,x,1.06,-0.23,0.14,0.18)
	_round(DARK,x,1.16,-0.23,0.15,0.02)
	_box(OAK,x,0.32,-0.53,0.6,0.02,0.1)
