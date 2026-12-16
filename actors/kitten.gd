extends Node3D

# World position and heading belong to the companion controller. This rig
# faces local +Z. Its paws, spine, neck and tail have independent pivots.
const MILK := 0xfff5df
const HONEY := 0xef8d38
const COCOA := 0x372d38
const BROWN := 0x532629
const SIZE := 0.65
const SIDES := [-1.0, 1.0]
const LINKS := 28
var _rig := Node3D.new()
var _body: MeshInstance3D
var _head := Node3D.new()
var _collar := Node3D.new()
var _heart := Node3D.new()
var _neck: MeshInstance3D
var _tongue: MeshInstance3D
var _tail := MultiMesh.new()
var _eyes: Array[Node3D] = []
var _ears: Array[Node3D] = []
var _upper: Array[Node3D] = []
var _lower: Array[Node3D] = []
var _paws: Array[Node3D] = []
var _paint: Dictionary = {}
var _orb := SphereMesh.new()
var _phase := 0.0
var _walk := 0.0
var _run := 0.0
var _sit := 0.0
var _sniff := 0.0
var _groom := 0.0
var _watch := 0.0
var _look := 0.0

func _enter_tree() -> void:
	add_to_group("actor")

func _color(c:int) -> Color:
	return Color.hex((c << 8) | 255)

func _material(c:int) -> StandardMaterial3D:
	if _paint.has(c):
		return _paint[c]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _color(c)
	mat.roughness = 0.86
	if c in [0xffffff,0xffeac8,0xff4972]:
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.54
	_paint[c] = mat
	return mat

