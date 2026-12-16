extends Node3D

const Paths = preload("res://game/paths.gd")
const Life = preload("res://game/life.gd")
const Folk = preload("res://actors/folk.gd")
const Room = preload("res://world/room.gd")
const Gear = preload("res://world/transport.gd")
const Timeline = preload("res://game/timeline.gd")
const Economy = preload("res://game/economy.gd")
const Stories = preload("res://game/heart_stories.gd")
const Fair = preload("res://world/season_fair.gd")
const Preferences = preload("res://game/preferences.gd")
const Society = preload("res://game/society/society.gd")
const Workplace = preload("res://game/society/workplace.gd")
const LocalVoice = preload("res://game/society/local_voice.gd")
const SHOPS = ["山风磨坊","麦香面包店","四季杂货铺","麦田育苗房","云朵咖啡馆","星光邮局"]
const HOSTS = ["老卡","米娅","阿婆","老威廉","阿露","林叔"]
const GIFTS = ["麦香面粉","栗子面包","果蔬篮","小麦苗","手冲咖啡","邮戳明信片"]
const SHOP_RESIDENTS = [1,1,6,5,2,0]
const VISIT = [Vector2(-5.05,6.22),Vector2(14.22,6.49),Vector2(-10.32,25.71),Vector2(6.53,16.75),Vector2(23.31,8.65),Vector2(-17.91,7.26),Vector2(10.39,-9.82),Vector2(-4.6,14.37)]
const BAT_FLIGHT_SPEED := 5.4
const SHARDS = [Vector2(-24,8),Vector2(-9.65,5.39),Vector2(7.8,5.23),Vector2(24.19,6.57),Vector2(-14.86,-5.78),Vector2(9.13,-9.28),Vector2(-12.38,25.79),Vector2(8.03,18.56),Vector2(.78,9.57),Vector2(16.8,11.28),Vector2(-5.32,24.35),Vector2(2.12,-8.92)]
const START = Vector2(0,14.6)
const VILLA_BOXES = [[-4.11,1.68,1.44,3.54],[-2.44,2.05,1.35,1.4],[-1.14,-3.89,7.6,1.31],[-4.36,-2.74,1.06,1.26],[-1.84,-1.47,2.07,.95],[-2.247,-.52,.55,.55],[1.53,2.34,1.21,1.03],[2.81,-.42,.14,6.48]]
const BED_BOXES = [[-3.25,-2.21,2.83,3.75],[.42,-3.75,2.84,1.23],[-4.38,1.81,1.05,2.39],[.56,-2.63,1,.88],[2.81,-.42,.14,4.07],[4,1.99,2.47,6.03]]
const NOTES = ["第一杯咖啡的香气，留给路过的小橘。","再忙也陪糖豆晒会儿太阳吧。","等一片银杏落下，再许一个愿吧。","今天也有人记得，你喜欢趁热喝。"]
@onready var hud=$Interface
@onready var hero=$Orange
@onready var kitty=$Tangdou
@onready var cam=$FollowCamera
@onready var land=$Outdoors/Landscape
@onready var street=$Outdoors/HighStreet
@onready var houses=$Outdoors/Homes
var nav:=Paths.new()
var life:=Life.new()
var society:=Society.new()
## 居民开口说话的接口；接入大模型时替换成 Voice 的子类即可
var voice=LocalVoice.new()
## 小橘的健康值：雪地摔跤会下降，回床上睡一觉恢复
var health:=100.
var tumble:=0.
var glide:=0.
var equip:=""
var timeline:=Timeline.new()
var economy:=Economy.new()
var fairground:=Fair.new()
var season_override:=""
var gear:=Gear.new()
var town:Dictionary=_read("town")
var residents:Array=_read("residents")
var homes:Array=_read("homes")
var jobs:Dictionary=_read("jobs")
var buildings:Dictionary
var people:Array=[]
var room
var place:=-1
var p:=START
var velocity:=Vector2.ZERO
var yaw:=0.
var dest:=-1
var route:=PackedVector2Array()
var focus:=-1
var elapsed:=0.
var ride:="walk"
var pet:=0.
var angle_drag:=0.
var pressed:=false
## 季节锁：目前只保留冬季（暮雪星愿画面）。清空即恢复四季轮换，这是唯一入口。
const SEASON_LOCK:="winter"
var season:="winter"
var snow:="heavy"
var light:="auto"
var night:=false
var phase:=2
var day:=1
var minute:=360.
var score:=0
var bag:=Bag.new()
var progress:Array=[-1,-1,-1,-1,-1,-1]
var work:=0.
var brew:=0.
var order:=0.
var drink:=""
var fish:=-1.
var bite:=0.
var record:=0
var music:=false
var motion_blur:=true
var delay:=0.
var visit:=-1
var bat_site:=0
var interact_id:=-1
var hold_door:=0.
var pieces:Array=[]
var stars:Array=[]
var auto_save:=0.
var save_slot:=1
var audio:Dictionary={}
var target_ring:=MeshInstance3D.new()

static func _read(key:String):
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/"+key+".json"))

static func xy(a:Array)->Vector2:
	return Vector2(a[0],a[1])

static func flat(v:Vector3)->Vector2:
	return Vector2(v.x,v.z)

static func xyz(a:Vector2,y:=0.)->Vector3:
	return Vector3(a.x,y,a.y)

func _ready():
	Matte.apply.call_deferred(self)
	nav.setup(town,homes)
	land.build(town,homes,nav.outdoor_valid)
	# 暮雪星愿的全屏后期（景深、高度雾、调色、暗角）
	land.grade=Grade.post(cam,land.METRES_PER_UNIT)
	land.grade.material_override.set_shader_parameter("bank",.45)
	land.grade.material_override.set_shader_parameter("near_blur",0.)
	$Outdoors.add_child(fairground)
	buildings=street.build(town)
	var villages:Array=houses.build(homes)
	for i in homes.size():
		buildings[60+i]=villages[i]
	for i in residents.size():
		var r:=Folk.new()
		r.name=residents[i].name
		$Residents.add_child(r)
		var look:Dictionary=residents[i].get("look",{})
		if look.has("shop"):r.build_shop(int(look.shop),bool(look.get("guest",false)))
		else:r.build(i)
		people.append(r)
	add_child(gear)
	gear.bind_joints(hero.feet,hero.hands)
	var hoop:=TorusMesh.new()
	hoop.inner_radius=.236
	hoop.outer_radius=.281
	target_ring.mesh=hoop
	target_ring.material_override=Folk._paint(0xffe07d)
	target_ring.visible=false
	add_child(target_ring)
	for j in 3:
		var gem:=Node3D.new()
		for k in 5:
			var a:=TAU*k/5.
			var part:=Folk._ell(gem,0xffdf71,Vector3(.091*sin(a),.091*cos(a),0),Vector3(.072,.161,.054))
			part.rotation.z=-a
		var lamp:=OmniLight3D.new()
		lamp.light_color=Color("ffbe51")
		lamp.omni_range=2.4
		lamp.light_energy=2.1
		gem.add_child(lamp)
		$Outdoors.add_child(gem)
		stars.append(gem)
		gem.visible=false
	for s in ["arrive","success","newday","click","bgm","save"]:
		var path:String="res://assets/audio/"+s+".mp3"
		if ResourceLoader.exists(path):audio[s]=load(path)
	if audio.has("bgm"):
		$Music.stream=audio.bgm
		$Music.stream.loop=true
	hud.command.connect(command)
	var cfg:=ConfigFile.new()
	if cfg.load("user://current.cfg")==OK: save_slot=clampi(cfg.get_value("profile","slot",1),1,3)
	_restore(save_slot)
	_present(.016)

func _sound(key:String):
	if audio.has(key):
		$Effects.stream=audio[key]
		$Effects.play()

func _save():
	var cfg:=ConfigFile.new()
	var data:={"pos":p,"place":place,"day":day,"minute":minute,"score":score,"progress":progress,"bag":bag.save(),"record":record,"season":season,"snow":snow,"night":light,"phase":phase,"pieces":pieces,"visit":visit,"bat_site":bat_site,"music":music,"motion_blur":motion_blur,"order":order,"drink":drink,"social":life.social_state(),"health":health,"minds":society.snapshot(),"folk_health":residents.map(func(r):return r.get("health",90.))}
	data.calendar=timeline.snapshot()
	data.economy=economy.snapshot()
	data.season_override=season_override
	cfg.set_value("town","state",data)
	if cfg.save("user://town_%d.cfg"%save_slot)!=OK:
		hud.toast("存档写入失败")
		return
	var current:=ConfigFile.new()
	current.set_value("profile","slot",save_slot)
	current.save("user://current.cfg")

func _restore(slot:int):
	save_slot=slot
	var cfg:=ConfigFile.new()
	var state:Dictionary={}
	if cfg.load("user://town_%d.cfg"%slot)==OK: state=cfg.get_value("town","state",{})
	day=maxi(1,int(state.get("day",1)))
	minute=clampf(state.get("minute",360.),Timeline.START,Timeline.END)
	score=state.get("score",0)
	progress=state.get("progress",[-1,-1,-1,-1,-1,-1])
	bag.load_state(state.get("bag",[]))
	_starter_gear()
	season_override=state.get("season_override",state.get("season","") if state.get("season","spring")!=Timeline.season_on(day) else "")
	season=_season_now()
	snow=state.get("snow","heavy")
	light=state.get("night","auto")
	phase=state.get("phase",randi_range(0,6))
	pieces=state.get("pieces",[])
	visit=state.get("visit",-1)
	bat_site=state.get("bat_site",clampi(visit,0,7))
	delay=randf_range(5.,18.)
	record=state.get("record",0)
	music=state.get("music",false)
	motion_blur=state.get("motion_blur",true)
	order=state.get("order",0.)
	drink=state.get("drink","")
	$Music.playing=music and audio.has("bgm")
	residents=_read("residents")
	Preferences.setup(residents)
	var saved_health:Array=state.get("folk_health",[])
	for i in mini(saved_health.size(),residents.size()):residents[i].health=float(saved_health[i])
	health=float(state.get("health",100.))
	society.setup(residents,homes)
	life.society=society
	life.door_of=_goal
	life.setup(residents,homes,nav.pathfind,nav.valid)
	life.restore_social_state(state.get("social",{}))
	life.place_now(int(minute))
	society.restore(state.get("minds",[]))
	life.set_day(day)
	timeline.setup(residents,day,state.get("calendar",{}))
	economy.setup(residents,state.get("economy",{}))
	economy.begin_day(day,season)
	_settle(int(minute))
	nav.set_winter(season=="winter")
	_enter(state.get("place",-1),state.get("pos",START))
	_change()

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():_save()

