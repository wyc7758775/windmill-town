extends Node3D
# Motion is solved in local metres. A planted foot follows the ground
# backwards at the same speed as the pelvis moves forward.
const Forms = preload("res://actors/folk.gd")
const Rig = preload("res://actors/rig.gd")
const RIG_PATH := "res://assets/rigs/orange.glb"
var rig
var use_rig := false
const SKIN := 0xffcaa3
var phase := 0.0
var feet: Array[Node3D] = []
var hands: Array[Node3D] = []
var shoulders: Array[Node3D] = []
var forearms: Array[Node3D] = []
var thighs: Array[Node3D] = []
var knees: Array[Node3D] = []
var eyes: Array[Node3D] = []
var sleeves: Array[MeshInstance3D] = []
var body: Node3D
var spine: Node3D
var neck: Node3D
var head: Node3D
var cap: Node3D
var skirt: Node3D
var winter: Node3D
var scarf: Node3D
var vest: Node3D
var weight := 0.0
var sprint := 0.0
var idle := 0.0
var greeting := 0.0
var carry := 0.0
var lean := 0.0
var old_yaw := 0.0
var gaze := 0.0
var speed_before := 0.0
var start_lean := 0.0
var ankle_locks := [Vector3.ZERO,Vector3.ZERO]
var locked := [false,false]
var cloth := StandardMaterial3D.new()
var tumble := -1.0
## 由 town 设置：Shift 加速中（溜冰时切换为摆臂冲刺动作）
var boost := false
var skate_w := 0.0
var skate_sprint := 0.0
## 溜冰装：长裤包住胯部和腰线，鞋底加冰刀；溜冰时替换裙子
var skate_kit: Node3D
var blades: Array[Node3D] = []
var _kit_on := false
const PANTS := 0x34405e
const SKATE_STRIDE := 3.4

func _enter_tree() -> void:
	add_to_group("actor")

func _joint(parent:Node3D,key:String,pos:Vector3) -> Node3D:
	return Forms._joint(parent,pos,key)

func _model(parent:Node3D,key:String,pos:Vector3) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=load("res://assets/models/"+key+".res")
	m.material_override=cloth
	parent.add_child(m)
	m.position=pos
	m.name=key.capitalize()
	return m

func _oval(p:Node3D,c:int,at:Vector3,r:Vector3) -> MeshInstance3D:
	return Forms._ell(p,c,at,r)

