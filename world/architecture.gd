extends Node3D

# Unit geometry and one instance buffer per primitive and finish, per address.
const OAK := 0x79412C
const DARK := 0x493031
const HONEY := 0xBD7442
const CREAM := 0xFFF1D1
const GOLD := 0xF6B446
const LEAF := 0x5A934D
const RED := 0xCB453B
const TEAL := 0x36807B
const ROSE := 0xF68998
const BLUE := 0x476C9E
const GLASS := -1
const SNOW := -2
const SIDES := [-1.0, 1.0]
const TILE := [0x336B86,0xA34C38,0x237775,0xB45372,0x447257,0x594570,0x4f6a52,0x8a5a3c,0x3f6f8f]
const BOOKS := [TEAL, RED, GOLD, BLUE, HONEY, CREAM, ROSE]
const EAVES := [3.73,3.81,4.41,3.58,4.13,4.30,3.6,3.92,3.68]
const RISE := [2.21,1.61,1.14,2.00,1.36,2.71,1.8,1.9,1.72]

var _forms: Array[Mesh] = []
var _glow := StandardMaterial3D.new()
var _snow: Array[MultiMeshInstance3D] = []
var _batches: Dictionary = {}
var _frame := Transform3D.IDENTITY
var _winter := false

func _init() -> void:
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo = true
	wood.vertex_color_is_srgb = true
	wood.roughness = 0.85
	_glow.emission_enabled = true
	_glow.emission = Color("ffbd61")
	var block := BoxMesh.new()
	block.size = Vector3.ONE
	var oval := SphereMesh.new()
	oval.radial_segments = 12
	oval.rings = 6
	var pipe := CylinderMesh.new()
	pipe.radial_segments = 16
	pipe.height = 1
	var peak := CylinderMesh.new()
	peak.top_radius = 0.012
	peak.radial_segments = 10
	peak.height = 1
	_forms.assign([block, oval, pipe, peak])
	for shape in _forms:
		shape.material = wood
	change(false, "spring")

func _add(form: int, hex: int, center: Vector3, size: Vector3, angles := Vector3.ZERO) -> void:
	var key := form + (4 if hex == GLASS else (8 if hex == SNOW else 0))
	if not _batches.has(key):
		_batches[key] = []
	var rgb := Color.hex((hex << 8) | 255) if hex >= 0 else Color("f3faff")
	var basis_local := Basis.from_euler(angles) * Basis.from_scale(size)
	_batches[key].append([_frame * Transform3D(basis_local,center),rgb])

func _box(c:int,x:float,y:float,z:float,w:float,h:float,d:float,rz:=0.0,rx:=0.0) -> void:
	_add(0,c,Vector3(x,y,z),Vector3(w,h,d),Vector3(rx,0,rz))

func _oval(c:int,x:float,y:float,z:float,w:float,h:float,d:float,rz:=0.0) -> void:
	_add(1,c,Vector3(x,y,z),Vector3(w,h,d)*2,Vector3(0,0,rz))

func _round(c:int,x:float,y:float,z:float,r:float,h:float,rx:=0.0) -> void:
	_add(2,c,Vector3(x,y,z),Vector3(r*2,h,r*2),Vector3(rx,0,0))

func _finish(parent:Node3D) -> void:
	for key: int in _batches:
		var pieces: Array = _batches[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = _forms[key%4]
		batch.instance_count = pieces.size()
		for i in pieces.size():
			batch.set_instance_transform(i,pieces[i][0])
			batch.set_instance_color(i,pieces[i][1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		if key >= 8:
			_snow.append(node)
			node.visible = _winter
		elif key >= 4:
			node.material_override = _glow
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	_batches.clear()
	_frame = Transform3D.IDENTITY

func change(night:bool,season:String) -> void:
	_winter = season == "winter"
	_glow.albedo_color = Color("ffcc92" if night else "87b8ca")
	_glow.emission_energy_multiplier = 1.44 if night else 0.047
	for cap in _snow:
		if is_instance_valid(cap):
			cap.visible = _winter

func _flower(x:float,y:float,z:float,r:float,c:int) -> void:
	for j in 5:
		var a := TAU*j/5
		_oval(c,x+sin(a)*r*0.61,y+cos(a)*r*0.61,z,r*0.51,r*0.51,r*0.415)
	_oval(GOLD,x,y,z+r*0.365,r*0.48,r*0.48,r*0.29)

func _window(x:float,y:float,z:float,w:float,h:float,c:int) -> void:
	_box(c,x,y,z,w+0.18,h+0.19,0.13)
	_box(GLASS,x,y,z+0.08,w,h,0.046)
	for j in [-1,0,1]:
		_box(CREAM,x+w*j*0.48,y,z+0.129,0.066,h,0.052)
	_box(CREAM,x,y+h*0.1,z+0.13,w,0.068,0.06)
	_box(c,x,y-h*0.5-0.069,z+0.116,w+0.28,0.126,0.31)

func _clock(x:float,y:float,z:float,r:float,c:int) -> void:
	_round(DARK,x,y,z,r*1.12,0.117,PI/2)
	_round(c,x,y,z+0.068,r,0.056,PI/2)
	for j in 12:
		var a := j*PI/6
		_box(OAK,x+sin(a)*r*0.83,y+cos(a)*r*0.83,z+0.113,0.037,r*0.17,0.035,-a)
	_box(DARK,x-r*0.18,y+r*0.2,z+0.139,0.045,0.55*r,0.03,0.72)
	_box(DARK,x+r*0.29,y+r*0.17,z+0.145,0.045,0.69*r,0.033,-1.04)
	_oval(GOLD,x,y,z+0.165,0.048,0.048,0.023)

func _envelope(x:float,y:float,z:float,w:float) -> void:
	_box(CREAM,x,y,z,w,w*0.63,0.062)
	for s in SIDES:
		_box(HONEY,x+s*w*0.226,y+w*0.132,z+0.04,w*0.55,0.023,0.019,0.59*s)
	_oval(RED,x,y-0.031,z+0.044,w*0.076,w*0.076,0.021)

func _moon(x:float,y:float,z:float,r:float) -> void:
	for j in range(1,15):
		var a := -0.31*PI+j*1.66*PI/15.0
		var w := 0.5*r*sqrt(sin(PI*j/15.0))+0.032
		_oval(GOLD,x-0.72*r*sin(a),y+0.72*r*cos(a),z,w,w,0.1)

func _awning(x:float,y:float,z:float,w:float,d:float,c:int,stripes:=false) -> void:
	var count := 9 if stripes else 1
	for j in count:
		var u := x+((j+0.5)/count-0.5)*w
		var fabric := CREAM if j%2 else c
		_box(fabric,u,y,z,w/count,0.11,d,0,0.26)
		if stripes:
			_oval(fabric,u,y-0.13*d,z+0.47*d,w/count/2,0.134,0.093)
	_box(SNOW,x,y+0.097,z,w+0.025,0.095,d,0,0.26)