func _new_mesh(p:Node3D, geometry:Mesh, paint:Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh=geometry
	m.material_override=paint
	p.add_child(m)
	return m

func _ball(p:Node3D,c:int,x:float,y:float,z:float,w:float,h:float,d:float) -> MeshInstance3D:
	var m := _new_mesh(p,_orb,_material(c))
	m.position=Vector3(x,y,z)
	m.scale=Vector3(w,h,d)
	return m

func _orient(n:Node3D,a:Vector3,b:Vector3,padding:float) -> void:
	var v := b-a
	n.position=(a+b)*0.5
	n.scale.y=v.length()*0.5+padding
	n.quaternion=Quaternion(Vector3.UP,v.normalized())

func _line(p:Node3D,c:int,a:Vector3,b:Vector3,r:float) -> void:
	_orient(_ball(p,c,0,0,0,r,1,r),a,b,r*1.4)

func _fur_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.94
	return m

# The coloured markings are built into the coat, including the forehead
# blaze, tabby stripes and the asymmetrical patches on the haunches.
func _coat(parent:Node3D,face:bool) -> MeshInstance3D:
	var base := SphereMesh.new()
	base.height = 2.0
	base.radius = 1.0
	base.radial_segments = 88 if face else 64
	base.rings = 50 if face else 38
	var arrays := base.get_mesh_arrays()
	var vertices:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors := PackedColorArray()
	colors.resize(vertices.size())
	for n in vertices.size():
		var v := vertices[n]
		var x := v.x
		var y := v.y
		var z := v.z
		var wave := 0.032*sin(17*x+11*y)+0.021*sin(27*y-9*z)+0.022*cos(21*z-7*y)
		var tone := MILK
		var ratio:Vector3
		if face:
			var cheek := 1.0+0.098*exp(-pow((y+0.28)*3.25,2))
			ratio=Vector3(0.297*cheek,0.257,0.249)
			vertices[n]=v*ratio
			var blaze := absf(x-0.045*y)<0.206-0.215*y+0.074*sin(4*y)+wave
			if (not blaze or z<0.24) and y+0.47*absf(x)-0.28*z+wave>0.027:
				tone = HONEY if x<0.091+0.111*z+0.086*y+wave else COCOA
			if z < -0.36 and x < -0.06 and y < 0.22+wave and y > -0.68+wave:
				tone = COCOA
			if x>0.75 and (z+0.095)**2+(y+0.143)**2 < 0.113+wave*0.7:
				tone = HONEY
			if tone==HONEY and z>0.4 and y>0.38 and cos(21*x+5*y)>0.63+0.5*(0.59-y):
				tone = 0xc66833
		else:
			var volume := 1.0-0.11*exp(-pow(z+0.06,2)*10)
			ratio=Vector3(0.22*volume,0.218*volume,0.404)
			vertices[n]=v*ratio+Vector3.UP*0.024*z
			if y > -0.08+0.23*cos(5*z-3*x)+wave:
				tone = COCOA if z < -0.3+0.39*x+wave else HONEY
			if (x+0.84)**2+(z-0.16)**2+(y+0.081)**2 < 0.185+wave:
				tone = COCOA
			if x>0.39 and z < -0.46 and y < 0.26 and y > -0.48+wave:
				tone = HONEY
			if (x-0.66)**2+(z-0.51)**2+(y-0.45)**2 < 0.16+wave:
				tone = COCOA
			if z > 0.71+0.15*y+wave:
				tone = MILK
		normals[n]=(v/ratio).normalized()
		var fiber := 1.0+0.015*sin(65*x+4*y+z)+0.046*y
		colors[n]=_color(tone)*Color(fiber,fiber,fiber,1)
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return _new_mesh(parent,mesh,_fur_material())

func _ear(s:float) -> void:
	var ear := Node3D.new()
	_head.add_child(ear)
	ear.position=Vector3(s*0.173,0.159,-0.018)
	_ears.append(ear)
	# A rounded wedge with a pink inset and a small tuft at the root.
	var cap := CylinderMesh.new()
	cap.radial_segments=16
	cap.bottom_radius=0.149
	cap.top_radius=0.022
	cap.height=0.274
	var shell := _new_mesh(ear,cap,_material(HONEY if s<0 else COCOA))
	shell.position.y=0.042
	shell.scale.z=0.59
	_ball(ear,HONEY if s<0 else COCOA,0,0.179,0,0.022,0.018,0.013)
	var pink := _new_mesh(ear,cap,_material(0xed8f88))
	pink.position = Vector3(0,0.049,0.048)
	pink.scale=Vector3(0.67,0.714,0.27)
	pink.rotation.x=-0.21
	for j in range(-1,2):
		_ball(ear,MILK,j*0.028,0.034,0.086,0.021,0.046-0.009*absf(j),0.013).rotation.z=-j*0.27

func _face() -> void:
	_coat(_head,true)
	for s:float in SIDES:
		_ear(s)
		var eye := Node3D.new()
		_head.add_child(eye)
		eye.position=Vector3(0.116*s,-0.019,0.229)
		eye.rotation.y=0.31*s
		_eyes.append(eye)
		_ball(eye,0x261824,0,0,0,0.053,0.061,0.021)
		_ball(eye,0xb57734,0,-0.006,0.008,0.047,0.052,0.019)
		_ball(eye,0x221925,0,0.005,0.013,0.041,0.048,0.021)
		_ball(eye,0xffffff,-0.014,0.023,0.032,0.014,0.015,0.006)
		_ball(eye,0xffeac8,0.016,-0.019,0.032,0.006,0.006,0.003)
		_ball(_head,0xfff8e9,0.039*s,-0.081,0.236,0.061,0.047,0.031)
		_ball(_head,0xf9a6a2,0.176*s,-0.081,0.202,0.038,0.018,0.009).rotation.y=0.62*s
		for j in range(-1,2):
			_ball(_head,0xb37959,0.063*s,-0.063+0.012*j,0.265-0.006*absf(j),0.004,0.004,0.004)
			var a := Vector3(0.117*s,-0.083+j*0.018,0.225)
			var b := Vector3(0.24*s,-0.075+j*0.041,0.23)
			var c := Vector3(s*(0.353+j*0.022),-0.087+j*0.062,0.209)
			_line(_head,0x805448,a,b,0.0042)
			_line(_head,0x805448,b,c,0.0037)
		var center := Vector3(0,-0.078,0.269)
		var dimple := Vector3(s*0.027,-0.096,0.268)
		_line(_head,BROWN,center,dimple,0.0052)
		_line(_head,BROWN,dimple,Vector3(s*0.049,-0.087,0.267),0.0052)
	_ball(_head,0xcb6661,0,-0.056,0.261,0.029,0.02,0.017)
	_ball(_head,0xffbcae,-0.007,-0.049,0.276,0.011,0.005,0.004)
	_ball(_head,BROWN,0,-0.074,0.267,0.004,0.018,0.004)
	_tongue=_ball(_head,0xff847e,0,-0.113,0.255,0.023,0.038,0.018)

func _limb(s:float,front:bool) -> void:
	var tone := HONEY if s<0 else COCOA
	if front and s>0:
		tone=MILK
	_upper.append(_ball(_rig,tone,0,0,0,0.072 if front else 0.096,1,0.088 if front else 0.132))
	_lower.append(_ball(_rig,MILK,0,0,0,0.058,1,0.062))
	var paw := Node3D.new()
	_rig.add_child(paw)
	_paws.append(paw)
	_ball(paw,MILK,0,0,0,0.07,0.052,0.086)
	for j in range(-1,2):
		_ball(paw,MILK,j*0.036,-0.01,0.051-0.009*j*j,0.031,0.037,0.041)
	_ball(paw,0xe69084,0,-0.045,0.018,0.036,0.009,0.028)

# Keep the articulated pivots. Group only the static subparts, preserving
# emissive catchlights as separate surfaces.
func _batch_small_parts(pivot:Node3D) -> void:
	var items: Array[MeshInstance3D]=[]
	for n in pivot.get_children():
		if not (n is MeshInstance3D) or n==_tongue or n.mesh!=_orb:
			continue
		if n.material_override is StandardMaterial3D and not n.material_override.emission_enabled:
			items.append(n)
	if items.size()<3:
		return
	var set_of_parts := MultiMesh.new()
	set_of_parts.transform_format=MultiMesh.TRANSFORM_3D
	set_of_parts.use_colors=true
	set_of_parts.mesh=_orb
	set_of_parts.instance_count=items.size()
	for j in items.size():
		var piece := items[j]
		set_of_parts.set_instance_transform(j,piece.transform)
		set_of_parts.set_instance_color(j,piece.material_override.albedo_color)
		piece.free()
	var surface := MultiMeshInstance3D.new()
	surface.multimesh=set_of_parts
	surface.material_override=_fur_material()
	pivot.add_child(surface)

func _ready() -> void:
	_orb.height=2
	_orb.radius=1
	_orb.radial_segments=14
	_orb.rings=9
	add_child(_rig)
	_rig.scale=Vector3.ONE*SIZE
	_body=_coat(_rig,false)
	_rig.add_child(_head)
	_face()
	_neck=_ball(_rig,MILK,0,0,0,0.171,0.163,0.161)
	_rig.add_child(_collar)
	var band := TorusMesh.new()
	band.inner_radius=0.153
	band.outer_radius=0.205
	band.ring_segments=10
	band.rings=24
	_new_mesh(_collar,band,_material(0x138a86))
	_ball(_collar,0xffb01b,0,-0.049,0.192,0.052,0.052,0.052)
	_ball(_collar,BROWN,0,-0.066,0.241,0.01,0.011,0.01)
	_ball(_collar,0xfff1aa,-0.015,-0.027,0.237,0.012,0.012,0.012)
	for s in SIDES:
		_limb(s,false)
		_limb(s,true)
	for pivot in [_head,_collar]+_eyes+_ears+_paws:
		_batch_small_parts(pivot)
	_tail.transform_format=MultiMesh.TRANSFORM_3D
	_tail.use_colors=true
	_tail.mesh=_orb
	_tail.instance_count=LINKS
	for i in LINKS:
		var color := MILK
		if i<6 or (i>=16 and i<23):
			color=COCOA
		elif i<16:
			color=HONEY
		_tail.set_instance_color(i,_color(color))
	var plume := MultiMeshInstance3D.new()
	plume.multimesh=_tail
	plume.material_override=_fur_material()
	_rig.add_child(plume)
	_rig.add_child(_heart)
	for s in SIDES:
		_ball(_heart,0xff4972,0.042*s,0,0,0.057,0.102,0.034).rotation.z=-0.65*s
	_heart.visible=false
	pose(0,0,0,"follow",0,global_position)

func _curl_tail(t:float,pace:float,rub:float,center:Vector3) -> void:
	# Chain links keep their length when the tip curls around the haunch.
	for i in LINKS:
		var u := float(i)/LINKS
		var bend := -1.14+1.43*sin(PI*u*0.92)+0.76*u+0.17*sin(t*2-u*4)+rub*0.13
		var side := 0.47*sin(2.23*t-u*2.4)+0.22*sin(t*3.54-u*4.8)+0.33*pace
		var direction := Vector3(side,cos(bend)-_run*0.91,sin(bend)-_run*0.95)
		direction = direction.lerp(Vector3(sin(4.52*u),-0.39+0.35*u,-cos(4.52*u)),_sit)
		center+=direction.normalized()*(0.83/LINKS)
		center.y=maxf(0.069,center.y)
		var r := (0.044+0.021*sin(PI*u*0.83))*(1-0.27*smoothstep(0.87,1.0,u))
		_tail.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*r),center))

