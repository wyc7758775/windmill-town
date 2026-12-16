extends RefCounted

# 所有平面坐标按 (x, z) 保存。每个家庭的成员共享地址，抵达点各自留出空间。
var people: Array
# Society 持有居民对象（Resident）、住宅（Home）和营业场所（Workplace）；
# 每位居民自己决定饭点回家、上班、打烊，Life 负责走路、避让和社交。
var society
var heavy_snow := false
var door_of: Callable
# 居民的关系、会面和偏好是运行时状态。财政原始数据统一存放在 residents.json，
# 由 game/economy.gd 负责结算，Life 只读取，不复制一套钱包。
var relation_graph: Array[Dictionary] = []
var player_relation: Array[float] = []
var _day := 1
var _social_clock := 0.0
var _social_events: Array[String] = []
var _social_pairs_today: Dictionary = {}

var cat: Dictionary = {"pos":Vector2.ZERO,"yaw":0.0,"mood":"watch","speed":0.0}
var _pathfind: Callable
var _valid: Callable
var _outside_valid: Callable
var _outside_path: Callable
var _cat_path := PackedVector2Array()
var _pause := 0.0
var _replan := 0.0
var _touch := 0.0
var _pace := 0.0
var _side := 1.0
var _sprint := false
var _outing := 0.0
var _idles := 0

func setup(roster: Array, homes: Array, pathfind: Callable, valid: Callable) -> void:
	people = roster
	_pathfind = pathfind
	var engine := valid.get_object()
	_valid = Callable(engine,"cat_valid") if engine and engine.has_method("cat_valid") else valid
	_outside_valid = Callable(engine,"outdoor_valid") if engine and engine.has_method("outdoor_valid") else valid
	_outside_path = Callable(engine,"outdoor_pathfind") if engine and engine.has_method("outdoor_pathfind") else pathfind
	for i in people.size():
		var r: Dictionary = people[i]
		var spawn := Vector2(r.x, r.z)
		r.pos = _nearest(spawn, spawn)
		r.yaw = 0.0
		r.speed = 0.0
		r.atHome = false
		r.sheltered = false
		r.activity = "刚出门"
		r.hidden = r.kind == "bat"
		r.partner = -1 if r.partner == null else int(r.partner)
		r.stop = ""
		r.route = PackedVector2Array()
		r.wait = 0.8 + i * 0.43
		r.target = r.pos
		r.phase = "day"
		r.reply = ""
		r.home = -1
		r.door = r.pos
		r.idx = i
		r.enter = ""
		r.inside = ""
		for index in homes.size():
			var h: Dictionary = homes[index]
			if not h.members.has(i) and not h.members.has(float(i)):
				continue
			r.home = index
			var door := Vector2(h.goal[0],h.goal[1])
			if int(r.partner) >= 0:
				door.y += -0.59 if i < int(r.partner) else 0.59
			r.door = _nearest(door,door)
			# 清晨六点大家都在家里做早饭
			if r.kind != "bat":
				r.pos = r.door
				r.target = r.door
			break
	_init_social_records()

## 读档或开局时，把正在上班/在家吃饭的居民直接放到对应地点，避免开门时店里没人。
func place_now(minute: int) -> void:
	if not society:
		return
	for i in people.size():
		var r: Dictionary = people[i]
		if r.kind == "bat" or i >= society.residents.size():
			continue
		var choice: Dictionary = society.residents[i].decide(minute,door_of)
		var enter: String = choice.get("enter","")
		if enter.is_empty():
			continue
		var at: Vector2 = r.door if enter == "home" else _nearest(choice.point,r.pos)
		r.pos = at
		r.target = at
		r.route = PackedVector2Array()
		r.stop = str(choice.key)
		r.enter = enter
		r.inside = choice.get("inside","")
		r.activity = r.inside
		r.atHome = enter == "home"
		r.atWork = enter == "work"