func _change(manual:=true):
	night=light=="night" or (light=="auto" and minute>=Timeline.sunset(day))
	if not night and timeline.active.get("who",-1)==8:
		timeline.active.clear()
		hud.toast("暮暮回月影阁了，入夜后可以重新约他。")
	economy.begin_day(day,season)
	_update_schedule()
	nav.set_winter(season=="winter")
	land.change(season,night,snow,phase)
	street.change(night,season)
	houses.change(night,season)
	hero.dress(season,snow,night)
	for who in people:who.dress(season,snow,night)
	Matte.apply.call_deferred(self)
	if room:room.change(season,snow,night)
	_visit_tick(0.)
	if manual:
		fish=-1.
		p=nav.nearest(p)
		ride=_mode(false)
		life.reset_cat(p)
		_cancel()

func _cancel():
	dest=-1
	route.clear()
	target_ring.visible=false
	focus=-1

func _goal(id:int)->Vector2:
	if id<0:return START
	if id>=100:return SHARDS[id-100]
	if id>=60:return xy(homes[id-60].goal)
	if id==50:return xy(town.kiosk.counter)
	if id==51:return xy(town.kiosk.mail)
	if id==25 or id==26:return xy(town.villa.goal)
	if id==27:return Vector2(14.6,-38.)
	if id==28:return Vector2(10.7,-9.6)
	if id==29:return Vector2(4.2,-10.35)
	return xy(town.spots[id].goal)

func _title(id:int)->String:
	if id>=60:return homes[id-60].name
	if id==50:return "瑞幸花园店"
	if id==51:return "银杏邮筒"
	if id==25:return "小橘的家 · 一楼"
	if id==26:return "小橘的家 · 二楼"
	if id==27:return "风铃湖"
	if id==28:return "河畔石桥"
	if id==29:return "锦鱼河"
	return SHOPS[id] if id>=0 and id<6 else "风车小镇"

func _enter(id:int,at:Vector2):
	_cancel()
	velocity=Vector2.ZERO
	work=0.
	brew=0.
	fish=-1.
	ride="walk"
	place=id
	hold_door=.55
	pet=0.
	interact_id=-1
	if room:
		remove_child(room)
		room.queue_free()
		room=null
	$Outdoors.visible=id<0
	land.set_outdoors(id<0)
	var boxes:Array=[]
	if id>=0:
		room=Room.new()
		add_child(room)
		room.hero=hero
		if id<6:
			var owner:=society.owner_of(id)
			var look:Dictionary=residents[owner].get("look",{}) if owner>=0 else {}
			room.keeper_look={"shop":int(look.shop)} if look.has("shop") else ({"id":owner} if owner>=0 else {})
		room.build(id,town)
		boxes=room.boxes(id)
		if id>=60: houses.furnish(room,id)
		if id in [25,26]:
			for rect in (VILLA_BOXES if id==25 else BED_BOXES):
				boxes.append(Rect2(rect[0]-rect[2]*.5,rect[1]-rect[3]*.5,rect[2],rect[3]))
		var fill:=DirectionalLight3D.new()
		fill.rotation_degrees=Vector3(-48,-36,0)
		fill.shadow_enabled=true
		fill.light_energy=.6
		room.add_child(fill)
		var env:=Environment.new()
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color=Color("f9e6cd")
		env.ambient_light_energy=.42
		env.background_mode=Environment.BG_COLOR
		env.background_color=Color("99765a")
		cam.environment=env
		room.change(season,snow,night)
		Matte.apply(room)
	else:cam.environment=null
	nav.enter(id,boxes)
	p=nav.nearest(at)
	yaw=PI if room else 0.
	life.reset_cat(p)

func _leave():
	if room:
		var gate:=place
		_enter(-1,_goal(gate))
		yaw=buildings[25 if gate==26 else gate].rotation.y

func _go(to:Vector2,id:=-1):
	_cancel()
	var point:=nav.nearest(to)
	fish=-1.
	if point.distance_to(p)<.16:
		velocity=Vector2.ZERO
		if id>=0:_arrive(id)
		return
	route=nav.pathfind(p,point)
	if route.is_empty():
		hud.toast("这条路被挡住了")
		return
	dest=id
	target_ring.position=xyz(point,.062+_height(point))
	target_ring.visible=true

func _travel(id:int):
	_leave()
	_go(_goal(id),id)

func _arrive(id:int):
	if id<0:return
	if id>=100:_collect(id-100)
	elif id==66:
		if residents[4].sheltered:_talk(4)
		else:hud.chat("旧站长椅","星铃把毯子叠得整整齐齐，碗里压着一张没写地址的信。",[["去找星铃",_meet.bind(4)]])
	elif id<6 and not society.is_open(id,int(minute)):
		hud.chat(SHOPS[id],society.status(id,int(minute),residents),[["好的",hud.close]])
	elif id>=60 or id==25 or id<6:
		_enter(id,Vector2(0,2.48))
		_sound("arrive")
	elif id==50 or id==51:_coffee(id)
	elif id==52:
		yaw=PI
		brew=.01
	elif id==54:
		if place==25:
			_enter(26,TOP)
			yaw=-PI*.5
		else:
			_enter(25,Vector2(3.86,-1.93))
			yaw=0.
			_go(BOTTOM)
	elif id==53:_pet_cat()
	elif id==55:_job_action()
	elif id==56:_leave()
	elif id==57:_accept()
	elif id==59:_activity()
	elif id>=10 and id<10+residents.size():_talk(id-10)

func _job_step()->int:
	if place<0 or place>=6:return -1
	var step:=int(progress[place])
	return step if step>=0 and step<jobs.orders[place].size() else -1

func _accept():
	if place<0 or place>=6:return
	if progress[place]>=jobs.orders[place].size():
		hud.chat(_host(place),"今天多亏了你，明早再来坐坐吧。",[["明天见",hud.close]])
		return
	var visitor:Array=jobs.visitors[place]
	hud.chat(visitor[0],visitor[1],[["我来帮忙",_start_job],["等会儿再来",hud.close]])

func _start_job():
	progress[place]=0
	_job_action()

func _job_action():
	var index:=_job_step()
	if index<0:return
	var job:Dictionary=jobs.orders[place][index]
	if p.distance_to(xy(job.goal))>.42:
		_go(xy(job.goal),55)
		return
	yaw=atan2(job.point[0]-p.x,job.point[2]-p.y)
	velocity=Vector2.ZERO
	work=.001

func _finish_job():
	work=0.
	progress[place]+=1
	_sound("arrive")
	if progress[place]==jobs.orders[place].size():
		bag.add(GIFTS[place])
		var helper:int=SHOP_RESIDENTS[place]
		life.adjust_player_affinity(helper,4.,"帮忙完成"+SHOPS[place]+"的订单")
		economy.reward(helper,1.5,SHOPS[place]+"供货分成","shop"+str(place))
		score+=3
		_sound("success")
		hud.chat(jobs.visitors[place][0],jobs.visitors[place][2]+"　"+residents[helper].name+"也收到了供货分成。",[["收下"+GIFTS[place],hud.close]])
	_save()

func _coffee(id:int):
	yaw=PI
	if id==50 and order<=0. and not society.is_open(Society.KIOSK,int(minute)):
		hud.chat("瑞幸花园店",society.status(Society.KIOSK,int(minute),residents),[["好的",hud.close]])
		return
	if id==51:
		var note:=_open_mail()
		hud.chat("银杏邮筒 · 给小橘",note,[["收好信",hud.close]])
	elif order>=5.65:
		bag.add(drink)
		order=0.
		hud.toast("拿到一杯"+drink+"，还热着呢。")
		_sound("arrive")
	elif order>0:hud.toast("咖啡师正在制作饮品。")
	else:hud.chat("瑞幸 · 花园店",_kiosk_greeting(),[["生椰拿铁",_buy.bind("生椰拿铁")],["热牛奶",_buy.bind("热牛奶")]])

func _kiosk_greeting()->String:
	# 当班的是谁就由谁招呼，名字来自居民对象，不写死店员。
	var crew:Array=society.workplace(Society.KIOSK).on_duty.keys()
	if crew.is_empty():return "柜台暂时没人，稍等一下。今天想喝什么？"
	if crew.size()==1:return "%s一个人守着吧台。今天想喝什么？"%residents[crew[0]].name
	return "%s在窗口接单，%s已经把咖啡机预热了。今天想喝什么？"%[residents[crew[1]].name,residents[crew[0]].name]

func _buy(title:String):
	drink=title
	order=.01
	_sound("click")

