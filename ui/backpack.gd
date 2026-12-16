extends Control
# 网格背包界面（参考《逃离鸭科夫》）：左侧装备槽与状态，中间网格可拖放、
# 拖动时按 R 旋转、拖到装备槽即装备；右侧是选中物品的详情与操作。
signal used(item:String)
signal dropped(item:String)
signal changed

const Bag = preload("res://game/bag.gd")
const CELL := 62.
# 配色与 HUD 其他面板（设置、对话）一致：纸色底、木色描边、墨色文字、叶绿强调。
const RARE := [Color("b9a88c"),Color("6fae7f"),Color("6c9fd1"),Color("a787cf"),Color("e0a63c")]
const TILE := [Color("efe3cb"),Color("e1f0e2"),Color("e0ecf8"),Color("ece3f6"),Color("fbedcc")]
const PAPER := Color("fff9e9")
const SHEET := Color("fbefd6")
const RIM := Color("ead2a1")
const EDGE := Color("b38657")
const LINE := Color("e3cfa6")
const CELL_BG := Color("f6e8ca")
const TEXT := Color("523925")
const DIM := Color("7a6045")
const GOLD := Color("31775a")

var bag:Bag
var hud
var stats:Dictionary = {}
var _font:Font
var _grid := Control.new()
var _slots := {}
var _drag:Dictionary = {}
var _drag_rot := false
var _grab := Vector2.ZERO
var _mouse := Vector2.ZERO
var _selected:Dictionary = {}
var _selected_slot := ""
var _name := Label.new()
var _meta := Label.new()
var _desc := Label.new()
var _icon := Control.new()
var _weight := Label.new()
var _status := Label.new()
var _use:Button
var _drop:Button

func setup(the_bag:Bag,the_hud,the_stats:Dictionary) -> void:
	bag = the_bag
	hud = the_hud
	stats = the_stats
	_font = hud._font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color("271b1566")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var w := 1180.
	var h := 640.
	var sheet := Panel.new()
	sheet.add_theme_stylebox_override("panel",hud._skin(PAPER,EDGE,26,2,14,24))
	hud._place(sheet,self,-w*.5,-h*.5,w,h,.5,.5)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 顶栏
	var title := Label.new()
	_text(title,26,TEXT)
	title.text = "背包"
	hud._place(title,sheet,28,18,200,36)
	_text(_weight,15,Color("255740"))
	_weight.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weight.add_theme_stylebox_override("normal",hud._skin(Color("e3f0e4"),Color("9cc3a8"),14,1,0,12))
	hud._place(_weight,sheet,100,22,330,30)
	var tidy:Button = hud._button("整理",false,true)
	tidy.pressed.connect(func():
		bag.sort()
		_selected = {}
		_refresh()
		changed.emit())
	hud._place(tidy,sheet,w-260,16,110,40)
	var shut:Button = hud._button("×",false,true)
	shut.tooltip_text = "关闭"
	shut.pressed.connect(hud.close)
	hud._place(shut,sheet,w-72,16,44,40)
	tidy.position.x = w-72-122
	var rule := ColorRect.new()
	rule.color = RIM
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._place(rule,sheet,24,64,w-48,2)
	# 左：装备与状态
	var left := _card(sheet,24,74,250,h-98,"装备")
	var y := 44.
	for slot in Bag.SLOTS:
		var box := Control.new()
		box.mouse_filter = Control.MOUSE_FILTER_STOP
		box.draw.connect(_draw_slot.bind(box,slot))
		box.gui_input.connect(_slot_input.bind(slot))
		hud._place(box,left,16,y,218,86)
		_slots[slot] = box
		y += 100.
	_text(_status,15,DIM)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud._place(_status,left,18,y+6,214,240)
	# 中：网格
	var mid := _card(sheet,290,74,Bag.COLS*CELL+32,h-98,"物品  ·  拖动摆放，拖动中按 R 旋转，拖到左侧装备")
	_grid.mouse_filter = Control.MOUSE_FILTER_STOP
	_grid.draw.connect(_draw_grid)
	_grid.gui_input.connect(_grid_input)
	hud._place(_grid,mid,16,44,Bag.COLS*CELL,Bag.ROWS*CELL)
	# 右：详情
	var right := _card(sheet,290+Bag.COLS*CELL+48,74,w-(290+Bag.COLS*CELL+48)-24,h-98,"详情")
	_icon.draw.connect(_draw_icon)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._place(_icon,right,18,46,96,96)
	_text(_name,22,TEXT)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud._place(_name,right,126,48,120,64)
	_text(_meta,14,DIM)
	_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud._place(_meta,right,126,106,124,70)
	_text(_desc,16,TEXT)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud._place(_desc,right,18,184,224,300)
	_use = hud._button("使用",true,true)
	_use.pressed.connect(_use_selected)
	hud._place(_use,right,18,h-98-62,108,42)
	_drop = hud._button("丢弃",false,true)
	_drop.pressed.connect(_drop_selected)
	hud._place(_drop,right,134,h-98-62,108,42)
	_refresh()

