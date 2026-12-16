extends Camera3D

# +Z is the open side of the rooms. Keep the player's preferred bearing
# separate from temporary conversation or fishing shots.
const LOW := .137
const HIGH := .935
const DEFAULT_RANGE := 9.1
var yaw:float = 0.
const ROOM_YAW := 1.05
var _room_yaw := 0.
var _room_pitch := .74
var _angle := LOW
var _range := DEFAULT_RANGE
var _inside := false
var _ready_shot := false
var _aim := Vector3.ZERO
var _bearing := 0.
var _elevation := LOW
var _arm := DEFAULT_RANGE
var _subject := 0
var _side := 1.
var _hidden := {}
var _last := Vector3.ZERO
var _lens := ColorRect.new()
var _filter := ShaderMaterial.new()
var _blur := ColorRect.new()
var _blur_mat := ShaderMaterial.new()
var _blur_now := 0.

func _ready() -> void:
	near = .055
	far = 320.
	fov = 39.
	keep_aspect = Camera3D.KEEP_HEIGHT
	current = true
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_lens)
	_lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter.shader = preload("res://world/shaders/long_lens.gdshader")
	_lens.material = _filter
	_lens.hide()
	_blur_mat.shader = preload("res://world/shaders/speed_blur.gdshader")
	_blur.material = _blur_mat
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_blur)
	_blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blur.hide()

## 高速动态模糊强度 0..1（由 town 按速度和设置项给出），平滑过渡。
func speed_blur(target:float,dt:float) -> void:
	_blur_now = lerpf(_blur_now,clampf(target,0.,1.),1.-exp(-dt*5.))
	_blur.visible = _blur_now > .02
	if _blur.visible:
		_blur_mat.set_shader_parameter("strength",_blur_now)

func orbit(delta:Vector2) -> void:
	if _inside:
		# 室内可以转动视角，但只在敞开的一侧（+Z）扇形范围内，避免穿墙。
		_room_yaw = clampf(_room_yaw-.005*delta.x,-ROOM_YAW,ROOM_YAW)
		_room_pitch = clampf(_room_pitch+.004*delta.y,.32,1.12)
		return
	yaw = wrapf(yaw-.006*delta.x,-PI,PI)
	_angle = clampf(_angle+.0045*delta.y,.056,1.24)

func zoom_by(delta:float) -> void:
	_range = clampf(_range+delta,5.05,18.5)

func toggle() -> void:
	_angle = LOW if _angle>.56 else HIGH

## 当前操作方向：室内用室内视角的朝向，室外用玩家设定的朝向。
func view_yaw() -> float:
	return _room_yaw if _inside else yaw

func reset_view() -> void:
	_room_yaw = 0.
	_room_pitch = .74
	yaw = 0.
	_range = DEFAULT_RANGE
	_angle = LOW
	_subject = 0

func _offset(bearing:float,elevation:float) -> Vector3:
	return Vector3(sin(bearing)*cos(elevation),sin(elevation),cos(bearing)*cos(elevation))

func _bounds(id:int,slack:float) -> AABB:
	var size := Vector3(4.29,8.75,3.74)
	if id>=60:
		size = Vector3(3.63,6.47,2.98)
	match id:
		0: size = Vector3(3.5,11.78,3.54)
		25: size = Vector3(4.37,8.7,3.88)
		50: size = Vector3(4.51,4.85,2.68)
		66: size = Vector3(1.55,2.9,.69)
	return AABB(Vector3(-size.x,0,-size.z),Vector3(2.*size.x,size.y,2.*size.z)).grow(slack)

func _blocked(id:int,house:Node3D,eye:Vector3,subject:Vector3,slack:float) -> bool:
	var centre := house.global_position
	if centre.distance_squared_to(subject)>pow(eye.distance_to(subject)+8.,2):
		return false
	var box := _bounds(id,slack)
	var a := house.to_local(eye)
	var b := house.to_local(subject)
	# At a doorway, the target may touch the eaves. Only hide a building
	# when the sight line crosses it in front of the person.
	b = b.move_toward(a,.43)
	return box.has_point(a) or box.intersects_segment(a,b)!=null

func _penalty(eye:Vector3,a:Vector3,b:Vector3,buildings:Dictionary) -> int:
	var cost := 0
	for id in buildings:
		var house:Node3D = buildings[id]
		if int(id)==3 or not is_instance_valid(house):
			continue
		if _blocked(id,house,eye,a,.045) or _blocked(id,house,eye,b,.045):
			cost += 1
	return cost

func _frame_pair(start:Vector3,end:Vector3,buildings:Dictionary) -> void:
	# Choose one side once, so tiny movements never flip the shot.
	var line := end-start
	var side := atan2(line.x,line.z)+PI*.5
	var mid := start.lerp(end,.5)
	var best := INF
	for sign_x:float in [-1.,1.]:
		var candidate := side if sign_x>0 else side-PI
		var eye := mid+_offset(candidate,.24)*6.4
		var score := absf(angle_difference(_bearing,candidate))+2.1*_penalty(eye,start,end,buildings)
		if score<best:
			best = score
			_side = sign_x

