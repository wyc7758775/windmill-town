extends RefCounted
## 居民的内心：需求、动机与短期记忆。行为决策和对话都从这里取“为什么”。
## 需求以 0~100 表示：hunger 越高越饿，energy 越低越累，social 越高越想找人说话。

var hunger := 15.0
var energy := 92.0
var social := 40.0
var memories:Array = []                # [{day, minute, text}]，最多保留 12 条
var _last_minute := -1

func tick(minute:int,working:bool,outdoors_cold:bool) -> void:
	if _last_minute < 0 or minute < _last_minute:
		_last_minute = minute
		return
	var m := float(minute-_last_minute)
	_last_minute = minute
	hunger = clampf(hunger+m*0.12,0.,100.)
	energy = clampf(energy-m*(0.06+(0.035 if working else 0.)+(0.02 if outdoors_cold else 0.)),0.,100.)
	social = clampf(social+m*0.035,0.,100.)

func eat(amount:=70.0) -> void:
	hunger = maxf(0.,hunger-amount)

func rest(amount:float) -> void:
	energy = clampf(energy+amount,0.,100.)

func chatted() -> void:
	social = maxf(0.,social-25.)

func sleep() -> void:
	energy = 100.
	hunger = clampf(hunger+12.,0.,100.)
	social = 35.

func remember(day:int,minute:int,text:String) -> void:
	memories.push_front({"day":day,"minute":minute,"text":text})
	if memories.size() > 12:
		memories.pop_back()

func recent(count:=4) -> Array:
	return memories.slice(0,count)

## 用一句话说明当前最强烈的需求，供 UI 与大模型使用。
func strongest() -> String:
	if hunger > 75.:
		return "饿了"
	if energy < 25.:
		return "累了"
	if social > 80.:
		return "想找人说说话"
	return ""

func snapshot() -> Dictionary:
	return {"hunger":hunger,"energy":energy,"social":social,"memories":memories.duplicate(true)}

func restore(data:Dictionary) -> void:
	hunger = float(data.get("hunger",hunger))
	energy = float(data.get("energy",energy))
	social = float(data.get("social",social))
	memories = data.get("memories",[]).duplicate(true)