func _box(fill:Color,rim:Color,radius:int,edge:int,pad:int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = rim
	b.set_border_width_all(edge)
	b.set_corner_radius_all(radius)
	b.content_margin_left = pad
	b.content_margin_right = pad
	b.shadow_size = 14
	b.shadow_color = Color(0,0,0,.35)
	return b

func _text(l:Label,pt:int,c:Color) -> void:
	hud._type(l,pt,c)

func _card(parent:Control,x:float,y:float,w:float,h:float,caption:String) -> Control:
	# 与设置面板的分组卡片相同：浅纸色卡片 + 左侧叶绿竖条标题 + 灰褐提示。
	var card := Panel.new()
	card.add_theme_stylebox_override("panel",hud._skin(SHEET,RIM,18,1,3,18))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._place(card,parent,x,y,w,h)
	var mark := ColorRect.new()
	mark.color = Color("31775a")
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._place(mark,card,16,12,5,22)
	var parts := caption.split("  ·  ",true,1)
	var l := Label.new()
	_text(l,19,TEXT)
	l.text = parts[0]
	hud._place(l,card,30,8,w-40,28)
	if parts.size() > 1:
		var hint := Label.new()
		_text(hint,13,DIM)
		hint.text = parts[1]
		hud._place(hint,card,30+parts[0].length()*21+10,13,w-60-parts[0].length()*21,22)
	return card

func _refresh() -> void:
	var w := bag.weight()
	_weight.text = "负重 %.1f / %.0f kg　·　%d 件物品" % [w,Bag.LIMIT,bag.names().size()]
	_weight.add_theme_color_override("font_color",Color("c4513a") if w > Bag.LIMIT else Color("255740"))
	var lines := []
	for k in stats:
		lines.append("%s　%s" % [k,str(stats[k])])
	_status.text = "\n".join(lines)
	var name := ""
	if not _selected.is_empty():
		name = _selected.name
	elif _selected_slot != "":
		name = bag.slots[_selected_slot]
	if name == "":
		_name.text = "未选择"
		_meta.text = ""
		_desc.text = "点选一件物品查看详情。\n拖动可以重新摆放；同类物品会自动堆叠。"
		_use.hide()
		_drop.hide()
	else:
		var d := Bag.info(name)
		_name.text = Bag.label(name)
		_name.add_theme_color_override("font_color",TEXT)
		var sz := "%d×%d" % [int(d.w),int(d.h)]
		var n := 1 if _selected.is_empty() else int(_selected.count)
		_meta.text = "%s · %s\n%s格 · %.2f kg%s" % [Bag.RARITY[int(d.rarity)],d.kind,sz,float(d.weight)*n," · ×%d"%n if n>1 else ""]
		_desc.text = str(d.desc)
		var use:String = d.get("use","")
		_use.visible = use != ""
		_use.text = {"eat":"吃掉","drink":"喝掉","read":"阅读","equip":"卸下" if _selected_slot != "" else "装备"}.get(use,"使用")
		_drop.visible = _selected_slot == "" and d.kind != "装备"
	_grid.queue_redraw()
	_icon.queue_redraw()
	for s in _slots:
		_slots[s].queue_redraw()

# —— 绘制 ——
func _tile(ci:Control,r:Rect2,name:String,count:int,ghost:=false,bad:=false) -> void:
	var d := Bag.info(name)
	var base:Color = RARE[int(d.rarity)]
	var a := .6 if ghost else 1.
	ci.draw_rect(r.grow(-2),Color(TILE[int(d.rarity)],a))
	ci.draw_rect(Rect2(r.position+Vector2(2,r.size.y-6),Vector2(r.size.x-4,4)),Color(base,a))
	ci.draw_rect(r.grow(-2),Color(base,a),false,1.5)
	if bad:
		ci.draw_rect(r.grow(-2),Color(.9,.25,.2,.45))
	var c := r.get_center()
	var rad := minf(r.size.x,r.size.y)*.3
	ci.draw_circle(c,rad,Color(Color(str(d.color)),.95*a))
	ci.draw_circle(c,rad,Color(EDGE,.45*a),false,1.5,true)
	var glyph:String = d.icon
	var pt := int(rad*1.05)
	var gs := _font.get_string_size(glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,pt)
	ci.draw_string(_font,c+Vector2(-gs.x*.5,pt*.36),glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,Color(.18,.12,.08,a))
	var label := Bag.label(name)
	ci.draw_string(_font,r.position+Vector2(6,15),label,HORIZONTAL_ALIGNMENT_LEFT,r.size.x-10,11,Color(TEXT,.9*a))
	if count > 1:
		var t := "×%d" % count
		var ts := _font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,13)
		ci.draw_string(_font,r.end-Vector2(ts.x+6,6),t,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color(GOLD,a))