func _visit_tick(dt:float):
	var bat:Dictionary=residents[8]
	if night and visit<0 and not room and p.y>=-23.:
		delay-=dt
		if delay<=0:
			bat_site=randi()%VISIT.size()
			visit=bat_site
			hud.toast("暮暮落在镇上了，去居民手册找他吧！")
			_sound("arrive")
	bat.hidden=not night or visit<0
	bat.atHome=visit==9
	if visit>=0 and visit<9:bat.pos=VISIT[bat_site]
	if bat.atHome:bat.pos=xy(homes[5].goal)
	# 暮暮是飞行中的夜行 NPC，保持明显的飞行动势，避免像普通居民一样原地滑行。
	bat.speed=BAT_FLIGHT_SPEED if not bat.hidden and not bat.atHome and not _at_story() else 0.0
	bat.activity="回月影阁休息" if bat.atHome else "在找遗失的月光"
	if night and _at_story() and timeline.active.get("who",-1)==8:
		bat.atHome=false
		bat.hidden=false
		bat.pos=timeline.active.site+Vector2(-.77,0)
		bat.speed=0.0
		bat.activity="赴约 · "+timeline.active.title
	for j in 3:
		var star:Node3D=stars[j]
		star.visible=night and j<pieces.size()
		if star.visible:
			star.position=xyz(SHARDS[pieces[j]],.8+.16*sin(elapsed*2.+j))
			star.rotation.y=elapsed*1.8+j

func _start_search():
	var ids:=range(SHARDS.size())
	ids.shuffle()
	pieces=ids.slice(0,3)
	_save()
	_travel(100+pieces[0])

func _collect(i:int):
	if not night or not pieces.has(i) or p.distance_to(SHARDS[i])>1.6:return
	pieces.erase(i)
	if pieces.is_empty():
		visit=8
		hud.toast("三片月光找齐了，回去找暮暮吧。")
	else:hud.toast("月光碎片　%d / 3"%[3-pieces.size()])
	_sound("arrive")
	_save()

func _reward():
	if visit!=8:return
	visit=9
	score+=3
	bag.add("月翼胸针")
	life.adjust_player_affinity(8,8.,"找回月光")
	_sound("success")
	hud.toast("暮暮送给你一枚月翼胸针。")
	_save()

func _guest_here(i:int)->bool:
	var r:Dictionary=residents[i]
	if r.hidden or r.get("atWork",false):return false
	if r.atHome:return place==int(homes[r.home].id)
	return place<0

func _meet(i:int):
	var r:Dictionary=residents[i]
	if r.hidden:return
	if not _guest_here(i):
		if r.atHome:
			_travel(int(homes[r.home].id))
			return
		_leave()
	var where:Vector2=flat(people[i].position) if r.atHome else r.pos
	var delta:=p-where
	if delta.length()<2.05:
		_talk(i)
		return
	for k in 12:
		var to:=where+delta.normalized().rotated(PI*k/6.)*1.26
		if nav.valid(to):
			_go(to,10+i)
			return
	_go(where,10+i)

func _talk(i:int):
	if not _guest_here(i):return
	_cancel()
	focus=i
	var r:Dictionary=residents[i]
	var off:=flat(people[i].position)-p
	yaw=atan2(off.x,off.y)
	velocity=Vector2.ZERO
	if timeline.mark("talk",i):
		life.adjust_player_affinity(i,2.,"今天第一次打招呼")
		_save()
	if _at_fair() and i in Timeline.fair(day).slice(3,5) and p.distance_to(Timeline.PLAZA)<4. and r.pos.distance_to(Timeline.PLAZA)<3.:
		if timeline.mark("host",i):
			life.adjust_player_affinity(i,3.,"一起筹备"+Timeline.fair(day)[0])
			_save()
			var f:=Timeline.fair(day)
			var task:String=f[5] if i==f[3] else f[6]
			hud.chat(r.name+" · "+f[0],"我在"+task+"。多亏你来帮忙！等另一边也准备好，我们就在彩旗下碰头。",[["去彩旗下",_visit_activity],["再聊两句",_talk.bind(i)]])
			return
	if _at_story() and i in [timeline.active.who,timeline.active.other] and _story_ready():
		_play_story()
		return
	if i==8 and visit!=9:
		if visit==8:
			hud.chat("暮暮","都找回来了！我把这枚胸针别在你的衣领上，好吗？",[["交还月光",_reward],["聊聊近况",_friend_menu.bind(i)]])
		elif pieces.is_empty():
			hud.chat("暮暮","风把斗篷上的月光吹散了，能帮我收回那三片吗？",[["一起去找",_start_search],["聊聊近况",_friend_menu.bind(i)],["一会儿来",hud.close]])
		else:hud.chat("暮暮","还差 %d 片，顺着金色的光就能找到。"%pieces.size(),[["去找下一片",_travel.bind(100+pieces[0])],["聊聊近况",_friend_menu.bind(i)]])
		return
	var kind:="arrival" if r.atHome else ("reunion" if str(r.get("reply",""))==str(r.get("reunion","")) and r.get("reply","")!="" else "greet")
	if i<society.residents.size():society.residents[i].mind.chatted()
	voice.speak(_voice_context(i,{"type":kind}),func(reply:Dictionary):
		if focus!=i:return
		var line:String=str(reply.get("line",""))
		if Timeline.born(day)==i and not timeline.has("gift",i):line="今天是我的生日。你也记得呀！"+line
		elif timeline.memories.has(str(i)) and timeline.mark("recall",i):
			line="上次你送的"+timeline.memories[str(i)].item+"，我还记得。"+line
		var opts:Array=[]
		for q in reply.get("choices",[]):opts.append([str(q),_answer.bind(i,str(q))])
		opts.append(["送礼 · 约见",_friend_menu.bind(i)])
		hud.chat(r.name+" · "+life.player_relationship(i),line,opts))

func _answer(i:int,question:String):
	if i==4:people[i].show_star()
	voice.speak(_voice_context(i,{"type":"answer","question":question}),func(reply:Dictionary):
		hud.chat(residents[i].name,str(reply.get("line","")),[["再聊两句",_talk.bind(i)],["回头见",hud.close]]))

## 交给对话层（本地兜底或大模型）的完整上下文，字段说明见 game/society/voice.gd
func _voice_context(i:int,situation:Dictionary)->Dictionary:
	var r:Dictionary=residents[i]
	var agent=society.residents[i] if i<society.residents.size() else null
	var work=society.workplace(int(r.get("work",-1)))
	var house:Dictionary=homes[r.home] if r.home>=0 else {}
	var near:=_neighbors(i)
	var neighbors:Array=[]
	for j in near.slice(0,2):neighbors.append({"name":residents[j].name,"bond":_bond(i,j),"affinity":life.affinity(i,j)})
	return {
		"speaker":{"name":r.name,"age":r.get("age",0),"gender":r.get("gender",""),"job":r.job,"role":r.get("role",""),
			"trait":r.trait,"wish":r.wish,"likes":r.likes,"dislikes":r.dislikes,"favorite":r.get("favorite",""),
			"home":house.get("name","无家可归"),"workplace":work.name if work else "",
			"partner":residents[r.partner].name if int(r.partner)>=0 else ""},
		"state":{"activity":r.activity,"motive":agent.motive(int(minute)) if agent else "","needs":agent.needs() if agent else {},
			"health":r.get("health",90.),"mood":r.get("mood",""),"wallet":r.wallet,"expense":r.expense,
			"location":"家里" if r.atHome else ("店里" if r.get("atWork",false) else "镇上")},
		"relation":{"level":life.player_relationship(i),"affinity":life.player_affinity(i),"gifts_this_week":timeline.gift_count(i)},
		"neighbors":neighbors,
		"world":{"day":day,"date":Timeline.today(day),"minute":int(minute),"season":season,"snow":snow,"night":night,
			"fair":Timeline.fair(day)[0] if not Timeline.fair(day).is_empty() else ""},
		"memory":agent.mind.recent() if agent else [],
		"situation":situation,
		"samples":{"lines":r.get("lines",[]),"choices":r.get("choices",[])}}

func _new_day():
	_settle(Timeline.END)
	society.new_day()
	health=minf(100.,health+30.)
	timeline.next_day(life)
	day=timeline.day
	minute=float(Timeline.START)
	life.place_now(int(minute))
	season=_season_now()
	economy.begin_day(day,season)
	_settle(int(minute))
	light="auto"
	progress=[-1,-1,-1,-1,-1,-1]
	order=0.
	visit=-1
	delay=randf_range(5.,18.)
	pieces.clear()
	phase=randi_range(0,6)
	bag.remove_where(func(a):return a in NOTES)
	_enter(-1,START)
	_change()
	_sound("newday")
	hud.toast(Timeline.today(day)+"　"+timeline.label(day))
	_save()

func _neighbors(i:int)->Array[int]:
	var neighbors:Array[int]=[]
	for j in residents.size():
		if j!=i:neighbors.append(j)
	neighbors.sort_custom(func(a:int,b:int)->bool:
		var av:=life.affinity(i,a)
		var bv:=life.affinity(i,b)
		return av>bv if av!=bv else a<b)
	var spouse:=int(residents[i].partner)
	if spouse in neighbors:
		neighbors.erase(spouse)
		neighbors.push_front(spouse)
	return neighbors

func _bond(i:int,j:int)->String:
	if int(residents[i].partner)==j:
		return "妻子" if residents[j].gender=="女" else "丈夫"
	return life.relationship(i,j)

func _host(id:int)->String:
	var owner:=society.owner_of(id)
	return residents[owner].name if owner>=0 else SHOPS[id]

