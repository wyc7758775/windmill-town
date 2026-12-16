extends RefCounted
## 一位居民：持有自己的状态（共享 residents.json 的字典，便于存档与 UI 读取），
## 并根据需要（吃饭、睡觉）、职业班次和个人行程自行决定下一步去哪里、做什么。
##
## 决策优先级：深夜睡觉 > 21:00 打烊回家 > 饭点回家做饭 > 上班 > 个人行程

const Home = preload("home.gd")
const Profession = preload("profession.gd")
const Mind = preload("mind.gd")
const LATE := 1260                     # 21:00 关门、回家
const BREAKFAST := [360,400]
const LUNCH := [720,770]
const DINNER := [1080,1130]
const SENIOR_LUNCH := [690,740]
const SENIOR_DINNER := [1050,1100]

var index:int
var data:Dictionary
var home                               # Home 或 null（星铃露宿街头）
var job                                # Profession
var meals:Array = []                   # [[开始, 结束, 名称]]
var mind = Mind.new()

func _init(i:int,record:Dictionary,house) -> void:
	index = i
	data = record
	home = house
	job = Profession.from_json(record)
	var age := int(record.get("age",30))
	var custom:Dictionary = record.get("meals",{})
	var lunch:Array = custom.get("lunch",SENIOR_LUNCH if age>=60 else LUNCH)
	var dinner:Array = custom.get("dinner",SENIOR_DINNER if age>=60 else DINNER)
	meals = [[BREAKFAST[0],BREAKFAST[1],"早饭"],[lunch[0],lunch[1],"午饭"],[dinner[0],dinner[1],"晚饭"]]
	if not record.has("health"):
		record.health = clampf(100.0-maxf(0.0,age-35)*0.7,55.0,98.0)
	record.atWork = false
	record.fall = 0.0

func is_vampire() -> bool:
	return data.kind == "bat"

func is_homeless() -> bool:
	return home == null or home.shelter

func age() -> int:
	return int(data.get("age",30))

## 雪地每秒摔跤概率：年龄越大、健康越差、走得越快越容易摔。
func fall_risk(heavy_snow:bool,speed:float) -> float:
	var a := age()
	var age_factor := 0.3 if a<30 else (0.6 if a<50 else (1.1 if a<65 else 2.1))
	var health_factor := 1.0+(100.0-float(data.health))/45.0
	var pace_factor := clampf(speed/1.4,0.4,2.4)
	return 0.0011*age_factor*health_factor*pace_factor*(1.6 if heavy_snow else 1.0)

func meal_now(minute:int) -> Array:
	for m in meals:
		if minute>=int(m[0]) and minute<int(m[1]):
			return m
	return []

## 返回 {key, point, action, enter} 或空字典（交给个人行程表）。
## enter 为 "home"/"work" 时，到达门口后进屋（户外隐藏，室内可见）。
func decide(minute:int,door_of:Callable) -> Dictionary:
	if is_vampire():
		return {}
	# 身体先于一切：健康太差就回家躺着（店主不在，店也就暂停营业）
	if float(data.health) < 32. and home and not home.shelter:
		return {"key":"sick","point":home.door,"action":"身体不舒服，回家躺着","enter":"home","inside":"在家躺着休息"}
	var meal := meal_now(minute)
	if meal.is_empty() and mind.hunger > 88. and home and not home.shelter:
		return {"key":"snack","point":home.door,"action":"饿得受不了，回家垫两口","enter":"home","inside":"在厨房找吃的"}
	if not meal.is_empty():
		if is_homeless():
			if meal[2]=="早饭":
				return {}
			# 星铃没有厨房：饭点去面包店后门领一份面包。
			return {"key":"meal"+meal[2],"point":door_of.call(1)+Vector2(1.4,0.6),"action":"去面包店后门领"+meal[2],"enter":""}
		var cook := "回家做" if home.members.find(index)==0 else "回家吃"
		return {"key":"meal"+meal[2],"point":home.door,"action":cook+meal[2],"enter":"home",
			"inside":("在厨房做" if cook=="回家做" else "在餐桌等")+meal[2]}
	# 按路程提前出门上班：游戏里 1 秒 = 2 分钟，住得远的人要早点动身
	var lead := 0
	if job.workplace>=0 and home:
		var walk := float(home.door.distance_to(door_of.call(job.workplace)))
		lead = clampi(int(walk/(float(data.get("pace",1.2))*0.5))+4,4,45)
	if job.workplace>=0 and (job.on_shift(minute) or job.on_shift(minute+lead) and meal_now(minute).is_empty()):
		return {"key":"work%d"%job.workplace,"point":door_of.call(job.workplace),"action":"去上班 · "+job.title,
			"enter":"work","inside":job.work_label()}
	if job.workplace>=0 and not job.shifts.is_empty() and minute<int(job.shifts[0][0]) and home:
		return {"key":"morning","point":home.door,"action":"在家准备出门","enter":"home","inside":"在家收拾"}
	return {}

func eat(meal:String) -> void:
	data.health = clampf(float(data.health)+1.5,0.0,100.0)
	data.last_meal = meal
	mind.eat(35. if meal=="snack" else 70.)
	if meal=="sick":
		mind.rest(20.)

func sleep_recover() -> void:
	var gain := 6.0 if is_homeless() else 14.0
	data.health = clampf(float(data.health)+gain,0.0,100.0)
	mind.sleep()

## 此刻这么做的理由（第一人称），给对话和大模型当上下文。
func motive(minute:int) -> String:
	var stop := str(data.get("stop",""))
	var partner := int(data.get("partner",-1))
	if stop=="sick":
		return "身体不舒服，我得回家躺一会儿。"
	if stop=="snack":
		return "饿得前胸贴后背，先回家垫两口。"
	if stop.begins_with("meal"):
		var meal := stop.substr(4)
		if is_homeless():
			return "栗栗说面包店后门每天给我留一份%s。"%meal
		if home.members.find(index)==0 and partner>=0:
			return "到饭点了，我得回家做%s，不然那位又要凑合。"%meal
		return "到饭点了，回家吃%s。"%meal
	if stop.begins_with("work"):
		if job.role=="店主":
			return "店里离不开人，开到晚上九点才能歇。"
		return "这会儿轮到我当班。"
	if stop=="morning":
		return "吃过早饭，收拾收拾就去开门。"
	if stop=="home" or stop=="meet" or minute>=LATE:
		return "九点了，店都关了，回家歇着。"
	if stop.begins_with("festival"):
		return "今天镇上有集市，大家都去凑热闹。"
	if stop.begins_with("job"):
		return "钱袋子见底了，去杂货铺问问有没有活。"
	var need := mind.strongest()
	if need=="累了":
		return "手上这点活干完就该歇歇了。"
	return ""

## 给对话层的状态快照
func needs() -> Dictionary:
	return {"hunger":snappedf(mind.hunger,1.),"energy":snappedf(mind.energy,1.),"social":snappedf(mind.social,1.)}
