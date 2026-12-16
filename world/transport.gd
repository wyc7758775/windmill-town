extends Node3D

# Rig origin is the surface. +Z points to the bow. The avatar and kitten
# are siblings of this node, so gear follows the same camera and heading.
const SIDES := [-1.,1.]
const TEAL := 0x12717a
const RED := 0xe3482d
const IVORY := 0xfff1cd
const GOLD := 0xffb137
const AMBER := 0xd18a44
const WOOD := 0x71351f
const INK := 0x253347
const SILVER := 0xb9d6e4
const LANTERN := 0xffc367
var _board := Node3D.new()
var _boat := Node3D.new()
var _skate := Node3D.new()
var _ski := Node3D.new()
var _tackle := Node3D.new()
var _wheels: Array[Node3D] = []
var _runners: Array[Node3D] = []
var _blades: Array[Node3D] = []
var _poles: Array[Node3D] = []
var _oars: Array[Node3D] = []
var _rod: Array[Node3D] = []
var _cord: Array[Node3D] = []
var _float := Node3D.new()
var _reel := Node3D.new()
var _rings: Array[Node3D] = []
var _wake: Array[Node3D] = []
var _paints := {}
var _forms: Array[Mesh] = []
var _turn := 0.
var _fishing := false
var _cast := Vector3.ZERO
var _cast_side := 1.
var _feet: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _heel := Vector3(0,-.091,.04)

func bind_joints(feet:Array,hands:Array,heel:=Vector3(0,-.091,.04)) -> void:
	_feet.assign(feet)
	_hands.assign(hands)
	_heel = heel

func _ready() -> void:
	var ball := SphereMesh.new()
	ball.radial_segments = 16
	ball.rings = 8
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 14
	cylinder.height = 1.
	var ring := TorusMesh.new()
	ring.inner_radius = .46
	ring.outer_radius = .50
	ring.rings = 30
	ring.ring_segments = 5
	_forms.assign([BoxMesh.new(),ball,cylinder,ring])
	for base in [_board,_boat,_skate,_ski,_tackle]:
		add_child(base)
		base.visible = false
	_build_gear()
	_build_boat()
	_build_rod()

func _paint(color:int) -> StandardMaterial3D:
	if not _paints.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color.hex((color<<8)|255)
		mat.roughness = .75
		if color == SILVER:
			mat.metallic = .44
			mat.roughness = .24
		if color == LANTERN:
			mat.emission_enabled = true
			mat.emission = Color("ffae45")
			mat.emission_energy_multiplier = .72
		_paints[color] = mat
	return _paints[color]

func _pivot(parent:Node3D,pos:=Vector3.ZERO) -> Node3D:
	var o := Node3D.new()
	parent.add_child(o)
	o.position = pos
	return o

func _part(parent:Node3D,form:int,c:int,p:Vector3,s:Vector3,angles:=Vector3.ZERO) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = _forms[form]
	o.material_override = _paint(c)
	o.transform = Transform3D(Basis.from_euler(angles)*Basis.from_scale(s),p)
	parent.add_child(o)
	return o

func _span(o:Node3D,a:Vector3,b:Vector3,width:float) -> void:
	var direction := b-a
	var basis_local := Basis(Quaternion(Vector3.UP,direction.normalized()))
	o.transform = Transform3D(basis_local*Basis.from_scale(Vector3(width,direction.length(),width)),(a+b)*.5)