func _cell_rect(x:int,y:int,sz:Vector2i) -> Rect2:
	return Rect2(Vector2(x,y)*CELL,Vector2(sz)*CELL)

func _draw_grid() -> void:
	for y in Bag.ROWS:
		for x in Bag.COLS:
			var r := Rect2(Vector2(x,y)*CELL,Vector2.ONE*CELL)
			_grid.draw_rect(r.grow(-2),CELL_BG)
			_grid.draw_rect(r.grow(-2),LINE,false,1.)
	for it in bag.items:
		if it == _drag: continue
		var r := _cell_rect(it.x,it.y,bag.size_of(it))
		_tile(_grid,r,it.name,int(it.count))
		if it == _selected:
			_grid.draw_rect(r.grow(-1),GOLD,false,2.5)
	if not _drag.is_empty():
		var sz := bag.size_of({"name":_drag.name,"rot":_drag_rot})
		var cell := _hover_cell(sz)
		var ok := bag.can_place(_drag,cell.x,cell.y,_drag_rot)
		_grid.draw_rect(_cell_rect(cell.x,cell.y,sz).grow(-2),Color(.4,.85,.45,.28) if ok else Color(.9,.3,.25,.3))
		_tile(_grid,Rect2(_mouse-_grab_offset(sz),Vector2(sz)*CELL),_drag.name,int(_drag.count),true,not ok)

func _grab_offset(sz:Vector2i) -> Vector2:
	var g := _grab
	if _drag_rot != bool(_drag.rot):
		g = Vector2(g.y,g.x)
	return Vector2(clampf(g.x,0,sz.x*CELL),clampf(g.y,0,sz.y*CELL))

func _hover_cell(sz:Vector2i) -> Vector2i:
	var top := _mouse-_grab_offset(sz)+Vector2.ONE*CELL*.5
	return Vector2i(floori(top.x/CELL),floori(top.y/CELL))

func _draw_slot(box:Control,slot:String) -> void:
	var r := Rect2(Vector2.ZERO,box.size)
	box.draw_rect(r,CELL_BG)
	box.draw_rect(r,GOLD if _selected_slot == slot else LINE,false,2. if _selected_slot == slot else 1.)
	box.draw_string(_font,Vector2(10,20),Bag.SLOTS[slot],HORIZONTAL_ALIGNMENT_LEFT,-1,13,DIM)
	var name:String = bag.slots[slot]
	if name != "":
		_tile(box,Rect2(Vector2(10,28),Vector2(box.size.x-20,52)),name,1)
	else:
		box.draw_string(_font,Vector2(10,62),"空　（把装备拖到这里）",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color(DIM,.6))