func _stride(n:int,y:float,z:float,hang:float) -> void:
	var front := n%2==1
	var side := -1.0 if n<2 else 1.0
	var fore := 1.0 if front else -1.0
	var stance := 0.61-0.3*_run
	var cycle := _phase
	if side<0:
		cycle+=0.5-0.37*_run
	if front:
		cycle+=0.42+0.04*_run
	cycle=fposmod(cycle,1.0)
	var lift := clampf((cycle-stance)/(1.0-stance),0.0,1.0)
	var swing := 1-2*cycle/stance if cycle<stance else -cos(lift*PI)
	var rise := pow(sin(lift*PI),2)*_walk
	var groom := _groom if n==3 else 0.0
	var hip := Vector3(side*(0.113+(0.0 if front else 0.02*_sit)),y,z)
	var ankle := Vector3(
		side*(0.111+(0.0 if front else 0.052*_sit))-0.04*groom,
		0.054+(0.115+0.061*_run)*rise+0.242*groom+hang,
		fore*0.21+_walk*(0.176+0.129*_run)*swing+(-0.041 if front else 0.154)*_sit+0.238*groom
	)
	var knee := hip.lerp(ankle,0.47)
	knee.z+=-fore*(0.049+0.061*rise)+(0.0 if front else 0.079*_sit)
	knee.x+=0.018*side
	_paws[n].position=ankle
	_paws[n].rotation.x=0.28*rise-1.16*groom
	_orient(_upper[n],hip,knee,0.057 if front else 0.088)
	_orient(_lower[n],knee,ankle,0.046)