func _ready():
	use_rig=ResourceLoader.exists(RIG_PATH)
	cloth.vertex_color_use_as_albedo=true
	cloth.vertex_color_is_srgb=true
	cloth.cull_mode=BaseMaterial3D.CULL_DISABLED
	cloth.roughness=.79
	body=_joint(self,"Pelvis",Vector3.ZERO)
	spine=_joint(body,"Spine",Vector3(0,.856,0))
	var blouse:=_model(spine,"blouse",Vector3(0,-.736,0))
	blouse.scale.y=1.035
	blouse.position.y=-.762
	skirt=_model(body,"skirt",Vector3(0,.916,0))
	# 缩短颈部连接并把头部重心压回躯干，避免从低视角看成“莲藕脖”。
	neck=_joint(spine,"Neck",Vector3(0,.565,-.009))
	head=_model(neck,"xiaojv",Vector3(0,.258,.02))
	head.scale=Vector3.ONE*.918
	cap=_model(head,"hat",Vector3(0,.19,-.017))
	vest=_joint(spine,"Cardigan",Vector3.ZERO)
	scarf=_joint(spine,"Scarf",Vector3(0,.495,0))
	winter=_joint(spine,"Parka",Vector3.ZERO)
	Forms._section(winter,"parka",0xe84f3f,[[.04,.235],[.075,.26],[.19,.253],[.37,.243],[.47,.19],[.5,.1]],.88)
	_oval(scarf,0xf2962e,Vector3.ZERO,Vector3(.18,.053,.17))
	_oval(scarf,0xe87627,Vector3(-.106,-.089,.169),Vector3(.055,.125,.036)).rotation.z=-.31
	for i in 3:
		_oval(winter,0xffce6e,Vector3(0,.103+.102*i,.223),Vector3(.02,.02,.014))
	for s:float in [-1.0,1.0]:
		var e:=_joint(head,"Eye",Vector3(.116*s,-.062,.32))
		e.rotation.y=.337*s
		# 眼睛稍大一点，带一大一小两颗高光，看起来有神。
		_oval(e,0x2a1a22,Vector3.ZERO,Vector3(.04,.05,.012))
		_oval(e,0x5a3a3e,Vector3(0,-.016,.006),Vector3(.026,.022,.006))
		_oval(e,0xfffaf0,Vector3(-.012,.018,.012),Vector3(.011,.011,.004))
		_oval(e,0xfffaf0,Vector3(.011,-.012,.012),Vector3(.005,.005,.003))
		eyes.append(e)
		_oval(vest,0xbb6139,Vector3(s*.151,.245,0),Vector3(.103,.251,.179))
		var a:=_joint(spine,"Shoulder",Vector3(.211*s,.405,0))
		var b:=_joint(a,"Elbow",Vector3(0,-.294,0))
		var h:=_joint(b,"Wrist",Vector3(0,-.293,0))
		shoulders.append(a)
		forearms.append(b)
		hands.append(h)
		if not use_rig: sleeves.append(Forms._section(a,"blouse_sleeve",0xfffcf1,[[-.34,.04],[-.305,.075],[-.12,.09],[0,.093],[.071,.055],[.082,.006]]))
		if not use_rig: sleeves.append(Forms._section(b,"blouse_cuff",0xfffcf1,[[-.266,.054],[-.258,.063],[-.23,.059],[-.222,.063],[-.103,.074],[.01,.074],[.053,.043]]))
		_oval(h,SKIN,Vector3(0,-.008,0),Vector3(.047,.078,.059))
		_oval(h,SKIN,Vector3(-.034*s,-.013,.04),Vector3(.022,.042,.021))
		for f in 4:
			_oval(h,SKIN,Vector3(-.008*s,-.058,.026*f-.039),Vector3(.019,.032+.007*sin(f),.015))
		var thigh:=_joint(body,"Hip",Vector3(.104*s,.81,0))
		var knee:=_joint(thigh,"Knee",Vector3(0,-.371,0))
		var shoe:=_joint(knee,"Ankle",Vector3(0,-.363,0))
		thighs.append(thigh)
		knees.append(knee)
		feet.append(shoe)
		if not use_rig: Forms._section(thigh,"shorts_leg",SKIN,[[-.403,.05],[-.37,.072],[-.25,.08],[-.04,.09],[.021,.075]])
		if not use_rig: Forms._section(knee,"calf",SKIN,[[-.178,.068],[-.1,.074],[0,.071],[.045,.045]])
		Forms._section(knee,"sock",0xfffaf0,[[-.385,.058],[-.265,.065],[-.15,.074],[-.135,.079],[-.127,.073],[-.125,.055]])
		_oval(shoe,0xb52029,Vector3(0,-.015,.041),Vector3(.094,.071,.15))
		_oval(shoe,0x832131,Vector3(0,-.063,.04),Vector3(.097,.028,.15))
		_oval(shoe,0xfff9f3,Vector3(0,.031,.033),Vector3(.073,.034,.081))
		_oval(shoe,0xcd2032,Vector3(0,.051,.072),Vector3(.08,.015,.025))
		_oval(shoe,0xf4bf57,Vector3(s*.078,.033,.071),Vector3(.013,.016,.016))
	skate_kit=_joint(body,"SkateKit",Vector3.ZERO)
	# 胯部做成一段到腰线的裤腰，前倾时盖住上衣下摆与胯之间的缝
	Forms._section(skate_kit,"skate_pants",PANTS,[[.74,.11],[.79,.175],[.86,.2],[.93,.205],[1.,.19],[1.05,.17]],.82)
	for i in 2:
		var blade:=_joint(feet[i],"Blade",Vector3.ZERO)
		_oval(blade,0xd9dee6,Vector3(0,-.118,.045),Vector3(.012,.018,.2))
		_oval(blade,0x2b2b33,Vector3(0,-.086,.045),Vector3(.03,.016,.12))
		blades.append(blade)
	skate_kit.visible=false
	for b in blades: b.visible=false
	if use_rig:
		# Blender 蒙皮手臂、腿和脖子，关节节点继续驱动骨骼。
		var joints:={"Hips":body,"Spine":spine,"Neck":neck}
		for i in 2:
			var n:="R" if i==0 else "L"
			joints["Arm"+n]=shoulders[i]
			joints["Elbow"+n]=forearms[i]
			joints["Hand"+n]=hands[i]
			joints["Thigh"+n]=thighs[i]
			joints["Knee"+n]=knees[i]
			joints["Foot"+n]=feet[i]
		rig=Rig.create(RIG_PATH,self,joints)
	dress("spring","light",false)