func _restore() -> void:
	for house in _hidden:
		if is_instance_valid(house):
			house.visible = true
	_hidden.clear()

func _occlusion(dt:float,hero:Vector3,partner:Vector3,duo:bool,buildings:Dictionary) -> void:
	for id in buildings:
		if int(id)==3:
			continue
		var house:Node3D = buildings[id]
		if not is_instance_valid(house):
			continue
		var cut := _hidden.has(house)
		if not cut and not house.visible:
			continue
		var slack := .22 if cut else .025
		var blocked := _blocked(id,house,global_position,hero,slack)
		if not blocked and duo:
			blocked = _blocked(id,house,global_position,partner,slack)
		if blocked:
			_hidden[house] = .145
			house.visible = false
		elif cut:
			_hidden[house] -= dt
			if _hidden[house]<=0.:
				_hidden.erase(house)
				house.visible = true

func advance(dt:float,hero:Node3D,partner:Node3D,inside:bool,buildings:Dictionary) -> void:
	if not is_instance_valid(hero):
		return
	var foot := hero.global_position
	var a := foot+Vector3.UP*1.16
	var snap := not _ready_shot or inside!=_inside or foot.distance_squared_to(_last)>49.
	if inside and not _inside:
		_room_yaw = 0.
		_room_pitch = .74
	_last = foot
	_ready_shot = true
	_inside = inside
	if snap:
		_restore()
		_subject = 0
	var rect := get_viewport().get_visible_rect().size
	var aspect := clampf(rect.x/maxf(rect.y,1.),.48,2.5)
	var duo := is_instance_valid(partner) and partner!=hero
	var b := partner.global_position+Vector3.UP*1.14 if duo else a
	var spread := Vector2(b.x-a.x,b.z-a.z).length()
	var target := a
	var bearing := yaw
	var pitch := _angle
	var distance := _range*(1.+.42*smoothstep(.35,1.1,pitch))
	var lens := 39.+maxf(0.,1.-aspect)*12.
	if inside:
		target = Vector3(foot.x*.29,.97+foot.y*.8,foot.z*.29)
		bearing = _room_yaw
		pitch = _room_pitch
		lens = 54.
		distance = clampf(11.1+(_range-DEFAULT_RANGE)*.46,9.5,15.)
		distance *= maxf(1.,1.03/aspect)
	elif not duo:
		# 旧版透视：低机位时广角（横屏 35°→55°），瞄点抬到胸口以上，
		# 近处草地拉开、远山压低，纵深感来自广角而不是长焦。
		pitch = _angle+.052*(smoothstep(15.,42.,_range)-.51)
		var low := 1.-smoothstep(.29,.91,pitch)
		lens = (41.+low*24.) if aspect<.9 else (35.+low*20.)
		target.y = foot.y+.63+low*(.73+.66*smoothstep(6.,11.7,_range))
		# Retain the horizon at low angles and leave space ahead on the path.
		target -= Vector3(sin(yaw),0,cos(yaw))*smoothstep(.12,.86,pitch)*.51
	if duo:
		var id := partner.get_instance_id()
		if _subject!=id and not inside:
			_frame_pair(a,b,buildings)
		_subject = id
		var fishing := spread>3.4 and not inside
		var centre := a.lerp(b,.49)
		# Moving the optical axis down keeps both faces above the dialogue.
		target = centre-Vector3.UP*(.34 if fishing else .42)
		if inside:
			target.x = clampf(target.x,-3.69,3.69)
			pitch = .52
			lens = 47.
			distance = maxf(6.35,5.5+.82*spread)
		else:
			var line := b-a
			bearing = atan2(line.x,line.z)+_side*PI*.5 if spread>.24 else _bearing
			pitch = .474 if fishing else .226
			lens = 39. if fishing else 36.
			distance = maxf(6.48,4.64+.69*spread)
		distance = maxf(distance,(spread*.5+.93)/(aspect*tan(deg_to_rad(lens)*.5)*.82))
	else:
		_subject = 0
	var rate := 5.35 if duo else 7.2
	var k := 1. if snap else 1.-exp(-rate*dt)
	var follow := k if duo else (1. if snap else 1.-exp(-13.8*dt))
	_aim = _aim.lerp(target,follow)
	_bearing = lerp_angle(_bearing,bearing,k)
	_elevation = lerpf(_elevation,pitch,k)
	_arm = lerpf(_arm,distance,k)
	fov = lerpf(fov,lens,k)
	var eye := _aim+_offset(_bearing,_elevation)*_arm
	if inside:
		eye.x = clampf(eye.x,-4.28,4.28)
		eye.z = maxf(eye.z,4.82)
		eye.y = maxf(eye.y,foot.y+3.3)
	global_position = eye
	look_at(_aim,Vector3.UP)
	var amount := smoothstep(12.1,17.4,_arm)
	_lens.visible = not inside and not duo and amount > .001
	if _lens.visible:
		_filter.set_shader_parameter("strength",amount)
	if not inside:
		_occlusion(dt,a,b,duo,buildings)
