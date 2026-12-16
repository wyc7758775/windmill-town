extends SceneTree
# 居民社会模拟：按游戏节奏跑一整天 + 三个大雪天，检查作息、营业、摔跤与对话。
# 用法：Godot --headless --path . --script $PWD/tools/verify_society.gd
const Life=preload("res://game/life.gd")
const Paths=preload("res://game/paths.gd")
const Society=preload("res://game/society/society.gd")
const LocalVoice=preload("res://game/society/local_voice.gd")
var nav:=Paths.new()
var life:=Life.new()
var society:=Society.new()
var town:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/town.json"))
var roster:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/residents.json"))
var homes:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/homes.json"))
var errors:=0
var checks:=0
func check(ok:bool,why:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<=20:print("FAILED: ",why)
func door_of(id:int)->Vector2:
	if id==50:return Vector2(town.kiosk.counter[0],town.kiosk.counter[1])
	return Vector2(town.spots[id].goal[0],town.spots[id].goal[1])
func run(from:float,to:float,season:String,snapshots:Dictionary)->Dictionary:
	var minute:=from
	var seen:={}
	var dt:=.25
	while minute<to:
		var before:=int(minute)
		minute+=dt*2.
		if int(minute)!=before:society.tick(int(minute),season=="winter")
		society.refresh_duty()
		life.advance(dt,int(minute),season,minute>=1260,Vector2(999,999),-1)
		for at in snapshots:
			if before<int(at) and int(minute)>=int(at):seen[at]=snapshots[at].call(int(minute))
	return seen
func _init():
	nav.setup(town,homes)
	society.setup(roster,homes)
	life.society=society
	life.door_of=door_of
	life.setup(roster,homes,nav.pathfind,nav.valid)
	life.place_now(360)
	# 每户都有厨房，除星铃（流浪）外人人有家
	for a in society.residents:
		if a.data.kind in ["prince"]:check(a.is_homeless(),"星铃露宿")
		elif a.data.kind!="bat":check(a.home!=null and a.home.has_kitchen,a.data.name+" 有带厨房的家")
	for id in [0,1,2,3,4,5,50]:check(society.owner_of(id)>=0,"店铺 %d 有店主"%id)
	var snaps:={
		370:func(m):return roster.filter(func(r):return r.kind!="bat" and r.kind!="prince" and not r.atHome).map(func(r):return r.name),
		560:func(m):return [0,1,2,3,4,5,50].filter(func(id):return not society.is_open(id,m)),
		755:func(m):return {"bakery":society.is_open(1,m),"baker_home":roster[1].atHome},
		725:func(m):return {"kiosk":society.is_open(50,m),"xm":roster[11].atHome,"as":roster[12].get("atWork",false)},
		800:func(m):return {"kiosk":society.is_open(50,m),"xm":roster[11].get("atWork",false),"as":roster[12].atHome},
		1100:func(m):return roster.filter(func(r):return r.get("work",-1)>=0 and r.age<60 and not r.atHome).map(func(r):return r.name+":"+r.activity),
		1400:func(m):return {"out":roster.filter(func(r):return r.kind!="bat" and r.phase!="rest").map(func(r):return r.name+" "+str(r.pos)+" "+r.activity),"open":[0,1,2,3,4,5,50].filter(func(id):return society.is_open(id,m))},
	}
	var seen:=run(360,1440,"spring",snaps)
	check(seen[370].is_empty(),"清晨都在家做早饭: "+str(seen[370]))
	check(seen[560].is_empty(),"上午九点店铺全部开门，未开: "+str(seen[560]))
	check(not seen[755].bakery and seen[755].baker_home,"午饭时栗栗回家，面包店午休: "+str(seen[755]))
	check(seen[725].kiosk and seen[725].xm and seen[725].as,"小满吃饭时阿树守亭: "+str(seen[725]))
	check(seen[800].kiosk and seen[800].xm and seen[800].as,"阿树吃饭时小满守亭: "+str(seen[800]))
	check(seen[1100].size()>=3,"晚饭时年轻店主在家: "+str(seen[1100]))
	check(seen[1400].out.is_empty(),"23:20 全员到家: "+str(seen[1400].out))
	check(seen[1400].open.is_empty(),"21:00 后全部打烊")
	# 大雪天摔跤：按年龄统计
	var falls:={"young":0,"senior":0}
	var exposure:={"young":0.,"senior":0.}
	var health_before:Array=roster.map(func(r):return float(r.health))
	for d in 5:
		society.new_day()
		life.place_now(360)
		var minute:=360.
		while minute<1260.:
			minute+=.5
			if int(minute*2)%2==0:society.tick(int(minute),true)
			society.refresh_duty()
			life.heavy_snow=true
			for r in roster:
				if float(r.speed)>0.3 and r.kind!="bat":exposure["senior" if int(r.age)>=60 else "young"]+=.25
				if float(r.get("fall",0.))>2.5:
					falls["senior" if int(r.age)>=60 else "young"]+=1
					r.fall=2.49
			life.advance(.25,int(minute),"winter",false,Vector2(999,999),-1)
	var rate_young:float=falls.young/maxf(1.,exposure.young)*60.
	var rate_senior:float=falls.senior/maxf(1.,exposure.senior)*60.
	print("snow falls ",falls," walking seconds ",exposure," per-minute young %.3f senior %.3f"%[rate_young,rate_senior])
	check(falls.senior+falls.young>0 and rate_senior>rate_young,"老人每分钟摔跤概率更高")
	var young_risk:float=society.residents[3].fall_risk(true,1.4)
	var senior_risk:float=society.residents[7].fall_risk(true,1.4)
	check(senior_risk>young_risk*3.,"同速下老人风险是年轻人三倍以上 %.5f vs %.5f"%[senior_risk,young_risk])
	var hurt:=0
	for i in roster.size():if float(roster[i].health)<health_before[i]:hurt+=1
	var low:float=roster.map(func(r):return float(r.health)).min()
	society.new_day()
	check(roster.map(func(r):return float(r.health)).min()>low,"睡一觉健康回升")
	# 对话：同一个人在不同状态下说的话不同
	var voice:=LocalVoice.new()
	var said:={}
	for state in [{"activity":"在厨房做午饭","motive":society.residents[1].motive(730),"health":90,"needs":{"hunger":80}},{"activity":"在店里忙","motive":"店里离不开人。","health":35,"needs":{"energy":20}}]:
		var ctx:={"speaker":{"name":"栗栗","partner":"柚柚"},"state":state,"relation":{"affinity":40},"world":{"minute":730,"season":"winter","snow":"heavy"},"memory":[],"situation":{"type":"greet"},"samples":{"lines":roster[1].lines,"choices":roster[1].choices}}
		voice.speak(ctx,func(reply):said[state.activity]=reply.line)
	check(said.size()==2 and said.values()[0]!=said.values()[1] and not said.values()[0].is_empty(),"对话随状态变化 "+str(said))
	print(said)
	print("SOCIETY checks=",checks," errors=",errors)
	quit()