func _profile(i:int):
	var r:Dictionary=residents[i]
	var home:Dictionary=homes[r.home] if r.home>=0 else homes[6]
	var book:Dictionary=economy.ledger(i)
	var near:=_neighbors(i)
	var bonds:=PackedStringArray()
	for j in near.slice(0,2):
		bonds.append("%s（%s）"%[residents[j].name,_bond(i,j)])
	var address:String=("落脚处" if home.street else "住处")+"　"+home.name
	if r.partner>=0:address+="　与"+residents[r.partner].name+"同住"
	var scene:=Stories.next(i,life.player_affinity(i),timeline.seen)
	var lines:=PackedStringArray([
		"和小橘　%s　·　好感 %.0f　·　本周礼物 %d 份"%[life.player_relationship(i),life.player_affinity(i),timeline.gift_count(i)],
		"邻里　"+"　".join(bonds),
		"可约见 · "+scene.title if not scene.is_empty() else life.next_friendship(i),
		"生日　%s　·　心情　%s"%[timeline.birthday(i),r.mood],
		address,
		"职业　%s　·　%s%s"%[r.job,r.get("role",""),"　·　"+society.workplace(int(r.get("work",-1))).name if society.workplace(int(r.get("work",-1))) else ""],
		"健康　%.0f / 100"%float(r.get("health",90.)),
		"此刻　"+("白天休息，入夜来访" if r.hidden else r.activity),
		"",
		"性格　"+r.trait,
		"心愿　"+r.wish,
		"爱好　"+str(r.favorite)+"　·　最爱的礼物　"+r.loved,
		"喜欢　"+"、".join(r.likes),
		"不喜欢　"+"、".join(r.dislikes),
		"",
		"钱包　%.1f 铜币　·　今日收入 %.1f　·　支出 %.1f"%[book.wallet,book.earned,book.spent],
		"日收入 %.1f　·　日常预算 %.1f　·　房租 %.1f"%[book.income,book.expense,book.rent]
	])
	var opts:Array=[["邻里关系",_relations.bind(i)],["收支明细",_ledger_page.bind(i)],[home.name,_travel.bind(int(home.id))],["小镇日历",_calendar],["居民手册",_roster]]
	if not r.hidden:opts.push_front(["去找"+r.name,_meet.bind(i)])
	hud.panel("%s · %s　%d 岁"%[r.name,r.job,int(r.age)],"\n".join(lines),opts,3)

func _relations(i:int):
	var r:Dictionary=residents[i]
	var opts:Array=[]
	for j in _neighbors(i):
		opts.append(["%s · %s　%.1f"%[residents[j].name,_bond(i,j),life.affinity(i,j)],_profile.bind(j)])
	opts.append(["返回"+r.name+"的档案",_profile.bind(i)])
	opts.append(["邻里近况",_social_news])
	var body:="和小橘　%s　·　好感 %.0f\n点图中的邻居切换视角，右侧可查看档案。"%[life.player_relationship(i),life.player_affinity(i)]
	var nodes:Array=[]
	for j in residents.size():
		nodes.append({"name":residents[j].name,"id":j,"center":j==i,"partner":j==r.partner,
			"score":life.player_affinity(i) if j==i else life.affinity(i,j),
			"label":life.player_relationship(i) if j==i else _bond(i,j),
			"action":_profile.bind(i) if j==i else _relations.bind(j)})
	hud.show_bonds(r.name+"的邻里关系",body+"\n"+life.next_friendship(i),nodes,opts)

func _ledger_page(i:int):
	var book:Dictionary=economy.ledger(i)
	var goods:=PackedStringArray()
	for item in book.stock:
		goods.append("%s × %d"%[item,int(book.stock[item])])
	var lines:=PackedStringArray([
		"钱包 %.1f 铜币　·　今日收入 %.1f　·　支出 %.1f"%[book.wallet,book.earned,book.spent],
		"库存　"+("、".join(goods) if not goods.is_empty() else "空空的"),
		"",
		"最近收支" if not book.transactions.is_empty() else "还没有收支记录。"
	])
	for entry:Dictionary in book.transactions:
		var when:=int(entry.minute)
		var change:="%+.1f"%float(entry.amount) if entry.amount!=0 else "收支持平"
		if int(entry.count)!=0:change+="　%s × %+d"%[entry.item,int(entry.count)]
		lines.append("第 %d 天 %02d:%02d　%s\n　%s　·　余额 %.1f"%[int(entry.day),floori(when/60.),when%60,entry.action,change,entry.balance])
	hud.panel(residents[i].name+"的小账本","\n".join(lines),[["返回档案",_profile.bind(i)],["居民手册",_roster]],2)

func _social_news():
	var events:=life.recent_social_events()
	var body:String=timeline.today(day)+"\n\n"
	body+="\n".join(events) if not events.is_empty() else "还没有新消息。去和邻居打个招呼吧。"
	hud.panel("邻里近况",body,[["居民手册",_roster],["小镇日历",_calendar]],2)

func _roster():
	var opts:Array=[]
	for i in residents.size():
		var r:Dictionary=residents[i]
		opts.append(["%s · %s　好感 %.0f"%[r.name,r.job,life.player_affinity(i)],_profile.bind(i)])
	opts.append(["邻里近况",_social_news])
	opts.append(["邻里纪念册",_album])
	opts.append(["小镇日历",_calendar])
	opts.append(["返回地图",_map])
	hud.panel("居民手册",timeline.today(day)+"\n选一位居民，查看喜好、邻里关系和小账本。",opts,2)

func _map():
	var opts:Array=[["居民手册",_roster],["小橘的家",_travel.bind(25)]]
	for id in [0,1,2,3,4,5,50,51,27,29,60,61,62,63,64,65,66]:
		opts.append([_title(id),_travel.bind(id)])
	opts.append(["回到村口",_enter.bind(-1,START)])
	hud.town_map(opts,town,homes,p if place<0 else _goal(place),season)

func _journal():
	var opts:Array=[]
	if night and visit>=0 and visit!=9:
		if pieces.is_empty():opts.append(["拜访暮暮",_meet.bind(8)])
		else:opts.append(["找下一片月光",_travel.bind(100+pieces[0])])
	for i in 6:
		var done:bool=int(progress[i])>=jobs.orders[i].size()
		opts.append([SHOPS[i]+("　已完成" if done else ("　继续" if progress[i]>=0 else "　接单")),_travel.bind(i)])
	opts.append(["开启新的一天",_confirm_day])
	hud.panel("镇民委托","到店和店主见面，再亲手把东西交给客人。",opts,2)

func _confirm_day():
	hud.panel("回家休息","明早六点起床，结清今天的收支。委托和未取饮品会重置，物品、交情、账本和已完成的故事保留。",[["睡到明天",_new_day],["再逛一会儿",hud.close]])

func _set_time(value:String):
	light=value
	if value=="night" and not night:phase=randi_range(0,6)
	_change()
	_save()

func _weather(value:String,kind:="light"):
	season_override=value
	season=_season_now()
	snow=kind
	_change()
	_save()

func _season_now()->String:
	if not SEASON_LOCK.is_empty():return SEASON_LOCK
	return Timeline.season_on(day) if season_override.is_empty() else season_override

func _music():
	music=not music
	$Music.playing=music
	_save()

func _settings():
	var manual:=not season_override.is_empty()
	var is_season:=func(v:String,k:String)->bool:return season_override==v and (v!="winter" or snow==k)
	var sections:Array=[
		{title="季节与天气",hint="手动季节不会改变日历日期",columns=3,items=[
			["跟随日历",_stay(_weather.bind("","heavy")),not manual],
			["冬 · 小雪",_stay(_weather.bind("winter")),is_season.call("winter","light")],
			["冬 · 大雪",_stay(_weather.bind("winter","heavy")),is_season.call("winter","heavy")]]},
		{title="时间与光照",hint="自然昼夜跟随时钟",columns=3,items=[
			["自然昼夜",_stay(_set_time.bind("auto")),light=="auto"],
			["白昼",_stay(_set_time.bind("day")),light=="day"],
			["夜色",_stay(_set_time.bind("night")),light=="night"]]},
		{title="画面",hint="滑雪、溜冰、滑板高速时的径向模糊",columns=3,items=[
			["动态模糊 · 开",_stay(func():motion_blur=true;_save()),motion_blur],
			["动态模糊 · 关",_stay(func():motion_blur=false;_save()),not motion_blur]]},
		{title="声音",columns=3,items=[
			["音乐 · 开",_stay(_music if not music else Callable()),music],
			["音乐 · 关",_stay(_music if music else Callable()),not music]]},
		{title="小镇",hint="日历、居民与存档",columns=3,items=[
			["小镇日历",_calendar],["居民手册",_roster],["存档管理",_slots]]}]
	hud.settings("设置",Timeline.today(day)+" · "+("手动季节" if manual else "跟随日历")+" · 存档 %d"%save_slot,sections,[["操作说明",_help],["开启新的一天",_confirm_day]])

func _stay(action:Callable)->Callable:
	return func():
		if action.is_valid():action.call()
		_settings()

func _slots():
	var opts:Array=[]
	for i in range(1,4):
		opts.append(["存档 %d%s"%[i," · 当前" if i==save_slot else ""],_switch.bind(i)])
	hud.panel("旅行手记","切换前会先保存当前进度。空位会从第一天开始。",opts)

func _switch(i:int):
	_save()
	_restore(i)
	_save()

func _help():
	hud.panel("小镇指南","WASD / 方向键移动，Shift 跑步，G 穿上或收起滑板（冬天是滑雪板，冰面上溜冰）。拖动环视，滚轮缩放，V 切换俯视，R 回正。\n\n点地面或房子自动步行。E 互动，点糖豆摸头，点小橘挥手。Esc 退出面板、取消路线或出门。\n\nC 日历，M 地图，N 居民，J 委托，B 背包，T 天气，L 往返湖边。船上按 E 抛竿，鱼漂下沉时再按 E。",[["去散步",hud.close]])

