extends RefCounted

# Absolute game day is the only calendar key. A weather override never advances it.
const SEASONS := ["spring","summer","autumn","winter"]
const NAMES := ["春","夏","秋","冬"]
const WEEK := ["周一","周二","周三","周四","周五","周六","周日"]
const START := 360
const END := 1560
const PLAZA := Vector2(0,8.2)
const DAYS := [3,47,14,52,64,9,92,105,83,31,70,98,20]
const MAIL := {5:"旧站来信",113:"修铃摊来信",225:"纪念册来信"}
# Each fair uses a pair of hosts. Talk to both at the square before joining the finale.
# annual day -> name, opening, closing, hosts, two activities, finale, souvenir
const FAIRS := {
	1:["迎风早市",420,780,0,5,"替新居民盖邮戳","分发窗台花种","把花种装进欢迎信","花种"],
	12:["燕子归巢日",540,900,5,4,"给旧站种报春花","替花盆挂风铃","在旧站系上黄丝带","铜风铃"],
	23:["风筝画会",780,1120,2,3,"给风筝描云","替风筝收紧渔线","放飞一对燕尾风筝","画片"],
	38:["青梅茶席",660,960,6,1,"试泡青梅茶","给邻居切茶点","把茶点分给邻居","姜茶"],
	55:["水灯夜航",1200,1410,3,0,"校对河道星图","给水灯写祝福","沿着星图点亮河灯","邮戳明信片"],
	70:["麦香长桌",600,960,1,6,"摆好栗子面包","把新茶斟满","合上长桌的最后一块木板","栗子面包"],
	82:["旧物铃集",1020,1320,4,7,"调试铜风铃","从旧钟拆出齿轮","让旧站的风铃重新响起","小齿轮"],
	93:["雪地印章会",540,840,7,2,"刻一枚雪花章","给雪花章上色","在初雪画册上盖章","画片"],
	108:["围炉夜话",1080,1380,6,4,"给过路人煮茶","把长椅挪近火炉","和大家围炉交换心愿","热牛奶"]
}
# Repeating circles share a destination but have separate places to stand.
const CLUBS := [
	["旧站花坛",Vector2(1.6,19.1),5,4,"替花苗换土","修理花坛的旧风铃"],
	["邮局校时",Vector2(7.8,2.05),0,7,"核对投递时间","校准邮局挂钟"],
	["河岸写生",Vector2(8.7,-9.8),2,3,"画河上的倒影","给画纸标星位"],
	["面包试吃",Vector2(-26.3,7.45),1,6,"切开新口味面包","给面包配茶"],
	["旧站茶摊",Vector2(2.1,18.7),6,4,"分给街坊姜茶","替奶奶搭茶摊"],
	["花田调色",Vector2(7.9,17.7),2,5,"调出麦穗的颜色","采集花瓣做染料"],
	["桥畔观星",Vector2(12.8,-9.6),3,7,"推算星星的位置","校对怀表走时"]
]
const STORY_SPOTS := [Vector2(1.65,19),Vector2(-25.7,7.52),Vector2(7.9,17.7),Vector2(8.3,-9.4),Vector2(1.65,19),Vector2(-12,25.8),Vector2(27.7,10.9),Vector2(7.9,2.4),Vector2(0,8.2),Vector2(-18.34,-14.62),Vector2(-7.33,5.56),Vector2(-4.7,21.62),Vector2(-4.7,21.62)]
var day:=1
var seen:Dictionary={}
var active:Dictionary={}
var _daily:Dictionary={}
var _gifts:Dictionary={}
var _week:=0
var _names:Array=[]
var memories:Dictionary={}
var badges:Dictionary={}

func setup(roster:Array,now:int,saved:Dictionary={}):
	_names=roster.map(func(r):return r.name)
	day=now
	seen=saved.get("seen",{}).duplicate(true)
	memories=saved.get("memories",{}).duplicate(true)
	badges=saved.get("badges",{}).duplicate(true)
	_week=floori(day/7.)
	_gifts=saved.get("gifts",{}).duplicate() if int(saved.get("week",-1))==_week else {}
	var same:bool=int(saved.get("day",-1))==day
	_daily=saved.get("daily",{}).duplicate() if same else {}
	active=saved.get("active",{}).duplicate(true) if same else {}

func snapshot()->Dictionary:
	return {"day":day,"seen":seen,"memories":memories,"week":_week,"gifts":_gifts,"daily":_daily,"active":active,"badges":badges}.duplicate(true)

func next_day(life):
	for i in _names.size():
		var score:float=life.player_affinity(i)
		if not has("talk",i) and score>0. and score<100.:
			life.adjust_player_affinity(i,-.25)
		if (day+1)%7==0 and gift_count(i)>=2:
			life.adjust_player_affinity(i,1.,"这周常来往")
	day+=1
	if day%7==0:_gifts.clear()
	_week=floori(day/7.)
	_daily.clear()
	active.clear()
	life.set_day(day)

