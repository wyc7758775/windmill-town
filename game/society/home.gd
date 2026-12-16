extends RefCounted
## 一户人家：门牌、住户和厨房。所有住宅（含新建的两栋）室内东墙都有灶台。

const KITCHEN := Vector2(3.72,0.32)    # 室内灶台前站位（房间局部 x,z）
const TABLE := Vector2(2.92,1.63)      # 餐桌旁座位
const SOFA := Vector2(-3.2,0.48)       # 夜里歇息的位置

var id:int
var name:String
var door:Vector2
var members:Array[int] = []
var has_kitchen := true
var shelter := false                   # 旧站长椅：露宿，没有厨房

static func from_json(data:Dictionary):
	var h = new()
	h.id = int(data.id)
	h.name = String(data.name)
	h.door = Vector2(data.goal[0],data.goal[1])
	for m in data.members:
		h.members.append(int(m))
	h.shelter = bool(data.get("street",false))
	h.has_kitchen = not h.shelter
	return h

## 家人在室内的站位：做饭的人在灶台前，其他人在餐桌或沙发。
func spot(member:int,activity:String) -> Vector2:
	var order := members.find(member)
	if activity.contains("做") and order==0:
		return KITCHEN
	if activity.contains("饭") or activity.contains("吃") or activity.contains("做"):
		return TABLE+Vector2(0,-.9*order)
	return SOFA+Vector2(0,1.1*order)