func _menu():
	var opts:Array=[
		["地图",_map],
		["小镇日历",_calendar],
		["今日委托",_journal],
		["背包",_open_bag],
		["居民手册",_roster],
		["视角",cam.toggle],
		["设置",_settings],
		["操作说明",_help],
	]
	hud.panel("小镇菜单","选择一个入口继续。键盘快捷键仍然有效。",opts,2)

func command(key:String):
	if work>0 or brew>0:return
	match key:
		"menu":_menu()
		"map":_map()
		"calendar":_calendar()
		"bag":_open_bag()
		"jobs":_journal()
		"roster":_roster()
		"help":_help()
		"clock","settings":_settings()
		"camera":cam.toggle()
		"equip":_toggle_equip()
		"exit":_leave()
		"action":_interact()
		"lake":_travel(28 if p.y < -23. and not room else 27)
		"reset":cam.reset_view()

const GATES = [0,1,2,3,4,5,25,50,51,60,61,62,63,64,65,66]
const MACHINE = Vector2(.72,-2.47)
const TOP = Vector2(3.86,-3.36)
const BOTTOM = Vector2(3.86,2.64)
const KEYS = {KEY_C:"calendar",KEY_M:"map",KEY_N:"roster",KEY_J:"jobs",KEY_B:"bag",KEY_G:"equip",KEY_V:"camera",KEY_R:"reset",KEY_L:"lake",KEY_T:"settings",KEY_H:"help",KEY_E:"action",KEY_SPACE:"action"}

func _height(q:Vector2)->float:
	if place in [25,26] and q.x>2.82:
		return 3.*clampf((1.6-q.y)/4.2,0.,1.)-(3. if place==26 else 0.)
	if not room and (nav.river(q) or nav.lake(q)) and not _pier(q):return -.05
	return 0.

func _pier(q:Vector2)->bool:
	return absf(q.x-town.bridgeX)<2.4 and q.y> -32.98 and q.y< -23.

func _mode(_fast:bool)->String:
	# Shift 只是跑步。滑板、滑雪、溜冰都要玩家主动装备（G 键或背包里使用）；
	# 只有水面划船是自动的。
	if room:return "walk"
	var ice:=season=="winter" and (nav.lake(p) or nav.river(p)) and not _pier(p)
	if nav.lake(p) and not _pier(p) and season!="winter":return "boat"
	if equip=="":return "walk"
	if ice:return "skate"
	if season=="winter":return "ski"
	return "board"

func _toggle_equip():
	if room:
		hud.toast("在室内不能用滑行装备")
		return
	var want:="滑雪板" if season=="winter" else "滑板"
	if equip!="":
		equip=""
		hud.toast("收起了"+want+"，Shift 跑步")
	else:
		if bag.slots.feet!=want:
			var held:Dictionary={}
			for it in bag.items:
				if it.name==want:held=it
			if held.is_empty():
				hud.toast("背包里没有"+want+"。")
				return
			bag.equip(held)
		equip="glide"
		hud.toast(("穿上滑雪板（冰面上就是溜冰）" if season=="winter" else "踩上滑板")+"，Shift 加速，再按 G 收起")
	ride=_mode(false)

func _starter_gear():
	for g in ["滑板","滑雪板","钓竿"]:
		if not bag.has(g):bag.add(g)
	if bag.slots.hand=="":
		for it in bag.items:
			if it.name=="钓竿":
				bag.equip(it)
				break

func _bag_stats()->Dictionary:
	return {"积分":score,"健康":"%.0f / 100"%health,"最长锦鲤":"%d 厘米"%record if record>0 else "还没钓到","出行":{"walk":"步行","board":"滑板","ski":"滑雪","skate":"溜冰","boat":"划船"}.get(ride,ride),"装备键":"G 穿上/收起滑行装备"}

func _open_bag():
	var view=preload("res://ui/backpack.gd").new()
	hud.modal(view)
	view.setup(bag,hud,_bag_stats())
	view.used.connect(_use_item.bind(view))
	view.dropped.connect(func(item):hud.toast("丢掉了"+Bag.label(item));_save())
	view.changed.connect(func():
		if equip!="" and bag.slots.feet not in ["滑板","滑雪板"]:equip=""
		_save())

func _use_item(item:String,view):
	var d:=Bag.info(item)
	match str(d.get("use","")):
		"eat","drink":
			bag.remove(item)
			var gain:=8. if d.use=="drink" else 6.
			health=minf(100.,health+gain)
			hud.toast("%s了%s，健康 +%.0f"%["喝" if d.use=="drink" else "吃",item,gain])
			view.set_stats(_bag_stats())
			_save()
		"read":
			hud.chat("一封信",item,[["收好",hud.close]])

const SKI_MAX := 8.2
const SKATE_MAX := 7.8
const SKATE_CRUISE := 4.4
const SKATE_PUSH := 1.9
const SKI_PUSH := 1.7
const FALL_TIME := 2.6

func _hero_fall(reason:String):
	tumble=FALL_TIME
	velocity=Vector2.ZERO
	glide=0.
	_cancel()
	var hurt:=3.+(100.-health)/40.
	health=maxf(0.,health-hurt)
	hud.toast("%s，健康 -%.0f（现在 %.0f）"%[reason,hurt,health])

func _move(dt:float):
	hold_door=maxf(0.,hold_door-dt)
	if tumble>0.:
		tumble=maxf(0.,tumble-dt)
		velocity=Vector2.ZERO
		return
	var stick:Vector2=hud.stick
	stick.x+=int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	stick.y+=int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	stick=stick.limit_length().rotated(-cam.view_yaw())
	var manual:=stick.length_squared()>.001
	if manual:
		if not route.is_empty():_cancel()
		fish=-1.
		pet=0.
	var auto:=not route.is_empty()
	var fast:bool=manual and (Input.is_key_pressed(KEY_SHIFT) or hud.fast)
	ride=_mode(fast)
	var speed:=1.78
	if ride=="board":speed=6.4 if fast else 4.4
	elif fast:speed=3.4 if room else 4.2
	elif auto:speed=2.65 if room else 4.6
	elif ride=="boat":speed=3.45
	elif ride=="skate":speed=4.08
	if auto:
		var delta:=route[0]-p
		stick=delta.normalized()
		if route.size()==1:speed=minf(speed,sqrt(22.*delta.length()))
	var accel:=12.5
	if ride in ["boat","skate"]:accel=5.3 if manual else 3.6
	var start:=p
	if auto:
		# At corners preserve the checked line segment, so even a fast turn clears the wall.
		var stride:=move_toward(velocity.length(),speed,dt*13.)
		p=p.move_toward(route[0],stride*dt)
		if p.distance_squared_to(route[0])<.0001:
			p=route[0]
			route.remove_at(0)
	elif ride=="skate":
		# 溜冰：冰面几乎没有摩擦，蹬冰慢慢加速；Shift 冲刺提高极速和蹬冰力度。
		# 速度越快转向越钝，松手后靠惯性长距离滑行。
		var s:=velocity.length()
		var heading:=velocity/s if s>.05 else Vector2(sin(yaw),cos(yaw))
		if manual:
			var want:=stick.normalized()
			if s<.6:heading=want  # 原地起步可以随意转向
			var turn:=heading.angle_to(want)
			var rate:=lerpf(4.2,1.5,clampf(s/SKATE_MAX,0.,1.))
			heading=heading.rotated(clampf(turn,-rate*dt,rate*dt))
			var top:=SKATE_MAX if fast else SKATE_CRUISE
			var push:=(SKATE_PUSH*1.6 if fast else SKATE_PUSH)*(1.-.55*s/SKATE_MAX)
			s=move_toward(s,top,push*dt) if s<top else move_toward(s,top,.9*dt)
			s-=absf(turn)*.8*dt*clampf(s/3.,0.,1.)
		s=move_toward(maxf(s,0.),0.,(.12 if manual else .32)*dt)
		velocity=heading*s
		p=nav.move(p,velocity*dt)
		glide=s
	elif ride=="ski":
		# 滑雪有惯性：蹬雪慢慢加速到最高速，速度越快转向越迟钝，急转会掉速。
		var s:=velocity.length()
		var heading:=velocity/s if s>.05 else Vector2(sin(yaw),cos(yaw))
		var carve:=0.
		if manual:
			var want:=stick.normalized()
			carve=heading.angle_to(want)
			var rate:=lerpf(3.4,1.0,clampf(s/SKI_MAX,0.,1.))
			heading=heading.rotated(clampf(carve,-rate*dt,rate*dt))
			s=move_toward(s,SKI_MAX,SKI_PUSH*(1. if fast else .55)*(1.-.6*s/SKI_MAX)*dt)
			s-=absf(carve)*1.4*dt
		s=move_toward(maxf(s,0.),0.,(0.45 if fast else 1.5)*dt)
		velocity=heading*s
		var before_move:=p
		p=nav.move(p,velocity*dt)
		glide=s
		if s>5.5 and absf(carve)>1.3 and randf()<.9*dt:
			_hero_fall("转得太急，小橘摔在雪里了")
		elif s>4. and p.distance_to(before_move)<s*dt*.25:
			_hero_fall("一头撞上了障碍，小橘摔倒了")
	else:
		velocity=velocity.move_toward(stick*speed,dt*accel)
		if fish>=0.:velocity=Vector2.ZERO
		p=nav.move(p,velocity*dt)
		glide=0.
		# 雪天走路偶尔会滑一跤；小橘年纪小，概率很低，健康差时更容易摔。
		if season=="winter" and not room and velocity.length()>1.:
			var risk:=0.00035*(1.+(100.-health)/45.)*clampf(velocity.length()/1.8,.5,2.)*(1.5 if snow=="heavy" else 1.)
			if randf()<risk*dt:_hero_fall("雪地太滑，小橘摔了一跤")
	velocity=(p-start)/maxf(.00001,dt)
	if velocity.length_squared()>.005:
		yaw=lerp_angle(yaw,atan2(velocity.x,velocity.y),1.-exp(-dt*(7. if ride=="boat" else 14.)))
	ride=_mode(fast)
	if auto and route.is_empty():
		var arrived:=dest
		_cancel()
		velocity=Vector2.ZERO
		_arrive(arrived)
		return
	if manual and hold_door<=0.:
		if place==25 and p.x>3.23 and p.y< -3.24 and stick.y<-.3:
			_arrive(54)
		elif place==26 and p.x>3.23 and p.y>= -1.99 and stick.y>.3:
			_arrive(54)
		elif room and absf(p.x)<1.2 and p.y>4.04 and stick.y>.45:
			_leave()
		elif not room:
			for id in GATES:
				if id in [50,51,66]:continue
				var to_door:=_goal(id)-p
				if to_door.length()<.82 and stick.dot((flat(buildings[id].position)-p).normalized())>.72:
					_arrive(id)
					break