func _init_social_records() -> void:
	_day = 1
	_social_clock = 0.
	relation_graph.clear()
	player_relation.clear()
	_social_events.clear()
	_social_pairs_today.clear()
	for i in people.size():
		var r:Dictionary = people[i]
		relation_graph.append({})
		player_relation.append(_score(r.get("player_affinity",0.)))
		r.player_affinity = player_relation[i]
		r.social_partner = -1
		r.social_pause = 0.
		r.relationships = relation_graph[i]
	for i in people.size():
		for j in range(i+1,people.size()):
			var a:Dictionary = people[i]
			var b:Dictionary = people[j]
			# 老相识由职业、日程和过往故事确定。陌生邻居从共同兴趣开始。
			var common := 0
			for item in a.get("likes",[]):
				if item in b.get("likes",[]):common+=1
			var declared:Dictionary = a.get("connections",{})
			var other:Dictionary = b.get("connections",{})
			var bond := _score(declared.get(b.kind,other.get(a.kind,10.+4.*common)))
			if a.partner==j:bond=88.
			relation_graph[i][str(j)] = bond
			relation_graph[j][str(i)] = bond

func _score(value:Variant) -> float:
	if not (value is float or value is int) or not is_finite(float(value)):return 0.
	return clampf(float(value),0.,100.)

func _remember(entry:String) -> void:
	_social_events.push_front("第 %d 天　%s"%[_day,entry])
	if _social_events.size()>12:_social_events.pop_back()

func player_affinity(i:int) -> float:
	return player_relation[i] if i>=0 and i<player_relation.size() else 0.

func adjust_player_affinity(i:int,amount:float,reason:="") -> float:
	if i<0 or i>=player_relation.size() or not is_finite(amount):return 0.
	var before := player_relation[i]
	var value := _score(before+amount)
	player_relation[i] = value
	people[i].player_affinity = value
	if not reason.is_empty() and value!=before:
		_remember("小橘和%s · %s　好感 %.1f → %.1f"%[people[i].name,reason,before,value])
	return value

func player_relationship(i:int) -> String:
	var v:=player_affinity(i)
	if v>=75:return "知心好友"
	if v>=45:return "好朋友"
	if v>=20:return "熟悉的邻居"
	return "刚认识"

func next_friendship(i:int) -> String:
	var score:=player_affinity(i)
	for stage in [[20,"熟悉的邻居"],[45,"好朋友"],[75,"知心好友"]]:
		if score<stage[0]:
			return "再增加 %s 点好感，成为%s"%[str(snappedf(stage[0]-score,.1)),stage[1]]
	return "已经是知心好友啦"

func affinity(a:int,b:int) -> float:
	if a<0 or a>=relation_graph.size():return 0.
	return float(relation_graph[a].get(str(b),0.))

func adjust_affinity(a:int,b:int,amount:float,reason:="") -> float:
	if a<0 or b<0 or a>=people.size() or b>=people.size() or a==b or not is_finite(amount):return 0.
	var before:=affinity(a,b)
	var value:=_score(before+amount)
	relation_graph[a][str(b)]=value
	relation_graph[b][str(a)]=value
	if not reason.is_empty() and value!=before:
		_remember("%s和%s · %s　交情 %.1f → %.1f"%[people[a].name,people[b].name,reason,before,value])
	return value

func relationship(a:int,b:int) -> String:
	if a>=0 and a<people.size() and b>=0 and people[a].partner==b:return "夫妻"
	var v:=affinity(a,b)
	if v>=75:return "挚友"
	if v>=45:return "好友"
	if v>=20:return "熟人"
	if v<5:return "有点疏远"
	return "点头之交"

func profile(i:int) -> Dictionary:
	if i<0 or i>=people.size():return {}
	var r:Dictionary=people[i]
	return {
		"name":r.name,"job":r.job,"personality":r.trait,"favorite":r.get("favorite",""),
		"likes":r.get("likes",[]).duplicate(),"dislikes":r.get("dislikes",[]).duplicate(),
		"wallet":float(r.get("wallet",0.)),"income":float(r.get("income",0.)),"expense":float(r.get("expense",0.)),
		"mood":r.get("mood","平静"),"player_affinity":player_affinity(i),
		"player_relationship":player_relationship(i),"relationships":relation_graph[i].duplicate()
	}

