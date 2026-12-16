extends RefCounted

# Items in each row are obtainable from jobs, a fair or the coffee counter.
# A tendency can be shared by several residents with different occupations.
const TASTES := {
	"细心":["邮戳明信片","热牛奶","家酿咖啡","安心"],
	"慢热":["麦香面粉","栗子面包","生椰拿铁","安静"],
	"好奇":["画片","邮戳明信片","麦香面粉","好奇"],
	"话不多":["手冲咖啡","热牛奶","花种","自在"],
	"要强":["铜风铃","栗子面包","麦香面粉","振作"],
	"耐心":["小麦苗","花种","家酿咖啡","专心"],
	"爽快":["果蔬篮","姜茶","手冲咖啡","愉快"],
	"严谨":["小齿轮","家酿咖啡","生椰拿铁","专注"],
	"怕生":["月翼胸针","邮戳明信片","手冲咖啡","谨慎"]
}
const REACTIONS := [
	"让我仔细看看邮戳！我会把它夹进收信簿的第一页。",
	"这粉闻着真香。明天开炉，第一只面包归你。",
	"连纸边的光都画进去了。我得把这张钉在画架上。",
	"今晚要等好久才看得见北斗，有它就不犯困了。",
	"你听，尾音还在颤呢！我会好好收着。",
	"已经长出第二片叶子啦。明天给它量量身高。",
	"一篮够做一锅汤。正好叫上街坊一起喝。",
	"齿距正好！你可帮了我的大忙。",
	"会发亮的小翅膀！这是我最舍不得送走的那一枚。"
]
static func setup(roster:Array):
	for r in roster:
		var tastes:Array=["热牛奶","栗子面包","家酿咖啡","平静"]
		for word in TASTES:
			if r.trait.contains(word):
				tastes=TASTES[word]
				break
		r.loved=tastes[0]
		r.disposition=tastes[3]
		r.mood=r.disposition
		for item in tastes.slice(0,2):
			if not item in r.likes:r.likes.append(item)
		if r.kind=="prince" and not "热牛奶" in r.likes:r.likes.append("热牛奶")
		if not tastes[2] in r.dislikes:r.dislikes.append(tastes[2])

static func gift_score(r:Dictionary,item:String)->int:
	if r.loved==item:return 8
	if item in r.dislikes:return -3
	if item in r.likes:return 5
	return 1