func pose(t:float,dt:float,speed:float,mood:String,pet:float,hero:Vector3) -> void:
	var rest := mood in ["boat","sit","groom"]
	var rub := sin(PI*clampf(pet/1.3,0.0,1.0))
	var ease := 1-exp(-dt*8)
	_walk=lerpf(_walk,smoothstep(0.01,0.61,speed),1-exp(-dt*16))
	_run=lerpf(_run,smoothstep(1.65,4.2,speed),ease)
	_sit=lerpf(_sit,1-_walk if rest else 0.0,ease)
	_sniff=lerpf(_sniff,1-rub if mood=="sniff" else 0.0,ease)
	_groom=lerpf(_groom,_sit*(1-rub) if mood=="groom" else 0.0,ease)
	_watch=lerpf(_watch,1-_walk if mood in ["watch","sit"] or pet>0 else 0.0,ease)
	var relative := to_local(hero)
	var yaw := clampf(atan2(relative.x,relative.z),-1,1)
	var focus := _watch*yaw+0.26*_groom+0.29*_sniff*sin(t*5)
	focus+=(0.19*sin(1.65*t)+0.09*cos(t*3.15))*(1-_walk)*(1-_watch)
	_look=lerpf(_look,focus,ease)
	# Foot contact phase is distance-driven, including the trot to gallop blend.
	var stride := SIZE*2*(0.176+0.129*_run)/(0.61-0.30*_run)
	_phase=fposmod(_phase+minf(4.85,speed/stride)*dt,1.0)
	var a := TAU*_phase
	var breath := 0.006*sin(3.27*t)
	var pace := _walk*sin(a)
	var hang := _run*0.059*maxf(0,cos(a*2+0.79))
	var y := 0.348-0.028*_sit-0.034*_sniff+breath+hang+0.013*_walk*sin(a*2)
	var tilt := -0.534*_sit+0.217*_sniff+0.043*pace+0.092*_run*cos(a)
	_body.position=Vector3(0.012*pace,y,-0.012-0.045*_sit)
	_body.rotation=Vector3(tilt,0.05*pace,0.049*pace)
	_body.scale=Vector3(1,1+breath,1+0.061*_run*sin(a))
	var shoulder := y-0.214*sin(tilt)
	var hip := y+0.214*sin(tilt)
	var lick := _groom*(0.5+0.5*sin(9*t))
	var h := shoulder+0.228-0.128*_sniff-0.047*_run-0.086*_groom-0.033*lick+0.041*rub+0.023*_watch
	_head.position=Vector3(0.016*pace+0.026*_look,h,0.266-0.09*_sit+0.125*_sniff+0.079*_run)
	_head.rotation=Vector3(
		-0.129-0.35*_watch+0.98*_sniff+0.071*_sniff*sin(10*t)+0.51*_groom+0.16*lick-0.22*rub+0.024*pace,
		_look,0.051*sin(1.92*t)+0.158*rub-0.1*_groom-0.12*_watch*sin(2*t))
	_neck.position=Vector3(0,shoulder+0.049-0.06*_sniff,_head.position.z-0.066)
	_collar.position=_neck.position+Vector3(0,-0.063*(1-_sniff),0.039-0.118*_sniff-0.051*_groom)
	_collar.rotation=Vector3(0.12+0.72*_sniff-0.16*_groom,0.034*pace,0.05*sin(t*2)+0.09*pace)
	var blink := pow(maxf(0,cos(1.43*t+0.74*sin(2*t)+2)),124)
	for j in 2:
		_eyes[j].scale.y=1-0.928*maxf(rub,maxf(0.84*lick,blink))
		var twitch := pow(maxf(0,cos(3.1*t+2*j+0.63*sin(t))),22)
		var sign_x := -1.0 if j==0 else 1.0
		_ears[j].rotation=Vector3(0.04+0.21*_run-0.14*_sniff,0.22*sign_x,-sign_x*(0.39+0.24*twitch+0.19*rub))
	_tongue.visible=lick>0.08 or rub>0.5
	_tongue.scale.y=maxf(0.002,0.031*lick+0.017*rub)
	_curl_tail(t,pace,rub,Vector3(0,y+0.046+0.228*sin(tilt),-0.331+0.029*_sit))
	for j in 4:
		var front := j%2==1
		_stride(j,shoulder if front else hip,0.177-0.063*_sit if front else -0.198,hang)
	_heart.visible=pet>0
	if _heart.visible:
		_heart.scale=Vector3.ONE*maxf(rub*1.54,0.001)
		_heart.position=Vector3(0,h+0.98-0.38*pet,_head.position.z)
		var camera := get_viewport().get_camera_3d()
		if camera:
			_heart.quaternion=_rig.global_basis.get_rotation_quaternion().inverse()*camera.global_basis.get_rotation_quaternion()