func social_state() -> Dictionary:
	return {"relations":relation_graph.duplicate(true),"player_relation":player_relation.duplicate(),
		"events":_social_events.duplicate(),"day":_day,"met":_social_pairs_today.duplicate()}

func restore_social_state(state:Dictionary) -> void:
	var relations:Array=state.get("relations",[])
	var scores:Array=state.get("player_relation",[])
	for i in people.size():
		if i<scores.size():
			player_relation[i]=_score(scores[i])
			people[i].player_affinity=player_relation[i]
		if i>=relations.size() or not relations[i] is Dictionary:continue
		for j in range(i+1,people.size()):
			if not relations[i].has(str(j)):continue
			var value:=_score(relations[i][str(j)])
			relation_graph[i][str(j)]=value
			relation_graph[j][str(i)]=value
	_social_events.clear()
	for entry in state.get("events",[]):
		if _social_events.size()>=12:break
		_social_events.append(str(entry))
	_day=maxi(1,int(state.get("day",_day)))
	_social_pairs_today=state.get("met",{}).duplicate()

func recent_social_events() -> Array[String]:
	return _social_events.duplicate()

func set_day(day:int) -> void:
	if _day==maxi(1,day):return
	_day=maxi(1,day)
	_social_pairs_today.clear()
	_social_clock=0.
	for r in people:
		_resume(r)

func _pair(a:int,b:int) -> String:
	return "%d/%d"%[mini(a,b),maxi(a,b)]

func like_score(i:int,topic:String) -> float:
	if i<0 or i>=people.size() or topic.is_empty():return 0.
	var r:Dictionary=people[i]
	if topic==r.get("favorite",""):return 1.
	if topic in r.get("likes",[]):return .72
	if topic in r.get("dislikes",[]):return -.72
	return 0.

func _resume(r:Dictionary) -> void:
	if r.social_partner<0:return
	r.activity=r.before_chat
	r.social_pause=0.
	r.social_partner=-1

func _pause_for_chat(i:int,j:int,topic:String) -> void:
	var r:Dictionary=people[i]
	r.social_partner=j
	r.before_chat=r.activity
	r.activity="和%s聊%s"%[people[j].name,topic]
	r.speed=0.
	r.social_pause=2.6

func _available(i:int,focus:int) -> bool:
	var r:Dictionary=people[i]
	return i!=focus and r.kind!="bat" and not r.hidden and not r.atHome and not r.sheltered and r.social_partner<0 and r.phase=="day"

func _social_step(dt:float,focus:int) -> void:
	_social_clock+=dt
	if _social_clock<.55:return
	_social_clock=0.
	for i in people.size():
		if not _available(i,focus):continue
		var a:Dictionary=people[i]
		for j in range(i+1,people.size()):
			if not _available(j,focus) or _social_pairs_today.has(_pair(i,j)):continue
			var b:Dictionary=people[j]
			var offset:Vector2=b.pos-a.pos
			if offset.length_squared()>3.42 or offset.length_squared()<.32:continue
			# Do not chat through fences or across a canal.
			if not _outside_valid.call(a.pos+offset*.5):continue
			var speaker:Dictionary=a if (_day+i+j)%2==0 else b
			var listener:=j if speaker==a else i
			var topic:=str(speaker.get("favorite",speaker.job))
			var shared:Array=[]
			for subject in speaker.get("likes",[]):
				if like_score(listener,subject)>0.:shared.append(subject)
			if not shared.is_empty():topic=str(shared[(_day+i+j)%shared.size()])
			var delta:=.8+like_score(listener,topic)*1.5
			_social_pairs_today[_pair(i,j)]=true
			adjust_affinity(i,j,delta,"聊起"+topic)
			_pause_for_chat(i,j,topic)
			_pause_for_chat(j,i,topic)
			break

func _nearest(goal: Vector2, fallback: Vector2, outside := true) -> Vector2:
	var predicate := _outside_valid if outside else _valid
	if predicate.call(goal):
		return goal
	for ring in range(1, 20):
		for i in 16:
			var probe := goal + Vector2.RIGHT.rotated(i * TAU / 16.0) * ring * 0.24
			if predicate.call(probe):
				return probe
	return fallback

