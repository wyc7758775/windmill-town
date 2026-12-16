extends SceneTree
const TL=preload("res://game/timeline.gd")
const Life=preload("res://game/life.gd")
const Pref=preload("res://game/preferences.gd")
const Law=preload("res://game/economy.gd")
const Hearts=preload("res://game/heart_stories.gd")
const Paths=preload("res://game/paths.gd")
const Society=preload("res://game/society/society.gd")
var society:=Society.new()
var cal:=TL.new()
var nav:=Paths.new()
var life:=Life.new()
var books:=Law.new()
var errors:=0
var checks:=0
var roster:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/residents.json"))
var homes:Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/homes.json"))
func check(ok:bool,why:String):
	checks+=1
	if ok:return
	errors+=1
	if errors<=15:print("FAILED: ",why)
func _init():
	nav.setup(JSON.parse_string(FileAccess.get_file_as_string("res://assets/town.json")),homes)
	Pref.setup(roster)
	society.setup(roster,homes)
	life.society=society
	life.door_of=door_of
	life.setup(roster,homes,nav.pathfind,nav.valid)
	cal.setup(roster,1)
	books.setup(roster)
	var fairs:=0
	var birthdays:=0
	var trades:=0
	var seen:={}
	for i in roster.size():
		var r:Dictionary=roster[i]
		check(Pref.gift_score(r,r.loved)==8 and Pref.gift_score(r,r.dislikes.back())<0,r.name+" gifts")
		check(Hearts.next(i,19.9,seen).is_empty(),r.name+" early")
		for level in [20.,50.]:
			var event:=Hearts.next(i,level,seen)
			check(not event.is_empty() and event.other!=i and event.choices.size()==2,r.name+" story")
			for answer in event.choices:check(answer.size()==4,"choices")
			seen[event.key]=true
		check(Hearts.next(i,100.,seen).is_empty(),r.name+" repeat")
	check(seen.size()==2*roster.size(),"two stories each")
	for d in [113,225]:
		check(cal.label(d).contains("迎风早市") and cal.label(d).contains(TL.MAIL[d]),"mail label "+str(d))
		check(cal.almanac(d).count("迎风早市")==1 and cal.almanac(d).contains(TL.MAIL[d]),"mail details "+str(d))
	for d in range(1,226):
		var season:=TL.season_on(d)
		books.begin_day(d,season)
		nav.set_winter(season=="winter")
		check(day_ok(d),"calendar "+str(d))
		check(not cal.almanac(d).is_empty(),"almanac")
		var b:=TL.born(d)
		if b>=0:birthdays+=1
		var f:=TL.fair(d)
		if f.size():
			fairs+=1
			check(TL.is_fair(d,f[1]) and not TL.is_fair(d,f[2]),"clock")
		if d<=3:check(cal.record_gift(0,"热牛奶"),"birthday over weekly limit "+str(d))
		if d==1:check(not cal.record_gift(0,"热牛奶"),"same day")
		if d==4:check(not cal.record_gift(0,"热牛奶"),"weekly")
		if d==7:check(cal.gift_count(0)==0,"sunday")
		for m in [360,600,720,780,930,960,1020,1200,1350,1559]:
			for e in books.tick(m):
				if e.type=="trade":
					trades+=1
					life.adjust_affinity(e.buyer,e.seller,.35,"午餐")
			cal.plan(roster,life,m,m>=TL.sunset(d),season=="winter")
			for r in roster:
				check(r.wallet>=0 and r.wallet==books.ledger(roster.find(r)).wallet,"wallet "+r.name)
				if not r.outing.is_empty():
					check(nav.valid(r.outing.point),"spot "+str(r.outing.point)+" "+r.name)
		check(books.tick(1560).is_empty(),"repeat settlement")
		if d==1:
			life.adjust_player_affinity(4,22.,"测试")
			save_roundtrip()
		if d<225:cal.next_day(life)
	check(TL.year(225)==3 and fairs==19 and birthdays==2*roster.size() and trades>0,"year 3")
	print("calendar ",fairs," fairs / ",birthdays," birthdays / ",trades," trades")
	print("simulation of actual routes")
	for winter in [false,true]:
		var season:="winter" if winter else "spring"
		nav.set_winter(winter)
		for stage in 2*roster.size():
			var i:=stage%roster.size()
			cal.setup(roster,2)
			var entry:Array=Hearts.STORIES[i][floori(stage/float(roster.size()))]
			var friend:int=entry[3]
			var spot:Vector2=TL.STORY_SPOTS[i]
			check(nav.valid(spot),"invalid story "+str(spot))
			cal.active={"key":entry[0],"title":entry[1],"who":i,"other":friend,"site":spot}
			cal.plan(roster,life,900,false,winter)
			for step in range(650):life.advance(.1,900,season,false,spot,-1)
			for j in [i,friend]:
				if j!=8:check(spot.distance_to(roster[j].pos)<1.65,"story unreachable "+str(i)+" "+str(j)+" "+str(roster[j].pos))
		cal.active.clear()
		cal.plan(roster,life,1400,true,winter)
		for step in 1500:life.advance(.1,1400,season,true,Vector2(99,99),-1)
		for i in walkers():check(roster[i].phase=="rest","going home "+roster[i].name)
		for stage in 2*roster.size():
			var i:=stage%roster.size()
			var entry:Array=Hearts.STORIES[i][floori(stage/float(roster.size()))]
			var friend:int=entry[3]
			var spot:Vector2=TL.STORY_SPOTS[i]
			cal.active={"key":entry[0],"title":entry[1],"who":i,"other":friend,"site":spot}
			cal.plan(roster,life,1300,true,winter)
			for step in 900:life.advance(.1,1300,season,true,spot,-1)
			for j in walkers():
				if j in [i,friend]:
					check(roster[j].phase=="day" and spot.distance_to(roster[j].pos)<1.65,"night appointment "+entry[0]+" "+roster[j].name)
				else:
					check(roster[j].phase=="rest","uninvited "+entry[0]+" "+roster[j].name)
			cal.active.clear()
			cal.plan(roster,life,1400,true,winter)
			for step in 950:life.advance(.1,1400,season,true,Vector2(99,99),-1)
			for j in walkers():check(roster[j].phase=="rest","home after "+entry[0]+" "+roster[j].name+" "+str(roster[j].pos))
		cal.setup(roster,55)
		cal.plan(roster,life,1210,true,winter)
		for step in 700:life.advance(.1,1210,season,false,Vector2(99,99),-1)
		for i in walkers():check(not roster[i].atHome and TL.PLAZA.distance_to(roster[i].pos)<3.,"festival "+roster[i].name)
	print("NEIGHBORS checks=",checks," errors=",errors)
	quit(1 if errors else 0)