func dress(season:String,snow:String,night:bool):
	winter.visible=season=="winter"
	scarf.visible=winter.visible and (night or snow=="heavy")
	vest.visible=season=="autumn"
	for s in sleeves:
		s.material_override=Forms._paint(0xe94b43 if winter.visible else (0xc4784f if vest.visible else 0xfff8f3))
		s.scale.x=1.18 if winter.visible else 1.
		s.scale.z=s.scale.x
	if rig:
		var sleeve:=Forms._paint(0xe94b43 if winter.visible else (0xc4784f if vest.visible else 0xfff8f3))
		rig.paint("Sleeve",sleeve)
		rig.paint("Fore",sleeve)
		rig.paint("Leg",Forms._paint(PANTS if _kit_on else SKIN))
		rig.paint("Skin",Forms._paint(SKIN))

func wave():
	greeting=2.1

func pose(t:float,dt:float,speed:float,mode:String,kitty:Vector3,pet:float,work:float,talking:bool):
	var walking:=mode=="walk"
	var moving:=speed>.07
	var rowing:=mode=="boat"
	var smooth:=1.0-exp(-dt*11.)
	weight=lerpf(weight,smoothstep(.02,1.21,speed) if walking else 0.,smooth)
	sprint=lerpf(sprint,smoothstep(2.19,4.4,speed) if walking else 0.,smooth)
	lean=lerpf(lean,clampf(angle_difference(old_yaw,rotation.y)/maxf(dt,.001),-6.,6.)/6.,smooth)
	old_yaw=rotation.y
	start_lean=lerpf(start_lean,clampf(speed-speed_before,-1.,1.),smooth)
	speed_before=lerpf(speed_before,speed,smooth)
	idle=0. if moving or talking or work>0 or not walking else idle+dt
	greeting=maxf(0.,greeting-dt) if not moving else 0.
	var length:=1.49+.68*sprint
	if rig:length=lerpf(1.25,2.3,sprint)
	var cadence:=.69
	if mode=="ski":cadence=1.15
	elif mode=="skate":cadence=clampf(speed/SKATE_STRIDE,.22,1.75)
	phase=fposmod(phase+TAU*dt*(minf(speed/length,2.45) if walking else cadence),TAU)
	# 走路/跑步改用 Blender 动作片段；下面的程序化公式暂时把步态权重置零，只保留表情、挥手、搬运等动作层。
	var wr:=weight
	var sr:=sprint
	var gait_on:=rig!=null and walking
	var gait:={}
	var cycle:={}
	if gait_on:
		cycle=rig.sample("Walk",phase/TAU)
		if sprint>.001:cycle=Rig.mix(cycle,rig.sample("Run",phase/TAU),sprint)
		gait=Rig.mix({},cycle,weight)
		weight=0.
		sprint=0.
	var swing:=sin(phase)*weight
	var balance:=cos(phase-.19)*weight
	var bob:=cos(2.*phase-.16)*weight
	var breath:=sin(t*2.52)
	var rest:=smoothstep(.2,1.42,idle)
	var gaze_target:=to_local(kitty)
	gaze=lerp_angle(gaze,clampf(atan2(gaze_target.x,gaze_target.z),-1.36,1.36),smooth*.67)
	var peek:=maxf(sin(PI*pet/1.3),rest*smoothstep(.64,1.,cos(.78*idle-2.76)))
	var wave_value:=smoothstep(0.,.42,greeting)*(1.-smoothstep(1.69,2.1,greeting))
	var stretch:=rest*smoothstep(.72,1.,cos(.51*idle-4.22))
	carry=lerpf(carry,work,smooth)
	var sway:=.033*balance+.022*rest*sin(t*1.12)
	var y:=-.036*weight+.031*bob-.034*bob*sprint-.058*peek
	if not walking:
		y={"boat":-.32,"ski":-.024,"board":.069,"skate":.034}.get(mode,0.)
		sway=.068*sin(phase) if mode=="skate" else 0.
	# 待机不再笔直站桩：重心在两脚间慢慢换边，偶尔歪头、四处看看，
	# 站久了会把手背到身后。
	var shift:=rest*sin(t*.55)
	var behind:=rest*smoothstep(.25,.85,sin(idle*.16-1.2))*(1.-peek)
	var look:=rest*(1.-behind*.5)*sin(t*.23+sin(t*.11)*1.7)
	if walking: sway+=.026*shift
	body.position=Vector3(sway,y,-.12 if rowing else 0.)
	if rig:
		body.position+=gait.get("hips",Vector3.ZERO)
		body.quaternion=gait.get("rot",{}).get("Hips",Quaternion.IDENTITY)
	else:
		body.rotation=Vector3.ZERO
	if walking: body.rotate_object_local(Vector3.FORWARD,.045*shift)
	var bend:=.051*weight+.11*sprint+.176*peek+.097*carry+.062*start_lean
	if not walking: bend=.106+.09*sin(phase) if rowing else .2
	spine.position.y=.856+.006*breath+.018*stretch
	spine.rotation=Vector3(bend,-.102*swing+.15*lean+peek*gaze*.22+(.65 if mode=="board" else 0.),-.037*balance-.068*lean-.031*rest*sin(t*1.12))
	Rig.apply(spine,gait,"Spine")
	neck.rotation=Vector3(.024*sin(2.*phase-.73)*weight-.54*bend+.31*peek+.016*breath+.041*sin(t*4.3)*float(talking),.074*sin(phase-.21)*weight+.72*gaze*peek+.17*lean+.068*sin(t*1.3)*rest-.51*float(mode=="board"),-.032*swing+.049*lean-.107*wave_value+.024*sin(t*1.5))
	if walking:
		neck.rotation.y+=.38*look*(1.-peek)
		neck.rotation.z+=.1*rest*sin(t*.55+1.3)
		neck.rotation.x+=.05*behind
	Rig.apply(neck,gait,"Neck")
	cap.rotation.x=-.082+.014*wr*sin(2.*phase-.86)
	skirt.rotation=Vector3(-.85 if rowing else -.127*wr-.073*sr,.087*sin(phase-.42)*wr,.026*cos(phase-.19)*wr)
	skirt.scale.z=1.+.11*wr+.093*sr
	for eye in eyes:
		eye.scale.y=1.-.936*maxf(stretch,pow(maxf(0.,cos(t*1.52+sin(t*.89))),230.))
	for i in 2:
		var s:=2.*i-1.
		var wrist:=s*weight*sin(phase-.212)
		var upper:=.12-wrist*(.35+.31*sprint)
		var fold:=-.32-.73*sprint-.167*maxf(0.,wrist)
		var spread:=.26+.028*breath
		if not walking:
			upper=-.81 if rowing else -.44+.46*s*sin(phase)
			fold=-.7 if rowing or mode=="ski" else -.31
			spread=.26 if rowing or mode=="ski" else 1.04
		if walking:
			# 待机：手臂微屈不再贴死在身侧；背手时上臂后摆、前臂折到身后。
			upper=lerpf(upper,upper-.06,rest)
			fold=lerpf(fold,fold-.22,rest)
			upper=lerpf(upper,.46,behind)
			fold=lerpf(fold,-1.35,behind)
			spread=lerpf(spread,.1,behind)
		upper=lerpf(upper,-.76,carry)
		fold=lerpf(fold,-1.01,carry)
		spread=lerpf(spread,0.,carry)
		var wave_hand:=wave_value if i==1 else 0.
		shoulders[i].rotation=Vector3(lerpf(upper,-.74,wave_hand),0,s*lerpf(spread,1.16,wave_hand)+s*1.76*stretch)
		forearms[i].rotation=Vector3(lerpf(fold,-1.75,wave_hand),0,wave_hand*(.32+.34*sin(t*11.)))
		hands[i].rotation.x=sin(phase-.4)*.088*weight
		var n:="R" if i==0 else "L"
		Rig.apply(shoulders[i],gait,"Arm"+n)
		Rig.apply(forearms[i],gait,"Elbow"+n)
		Rig.apply(hands[i],gait,"Hand"+n)
		_leg(i,s,mode,speed,length)
		if gait_on:
			# 站姿 IK 与片段腿部姿态按行走权重过渡
			var legs:Dictionary=cycle.get("rot",{})
			for pair in [[thighs[i],"Thigh"],[knees[i],"Knee"],[feet[i],"Foot"]]:
				var node:Node3D=pair[0]
				node.quaternion=node.quaternion.slerp(legs.get(pair[1]+n,Quaternion.IDENTITY),wr)
	_skate_layer(dt,speed,mode,smooth)
	weight=wr
	sprint=sr
	if tumble>=0.:
		Forms.fall_overlay(tumble,body,spine,neck,shoulders,forearms,thighs,knees,feet)
	if rig:rig.sync()