func _route(start: Vector2, goal: Vector2, outside := true) -> PackedVector2Array:
	var request := _outside_path if outside else _pathfind
	var points: PackedVector2Array = request.call(start,goal)
	while not points.is_empty() and start.distance_to(points[0]) < 0.035:
		points.remove_at(0)
	return points

func _plan(r: Dictionary, key: String, point: Vector2, action: String) -> void:
	if key == r.stop:
		return
	r.stop = key
	# 换了计划就从屋里/店里出来（人就站在门口）
	r.atWork = false
	if r.phase == "day":
		r.atHome = false
	r.target = _nearest(point,r.pos)
	r.route = _route(r.pos,r.target)
	r.activity = action
	r.reply = ""

func _schedule(r: Dictionary, minute: int, snow: bool, night: bool) -> void:
	var i := int(r.get("idx",-1))
	var out:Dictionary = r.get("outing",{})
	var invited:bool = str(out.get("key","")).begins_with("story")
	if night and not invited:
		# Keep the rest of the town asleep when just two people meet at night.
		var alone:bool = r.partner>=0 and str(people[r.partner].get("outing",{}).get("key","")).begins_with("story")
		if r.phase == "day":
			r.phase = "meet" if int(r.partner)>=0 and not alone and not people[r.partner].atHome else "return"
			r.wait = 0.0
		if r.phase == "meet" and (alone or people[r.partner].phase in ["return","rest"]):r.phase="return"
		if r.phase == "meet":
			var meet: Array = r.schedule.back()
			_plan(r,"meet",Vector2(meet[1],meet[2]),meet[3])
		elif r.phase == "return":
			var title := "回家"
			if r.kind == "prince":
				title = "去旧站长椅过夜"
			elif int(r.partner) >= 0:
				title = "和%s一起回家" % people[r.partner].name
			_plan(r,"home",r.door,title)
		return
	if r.phase != "day":
		r.atHome = false
		r.sheltered = false
		r.phase = "day"
		r.wait = 0.0
		r.stop = ""
	var outing:Dictionary=r.get("outing",{})
	if outing.get("point") is Vector2:
		r.enter = ""
		_plan(r,str(outing.key),outing.point,str(outing.action))
		return
	if society and i>=0 and i<society.residents.size():
		var choice:Dictionary = society.residents[i].decide(minute,door_of)
		if not choice.is_empty():
			r.enter = choice.get("enter","")
			r.inside = choice.get("inside","")
			_plan(r,str(choice.key),choice.point,str(choice.action))
			return
	r.enter = ""
	var slot := 0
	for n in range(1,r.schedule.size()):
		if int(r.schedule[n][0]) > minute:
			break
		slot = n
	var key := str(slot) + ("w" if snow else "d")
	if r.stop == key:
		return
	var stop: Array = r.schedule[slot]
	var winter: Dictionary = r.get("winterStops",{})
	if snow and winter.has(str(slot)):
		var special: Array = winter[str(slot)]
		_plan(r,key,Vector2(special[0],special[1]),special[2])
	else:
		_plan(r,key,Vector2(stop[1],stop[2]),stop[3])

func _face(r: Dictionary, point: Vector2, dt: float) -> void:
	var dir: Vector2 = point - r.pos
	if dir.length_squared() > 0.0001:
		r.yaw = lerp_angle(float(r.yaw),atan2(dir.x,dir.y),1.0-exp(-8.0*dt))

const FALL_TIME := 2.6

func _tumble(r: Dictionary) -> void:
	r.fall = FALL_TIME
	r.speed = 0.0
	r.before_fall = r.activity
	r.activity = "在雪地上滑了一跤"
	var hurt := 2.0+maxf(0.,float(r.get("age",30))-20.)/12.
	r.health = clampf(float(r.get("health",90.))-hurt,0.,100.)
	_remember("%s在雪地上摔了一跤，健康 -%.0f"%[r.name,hurt])
	if society and int(r.get("idx",-1))>=0:
		society.residents[int(r.idx)].mind.remember(_day,0,"在雪地上摔了一跤，健康掉了 %.0f"%hurt)