func _tick(dt:float):
	var before:=int(minute)
	minute=minf(Timeline.END,minute+dt*2.)
	if minute>=Timeline.END and work<=0. and brew<=0.:
		_new_day()
		return
	if before!=int(minute):
		society.tick(int(minute),season=="winter")
		_settle(int(minute))
		if light=="auto" and before<Timeline.sunset(day) and minute>=Timeline.sunset(day):_change(false)
		else:_update_schedule()
		if int(minute)==1440:hud.toast("已经午夜，两点会自动休息。")
		var f:=Timeline.fair(day)
		if not f.is_empty() and int(minute)==f[1]:hud.toast(f[0]+"开场啦，按 C 查看日历。")
	_visit_tick(dt)
	var waiting:=dest-10 if dest>=10 and dest<10+residents.size() else focus
	# 21:00 全镇打烊回家；天黑只影响灯光，不再提前赶人回家。
	var sleeping:=minute>=Workplace.CLOSE and not _at_fair()
	life.heavy_snow=snow=="heavy"
	society.refresh_duty()
	var kiosk=society.workplace(Society.KIOSK)
	street.set_staff(kiosk.on_duty.keys() if kiosk.in_hours(int(minute)) else [],residents)
	if place>=0 and place<6 and work<=0. and not society.is_open(place,int(minute)):
		hud.toast(society.status(place,int(minute),residents))
		_leave()
	life.advance(dt,int(minute),season,sleeping,p if not room else Vector2(999.,999.),waiting)
	_check_odd_jobs()
	pet=maxf(0.,pet-dt)
	if work>0.:
		work+=dt
		if work>=float(jobs.orders[place][_job_step()].seconds):_finish_job()
	elif brew>0.:
		brew+=dt
		if brew>=3.4:
			brew=0.
			bag.add("家酿咖啡")
			_sound("success")
			hud.toast("小橘的手冲咖啡做好了。")
	else:_move(dt)
	if order>0. and order<5.65:
		order=minf(order+dt,5.65)
		if order>=5.65:
			_sound("arrive")
			hud.toast("瑞幸花园店 · "+drink+"可以取啦")
	if fish>=0.:
		if ride!="boat":fish=-1.
		else:
			var old:=fish
			fish+=dt
			if old<bite and fish>=bite:_sound("click")
			if fish>bite+1.55:
				fish=-1.
				hud.toast("鱼游走了，换个位置再试试吧。")
	life.follow(dt,p,velocity,ride=="boat")
	auto_save+=dt
	if auto_save>=10.:
		auto_save=0.
		_save()

func _process(delta:float):
	var dt:=minf(delta,.067)
	elapsed+=dt
	if not hud.opened():
		focus=-1
		_tick(dt)
	_present(dt)

func _present(dt:float):
	var idle:bool=hud.opened()
	var speed:=0. if idle else velocity.length()
	var k:=life.cat
	var step:=_job_step()
	var amount:=0.
	if step>=0:amount=clampf(work/float(jobs.orders[place][step].seconds),0.,1.)
	var carrying:bool=step>=0 and jobs.orders[place][step].type!="take"
	hero.position=xyz(p,_height(p))
	hero.rotation.y=yaw
	# 景深对焦在主角身上（原版第一人称对焦 3 米，这里是跟随视角）
	if land.grade:land.grade.material_override.set_shader_parameter("focus",cam.global_position.distance_to(hero.global_position+Vector3(0,1,0))*land.METRES_PER_UNIT)
	gear.position=hero.position
	gear.rotation.y=yaw
	kitty.position=gear.to_global(Vector3(0,.385,.83)) if ride=="boat" else xyz(k.pos,_height(k.pos))
	kitty.rotation.y=yaw+.28 if ride=="boat" else k.yaw
	hero.tumble=1.-tumble/FALL_TIME if tumble>0. else -1.
	hero.boost=Input.is_key_pressed(KEY_SHIFT) or hud.fast
	var rush:=smoothstep(4.6,7.8,speed) if ride in ["skate","ski","board"] and not room else 0.
	cam.speed_blur(rush if motion_blur else 0.,dt)
	hero.pose(elapsed,dt,speed,ride,kitty.global_position,pet,1. if carrying or work>0. or brew>0. else 0.,focus>=0)
	kitty.pose(elapsed,dt,0. if idle else k.speed,k.mood,pet,hero.global_position)
	gear.advance(elapsed,dt,ride,speed,hero.phase,fish/maxf(.01,bite) if fish>=0. else -1.)
	for i in people.size():
		var n:Node3D=people[i]
		var r:Dictionary=residents[i]
		n.visible=_guest_here(i)
		if not n.visible:continue
		var cooking:=false
		if r.atHome:
			var house=society.homes[r.home]
			var spot:Vector2=house.spot(i,str(r.activity)) if house.has_kitchen else Vector2(-1.22,-.48)
			cooking=spot==house.KITCHEN and focus!=i
			n.position=Vector3(spot.x,0,spot.y)
		else:n.position=xyz(r.pos,_height(r.pos))
		var off:=p-flat(n.position)
		var face:float=atan2(off.x,off.y) if (focus==i and not r.sheltered) or r.atHome else r.yaw
		if cooking:face=PI*.5
		n.tumble=1.-float(r.get("fall",0.))/life.FALL_TIME if float(r.get("fall",0.))>0. else -1.
		n.rotation.y=lerp_angle(n.rotation.y,face,1.-exp(-dt*11.))
		n.pose(elapsed,dt,0. if idle or r.atHome else r.speed,r.activity,focus==i or r.social_partner>=0)
	if room:
		room.advance(elapsed,dt,int(progress[place]) if place<6 else -1,amount)
	else:
		street.advance(elapsed,dt,order)
		fairground.advance(elapsed)
	var partner:Node3D=people[focus] if focus>=0 else null
	if focus==4 and residents[4].sheltered:partner=people[4].get_node("Body/Hips")
	if fish>=0.:partner=gear._float
	if room and place<6 and idle and room.guest and hud.is_chat():
		partner=room.guest
	cam.advance(dt,hero,partner,room!=null,buildings)
	land.advance(elapsed,dt,hero.global_position,cam)
	var location:=_title(place)
	if not room:
		if p.y< -23.:location="风铃湖" + (" · 冰上" if ride=="skate" else (" · 泛舟" if ride=="boat" else " · 码头"))
		elif absf(p.y-town.bridgeZ)<3.6 and p.x> -7.:location="锦鱼河"
	var objective:=""
	if step>=0:objective="%d / %d　%s"%[step+1,jobs.orders[place].size(),jobs.orders[place][step].label]
	elif night and visit==8:objective="把三片月光还给暮暮"
	elif night and pieces:objective="月光碎片　%d / 3"%[3-pieces.size()]
	elif place>=60 and not people.any(func(n):return n.visible):objective="主人出门了，晚些时候再来吧"
	if day==1 and not room and minute<420.:objective="07:00 迎风早市 · 按 C 查看日历"
	if not room and _at_story():objective="赴约 · "+timeline.active.title
	elif not room and _at_fair() and not timeline.has("fair"):objective=Timeline.fair(day)[0]+"　准备 %d/2"%_host_count()
	if brew>0.:objective="手冲咖啡　%d%%"%int(brew*100./3.4)
	interact_id=_nearby()
	var action:="" if idle or work>0. or brew>0. else _prompt(interact_id)
	hud.status(day,int(minute),season,night,location,score,objective,action,room!=null)

func _nearby()->int:
	if not route.is_empty():return -1
	if room:
		if p.y>3.45 and absf(p.x)<1.5:return 56
		if place<6:return 55 if _job_step()>=0 else 57
		if place==25:
			if p.distance_to(MACHINE)<1.8:return 52
			if p.x>2.78 or p.distance_to(BOTTOM)<2.15:return 54
		if place==26 and p.distance_to(TOP)<2.36:return 54
		if place==26 and p.distance_to(Vector2(-1.54,-.08))<1.55:return 70
	else:
		if ride=="boat":return 58
		if _at_story() and p.distance_to(timeline.active.site)<1.2:return 59
		if _at_fair() and p.distance_to(Timeline.PLAZA)<1.18:return 59
		if night:
			for id in pieces:
				if p.distance_to(SHARDS[id])<1.55:return 100+id
		for id in GATES:
			if p.distance_to(_goal(id))<1.47:return id
	var closest:=-1
	var dist:=2.45
	for i in people.size():
		if not _guest_here(i):continue
		var d:=p.distance_to(flat(people[i].position))
		if d<dist:
			closest=10+i
			dist=d
	return closest

