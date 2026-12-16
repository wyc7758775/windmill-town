extends RefCounted
## 对话接口。游戏只通过 speak() 让居民开口，不直接读写死的台词。
##
## 接入大模型时：继承本类，重写 speak()，把 context 序列化成提示词发给模型，
## 拿到回复后调用 done.call({"line":..., "choices":[["小橘的问题", ...], ...]})。
## 回调可以异步触发（例如 HTTPRequest 完成后），town.gd 不关心何时返回。
##
## context 字段（见 build_context）：
##   speaker  人物设定：name/age/gender/job/role/trait/wish/likes/dislikes/home/workplace/partner
##   state    此刻状态：activity/motive/needs{hunger,energy,social}/health/mood/wallet/location
##   relation 与小橘：level/affinity/gifts_this_week；neighbors：最亲近的两位邻居
##   world    时间/日期/季节/天气/是否夜晚/当日节庆
##   memory   最近经历（摔跤、收礼、聊天、故事选择……）
##   situation 本次说话的场合：greet / answer / arrival / reunion，answer 时附带 question
##   samples  该居民的口吻样例（residents.json 的 lines/choices），只作风格参考

func speak(context:Dictionary,done:Callable) -> void:
	done.call({"line":"……","choices":[]})