func _skate_layer(dt:float,speed:float,mode:String,smooth:float) -> void:
	# 溜冰整套动作来自 Blender 片段：慢速张手滑行，巡航背手，Shift 冲刺双臂大摆。
	var skating:bool=mode=="skate" and rig!=null and rig.has_clip("SkateBack")
	skate_w=lerpf(skate_w,1. if skating else 0.,smooth*.6)
	_wear_kit(mode=="skate")
	if skate_w<.01 or rig==null:
		return
	skate_sprint=lerpf(skate_sprint,1. if boost and speed>1. else 0.,1.-exp(-dt*3.5))
	var cruise:=smoothstep(.5,2.2,speed)
	var u:=phase/TAU
	var clip:Dictionary=Rig.mix(rig.sample("SkateGlide",u),rig.sample("SkateBack",u),cruise)
	clip=Rig.mix(clip,rig.sample("SkateSwing",u),skate_sprint*cruise)
	var rot:Dictionary=clip.rot
	body.position=body.position.lerp(Vector3(0,.034,0)+clip.hips,skate_w)
	var pairs:=[[body,"Hips"],[spine,"Spine"],[neck,"Neck"]]
	for i in 2:
		var n:="R" if i==0 else "L"
		pairs.append_array([[shoulders[i],"Arm"+n],[forearms[i],"Elbow"+n],[hands[i],"Hand"+n],[thighs[i],"Thigh"+n],[knees[i],"Knee"+n],[feet[i],"Foot"+n]])
	for pair in pairs:
		var node:Node3D=pair[0]
		node.quaternion=node.quaternion.slerp(rot.get(pair[1],Quaternion.IDENTITY),skate_w)
	skirt.rotation.x=lerpf(skirt.rotation.x,-.2-.15*skate_sprint,skate_w)