func _prompt(id:int)->String:
	if id<0:return ""
	if id>=100:return "拾起月光"
	if id==70:return "睡到明天"
	if id==59:return "赴约 · "+timeline.active.title if _at_story() else Timeline.fair(day)[0]
	if id==66:return "看看旧站长椅"
	if id>=60 or id==25 or id<6:return "进入"+_title(id)
	if id<10+residents.size():return "和"+residents[id-10].name+"聊聊"
	match id:
		50:return "取"+drink if order>=5.65 else ("等待咖啡师" if order>0. else "点饮品")
		51:return "取信"
		52:return "冲一杯咖啡"
		54:return "上楼" if place==25 else "下楼"
		55:return jobs.orders[place][_job_step()].label
		56:return "出门"
		57:return "和"+_host(place)+"聊聊" if progress[place]>=0 else "询问客人的委托"
		58:return "抛竿" if fish<0. else ("提竿！" if fish>=bite else "等鱼上钩…")
	return ""

func _interact():
	var id:=_nearby()
	if id<0:return
	velocity=Vector2.ZERO
	match id:
		70:_confirm_day()
		54:
			_stairs()
		58:
			if fish<0.:
				fish=0.
				bite=randf_range(2.,5.3)
			elif fish>=bite:
				var length:=randi_range(16,75)
				record=maxi(record,length)
				score+=1
				fish=-1.
				_sound("success")
				hud.toast("钓到 %d 厘米的锦鲤，放它回湖里啦！"%length)
				_save()
			else:
				fish=-1.
				hud.toast("提早了，再试一次吧。")
		_:_arrive(id)

func _stairs():
	_go(Vector2(3.86,-1.88) if place==26 else TOP,54)

func _pet_cat():
	pet=1.3
	life.pet()
	velocity=Vector2.ZERO
	if ride!="boat":
		var to:=flat(kitty.position)-p
		yaw=atan2(to.x,to.y)

func _hit(at:Vector2,pos:Vector3,height:float,radius:float)->bool:
	if cam.is_position_behind(pos):return false
	var a:Vector2=cam.unproject_position(pos+Vector3.UP*radius)
	var b:Vector2=cam.unproject_position(pos+Vector3.UP*maxf(height-radius,radius+.01))
	var side:Vector2=cam.unproject_position(pos+cam.global_basis.x*radius+Vector3.UP*radius)
	return Geometry2D.get_closest_point_to_segment(at,a,b).distance_to(at)<maxf(14.,side.distance_to(a))

func _pick(at:Vector2):
	if _hit(at,kitty.position,.54,.34):
		_cancel()
		if p.distance_to(life.cat.pos)>1.45:
			life.pet()
			_go(Vector2(life.cat.pos).move_toward(p,.78),53)
		else:_pet_cat()
		return
	if _hit(at,hero.position,2.17,.43):
		hero.wave()
		return
	if not room and night:
		for j in pieces.size():
			if _hit(at,stars[j].position-Vector3.UP*.26,.52,.38):
				_travel(100+pieces[j])
				return
	for i in people.size():
		if _guest_here(i) and _hit(at,people[i].position,2.14,.48):
			_meet(i)
			return
	var ray:Vector3=cam.project_ray_normal(at)
	var eye:Vector3=cam.project_ray_origin(at)
	var hit=Plane(Vector3.UP,0.).intersects_ray(eye,ray)
	if room:
		if place<6:
			if _hit(at,room.guest.position,2.3,.5) or _hit(at,room.keeper.position,2.3,.5):
				if _job_step()<0:_accept()
				else:_job_action()
				return
			if _job_step()>=0:
				var goal:Array=jobs.orders[place][_job_step()].point
				if _hit(at,Vector3(goal[0],goal[1]-.42,goal[2]),.98,.69):
					_job_action()
					return
		if place==25 and _hit(at,Vector3(.72,.79,-3.43),1.18,.64):
			_go(MACHINE,52)
			return
		if hit!=null:
			if place in [25,26] and hit.x>2.86 and hit.x<5.17 and hit.z<2.4:
				_stairs()
				return
			if absf(hit.x)<1.54 and hit.z>4.13:
				_go(Vector2(0,3.97),56)
				return
	else:
		if _hit(at,xyz(_goal(51)),1.72,.48):
			_travel(51)
			return
		var pick:=-1
		var near:=INF
		for id in buildings:
			var node:Node3D=buildings[id]
			if not node.visible:continue
			var ext:=Vector3(3.82,6.62,3.27)
			if id>=60:ext=Vector3(3.43,5.58,2.79)
			match id:
				0:ext=Vector3(3.42,9.6,3.32)
				3:ext=Vector3(7.4,1.2,6.1)
				25:ext=Vector3(4.31,8.2,3.55)
				50:ext=Vector3(4.18,4.56,2.51)
				66:ext=Vector3(1.48,2.34,.66)
			var bounds:=AABB(Vector3(-ext.x,0,-ext.z),Vector3(2.*ext.x,ext.y,2.*ext.z))
			var contact=bounds.intersects_ray(node.to_local(eye),node.global_basis.inverse()*ray)
			if contact==null:continue
			var d:=eye.distance_to(node.to_global(contact))
			if d<near:
				near=d
				pick=id
		if pick>=0 and (hit==null or eye.distance_to(hit)>=near-.01):
			_travel(pick)
			return
	if hit!=null:_go(flat(hit))

func _unhandled_input(event:InputEvent):
	if event is InputEventKey and event.pressed and not event.echo:
		var code:Key=event.keycode
		if hud.opened():
			if code==KEY_ESCAPE:hud.close()
			elif code>=KEY_1 and code<=KEY_9:hud.choose(code-KEY_1)
			elif code in [KEY_ENTER,KEY_SPACE,KEY_E] and hud.is_chat():hud.choose(0)
			return
		if code==KEY_ESCAPE:
			if not route.is_empty():_cancel()
			elif fish>=0.:fish=-1.
			elif room and work<=0. and brew<=0.:_leave()
			else:command("settings")
		elif KEYS.has(code):command(KEYS[code])
		return
	if hud.opened() or work>0. or brew>0.:
		pressed=false
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:cam.zoom_by(-.8*event.factor)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:cam.zoom_by(.8*event.factor)
			MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT:
				if event.pressed:angle_drag=0.
				elif pressed and angle_drag<6. and event.button_index==MOUSE_BUTTON_LEFT:_pick(event.position)
				pressed=event.pressed
	elif event is InputEventMouseMotion and pressed:
		if event.button_mask==0:
			pressed=false
			return
		angle_drag+=event.relative.length()
		if angle_drag>=6.:cam.orbit(event.relative)

func _settle(until:int):
	for event in economy.tick(until):
		if event.type=="trade":
			life.adjust_affinity(event.buyer,event.seller,.35,"买了"+event.item)

func _check_odd_jobs():
	for i in 8:
		var r:Dictionary=residents[i]
		var out:Dictionary=r.get("outing",{})
		if out.is_empty() or r.stop!=out.key or r.pos.distance_to(out.point)>.3:continue
		if out.key.begins_with("job") and economy.reward(i,1.6,"杂货铺临工","odd"):
			r.activity="拿到工钱，清点零钱"
		if out.key.begins_with("bells"):economy.reward(i,2.,"旧站修铃","bells")

func _at_fair()->bool:
	return Timeline.is_fair(day,int(minute))

func _at_story()->bool:
	return not timeline.active.is_empty() and not _at_fair()

func _update_schedule():
	timeline.plan(residents,life,int(minute),night,season=="winter" and snow=="heavy")
	fairground.sync(Timeline.PLAZA,Timeline.season_on(day) if _at_fair() else "",night)

func _open_mail()->String:
	var text:String=NOTES[(day-1)%NOTES.size()]
	if not bag.has(text):bag.add(text)
	if day>=5 and not timeline.badges.has("post"):
		timeline.badges.post=true
		bag.add("邮戳明信片")
		text+="\n棉棉附了一张旧站明信片。去问问她那封没有门牌的信吧。"
	if day>=113 and not timeline.badges.has("stall"):
		timeline.badges.stall=true
		bag.add("铜风铃")
		text+="\n星铃的修铃摊开张了。他寄来了第一串铜铃。"
	if day>=225 and not timeline.badges.has("album"):
		timeline.badges.album=timeline.seen.size()
		bag.add("邻里纪念册")
		text+="\n大家把你们的 %d 段故事装订成一册。"%timeline.seen.size()
	_save()
	return text

func _calendar(first:=0):
	if first<1:first=day-Timeline.date(day)+1
	var cells:Array=[]
	for d in range(first,first+28):
		cells.append({"day":Timeline.date(d),"label":timeline.label(d),"festival":not Timeline.fair(d).is_empty(),"today":d==day,"past":d<day,"action":_date_details.bind(d)})
	var opts:Array=[]
	if first>1:opts.append(["上一季",_calendar.bind(first-28)])
	opts.append(["下一季",_calendar.bind(first+28)])
	opts.append(["今天",_date_details.bind(day)])
	opts.append(["居民手册",_roster])
	if _at_story() or _at_fair():opts.push_front(["去赴约" if _at_story() else "前往会场",_visit_activity])
	var title:="第 %d 年　%s月"%[Timeline.year(first),Timeline.NAMES[Timeline.month(first)]]
	var summary:=Timeline.today(day)+"\n"+timeline.almanac(day)+"\n\n"+("场景季节已手动切换，日历照常前进。" if not season_override.is_empty() else "每季 28 天。点选日期查看安排。")
	hud.show_calendar(title,summary,cells,opts)