func _build_gear() -> void:
	_part(_board,0,AMBER,Vector3(0,.124,0),Vector3(.45,.048,1.04))
	_part(_board,0,TEAL,Vector3(0,.15,0),Vector3(.456,.018,1.04))
	_part(_board,0,IVORY,Vector3(0,.16,0),Vector3(.052,.006,1.04))
	for side:float in SIDES:
		var end := _pivot(_board,Vector3(0,.123,.501*side))
		end.rotation.x = -.234*side
		_part(end,1,AMBER,Vector3(0,0,.024*side),Vector3(.456,.053,.46))
		_part(end,1,TEAL,Vector3(0,.025,.024*side),Vector3(.445,.035,.451))
		_part(end,0,IVORY,Vector3(0,.044,.055*side),Vector3(.36,.009,.041))
		var z := side*.397
		_part(_board,0,INK,Vector3(0,.096,z),Vector3(.25,.067,.102))
		_part(_board,2,INK,Vector3(0,.073,z),Vector3(.041,.47,.041),Vector3(0,0,PI/2))
		for sign_x:float in SIDES:
			var hub := _pivot(_board,Vector3(sign_x*.206,.074,z))
			_part(hub,2,RED,Vector3.ZERO,Vector3(.148,.088,.148),Vector3(0,0,PI/2))
			_part(hub,2,IVORY,Vector3(sign_x*.043,0,0),Vector3(.113,.014,.113),Vector3(0,0,PI/2))
			_part(hub,1,INK,Vector3(sign_x*.052,0,0),Vector3.ONE*.041)
			_part(hub,1,GOLD,Vector3(sign_x*.052,.039,0),Vector3.ONE*.021)
			_wheels.append(hub)
		var blade := _pivot(_skate)
		_blades.append(blade)
		_part(blade,0,SILVER,Vector3(0,.028,0),Vector3(.03,.056,.395))
		_part(blade,0,INK,Vector3(0,.095,0),Vector3(.115,.022,.321))
		var runner := _pivot(_ski)
		_runners.append(runner)
		_part(runner,0,RED,Vector3(0,.035,0),Vector3(.193,.053,1.77))
		_part(runner,0,IVORY,Vector3(0,.064,0),Vector3(.054,.014,1.77))
		for tip:float in SIDES:
			_part(blade,0,TEAL,Vector3(0,.069,.12*tip),Vector3(.052,.068,.061),Vector3(-.19*tip,0,0))
			_part(blade,1,SILVER,Vector3(0,.036,.19*tip),Vector3(.032,.048,.112),Vector3(-.37*tip,0,0))
			_part(runner,1,RED,Vector3(0,.069,.947*tip),Vector3(.194,.081,.347),Vector3(-.41*tip,0,0))
			_part(runner,0,TEAL,Vector3(0,.066,.73*tip),Vector3(.195,.016,.122))
			_part(runner,0,GOLD,Vector3(0,.066,.619*tip),Vector3(.191,.016,.053))
			_part(runner,0,INK,Vector3(0,.073,.096*tip),Vector3(.167,.039,.094))
		var pole := _pivot(_ski)
		_poles.append(pole)
		_part(pole,2,INK,Vector3.ZERO,Vector3(.075,.236,.075))
		_part(pole,2,RED,Vector3(0,-.551,0),Vector3(.04,1.,.04))
		_part(pole,2,IVORY,Vector3(0,-.277,0),Vector3(.043,.138,.043))
		_part(pole,2,INK,Vector3(0,-.97,0),Vector3(.164,.024,.164))

func _hull_point(u:float,h:float,side:float) -> Vector3:
	var w := .82*(.75+.25*h)*(1.-pow(absf(u),2.65)*.946)
	return Vector3(w*side,-.215+.70*h+.234*pow(u,4),u*1.94)

