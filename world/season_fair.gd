extends Node3D

# 路中央是地面花纹，彩旗和灯笼只挂在后方和两翼。所有季节共用同一组网格。
const THEMES := {
	"spring":[0xff95a7,0xf8c157,0x60ae78,0xfff2c8,0xfe875c],
	"summer":[0x37a9ac,0xf47969,0x35647c,0xffe39b,0xffb04d],
	"autumn":[0xd05337,0xec993c,0x795a40,0xffda86,0xe47539],
	"winter":[0x86d4df,0xed697a,0x537ca7,0xfff5d3,0xffb559]
}
const SIDES := [-1.,1.]
const WOOD := 5
const GOLD := 6
const ROPE := 7
const LEAF := 8
const LAMP := 9
var _theme := ""
var _night := false
var _materials:Array[StandardMaterial3D]=[]
var _meshes:Array[Mesh]=[]
var _flags:Array[Node3D]=[]
var _lanterns:Array[Node3D]=[]
var _lights:Array[OmniLight3D]=[]
var _flowers:Array[Node3D]=[]

func _ready() -> void:
	visible=false

func _build() -> void:
	for color:int in [0,0,0,0,0,0x884f33,0xe8ac53,0x4e3834,0x4f8851,0xffdf88]:
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color.hex((color<<8)|255)
		mat.roughness=.82
		_materials.append(mat)
	_materials[LAMP].emission_enabled=true
	var pipe:=CylinderMesh.new()
	pipe.radial_segments=10
	pipe.height=1.
	var ball:=SphereMesh.new()
	ball.radial_segments=10
	ball.rings=5
	var circle:=TorusMesh.new()
	circle.inner_radius=.476
	circle.outer_radius=.5
	circle.rings=48
	circle.ring_segments=6
	var cloth:=PrismMesh.new()
	cloth.size=Vector3.ONE
	_meshes.assign([pipe,ball,circle,cloth,BoxMesh.new()])
	_emblem()
	for side:float in SIDES:
		_post(side*2.32,-3.03)
		_post(side*3.78,-.28)
		_string(Vector3(side*2.32,3.78,-3.03),Vector3(side*3.78,3.78,-.28),6)
		for j in 3:
			var x:=side*(.69+.55*j)
			_flower(Vector3(x,0,-sqrt(13.8-x*x)),j)
	_string(Vector3(-2.32,3.78,-3.03),Vector3(2.32,3.78,-3.03),10)

func _part(parent:Node3D, shape:int, slot:int, pos:Vector3, size:Vector3) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.mesh=_meshes[shape]
	piece.material_override=_materials[slot]
	piece.scale=size
	piece.position=pos
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

func _emblem() -> void:
	# 贴着地面，保留原有路面纹理。
	_part(self,2,3,Vector3(0,.024,0),Vector3(2.37,.25,2.37))
	_part(self,2,2,Vector3(0,.023,0),Vector3(2.20,.30,2.20))
	_part(self,1,1,Vector3(0,.025,0),Vector3(.42,.016,.42))
	for i in 8:
		var a:=TAU*i/8.
		var ray:=Vector3(sin(a),0,cos(a))
		_part(self,1,i%2,ray*.57+Vector3.UP*.025,Vector3(.26,.015,.67)).rotation.y=a
		_part(self,4,3,ray*1.31+Vector3.UP*.022,Vector3(.115,.013,.115)).rotation.y=a+PI*.25

func _post(x:float,z:float) -> void:
	_part(self,0,WOOD,Vector3(x,1.95,z),Vector3(.11,3.9,.11))
	for h:float in [.11,.28,3.64,3.87]:
		_part(self,0,GOLD,Vector3(x,h,z),Vector3(.17,.082,.17))
	_part(self,1,0,Vector3(x,3.98,z),Vector3(.21,.20,.21))

func _point(a:Vector3,b:Vector3,f:float) -> Vector3:
	return a.lerp(b,f)-Vector3.UP*(1.28*f*(1.-f))

