extends "voice.gd"
## 离线兜底：没有接大模型时，根据 context 现场组织一句话。
## 不是固定台词：由“此刻在做什么 + 为什么 + 身体/钱包/记忆 + 口吻样例”拼成，
## 同一位居民在不同时间、需求、天气下说的话都会不同。

var _rng := RandomNumberGenerator.new()
var _last_sample := {}

func speak(context:Dictionary,done:Callable) -> void:
	var who:Dictionary = context.speaker
	var state:Dictionary = context.state
	var situation:Dictionary = context.situation
	var parts:PackedStringArray = []
	match situation.get("type","greet"):
		"answer":
			done.call({"line":_answer(context,str(situation.get("question",""))),"choices":_choices(context)})
			return
		"arrival":
			parts.append(_home_line(context))
		"reunion":
			parts.append("你看，%s来了。"%str(who.get("partner","老伴")) if who.get("partner","")!="" else "该回家了。")
	if parts.is_empty():
		parts.append(_opening(context))
	var motive := str(state.get("motive",""))
	if not motive.is_empty():
		parts.append(motive)
	var body := _body(state)
	if not body.is_empty():
		parts.append(body)
	var memory:Array = context.get("memory",[])
	if not memory.is_empty() and _rng.randf() < 0.5:
		parts.append("对了，"+_soften(str(memory[0].text))+"。")
	if _rng.randf() < 0.55:
		var sample := _sample(context)
		if not sample.is_empty():
			parts.append(sample)
	done.call({"line":"".join(parts),"choices":_choices(context)})

func _opening(context:Dictionary) -> String:
	var world:Dictionary = context.world
	var level := float(context.relation.get("affinity",0.))
	var hour := int(world.get("minute",600))/60
	var hello := "早呀" if hour<10 else ("中午好" if hour<14 else ("下午好" if hour<18 else "晚上好"))
	if level > 60.:
		hello += "，小橘！"
	elif level > 25.:
		hello += "，小橘。"
	else:
		hello += "。"
	if world.get("season","")=="winter" and world.get("snow","")=="heavy":
		hello += "雪这么大，你也出来啦。"
	return hello

func _home_line(context:Dictionary) -> String:
	var state:Dictionary = context.state
	var act := str(state.get("activity",""))
	if act.contains("做"):
		return "快进来，锅里正热着，我在%s。"%act.replace("在厨房","")
	if act.contains("饭"):
		return "来得正好，我们在%s，要不要一起？"%act.replace("在餐桌","")
	return "进来坐吧，屋里暖和。"

func _body(state:Dictionary) -> String:
	var health := float(state.get("health",90.))
	var needs:Dictionary = state.get("needs",{})
	if health < 40.:
		return "这两天身子骨不太利索，走两步就喘。"
	if float(needs.get("energy",80.)) < 25.:
		return "今天有点累，眼皮直打架。"
	if float(needs.get("hunger",0.)) > 75.:
		return "肚子已经咕咕叫了。"
	if float(state.get("wallet",50.)) < float(state.get("expense",0.)):
		return "最近手头有点紧。"
	return ""

func _answer(context:Dictionary,question:String) -> String:
	for pair in context.samples.get("choices",[]):
		if pair[0]==question:
			return str(pair[1])
	var state:Dictionary = context.state
	if question.contains("忙"):
		var why := str(state.get("motive",""))
		return "我%s。%s"%[str(state.get("activity","四处转转")),why]
	if question.contains("身体") or question.contains("还好"):
		var h := float(state.get("health",90.))
		return "还行，结实着呢。" if h>75. else ("凑合，得多歇歇。" if h>45. else "不太好，等会儿回家躺躺。")
	return "嗯……让我想想。"

func _choices(context:Dictionary) -> Array:
	var out:Array = []
	var pool:Array = context.samples.get("choices",[])
	if not pool.is_empty():
		var pick:Array = pool[_rng.randi()%pool.size()]
		out.append(pick[0])
	out.append("在忙什么呢？")
	if float(context.state.get("health",90.)) < 70.:
		out.append("身体还好吗？")
	return out

func _sample(context:Dictionary) -> String:
	var lines:Array = context.samples.get("lines",[])
	if lines.is_empty():
		return ""
	var name := str(context.speaker.name)
	var k := _rng.randi()%lines.size()
	if lines.size()>1 and _last_sample.get(name,-1)==k:
		k = (k+1)%lines.size()
	_last_sample[name] = k
	return str(lines[k])

func _soften(text:String) -> String:
	return text.replace("第 ","").trim_suffix("。")