func _build_boat() -> void:
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start := 0
	for s:float in SIDES:
		for j in 7:
			var color:int = [WOOD,0x945232,TEAL,0x229398,IVORY,TEAL,AMBER][j]
			for k in 25:
				var u := k/12.-1.
				for edge in 2:
					var p := _hull_point(u,(j+edge)/6. if j<6 else 1.,s)
					if j == 6:
						p.x -= s*.075*edge
						p.y += .014
					hull.set_color(Color.hex((color<<8)|255))
					hull.set_normal(Vector3(1.*s,-.25,1.28*pow(u,3)).normalized() if j<6 else Vector3.UP)
					hull.add_vertex(p)
				if k:
					for n in [-2,-1,0,0,-1,1]:
						hull.add_index(start+n)
				start += 2
		for i in range(2,24,3):
			_part(_boat,1,GOLD,_hull_point(i/12.-1.,.887,s),Vector3.ONE*.052)
	var shell := MeshInstance3D.new()
	shell.mesh = hull.commit()
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo = true
	wood.vertex_color_is_srgb = true
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	shell.material_override = wood
	_boat.add_child(shell)
	for i in 23:
		var u := (i-11.)/12.
		var p := _hull_point(u,0.,1.)
		_part(_boat,0,AMBER if i%2 else 0xba6e36,Vector3(0,.085+.168*pow(u,4),p.z),Vector3(2.*p.x+.084,.073,.164))
	for z:float in [-1.11,-.12,.83]:
		var w := _hull_point(z/1.94,.89,1.).x*2.
		_part(_boat,0,WOOD,Vector3(0,.333,z),Vector3(w,.087,.373))
		_part(_boat,0,0xe1a356,Vector3(0,.373,z),Vector3(w,.024,.382))
	for s:float in SIDES:
		_part(_boat,2,AMBER,Vector3(0,.421,s*1.91),Vector3(.151,.727,.151))
		var oar := _pivot(_boat,Vector3(.756*s,.532,-.018))
		_oars.append(oar)
		_part(oar,2,AMBER,Vector3(0,.537,0),Vector3(.075,2.196,.075))
		_part(oar,1,0xae5834,Vector3(0,1.61,0),Vector3(.248,.819,.104))
		_part(oar,1,TEAL,Vector3(0,1.855,0),Vector3(.211,.367,.108))
		_part(oar,1,IVORY,Vector3(0,1.766,0),Vector3(.227,.066,.111))
		_part(_boat,1,GOLD,oar.position,Vector3.ONE*.152)
	_part(_boat,2,WOOD,Vector3(0,.444,1.57),Vector3(.142,.395,.142))
	_part(_boat,2,LANTERN,Vector3(0,.735,1.57),Vector3(.234,.231,.234))
	_part(_boat,2,TEAL,Vector3(0,.88,1.57),Vector3(.307,.065,.307))
	var buoy := TorusMesh.new()
	buoy.inner_radius = .181
	buoy.outer_radius = .324
	buoy.rings = 24
	buoy.ring_segments = 10
	var vest := _part(_boat,3,RED,Vector3(0,.456,-1.18),Vector3.ONE)
	vest.mesh = buoy
	for i in 4:
		var band := _pivot(_boat,vest.position)
		band.rotation.y = i*PI/2
		_part(band,2,IVORY,Vector3(.25,0,0),Vector3(.158,.107,.158),Vector3(PI/2,0,0))
	for i in 8:
		_wake.append(_part(_boat,3,0xefebd9,Vector3.ZERO,Vector3.ONE))

func _build_rod() -> void:
	_tackle.add_child(_float)
	_tackle.add_child(_reel)
	for j in 9:
		_rod.append(_part(_tackle,2,WOOD if j==0 else (RED if j%3==0 else GOLD),Vector3.ZERO,Vector3.ONE))
	for j in 9:
		_cord.append(_part(_tackle,2,IVORY,Vector3.ZERO,Vector3.ONE))
	_part(_reel,2,INK,Vector3.ZERO,Vector3(.15,.122,.15),Vector3(0,0,PI/2))
	_part(_reel,1,GOLD,Vector3.ZERO,Vector3(.15,.14,.14))
	_part(_float,1,RED,Vector3.ZERO,Vector3(.21,.26,.21))
	_part(_float,1,IVORY,Vector3(0,-.04,0),Vector3(.216,.187,.216))
	_part(_float,2,GOLD,Vector3(0,.155,0),Vector3(.022,.117,.022))
	for i in 3:
		_rings.append(_part(_tackle,3,0xf1ffff,Vector3.ZERO,Vector3.ONE))

func _gear(mode:String,phase:float,power:float) -> void:
	for j in 2:
		var s:float = SIDES[j]
		var stride := s*sin(phase)*power
		var skate := mode=="skate"
		var runner := _blades[j] if skate else _runners[j]
		if _feet.size() == 2:
			var shoe := to_local(_feet[j].to_global(_heel))
			runner.position = Vector3(shoe.x,maxf(0.,shoe.y-(.105 if skate else .09)),shoe.z)
			runner.basis = global_basis.inverse().orthonormalized()*_feet[j].global_basis.orthonormalized()
		else:
			var push := maxf(0.,-stride)
			runner.position = Vector3(s*(.141+.166*push),.081*push,.164*stride) if skate else Vector3(.151*s,0.,.128*stride)
			runner.rotation = Vector3(.11*push,.21*s*push,-.083*stride) if skate else Vector3.ZERO
		if skate:
			continue
		var grip := to_local(_hands[j].global_position) if _hands.size()==2 else Vector3(.392*s,.913-.067*stride,.22-.218*stride)
		var reach := sqrt(maxf(.03,1.052*1.052-grip.y*grip.y))
		var end := Vector3(s*.52,0.,grip.z-reach+.121*stride)
		_poles[j].position = grip
		_poles[j].basis = Basis(Quaternion(Vector3.DOWN,(end-grip).normalized()))*Basis.from_scale(Vector3(1.,grip.distance_to(end)/1.052,1.))

