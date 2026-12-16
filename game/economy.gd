extends RefCounted
class_name TownEconomy

# 居民各持一本账，按游戏日期与时段入账。每笔四舍五入到一角。
const PRICES := {
	"栗子面包":2.4, "鲜鱼":3.1, "姜茶":1.8, "热牛奶":2.0, "手冲咖啡":3.5,
	"麦香面粉":2.3, "小麦苗":1.6, "邮戳明信片":1.5, "果蔬篮":3.4,
	"画片":3.0, "铜风铃":3.8, "花种":1.6, "小齿轮":2.2, "月光石":4.0
}
# 每天出产的货品、补货上限及工资来源。kind 是居民档案中不随改名改变的标识。
const WORK := {
	"bun":["邮戳明信片",2,"投递报酬"], "bear":["栗子面包",4,"烘焙工钱"],
	"fox":["画片",2,"画稿稿费"], "puff":["鲜鱼",3,"渔获分成"],
	"prince":["铜风铃",1,"零工和零钱"], "deer":["花种",3,"花圃工钱"],
	"panda":["姜茶",3,"茶摊分成"], "squirrel":["小齿轮",2,"修表工钱"],
	"bat":["月光石",1,"寄售月光石"]
}
const FOOD := ["栗子面包","鲜鱼","姜茶","热牛奶","果蔬篮"]
const STAGES := [540,720,960,1020]

var day := 0
var season := "spring"
var ledgers: Array[Dictionary] = []
var _people: Array
var _minute := 0
var _settled := {}
var _vendors := {}

func setup(roster:Array, saved:Dictionary={}) -> void:
	_people = roster
	ledgers.clear()
	_vendors.clear()
	for i in roster.size():
		var r:Dictionary = roster[i]
		var kind := str(r.get("kind",i))
		var expense := _money(maxf(0.,float(r.get("expense",4.))))
		var rate := 0. if kind=="prince" else .34
		var rent := _money(expense*rate)
		var goods: Array = WORK.get(kind,["",0,"工作报酬"])
		var stock:Dictionary = r.get("stock",{}).duplicate(true)
		if not str(goods[0]).is_empty():
			_vendors[goods[0]]=i
			if not r.has("stock"):stock[goods[0]]=goods[1]
		ledgers.append({
			"id":i, "kind":kind, "name":str(r.get("name",kind)), "job":str(r.get("job","居民")),
			"wallet":_money(maxf(0.,float(r.get("wallet",0.)))),
			"income":_money(maxf(0.,float(r.get("income",0.)))), "expense":expense,
			"rent":rent, "food_budget":_money(expense-rent), "earned":0., "spent":0.,
			"stock":stock, "last":"今日开账", "transactions":[]
		})
	restore(saved)

func begin_day(new_day:int, new_season:String) -> void:
	if new_day<day:return
	if new_day>day:
		# 提早休息也会结清当天剩余项目。tick 会跳过已经发放的报酬。
		if day>0:tick(STAGES.back())
		day=new_day
		_minute=0
		_settled.clear()
		for book in ledgers:
			book.earned=0.
			book.spent=0.
			book.last="今日开账"
	season=new_season

func tick(minute:int) -> Array:
	var events:Array=[]
	if day<1 or minute<=_minute:return events
	for stage:int in STAGES:
		if stage<=_minute or stage>minute:continue
		_minute=stage
		for i in ledgers.size():
			var book:Dictionary=ledgers[i]
			var before:float=book.wallet
			match stage:
				540:
					if book.rent<=0.:continue
					_pay(i,book.rent,"房租")
				720:
					var seller:=_lunch(i)
					if seller>=0:
						events.append({"type":"trade","buyer":i,"seller":seller,"resident":i,"item":book.transactions[0].item,"cost":_money(before-book.wallet)})
						continue
				960:
					var work:Array=WORK.get(book.kind,["",0,"工作报酬"])
					var item:String=work[0]
					var made:=maxi(0,int(work[1])-int(book.stock.get(item,0)))
					_record(i,work[2],book.income,item if made else "",made)
				1020:
					if season!="winter":continue
					_pay(i,maxf(.3,_money(book.expense*.18)),"冬季取暖")
			events.append({"type":"settlement","resident":i,"action":book.last,"amount":_money(book.wallet-before)})
	_minute=minute
	return events

func _money(amount:float) -> float:
	return roundi(amount*10.)/10.

