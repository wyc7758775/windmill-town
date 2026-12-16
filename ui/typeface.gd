class_name Typeface
# 中文字体：Godot 内置回退字体没有中文字形，SystemFont 在部分 macOS 启动方式下
# 也会返回空字体。这里按顺序直接加载系统字体文件，并确认能画出“中”字。
const FILES := [
	"res://assets/fonts/town.ttf",
	"res://assets/fonts/town.otf",
	"/System/Library/PrivateFrameworks/FontServices.framework/Versions/A/Resources/Reserved/PingFangUI.ttc",
	"/System/Library/Fonts/Hiragino Sans GB.ttc",
	"/System/Library/Fonts/STHeiti Medium.ttc",
	"/Library/Fonts/Arial Unicode.ttf",
	"C:/Windows/Fonts/msyh.ttc",
	"C:/Windows/Fonts/simhei.ttf",
	"/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
	"/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc",
	"/usr/share/fonts/truetype/wqy/wqy-microhei.ttc",
]
const NAMES := ["PingFang SC","Hiragino Sans GB","Microsoft YaHei","Noto Sans CJK SC","Source Han Sans SC","WenQuanYi Micro Hei"]
static var _cached:Font

static func chinese() -> Font:
	if _cached:
		return _cached
	var base:Font = ThemeDB.fallback_font
	for path:String in FILES:
		if path.begins_with("res://") and not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
			continue
		if not path.begins_with("res://") and not FileAccess.file_exists(path):
			continue
		var f := FontFile.new()
		if f.load_dynamic_font(path) == OK and f.has_char(0x4E2D):
			f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			f.hinting = TextServer.HINTING_LIGHT
			f.fallbacks = [base]
			_cached = f
			return f
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(NAMES)
	if sys.has_char(0x4E2D):
		sys.fallbacks = [base]
		_cached = sys
		return sys
	_cached = base
	return base

static func install() -> Font:
	var f := chinese()
	ThemeDB.fallback_font = f
	return f