func _row(t:float,phase:float,power:float) -> void:
	var pull := sin(phase)*power
	var dip := cos(phase)*power
	for j in 2:
		var s:float = SIDES[j]
		var axis := Vector3(s,-.258-.238*dip,.584*pull)
		if _hands.size()==2 and not _fishing:
			axis = _oars[j].position-to_local(_hands[j].global_position)
		_oars[j].basis = Basis(Quaternion(Vector3.UP,axis.normalized()))
		_oars[j].rotate_object_local(Vector3.UP,-.87*s)
	for i in _wake.size():
		var f := fposmod(t*1.16+i*.25,1.)
		var r := .17+.64*f
		_wake[i].visible = power>.12
		_wake[i].position = Vector3((.79+.61*f)*(1. if i>=4 else -1.),.008,-.46-1.93*f)
		_wake[i].scale = Vector3(r,.38,r*1.27)

func _choose_cast() -> void:
	# Pick a clear stretch of open water, keeping the float off the islands.
	var score := -INF
	for s:float in SIDES:
		for a:float in [.88,1.29,1.65,2.13,2.74]:
			var dir := Vector3(s*sin(a),0,cos(a))
			var free := 10.
			for d:float in [1.55,2.42,3.33,4.25]:
				var v := position+basis*dir*d
				var p := Vector2(v.x,v.z)
				free = minf(free,26.*(1.-((p-Vector2(10.7,-54))/Vector2(32.,26.)).length()))
				for island in [Vector3(0,-53,3.4),Vector3(24,-60,4.5),Vector3(16,-43,2.7)]:
					free = minf(free,p.distance_to(Vector2(island.x,island.y))-island.z)
			var quality := minf(1.2,free)-.14*a
			if quality > score:
				score = quality
				_cast_side = s
				_cast = dir*4.25

func _fish(t:float,progress:float) -> void:
	var bite := progress >= 1.
	var twitch := sin(t*15.) if bite else sin(t*3.2)*.16
	var grip := to_local(_hands[int(_cast_side>0)].global_position) if _hands.size()==2 else Vector3(.32*_cast_side,.802,.241)
	var dir := _cast.normalized()
	var previous := grip-dir*.16-Vector3.UP*.096
	for j in 9:
		var u := (j+1.)/9.
		var next := grip+dir*(u*2.-.16)+Vector3.UP*(1.52*u-(.53+.096*twitch+(.195 if bite else 0.))*u*u)
		_span(_rod[j],previous,next,.052-.0048*j)
		if j==0:
			_reel.position = next-Vector3.UP*.084
		previous = next
	_float.position = _cast+Vector3.UP*(.067-.083*twitch-(.052 if bite else 0.))
	_float.rotation.z = .24*twitch
	var tip := previous
	for j in 9:
		var u := (j+1.)/9.
		var next := tip.lerp(_float.position+Vector3.UP*.188,u)-Vector3.UP*(.169-.11*float(bite))*sin(PI*u)
		_span(_cord[j],previous,next,.011)
		previous = next
	for j in 3:
		var u := fposmod(t*(1.44 if bite else .46)+j/3.,1.)
		_rings[j].position = _cast+Vector3.UP*.009
		_rings[j].scale = Vector3(.21+u,.54,.21+u)

func advance(t:float,dt:float,mode:String,speed:float,phase:float,fishing:float) -> void:
	_skate.visible = mode=="skate"
	_board.visible = mode=="board"
	_ski.visible = mode=="ski"
	_boat.visible = mode=="boat"
	_tackle.visible = fishing>=0.
	var power := smoothstep(.0,2.8,speed)
	if _board.visible:
		_turn = fposmod(_turn+speed*dt/.074,TAU)
		for wheel in _wheels:
			wheel.rotation.x = _turn
	elif _skate.visible or _ski.visible:
		_gear(mode,phase,power)
	if _tackle.visible and not _fishing:
		_choose_cast()
	_fishing = _tackle.visible
	if _boat.visible:
		_row(t,phase,0. if _fishing else power)
	if _fishing:
		_fish(t,fishing)