func _date_details(d:int):
	var opts:Array=[]
	var text:=timeline.almanac(d)
	if d==day:
		if _at_fair() or _at_story():opts.append(["前往现场",_visit_activity])
		if _at_story():
			text+="\n正在赴约 · "+timeline.active.title
			opts.append(["取消约见",_cancel_story])
		if Timeline.fair(d).is_empty():
			var c:=Timeline.club(d)
			opts.append(["去碰面地点",_walk_outside.bind(Vector2(26.7,6.8) if season=="winter" and snow=="heavy" else c[1])])
		else:opts.append(["去风车广场",_walk_outside.bind(Timeline.PLAZA)])
		if d>=5:opts.append(["去取信",_travel.bind(51)])
		opts.append(["明天再见",_confirm_day])
	var birth:=Timeline.born(d)
	if birth>=0:opts.append([residents[birth].name+"的档案",_profile.bind(birth)])
	opts.append(["返回月历",_calendar.bind(d-Timeline.date(d)+1)])
	hud.panel(Timeline.today(d),text,opts,2)

func _walk_outside(to:Vector2):
	_leave()
	_go(to)

func _friend_menu(i:int):
	var r:Dictionary=residents[i]
	var event:=Stories.next(i,life.player_affinity(i),timeline.seen)
	var opts:Array=[["分一份早餐" if i==4 and (bag.has("热牛奶") or bag.has("栗子面包")) else "从背包选礼物",_choose_gift.bind(i)]]
	var detail:String="我最近迷上了"+r.favorite+"。"
	if r.wallet<r.expense:detail="钱袋轻了，明早得去杂货铺问问还有没有活。"
	if not timeline.active.is_empty():opts.append(["继续赴约",_visit_activity])
	elif not event.is_empty():
		detail+=" 我有件事想和"+residents[event.other].name+"商量，你能一起去吗？"
		opts.append([event.title,_invite.bind(i)])
	else:detail+=" "+("下次见面，咱们再聊。" if life.player_affinity(i)>=50 else "有空再来坐坐呀。")
	opts.append(["再聊聊",_talk.bind(i)])
	hud.chat("%s · 好感 %.1f"%[r.name,life.player_affinity(i)],detail,opts)

func _choose_gift(i:int):
	var block:=timeline.gift_block(i)
	if not block.is_empty():
		_answer(i,block)
		return
	var opts:Array=[]
	var listed:={}
	for item in bag.names():
		if item in NOTES or item=="邻里纪念册" or listed.has(item) or Bag.info(item).kind in ["装备","信件"]:continue
		listed[item]=true
		opts.append(["%s × %d"%[item,bag.count(item)],_give.bind(i,item)])
	var text:="本周已送 %d 份。每天一份，每周两份，周日刷新。"%timeline.gift_count(i)
	if Timeline.born(day)==i:text="生日礼物会让对方印象更深，今天不受周限。"
	if opts.is_empty():text="背包还没有礼物。去店里做委托，或到咖啡亭取一杯热牛奶。"
	opts.append(["先不送",_friend_menu.bind(i)])
	hud.panel("送给"+residents[i].name,text,opts,2)

func _give(i:int,item:String):
	if not _guest_here(i) or not bag.has(item) or not timeline.record_gift(i,item):return
	bag.remove(item)
	economy.gift(i,item)
	var reaction:=Preferences.gift_score(residents[i],item)
	if i<society.residents.size():society.residents[i].mind.remember(day,int(minute),"小橘送了我"+item)
	var birthday:=Timeline.born(day)==i
	var points:=reaction*(3 if birthday else 1)
	var previous:=life.player_affinity(i)
	var after:=life.adjust_player_affinity(i,points,("生日礼物 · " if birthday else "收到")+item)
	var line:="谢谢你特意带来"+item+"。"
	if reaction==8 and i<Preferences.REACTIONS.size():line=Preferences.REACTIONS[i]
	elif reaction<0:line="谢谢你的心意。其实，我不太喜欢"+item+"。下次陪我坐坐就好。"
	elif reaction==5:line=item+"！你竟然记得我喜欢这个。"
	if i==4 and item in ["热牛奶","栗子面包"]:
		line="我把这一半留给明早。你看，这是我在旧站捡到的星星。"
		people[4].show_star()
		score+=1
	if birthday:line="你记得我的生日！"+line
	hero.wave()
	_sound("arrive")
	_save()
	hud.chat("%s · 好感 %+.1f"%[residents[i].name,after-previous],line,[["再聊两句",_friend_menu.bind(i)],["明天见",hud.close]])

func _invite(i:int):
	var event:=Stories.next(i,life.player_affinity(i),timeline.seen)
	if event.is_empty() or not timeline.active.is_empty():return
	if _at_fair():
		_answer(i,"先一起逛完今天的集市吧。散场之后，咱们再碰头。")
		return
	# 预留冬夜从镇子另一端走来的时间。
	if minute>=1380.:
		_answer(i,"已经过了晚上十一点，明天再约吧。")
		return
	timeline.active={"who":i,"other":event.other,"key":event.key,"title":event.title,"site":Timeline.STORY_SPOTS[i]}
	_update_schedule()
	_visit_tick(0.)
	_save()
	_visit_activity()

func _cancel_story():
	if dest==59:_cancel()
	timeline.active.clear()
	_update_schedule()
	_visit_tick(0.)
	_save()

func _visit_activity():
	if not (_at_fair() or _at_story()):return
	_leave()
	_go(timeline.active.site if _at_story() else Timeline.PLAZA,59)

func _story_ready()->bool:
	if room or not _at_story():return false
	var a:=timeline.active
	if p.distance_to(a.site)>2.7:return false
	for i in [a.who,a.other]:
		if not _guest_here(i) or residents[i].pos.distance_to(a.site)>1.65:return false
	return true

func _host_count()->int:
	var f:=Timeline.fair(day)
	if f.is_empty():return 0
	return int(timeline.has("host",f[3]))+int(timeline.has("host",f[4]))

func _activity():
	if room:return
	if _at_story():
		if _story_ready():_play_story()
		else:hud.toast("等两位邻居都走到这里，再按 E 开始。")
		return
	if not _at_fair() or p.distance_to(Timeline.PLAZA)>1.4:return
	var f:=Timeline.fair(day)
	var opts:Array=[]
	for i in [f[3],f[4]]:
		if timeline.has("host",i):continue
		if residents[i].pos.distance_to(Timeline.PLAZA)<3.:
			opts.append(["找"+residents[i].name,_meet.bind(i)])
	if timeline.has("fair"):
		hud.toast("今天的纪念品已经领过啦。")
		return
	if _host_count()==2:
		hud.chat(f[0],"两边都准备好了。来吧，小橘！",[[f[7],_finale]])
	elif opts.is_empty():hud.toast("筹备人还在来广场的路上，等他们到了再按 E。")
	else:
		opts.append(["在这里等",hud.close])
		hud.panel(f[0],timeline.almanac(day)+"\n筹备进度 %d / 2"%_host_count(),opts)

func _finale():
	if not _at_fair() or _host_count()!=2 or not timeline.mark("fair"):return
	var f:=Timeline.fair(day)
	life.adjust_affinity(f[3],f[4],4.,f[0])
	timeline.badges[f[0]]=day
	bag.add(f[8])
	score+=5
	hero.wave()
	_sound("success")
	hud.toast(f[0]+" · 收到了"+f[8]+"，积分 +5")
	_save()

func _play_story():
	if not _story_ready():return
	var a:=timeline.active
	var event:=Stories.next(a.who,life.player_affinity(a.who),timeline.seen)
	if event.is_empty() or event.key!=a.key:
		_cancel_story()
		return
	focus=a.who
	var diff:Vector2=residents[focus].pos-p
	yaw=atan2(diff.x,diff.y)
	var opts:Array=[]
	for pair in event.choices:opts.append([pair[0],_resolve_story.bind(event,pair)])
	hud.chat(residents[focus].name+" · "+event.title,event.line,opts)

func _resolve_story(event:Dictionary,choice:Array):
	if not _story_ready() or timeline.seen.has(event.key):return
	var i:int=timeline.active.who
	timeline.seen[event.key]={"day":day,"choice":choice[0],"reply":choice[1],"title":event.title,"who":i}
	life.adjust_player_affinity(i,choice[2],event.title)
	life.adjust_affinity(i,event.other,choice[3],event.title)
	if event.key=="prince_apprentice" and choice[2]>5.:economy.reward(4,2.5,"帮松果整理零件",event.key)
	if event.key=="prince_pay":economy.reward(4,5.,"花铃订单",event.key)
	if event.key=="bat_chime" and choice[2]>5.:bag.add("铜风铃")
	timeline.active.clear()
	_update_schedule()
	_sound("success")
	_save()
	hud.chat(residents[i].name+" · "+event.title,choice[1],[["收进纪念册",hud.close]])

func _album():
	var lines:=PackedStringArray()
	var counts:={}
	for memory in timeline.seen.values():
		counts[memory.who]=int(counts.get(memory.who,0))+1
		lines.append("%s　%s · %s\n小橘说「%s」\n%s"%[Timeline.today(memory.day),residents[memory.who].name,memory.title,memory.choice,memory.reply])
	if lines.is_empty():lines.append("和邻居聊天，送一份喜欢的礼物。好感达到 20 和 50 时，见面聊聊，再约上另一位邻居。")
	var opts:Array=[]
	for i in residents.size():
		var hint:=Stories.next(i,life.player_affinity(i),timeline.seen)
		var status:String=hint.title if not hint.is_empty() else "%d / 2"%counts.get(i,0)
		opts.append([residents[i].name+" · "+status,_profile.bind(i)])
	opts.append(["居民手册",_roster])
	hud.panel("邻里纪念册　%d / 18"%timeline.seen.size(),"\n\n".join(lines),opts,2)