func _valid(i:int) -> bool:
	return i>=0 and i<ledgers.size()

func ledger(i:int) -> Dictionary:
	return ledgers[i] if _valid(i) else {}

func quote(item:String) -> float:
	return float(PRICES.get(item,2.))

func _pay(i:int,amount:float,reason:String) -> void:
	var cash:float=ledgers[i].wallet
	var paid:=minf(amount,cash)
	_record(i,reason if paid>=amount else reason+"（钱不够）",-paid)

func _lunch(i:int) -> int:
	var book:Dictionary=ledgers[i]
	var product:String=WORK.get(book.kind,[""])[0]
	# 礼物和库存会影响下一顿的开销。自产货先留给邻居。
	for food:String in FOOD:
		if food!=product and int(book.stock.get(food,0))>0:
			_record(i,"午饭用了"+food,0.,food,-1)
			return -1
	var budget:=minf(book.food_budget,book.wallet)
	var menu:=["栗子面包","鲜鱼","姜茶"]
	for j in menu.size():
		var food:String=menu[(i+day+j)%menu.size()]
		var seller:int=_vendors.get(food,-1)
		if quote(food)<=budget and trade(i,seller,food):
			_record(i,"午饭吃了"+food,0.,food,-1)
			return seller
	_pay(i,book.food_budget,"集市午饭")
	return -1

func trade(buyer:int,seller:int,item:String,count:int=1) -> bool:
	if not _valid(buyer) or not _valid(seller) or buyer==seller or count<=0 or item.is_empty():return false
	var b:Dictionary=ledgers[buyer]
	var s:Dictionary=ledgers[seller]
	var price:=_money(quote(item)*count)
	if b.wallet<price or int(s.stock.get(item,0))<count:return false
	_record(buyer,"向%s买%s"%[s.name,item],-price,item,count)
	_record(seller,"卖给%s%s"%[b.name,item],price,item,-count)
	return true

func reward(i:int,amount:float,reason:String,key:String) -> bool:
	if not _valid(i) or not is_finite(amount) or _money(amount)<=0. or key.is_empty():return false
	var id:=str(ledgers[i].kind)+":"+key
	if _settled.has(id):return false
	_settled[id]=true
	_record(i,reason,_money(amount))
	return true

func gift(i:int,item:String,count:int=1) -> bool:
	if not _valid(i) or item.is_empty() or count<1:return false
	_record(i,"小橘送来"+item,0.,item,count)
	return true

func _record(i:int,action:String,amount:float,item:String="",count:int=0) -> void:
	var book:Dictionary=ledgers[i]
	book.wallet=_money(book.wallet+amount)
	book.earned=_money(book.earned+maxf(0.,amount))
	book.spent=_money(book.spent+maxf(0.,-amount))
	if count!=0:
		var left:=int(book.stock.get(item,0))+count
		if left>0:book.stock[item]=left
		else:book.stock.erase(item)
	book.last=action
	_people[i].wallet=book.wallet
	book.transactions.push_front({"day":day,"minute":_minute,"action":action,"amount":amount,"balance":book.wallet,"item":item,"count":count})
	if book.transactions.size()>24:book.transactions.pop_back()

func snapshot() -> Dictionary:
	var records:Dictionary={}
	for book in ledgers:
		records[book.kind]={
			"wallet":book.wallet, "earned":book.earned, "spent":book.spent,
			"stock":book.stock.duplicate(true), "last":book.last, "transactions":book.transactions.duplicate(true)
		}
	return {"day":day,"season":season,"minute":_minute,"settled":_settled.duplicate(),"residents":records}

func restore(saved:Dictionary) -> void:
	day=maxi(0,int(saved.get("day",0)))
	season=str(saved.get("season","spring"))
	_minute=maxi(0,int(saved.get("minute",0)))
	_settled=saved.get("settled",{}).duplicate()
	var records:Dictionary=saved.get("residents",{})
	for book in ledgers:
		var prior:Dictionary=records.get(book.kind,records.get(str(book.id),{}))
		for key in ["wallet","earned","spent"]:
			book[key]=_money(maxf(0.,float(prior.get(key,book[key]))))
		book.last=str(prior.get("last",book.last))
		book.transactions=prior.get("transactions",[]).duplicate(true)
		book.stock=prior.get("stock",book.stock).duplicate(true)
		_people[book.id].wallet=book.wallet
