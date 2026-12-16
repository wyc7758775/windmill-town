class_name Bag
extends RefCounted
# 网格背包（参考《逃离鸭科夫》）：每件物品占 w×h 格，可旋转、堆叠、拖放；
# 另有两个装备槽。对外仍提供 has/count/add/remove，旧的委托与送礼逻辑不用改。
const COLS := 9
const ROWS := 6
const LIMIT := 20.0
const SLOTS := {"feet":"脚下","hand":"手持"}
const RARITY := ["普通","精良","稀有","珍贵","传说"]
const LETTER := {"w":1,"h":1,"kind":"信件","rarity":1,"stack":1,"weight":0.01,"icon":"信","color":"f6e7c8","desc":"","use":"read"}
const OTHER := {"w":1,"h":1,"kind":"杂物","rarity":0,"stack":1,"weight":0.2,"icon":"物","color":"d8c8a8","desc":"一件小东西。"}
static var catalog:Dictionary = {}
var items:Array = []   # {name, x, y, rot, count}
var slots:Dictionary = {"feet":"","hand":""}

static func info(name:String) -> Dictionary:
	if catalog.is_empty():
		var f := FileAccess.open("res://assets/items.json",FileAccess.READ)
		if f:
			catalog = JSON.parse_string(f.get_as_text())
	if catalog.has(name):
		return catalog[name]
	if name.length() > 8:
		var d := LETTER.duplicate()
		d.desc = name
		return d
	return OTHER

static func label(name:String) -> String:
	return "一封信" if name.length() > 8 else name

func size_of(it:Dictionary) -> Vector2i:
	var d := info(it.name)
	return Vector2i(int(d.h),int(d.w)) if it.rot else Vector2i(int(d.w),int(d.h))

func _fits(x:int,y:int,sz:Vector2i,skip:Dictionary={}) -> bool:
	if x<0 or y<0 or x+sz.x>COLS or y+sz.y>ROWS:
		return false
	var r := Rect2i(x,y,sz.x,sz.y)
	for it in items:
		if it == skip: continue
		if r.intersects(Rect2i(it.x,it.y,size_of(it).x,size_of(it).y)):
			return false
	return true

func can_place(it:Dictionary,x:int,y:int,rot:bool) -> bool:
	var probe := {"name":it.name,"rot":rot}
	return _fits(x,y,size_of(probe),it)

func place(it:Dictionary,x:int,y:int,rot:bool) -> bool:
	if not can_place(it,x,y,rot):
		return false
	it.x = x
	it.y = y
	it.rot = rot
	return true

func _spot(name:String) -> Dictionary:
	for rot in [false,true]:
		var sz := size_of({"name":name,"rot":rot})
		for y in ROWS:
			for x in COLS:
				if _fits(x,y,sz):
					return {"x":x,"y":y,"rot":rot}
	return {}

func add(name:String,n:=1) -> bool:
	var d := info(name)
	for k in n:
		var stacked := false
		for it in items:
			if it.name == name and it.count < int(d.stack):
				it.count += 1
				stacked = true
				break
		if stacked: continue
		var at := _spot(name)
		if at.is_empty():
			return false
		items.append({"name":name,"x":at.x,"y":at.y,"rot":at.rot,"count":1})
	return true

func remove(name:String,n:=1) -> bool:
	for k in n:
		var hit:Dictionary = {}
		for it in items:
			if it.name == name:
				hit = it
		if hit.is_empty():
			for s in slots:
				if slots[s] == name:
					slots[s] = ""
					hit = {"slot":true}
					break
			if hit.is_empty():
				return false
			continue
		hit.count -= 1
		if hit.count <= 0:
			items.erase(hit)
	return true

func remove_where(test:Callable) -> void:
	items = items.filter(func(it): return not test.call(it.name))

func count(name:String) -> int:
	var c := 0
	for it in items:
		if it.name == name:
			c += int(it.count)
	for s in slots:
		if slots[s] == name:
			c += 1
	return c

func has(name:String) -> bool:
	return count(name) > 0

func names() -> Array:
	var out := []
	for it in items:
		for k in int(it.count):
			out.append(it.name)
	return out

func weight() -> float:
	var w := 0.
	for it in items:
		w += float(info(it.name).weight)*int(it.count)
	for s in slots:
		if slots[s] != "":
			w += float(info(slots[s]).weight)
	return w

func equip(it:Dictionary) -> String:
	# 放进对应装备槽；槽里原来的东西退回网格。返回提示文字。
	var d := info(it.name)
	var slot:String = d.get("slot","")
	if slot == "":
		return ""
	var old:String = slots[slot]
	items.erase(it)
	slots[slot] = it.name
	if old != "" and not add(old):
		slots[slot] = old
		items.append(it)
		return "背包放不下换下来的"+old
	return "装备了"+it.name

func unequip(slot:String) -> String:
	var name:String = slots[slot]
	if name == "":
		return ""
	if not add(name):
		return "背包满了，放不下"+name
	slots[slot] = ""
	return "卸下了"+name

func sort() -> void:
	# 整理：按种类、稀有度、体积从大到小重新摆放，同名物品合并堆叠。
	var all := names()
	all.sort_custom(func(a,b):
		var da := info(a)
		var db := info(b)
		if da.kind != db.kind: return str(da.kind) < str(db.kind)
		if int(da.rarity) != int(db.rarity): return int(da.rarity) > int(db.rarity)
		return int(da.w)*int(da.h) > int(db.w)*int(db.h))
	var before := items.duplicate(true)
	items.clear()
	for n in all:
		if not add(n):
			items = before
			return

func save() -> Dictionary:
	return {"items":items.duplicate(true),"slots":slots.duplicate()}

func load_state(data) -> void:
	items.clear()
	slots = {"feet":"","hand":""}
	if data is Array:
		for n in data:
			add(str(n))
	elif data is Dictionary:
		for it in data.get("items",[]):
			items.append({"name":str(it.name),"x":int(it.x),"y":int(it.y),"rot":bool(it.rot),"count":int(it.count)})
		for s in data.get("slots",{}):
			if slots.has(s):
				slots[s] = str(data.slots[s])