func day_ok(d:int):
	return cal.day==d and TL.date(d)==(d-1)%28+1 and TL.annual(d)==(d-1)%112+1
func save_roundtrip():
	var cfg:=ConfigFile.new()
	cfg.set_value("sim","r",{"e":books.snapshot(),"s":life.social_state(),"t":cal.snapshot()})
	var result:=ConfigFile.new()
	check(result.parse(cfg.encode_to_text())==OK,"config")
	var state:Dictionary=result.get_value("sim","r")
	var before:float=roster[4].wallet
	life.setup(roster,homes,nav.pathfind,nav.valid)
	life.restore_social_state(state.s)
	books.setup(roster,state.e)
	cal.setup(roster,1,state.t)
	check(life.player_affinity(4)==22 and not cal.record_gift(0,"热牛奶") and books.tick(1560).is_empty() and is_equal_approx(roster[4].wallet,before),"restore")

# 除暮暮（夜行，由 town 管理）外的全部居民
func walkers()->Array:
	var out:=[]
	for i in roster.size():
		if roster[i].kind!="bat":out.append(i)
	return out

const SPOTS:=[Vector2(-22.6,-16.8),Vector2(-26.3,8.25),Vector2(-7.4,5.4),Vector2(-13.2,22.6),Vector2(25.9,8.4),Vector2(7.9,2.1)]
func door_of(id:int)->Vector2:
	var town:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/town.json"))
	if id==50:return Vector2(town.kiosk.counter[0],town.kiosk.counter[1])
	return Vector2(town.spots[id].goal[0],town.spots[id].goal[1])
