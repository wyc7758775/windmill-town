extends RefCounted
## 营业场所：六家店铺与瑞幸咖啡亭。营业时间统一 7:00–21:00，
## 只有至少一位员工在岗时才真正开门（店主回家吃饭时会挂“午休”）。

const OPEN := 420
const CLOSE := 1260

var id:int
var name:String
var owner:int = -1
var staff:Array[int] = []
var on_duty:Dictionary = {}

func _init(place:int,title:String) -> void:
	id = place
	name = title

func hire(resident:int,is_owner:bool) -> void:
	if not staff.has(resident):
		staff.append(resident)
	if is_owner or owner<0:
		owner = resident

func in_hours(minute:int) -> bool:
	return minute>=OPEN and minute<CLOSE

func is_open(minute:int) -> bool:
	return in_hours(minute) and not on_duty.is_empty()

## 给玩家看的状态说明
func status(minute:int,people:Array) -> String:
	if minute<OPEN:
		return "%s还没开门，营业时间 7:00–21:00。"%name
	if minute>=CLOSE:
		return "%s已经打烊了，明早七点再来吧。"%name
	if on_duty.is_empty():
		var away:Array = []
		for i in staff:
			away.append(String(people[i].name)+"·"+String(people[i].get("activity","外出")))
		return "%s暂停营业：%s。"%[name,"，".join(away)]
	return "%s营业中。"%name