func _wear_kit(on:bool) -> void:
	if on==_kit_on:
		return
	_kit_on=on
	skirt.visible=not on
	skate_kit.visible=on
	for b in blades: b.visible=on
	if rig:
		rig.paint("Leg",Forms._paint(PANTS if on else SKIN))
	for k in knees:
		for c in k.get_children():
			if c is MeshInstance3D: c.visible=not on

func _leg(i:int,s:float,mode:String,speed:float,length:float):
	var u:=fposmod(phase/TAU+.5*(1-i)+.5,1.)-.5
	var support:=.241-.092*sprint
	var on_ground:=absf(u)<=support
	var progress:=clampf((fposmod(u,1.)-support)/(1.-2.*support),0.,1.)
	var lift:=0. if on_ground else sin(PI*progress)
	var z:=-u*length if on_ground else length*support*(2.*smoothstep(0.,1.,progress)-1.)-.063*sin(TAU*progress)
	var toe:=.48*smoothstep(.45,1.,u/support)-.16*smoothstep(.61,1.,-u/support) if on_ground else lerpf(.48,-.16,progress)+.46*sin(TAU*progress)*lift
	var h:=.09+weight*((.105+.103*sprint)*lift+.15*maxf(0.,toe)+.081*maxf(0.,-toe))
	var target:=Vector3(.11*s,h,z*weight)
	if mode=="walk" and on_ground and weight>.93 and absf(lean)<.48:
		if not locked[i]:
			ankle_locks[i]=to_global(target)
			locked[i]=true
		var anchor:=to_local(ankle_locks[i])
		if anchor.distance_to(target)<.112:
			target.x=anchor.x
			target.z=anchor.z
		else:
			locked[i]=false
	else:
		locked[i]=false
	var stride:=s*sin(phase)*smoothstep(0.,2.8,speed)
	match mode:
		"boat":target=Vector3(s*.151,.137,.283)
		"skate":target=Vector3(s*(.141+.166*maxf(0.,-stride)),.195+.081*maxf(0.,-stride),.164*stride)
		"ski":target=Vector3(s*.151,.18,.128*stride)
		"board":target=Vector3(s*.068,.25,.215*s)
	var a:=thighs[i]
	a.position.z=-.018*s*weight*sin(phase)
	var d:=target-body.position-a.position
	var span:=clampf(d.length(),.08,.73399)
	var hip:=acos(clampf((.371*.371+span*span-.363*.363)/(.742*span),-1.,1.))
	var knee:=acos(clampf((span*span-.371*.371-.363*.363)/(.742*.363),-1.,1.))
	a.rotation_order=EULER_ORDER_ZXY
	a.rotation=Vector3(-atan2(d.z,Vector2(d.x,d.y).length())-hip,0.,atan2(d.x,-d.y))
	knees[i].rotation.x=knee
	feet[i].rotation=Vector3(-a.rotation.x-knee+toe*weight,.64 if mode=="board" else .061*s,-a.rotation.z)
