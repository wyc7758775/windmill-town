extends RefCounted
## 小镇社会：所有居民、住宅、营业场所对象的持有者。
## 负责分配住处、雇佣关系，并回答“谁在岗、店开没开”。

const Home = preload("home.gd")
const Workplace = preload("workplace.gd")
const Resident = preload("resident.gd")
const SHOPS := ["山风磨坊","麦香面包店","四季杂货铺","麦田育苗房","云朵咖啡馆","星光邮局"]
const KIOSK := 50

var homes:Array = []                   # Home
var residents:Array = []               # Resident
var workplaces:Dictionary = {}         # id -> Workplace

func setup(roster:Array,home_data:Array) -> void:
	homes.clear()
	residents.clear()
	workplaces.clear()
	for h in home_data:
		homes.append(Home.from_json(h))
	for i in SHOPS.size():
		workplaces[i] = Workplace.new(i,SHOPS[i])
	workplaces[KIOSK] = Workplace.new(KIOSK,"瑞幸花园店")
	for i in roster.size():
		var house = _assign_home(i)
		var agent = Resident.new(i,roster[i],house)
		residents.append(agent)
		var w:int = agent.job.workplace
		if workplaces.has(w):
			workplaces[w].hire(i,agent.job.role=="店主")

## 住处来自 homes.json 的 members；没有登记的居民分到还有空位的住宅。
func _assign_home(i:int):
	for h in homes:
		if h.members.has(i):
			return h
	for h in homes:
		if not h.shelter and h.members.size()<2:
			h.members.append(i)
			return h
	return null

func workplace(id:int):
	return workplaces.get(id)

func owner_of(id:int) -> int:
	var w = workplaces.get(id)
	return w.owner if w else -1

func refresh_duty() -> void:
	for w in workplaces.values():
		w.on_duty.clear()
	for agent in residents:
		if agent.data.get("atWork",false) and workplaces.has(agent.job.workplace):
			workplaces[agent.job.workplace].on_duty[agent.index] = true

func is_open(id:int,minute:int) -> bool:
	var w = workplaces.get(id)
	return w != null and w.is_open(minute)

func status(id:int,minute:int,people:Array) -> String:
	var w = workplaces.get(id)
	return w.status(minute,people) if w else ""

## 每分钟推进一次所有人的需求
func tick(minute:int,winter:bool) -> void:
	for agent in residents:
		var d:Dictionary = agent.data
		agent.mind.tick(minute,d.get("atWork",false),winter and not d.get("atHome",false))
		if d.get("atHome",false) and str(d.get("stop",""))=="sick":
			d.health = clampf(float(d.health)+0.02,0.,100.)

func snapshot() -> Array:
	return residents.map(func(a):return a.mind.snapshot())

func restore(minds:Array) -> void:
	for i in mini(minds.size(),residents.size()):
		if minds[i] is Dictionary:residents[i].mind.restore(minds[i])

func new_day() -> void:
	for agent in residents:
		agent.sleep_recover()
		agent.data.atWork = false
		agent.data.fall = 0.0