func _draw_icon() -> void:
	var name := ""
	if not _selected.is_empty(): name = _selected.name
	elif _selected_slot != "": name = bag.slots[_selected_slot]
	if name == "":
		_icon.draw_rect(Rect2(Vector2.ZERO,_icon.size),CELL_BG)
		return
	_tile(_icon,Rect2(Vector2.ZERO,_icon.size),name,1)

# —— 交互 ——
func _item_at(cell:Vector2i) -> Dictionary:
	for it in bag.items:
		if Rect2i(it.x,it.y,bag.size_of(it).x,bag.size_of(it).y).has_point(cell):
			return it
	return {}

func _grid_input(e:InputEvent) -> void:
	if e is InputEventMouseMotion:
		_mouse = e.position
		if not _drag.is_empty():
			_grid.queue_redraw()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_mouse = e.position
		var cell := Vector2i(floori(e.position.x/CELL),floori(e.position.y/CELL))
		if e.pressed:
			var it := _item_at(cell)
			_selected_slot = ""
			_selected = it
			if not it.is_empty():
				_drag = it
				_drag_rot = bool(it.rot)
				_grab = e.position-Vector2(it.x,it.y)*CELL
			_refresh()
		elif not _drag.is_empty():
			_finish_drag(e.global_position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		var it := _item_at(Vector2i(floori(e.position.x/CELL),floori(e.position.y/CELL)))
		if not it.is_empty():
			_selected = it
			_selected_slot = ""
			_use_selected()

func _finish_drag(global:Vector2) -> void:
	var it := _drag
	_drag = {}
	for slot in _slots:
		if _slots[slot].get_global_rect().has_point(global):
			var d := Bag.info(it.name)
			if d.get("slot","") == slot:
				hud.toast(bag.equip(it))
				_selected = {}
				_selected_slot = slot
				changed.emit()
			else:
				hud.toast("这个槽位放不了"+Bag.label(it.name))
			_refresh()
			return
	var sz := bag.size_of({"name":it.name,"rot":_drag_rot})
	var cell := _hover_cell(sz)
	if bag.place(it,cell.x,cell.y,_drag_rot):
		changed.emit()
	_refresh()

func _slot_input(e:InputEvent,slot:String) -> void:
	if e is InputEventMouseButton and e.pressed:
		_selected = {}
		_selected_slot = slot if bag.slots[slot] != "" else ""
		if e.button_index == MOUSE_BUTTON_RIGHT and _selected_slot != "":
			hud.toast(bag.unequip(slot))
			_selected_slot = ""
			changed.emit()
		_refresh()

func _unhandled_key_input(e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_R and not _drag.is_empty():
		_drag_rot = not _drag_rot
		_grid.queue_redraw()
		get_viewport().set_input_as_handled()

func _use_selected() -> void:
	if _selected_slot != "":
		hud.toast(bag.unequip(_selected_slot))
		_selected_slot = ""
		changed.emit()
		_refresh()
		return
	if _selected.is_empty():
		return
	var name:String = _selected.name
	var d := Bag.info(name)
	if d.get("use","") == "equip":
		hud.toast(bag.equip(_selected))
		_selected_slot = d.slot
		_selected = {}
		changed.emit()
		_refresh()
		return
	if not bag.items.has(_selected):
		_selected = {}
	used.emit(name)
	if not bag.items.has(_selected):
		_selected = {}
	_refresh()

func _drop_selected() -> void:
	if _selected.is_empty():
		return
	var name:String = _selected.name
	bag.remove(name)
	if not bag.items.has(_selected):
		_selected = {}
	dropped.emit(name)
	_refresh()

func set_stats(s:Dictionary) -> void:
	stats = s
	_refresh()