func _string(a:Vector3,b:Vector3,n:int) -> void:
	var start:=a
	for i in n:
		var end:=_point(a,b,float(i+1)/n)
		var d:=end-start
		var segment:=_part(self,0,ROPE,(start+end)*.5,Vector3(.022,d.length()+.007,.022))
		segment.quaternion=Quaternion(Vector3.UP,d.normalized())
		start=end
		if i==n-1:continue
		var hook:=Node3D.new()
		hook.position=end
		hook.rotation.y=-atan2(d.z,d.x)
		add_child(hook)
		if i%2==0:
			_flags.append(hook)
			var slot:=_flags.size()%3
			_part(hook,3,slot,Vector3(0,-.19,0),Vector3(.355,.38,.018)).rotation.z=PI
			_part(hook,4,3,Vector3(0,-.068,0),Vector3(.286,.041,.027))
			_part(hook,1,3,Vector3(0,-.179,0),Vector3(.072,.072,.026))
		else:
			_lantern(hook,i==1)

func _lantern(hook:Node3D,lit:bool) -> void:
	_lanterns.append(hook)
	_part(hook,0,ROPE,Vector3(0,-.071,0),Vector3(.017,.142,.017))
	_part(hook,1,LAMP,Vector3(0,-.297,0),Vector3(.33,.39,.33))
	for y:float in [-.126,-.467]:
		_part(hook,0,WOOD,Vector3(0,y,0),Vector3(.192,.061,.192))
	for j in 3:
		var r:=.324 if j==1 else .287
		_part(hook,2,4,Vector3(0,-.201-.096*j,0),Vector3(r,.46,r))
	_part(hook,0,1,Vector3(0,-.556,0),Vector3(.043,.132,.043))
	if lit:
		var light:=OmniLight3D.new()
		light.position=Vector3(0,-.43,0)
		light.omni_range=5.8
		light.light_color=Color("ffbc68")
		hook.add_child(light)
		_lights.append(light)

func _flower(at:Vector3,j:int) -> void:
	var plant:=Node3D.new()
	plant.position=at
	add_child(plant)
	_flowers.append(plant)
	var top:=.43+.12*(j%2)
	_part(plant,0,LEAF,Vector3(0,top*.5,0),Vector3(.032,top,.032))
	for s:float in SIDES:
		_part(plant,1,LEAF,Vector3(s*.093,.21,0),Vector3(.228,.082,.089)).rotation.z=s*.48
	for k in 5:
		var a:=TAU*k/5.
		_part(plant,1,j%2,Vector3(.115*sin(a),top+.115*cos(a),0),Vector3(.144,.223,.069)).rotation.z=-a
	_part(plant,1,3,Vector3(0,top,.025),Vector3(.158,.158,.126))

func sync(site:Vector2,theme:String,night:bool) -> void:
	position=Vector3(site.x,0,site.y)
	visible=THEMES.has(theme)
	if not visible:return
	if _theme==theme and _night==night:return
	if _meshes.is_empty():_build()
	_theme=theme
	_night=night
	var colors:Array=THEMES[theme]
	for i in colors.size():
		_materials[i].albedo_color=Color.hex((int(colors[i])<<8)|255)
	_materials[LAMP].albedo_color=_materials[3].albedo_color
	_materials[LAMP].emission=_materials[3].albedo_color
	_materials[LAMP].emission_energy_multiplier=1.46 if night else .035
	for light in _lights:
		light.visible=night
		light.light_energy=2.6 if night else 0.

func advance(time:float) -> void:
	if not visible:return
	for i in _flags.size():
		_flags[i].rotation.x=.18+.17*sin(2.54*time+.63*i)
	for i in _flowers.size():
		_flowers[i].rotation.z=.105*sin(1.84*time+.86*i)
	for i in _lanterns.size():
		_lanterns[i].rotation.z=.075*sin(1.45*time+.81*i)
	if _night:
		for i in _lights.size():
			_lights[i].light_energy=2.6+.14*sin(time*2.1+i)
