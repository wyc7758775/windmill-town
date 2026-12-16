extends RefCounted
## 职业：头衔、工作地点与班次。没有固定店面的职业（画师、渔夫、钟表匠……）
## 白天按自己的行程表在镇上工作。

var title:String
var workplace:int = -1                 # -1 户外职业；0~5 店铺；50 咖啡亭
var role:String = ""                   # 店主 / 店员 / 自由职业
var shifts:Array = []                  # [[开始分钟, 结束分钟], ...]

static func from_json(data:Dictionary):
	var p = new()
	p.title = String(data.get("job",""))
	p.workplace = int(data.get("work",-1))
	p.role = String(data.get("role","自由职业" if p.workplace<0 else "店员"))
	p.shifts = data.get("shifts",[])
	return p

func on_shift(minute:int) -> bool:
	for s in shifts:
		if minute>=int(s[0]) and minute<int(s[1]):
			return true
	return false

func work_label() -> String:
	return "在店里忙" if role=="店主" else "在岗位上工作"