func _arrive(r: Dictionary, dt: float) -> void:
	r.speed = move_toward(float(r.speed),0.0,7.0*dt)
	if r.phase == "day" and r.get("enter","") == "home" and r.home >= 0:
		if not r.atHome:
			r.atHome = true
			r.activity = r.get("inside","在家")
			if str(r.stop).begins_with("meal") and society:
				society.residents[int(r.idx)].eat(str(r.stop).substr(4))
		return
	if r.phase == "day" and r.get("enter","") == "work":
		if not r.get("atWork",false):
			r.atWork = true
			r.activity = r.get("inside","在店里忙")
		return
	if r.phase == "return":
		r.phase = "rest"
		r.sheltered = r.kind == "prince"
		r.atHome = not r.sheltered
		r.activity = "在旧站长椅歇脚" if r.sheltered else "在家休息"
		r.reply = r.arrival
	elif int(r.partner) >= 0:
		var spouse: Dictionary = people[r.partner]
		var here: Vector2 = r.pos
		if here.distance_to(spouse.pos) < 2.0:
			_face(r,spouse.pos,dt)
			r.reply = r.reunion

func _walk(r: Dictionary, i: int, dt: float, hero: Vector2, snow: bool) -> void:
	var pos: Vector2 = r.pos
	var path: PackedVector2Array = r.route
	if path.is_empty():
		if pos.distance_to(r.target) < 0.12:
			_arrive(r,dt)
		else:
			r.route = _route(pos,r.target)
			r.wait = 0.36
			r.speed = 0.0
		return
	var next: Vector2 = path[0]
	_face(r,next,dt)
	var health := float(r.get("health",90.))
	var pace: float = float(r.get("pace",1.4)) * (0.85 if snow else 1.0) * lerpf(0.78,1.0,health/100.)
	if r.phase == "return" and int(r.partner) >= 0:
		var mate: Dictionary = people[r.partner]
		pace = minf(pace,float(people[int(r.partner)].get("pace",1.4)) * (0.85 if snow else 1.0))
		# 走快的那位会等老伴跟上，绕开障碍的那位继续走。
		if pos.distance_to(mate.pos) > 1.9 and pos.distance_to(r.door)+0.25 < Vector2(mate.pos).distance_to(mate.door):
			pace *= 0.36
	# 年轻居民路远时小跑赶路，快到时放慢成步行；老人始终步行。
	# 雪天路滑，谁都不跑
	if not snow and int(r.get("age",30)) < 50 and not (r.phase == "return" and int(r.partner) >= 0):
		var left := pos.distance_to(next)
		for k in range(1,path.size()):
			left += path[k-1].distance_to(path[k])
		if left > 18.0:
			r["running"] = true
		elif left < 6.0:
			r["running"] = false
		if r.get("running",false):
			pace *= 2.15
	else:
		r["running"] = false
	if path.size() == 1:
		pace = minf(pace, sqrt(7.0*pos.distance_to(next)))
	r.speed = move_toward(float(r.speed),pace,dt*4.6)
	# 雪地随机摔跤：年龄、健康和速度决定概率（Resident.fall_risk）
	if snow and society and float(r.speed) > 0.3 and i < society.residents.size():
		if randf() < society.residents[i].fall_risk(heavy_snow,float(r.speed))*dt:
			_tumble(r)
			return
	var motion := pos.move_toward(next,dt*float(r.speed))
	var closest := pos.distance_to(hero)
	var obstacle := hero
	for other in people:
		if other == r or other.hidden or other.atHome:
			continue
		var d := pos.distance_to(other.pos)
		if d < closest:
			closest = d
			obstacle = other.pos
	# 遇到行人时先尝试从旁边经过，狭窄门口始终保留原有可行路线。
	if closest < 0.85 and motion.distance_to(obstacle) < closest and pos.distance_to(next) > 0.86:
		var across := (next-pos).normalized().orthogonal()
		if across.dot(obstacle-pos)>0.0:
			across = -across
		var bypass := motion.lerp(pos+across*float(r.speed)*dt,0.68)
		if _outside_valid.call(bypass):
			motion = bypass
	if not _outside_valid.call(motion):
		r.route = _route(pos,r.target)
		r.wait = 0.2
		r.speed = 0.0
		return
	r.pos = motion
	if motion.distance_to(next) < 0.025:
		r.pos = next
		path.remove_at(0)
		r.route = path