static func year(d:int)->int:return 1+floori((d-1)/112.)
static func annual(d:int)->int:return (d-1)%112+1
static func month(d:int)->int:return floori((annual(d)-1)/28.)
static func date(d:int)->int:return (d-1)%28+1
static func season_on(d:int)->String:return SEASONS[month(d)]
static func sunset(d:int)->int:return [1200,1200,1140,1080][month(d)]
static func today(d:int)->String:return "第%d年　%s月 %d 日　%s"%[year(d),NAMES[month(d)],date(d),WEEK[(d-1)%7]]
static func clock(m:int)->String:return "%02d:%02d"%[floori(m/60.)%24,m%60]
static func birthday(i:int)->String:return "%s月 %d 日"%[NAMES[month(DAYS[i])],date(DAYS[i])]
static func born(d:int)->int:return DAYS.find(annual(d))
static func fair(d:int)->Array:return FAIRS.get(annual(d),[])
static func club(d:int)->Array:return CLUBS[(d-1)%7]
static func is_fair(d:int,m:int)->bool:
	var f:=fair(d)
	return not f.is_empty() and m>=f[1] and m<f[2]

func label(d:int)->String:
	var f:=fair(d)
	var events:=PackedStringArray()
	if not f.is_empty():events.append(f[0])
	if born(d)>=0:events.append(_names[born(d)]+"生日")
	if MAIL.has(d):events.append(MAIL[d])
	return " · ".join(events)

func almanac(d:int)->String:
	var f:=fair(d)
	var c:=club(d)
	var line:="13:00–15:00　%s · %s、%s"%[c[0],_names[c[2]],_names[c[3]]]
	if not f.is_empty():
		line="%s–%s　%s · 风车广场\n找到%s和%s，再到彩旗下参加收尾活动。"%[clock(f[1]),clock(f[2]),f[0],_names[f[3]],_names[f[4]]]
	if born(d)>=0:
		line+="\n%s生日，%s。"%[_names[born(d)],"入夜后找他" if born(d)==8 else "下午三点半到广场庆生"]
	if MAIL.has(d):line+="\n"+MAIL[d]+"，去银杏邮筒看看。"
	return line

func has(kind:String,i:int=-1)->bool:
	return _daily.has(kind+str(i))

func mark(kind:String,i:int=-1)->bool:
	if has(kind,i):return false
	_daily[kind+str(i)]=true
	return true

func gift_count(i:int)->int:
	return int(_gifts.get(str(i),0))

func gift_block(i:int)->String:
	if has("gift",i):return "今天已经送过了。明天再来吧。"
	if gift_count(i)>=2 and born(day)!=i:return "本周已经送过两次。周日刷新，生日还能加送一份。"
	return ""

func record_gift(i:int,item:String)->bool:
	if not gift_block(i).is_empty():return false
	mark("gift",i)
	_gifts[str(i)]=gift_count(i)+1
	memories[str(i)]={"item":item,"day":day}
	return true

func _place(roster:Array,i:int,point:Vector2,text:String,key:String):
	roster[i].outing={"key":key+str(day),"point":point,"action":text}

func plan(roster:Array,life,m:int,night:bool,heavy:bool):
	for r in roster:
		r.outing={}
		r.mood="手头有点紧" if r.wallet<r.expense else r.disposition
	var f:=fair(day)
	var folk:Array=[]
	for i in roster.size():
		if roster[i].kind!="bat":folk.append(i)
	if is_fair(day,m):
		for n in folk.size():
			var i:int=folk[n]
			var angle:=TAU*n/float(folk.size())
			var action:String=f[0]+" · 和街坊逛集市"
			if i==f[3]:action=f[5]
			elif i==f[4]:action=f[6]
			_place(roster,i,PLAZA+Vector2(sin(angle),cos(angle))*(2.32+.5*(n%2)),action,"festival")
		return
	if m>=780 and m<900 and f.is_empty() and not night:
		var c:=club(day)
		var site:Vector2=Vector2(26.7,6.8) if heavy else c[1]
		for n in 2:
			_place(roster,c[n+2],site+Vector2(.69*(n*2-1),0),c[n+4]+("（避雪）" if heavy else ""),"club"+str(heavy))
	if m>=600 and m<675 and not night:
		for i in folk:
			var r:Dictionary=roster[i]
			if i==4 and day>=113:
				_place(roster,i,Vector2(2.1,19),"在旧站摆摊修铃","bells")
			elif float(r.wallet)<float(r.expense)*1.5:
				_place(roster,i,Vector2(-7.38+(i%9)*.28,5.45),"到杂货铺找零工","job")
	if m>=930 and m<1030 and not night and born(day)>=0 and born(day)<roster.size() and roster[born(day)].kind!="bat":
		var who:=born(day)
		var friend:=-1
		for j in folk:
			if j!=who and (friend<0 or life.affinity(who,j)>life.affinity(who,friend)):friend=j
		_place(roster,who,PLAZA+Vector2(-.7,0),"过生日，等朋友来","birthday")
		_place(roster,friend,PLAZA+Vector2(.7,0),"给"+roster[who].name+"庆生","party")
	if not active.is_empty():
		for i in [active.who,active.other]:
			if i==8:continue
			var point:Vector2=active.site+Vector2(-.77 if i==active.who else .77,0)
			_place(roster,i,point,"赴约 · "+active.title,"story"+active.key)