func advance(dt: float, minute: int, season: String, night: bool, hero: Vector2, focus: int) -> void:
	var snow := season == "winter"
	if not night:_social_step(dt,focus)
	for i in people.size():
		var r: Dictionary = people[i]
		if r.kind == "bat":
			continue
		if float(r.get("fall",0.)) > 0.:
			r.fall = maxf(0.,float(r.fall)-dt)
			r.speed = 0.0
			if r.fall <= 0.:
				r.activity = r.get("before_fall",r.activity)
			continue
		if r.atHome and r.phase == "day" or r.get("atWork",false):
			_schedule(r,minute,snow,night)
			continue
		if not _outside_valid.call(r.pos):
			r.pos = _nearest(r.pos,r.door)
			r.route = _route(r.pos,r.target)
		if r.sheltered:
			r.yaw = lerp_angle(float(r.yaw),-PI/2,1.0-exp(-dt*8))
		if r.social_partner>=0:
			var other:int=r.social_partner
			r.social_pause-=dt
			if r.social_pause>0. and not night and i!=focus and other!=focus:
				_face(r,people[other].pos,dt)
				continue
			_resume(r)
		if i == focus:
			r.speed = 0.0
			if not r.sheltered and Vector2(r.pos).distance_to(hero) < 2.55:
				_face(r,hero,dt)
			continue
		_schedule(r,minute,snow,night)
		if r.phase == "rest":
			r.speed = 0.0
		elif float(r.wait) > 0.0:
			r.wait -= dt
		else:
			_walk(r,i,dt,hero,snow)
	# 两个人都到达约定地点后再一起出发。
	if night:
		for i in people.size():
			var r: Dictionary = people[i]
			if r.phase != "meet" or int(r.partner) <= i or i == focus or r.partner == focus:
				continue
			var spouse: Dictionary = people[r.partner]
			if spouse.phase != "meet":
				continue
			if Vector2(r.pos).distance_to(r.target)<0.12 and Vector2(spouse.pos).distance_to(spouse.target)<0.12:
				var key:=_pair(i,r.partner)
				if not _social_pairs_today.has(key):
					_social_pairs_today[key]=true
					adjust_affinity(i,r.partner,1.,"收工后一起回家")
				r.phase = "return"
				spouse.phase = "return"

func reset_cat(hero: Vector2) -> void:
	cat.pos = _nearest(hero+Vector2(0.94,0.16),hero,false)
	cat.yaw = -0.45
	_touch = 0.0
	_outing = 0.0
	_idles = 0
	_rest("watch",randf_range(1.0,1.7))

func _rest(mood: String, seconds: float) -> void:
	_pause = seconds
	_cat_path.clear()
	cat.mood = mood
	cat.speed = 0.0

func pet() -> void:
	_touch = 1.3
	if cat.mood != "boat":
		_rest("watch",1.7)

func _explore(hero: Vector2) -> bool:
	var pos: Vector2 = cat.pos
	var angle := randf_range(-PI,PI)
	for i in 10:
		var goal := hero + Vector2.RIGHT.rotated(angle+i*2.4)*randf_range(0.99,2.72)
		var length := pos.distance_to(goal)
		if length < 0.9 or length > 3.4 or not _valid.call(goal):
			continue
		if Geometry2D.get_closest_point_to_segment(hero,pos,goal).distance_to(hero)<0.72:
			continue
		var leg := _route(pos,goal,false)
		if leg.is_empty() or leg.size()>2:
			continue
		_cat_path = leg
		_pace = randf_range(0.8,1.51)
		cat.mood = "explore"
		return true
	return false

func _catch_up(hero: Vector2, velocity: Vector2) -> void:
	var pos: Vector2 = cat.pos
	var gap := pos.distance_to(hero)
	var forward := velocity.normalized() if velocity.length()>.24 else (hero-pos).normalized()
	if forward.is_zero_approx():
		forward = Vector2(sin(cat.yaw),cos(cat.yaw))
	var across := forward.orthogonal()
	if absf(across.dot(pos-hero)) > 0.48:
		_side = signf(across.dot(pos-hero))
	if _outing <= 0.0:
		_sprint = velocity.length() < 3.6 and randf()<0.53
		_outing = randf_range(1.9,3.5)
	var lead := 1.82 if _sprint else minf(1.12,velocity.length()*0.29)
	if velocity.length()<0.24:
		lead = -0.64
	if velocity.length()>0.24 and forward.dot(pos-hero)>1.35 and gap < 2.5:
		_rest("watch",randf_range(0.48,0.95))
		return
	_cat_path.clear()
	for offset in [forward*lead+across*_side,across*_side,-across*_side,-forward,Vector2.ZERO]:
		var goal: Vector2 = hero+offset
		if _valid.call(goal):
			_cat_path = _route(pos,goal,false)
			if not _cat_path.is_empty():
				break
	_replan = randf_range(0.24,0.37)
	_pace = clampf(velocity.length() + (1.35 if _sprint else .39) + maxf(0.0,gap-1.6)*.9, 1.9, 13.0)
	cat.mood = "catchup" if gap>2.5 or _pace>3.6 else "follow"

func follow(dt: float, hero: Vector2, velocity: Vector2, boat: bool) -> void:
	if boat:
		cat.pos = hero
		_rest("boat",0.0)
		return
	if cat.mood == "boat" or not _valid.call(cat.pos):
		reset_cat(hero)
	var pos: Vector2 = cat.pos
	var gap := pos.distance_to(hero)
	var moving := velocity.length() > 0.24
	_touch -= dt
	_pause -= dt
	_outing -= dt
	_replan -= dt
	if _touch <= 0.0:
		if cat.mood in ["follow","catchup"]:
			if _replan<=0.0:
				if not moving and gap>0.65 and gap<2.2:
					_rest("watch",randf_range(.67,1.4))
				else:
					_catch_up(hero,velocity)
		elif gap>2.92 or gap<0.57 or (moving and gap>1.75 and _pause<=0.0):
			_catch_up(hero,velocity)
		elif _cat_path.is_empty() and _pause<=0.0 and not moving:
			if (_idles>=2 or randf()<.42) and _explore(hero):
				_idles = 0
			else:
				var mood := "groom" if cat.mood=="sit" else ("sit" if randf()<.59 else "sniff")
				_rest(mood,randf_range(2.2,4.2))
				_idles += 1
	if _cat_path.is_empty():
		if cat.mood=="watch" and gap>0.3:
			var angle := atan2(hero.x-pos.x,hero.y-pos.y)
			if absf(angle_difference(float(cat.yaw),angle))>0.87:
				cat.yaw = lerp_angle(float(cat.yaw),angle,1.0-exp(-2.45*dt))
		return
	var goal := _cat_path[0]
	var heading := atan2(goal.x-pos.x,goal.y-pos.y)
	cat.yaw = lerp_angle(float(cat.yaw),heading,1.0-exp(-dt*(15.0 if _pace>4.0 else 10.0)))
	var stop := 0.8 if _cat_path.size()==1 and goal.distance_to(hero)<.56 else 0.0
	var left := maxf(0.0,pos.distance_to(goal)-stop)
	var speed := minf(_pace,sqrt(16.0*left)) * maxf(0.0,cos(heading-float(cat.yaw)))
	cat.speed = lerpf(float(cat.speed),speed,1.0-exp(-10.0*dt))
	var step := minf(left,float(cat.speed)*dt)
	var motion := pos.move_toward(goal,step)
	if not _valid.call(motion):
		_rest("watch",0.47)
		return
	cat.pos = motion
	if left-step<.01:
		_cat_path.remove_at(0)
		if _cat_path.is_empty():
			var sniff: bool = cat.mood=="explore" or (moving and randf()<0.36)
			_rest("sniff" if sniff else "watch",randf_range(1.34,2.5) if sniff else randf_range(.61,1.5))
