extends CanvasLayer

signal command(key:String)

const INK := Color("493b32")
const MUTED := Color("796b5f")
const PAPER := Color("fcf8efef")
const EDGE := Color("b99a70b8")
const LEAF := Color("4a806c")
const DEEP := Color("315c50")
const LIGHT := Color("f7efdfef")
const RIM := Color("dfc9a5")
const Timeline = preload("res://game/timeline.gd")
var stick := Vector2.ZERO
var fast := false
var _font:Font
var _ui := Control.new()
var _clock:Button
var _date := Label.new()
var _time := Label.new()
var _location := Label.new()
var _score := Label.new()
var _objective := Label.new()
var _toast := Label.new()
var _timer := Timer.new()
var _exit:Button
var _action:Button
var _modal:Control
var _chat := false
var _choices:Array = []
var _dial := Control.new()
var _night := false
var _mobile := false
var _stick_bg := Panel.new()
var _knob := Panel.new()
var _sprint:Button
var _finger := -1
var _last:Array = []
var _nav_back := Panel.new()

func _skin(fill:Color,rim:Color,radius:int,edge:=1,drop:=0,pad:=0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color=fill
	box.border_color=rim
	box.set_border_width_all(edge)
	box.set_corner_radius_all(radius)
	box.content_margin_left=pad
	box.content_margin_right=pad
	box.content_margin_top=pad*0.42
	box.content_margin_bottom=pad*0.42
	if drop>0:
		box.shadow_size=drop
		box.shadow_color=Color(0.12,0.09,0.07,0.14)
		box.shadow_offset=Vector2(0,drop*0.42)
	return box

func _place(widget:Control,p:Control,x:float,y:float,w:float,h:float,ax:=0.0,ay:=0.0) -> void:
	p.add_child(widget)
	widget.set_anchor(SIDE_LEFT,ax)
	widget.set_anchor(SIDE_RIGHT,ax)
	widget.set_anchor(SIDE_TOP,ay)
	widget.set_anchor(SIDE_BOTTOM,ay)
	widget.offset_left=x
	widget.offset_right=x+w
	widget.offset_top=y
	widget.offset_bottom=y+h

func _type(widget:Control,points:int,tint:Color) -> void:
	# SystemFont 在部分 Godot macOS 启动环境会返回空字体，导致所有中文和数字消失。
	# Godot 自带回退字体稳定支持界面文本。
	widget.add_theme_font_override("font",_font if _font else ThemeDB.fallback_font)
	widget.add_theme_font_size_override("font_size",points)
	widget.add_theme_color_override("font_color",tint)
	widget.add_theme_color_override("font_outline_color",Color(0.20,0.14,0.09,0.08))
	widget.add_theme_constant_override("outline_size",1)
	widget.add_theme_color_override("font_shadow_color",Color(0.12,0.09,0.06,0.12))
	widget.add_theme_constant_override("shadow_offset_x",0)
	widget.add_theme_constant_override("shadow_offset_y",1)
	widget.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _button(words:String,main:=false,compact:=false) -> Button:
	var b:=Button.new()
	var text_color := PAPER if main else INK
	_type(b,17 if compact else 18,text_color)
	b.text=words
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.focus_mode=Control.FOCUS_NONE
	b.custom_minimum_size=Vector2(0,38 if compact else 44)
	for k in ["font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		b.add_theme_color_override(k,text_color)
	b.add_theme_stylebox_override("normal",_skin(LEAF if main else PAPER,DEEP if main else EDGE,12 if compact else 13,1,2,12))
	b.add_theme_stylebox_override("hover",_skin(Color("5d927c") if main else LIGHT,DEEP if main else EDGE,12 if compact else 13,1,3,12))
	b.add_theme_stylebox_override("pressed",_skin(DEEP if main else RIM,DEEP if main else EDGE,12 if compact else 13,1,1,12))
	return b

func _shortcut(key:String,words:String,tip:String,main:=false) -> Button:
	var b:=_button(words,main,true)
	b.tooltip_text=tip
	b.pressed.connect(func():command.emit(key))
	return b

func _paint_dial() -> void:
	var mid := _dial.size*0.5
	_dial.draw_circle(mid,22,Color("293d59") if _night else Color("ffe8a3"),true,-1,true)
	if _night:
		_dial.draw_circle(mid+Vector2(-1,1),12,Color("ffdf8f"),true,-1,true)
		_dial.draw_circle(mid+Vector2(5,-4),11,Color("293d59"),true,-1,true)
		_dial.draw_circle(mid+Vector2(11,-8),2,Color("fff8de"))
		_dial.draw_circle(mid+Vector2(6,4),1.3,Color("fff8de"))
	else:
		_dial.draw_circle(mid,8,Color("f39a27"),true,-1,true)
		for j in 8:
			var angle := Vector2.RIGHT.rotated(TAU*j/8)
			_dial.draw_line(mid+angle*11,mid+angle*16,Color("cf8027"),2.5,true)

func _ready() -> void:
	layer=10
	_font=Typeface.install()
	add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter=Control.MOUSE_FILTER_IGNORE

	_clock=_shortcut("clock","","时段、季节与天气")
	_place(_clock,_ui,23,21,190,72)
	_dial.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_place(_dial,_clock,9,10,52,52)
	_dial.draw.connect(_paint_dial)
	_type(_time,26,INK)
	_type(_date,15,LEAF)
	_place(_time,_clock,70,3,112,35)
	_place(_date,_clock,70,39,114,25)
	_type(_score,17,LEAF)
	_score.add_theme_stylebox_override("normal",_skin(PAPER,RIM,17,2,2,13))
	_score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_score.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_place(_score,_ui,222,21,112,42)

	_nav_back.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_nav_back.add_theme_stylebox_override("panel",_skin(Color("fff9eee0"),Color("d6b98b66"),17,1,2,8))
	_place(_nav_back,_ui,-158,13,135,64,1)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",7)
	bar.alignment=BoxContainer.ALIGNMENT_END
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_place(bar,_ui,-150,20,117,48,1)
	for row in [["menu","菜单","打开小镇菜单"]]:
		bar.add_child(_shortcut(row[0],row[1],row[2]))

	_type(_location,17,PAPER)
	_location.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_location.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_location.add_theme_stylebox_override("normal",_skin(Color("2f614fdc"),Color("fff1c89a"),19,1,2,14))
	_place(_location,_ui,-123,23,246,40,0.5)
	_type(_objective,16,INK)
	_objective.add_theme_stylebox_override("normal",_skin(Color("fff9e9ef"),RIM,13,1,2,13))
	_objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_objective.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_place(_objective,_ui,23,102,307,43)

	_exit=_shortcut("exit","离开","回到街上")
	_place(_exit,_ui,-126,80,102,45,1)
	_action=_shortcut("action","","互动",true)
	_action.add_theme_stylebox_override("normal",_skin(LEAF,DEEP,24,2,5,18))
	_action.add_theme_color_override("font_color",PAPER)
	_action.add_theme_font_size_override("font_size",19)
	_place(_action,_ui,-150,-92,300,54,0.5,1)
	_action.hide()
	_exit.hide()
	_location.hide()
	_objective.hide()
	_type(_toast,18,PAPER)
	_toast.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_toast.add_theme_stylebox_override("normal",_skin(Color("3a3028e8"),Color("fff5d557"),19,1,4,18))
	_place(_toast,_ui,-265,-160,530,52,0.5,1)
	_toast.hide()
	add_child(_timer)
	_timer.one_shot=true
	_timer.timeout.connect(_toast.hide)
	_touch_controls()

func _touch_controls() -> void:
	_mobile=DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_stick_bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_knob.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_stick_bg.add_theme_stylebox_override("panel",_skin(Color("5a453536"),Color("fff5d6ac"),88,3))
	_knob.add_theme_stylebox_override("panel",_skin(Color("fff1daba"),Color("926741a2"),36,2,4))
	_place(_stick_bg,_ui,50,-208,154,154,0,1)
	_place(_knob,_stick_bg,45,45,64,64)
	_sprint=_button("跑步",false,true)
	_sprint.toggle_mode=true
	_sprint.toggled.connect(func(on:bool):
		fast=on
		_sprint.text="慢行" if on else "跑步")
	_place(_sprint,_ui,-178,-147,115,73,1,1)
	_stick_bg.visible=_mobile
	_sprint.visible=_mobile

func _input(event:InputEvent) -> void:
	if opened():
		return
	if event is InputEventScreenTouch:
		if not _mobile:
			_mobile=true
			_stick_bg.show()
			_sprint.show()
		if event.pressed and _finger<0 and _stick_bg.get_global_rect().grow(9).has_point(event.position):
			_finger=event.index
			_move_stick(event.position)
		elif not event.pressed and event.index==_finger:
			_reset_stick()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index==_finger:
		_move_stick(event.position)

func _move_stick(pos:Vector2) -> void:
	var offset := (pos-_stick_bg.get_global_rect().get_center()).limit_length(49)
	stick=Vector2.ZERO if offset.length()<6 else offset/49
	_knob.position=Vector2(45,45)+offset
	get_viewport().set_input_as_handled()

func _reset_stick() -> void:
	stick=Vector2.ZERO
	_finger=-1
	_knob.position=Vector2(45,45)

func status(day:int,minute:int,season:String,night:bool,location:String,score:int,objective:String,action:String,inside:bool) -> void:
	var values := [day,minute,season,night,location,score,objective,action,inside]
	if values==_last:
		return
	_last=values
	if _night!=night:
		_night=night
		_dial.queue_redraw()
	_time.text="%02d:%02d" % [floori(minute/60.0)%24,minute%60]
	# 季节名跟随场景实际季节（季节锁定时日历月份可能不同）
	var shown:int=Timeline.SEASONS.find(season)
	_date.text="%s %d日  %s" % [Timeline.NAMES[shown if shown>=0 else Timeline.month(day)],Timeline.date(day),Timeline.WEEK[(day-1)%7]]
	_score.text="积分 %d" % score
	_location.text=location
	_location.visible=not location.is_empty()
	_objective.text=objective
	_objective.visible=not objective.is_empty()
	_objective.size=Vector2(307,43)
	_action.text=action
	_action.visible=not action.is_empty() and not opened()
	_exit.visible=inside

func toast(text:String) -> void:
	_toast.text=text
	_toast.visible=not text.is_empty()
	_timer.start(3.3)

func opened() -> bool:
	return is_instance_valid(_modal)

func is_chat() -> bool:
	return _chat and opened()

func close() -> void:
	_chat=false
	if opened():
		_modal.hide()
		_modal.queue_free()
	_modal=null
	_choices=[]
	_stick_bg.visible=_mobile
	_sprint.visible=_mobile
	_action.visible=not _action.text.is_empty()

func choose(i:int) -> void:
	if not opened() or i<0 or i>=_choices.size():
		return
	var callback:Callable=_choices[i][1]
	close()
	if callback.is_valid():
		callback.call()

## 全屏的自绘界面（如网格背包）作为模态窗打开，Esc / close() 关闭。
func modal(view:Control) -> void:
	close()
	_reset_stick()
	_stick_bg.hide()
	_sprint.hide()
	_action.hide()
	_choices=[]
	_modal=view
	_ui.add_child(view)

func panel(title:String,body:String,buttons:Array,columns:int=1) -> void:
	_present(title,body,buttons,clampi(columns,1,5),false)

# sections: [{title, hint, columns, items:[[文字, Callable, 是否当前]]}]，footer 同 items。
func settings(title:String,summary:String,sections:Array,footer:Array) -> void:
	close()
	_reset_stick()
	_stick_bg.hide()
	_sprint.hide()
	_action.hide()
	_toast.hide()
	_choices=[]
	var shade := ColorRect.new()
	_modal=shade
	_ui.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color=Color("271b1566")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",_skin(PAPER,EDGE,18,1,8,24))
	var w := 820
	var h := 640
	_place(frame,shade,-w*0.5,-h*0.5,w,h,0.5,0.5)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",12)
	frame.add_child(stack)
	# 标题栏：大标题 + 状态胶囊 + 关闭
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation",12)
	stack.add_child(head)
	var name_label := Label.new()
	_type(name_label,26,INK)
	name_label.text=title
	head.add_child(name_label)
	var state := Label.new()
	_type(state,15,DEEP)
	state.text=summary
	state.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	state.add_theme_stylebox_override("normal",_skin(Color("e3f0e4"),Color("9cc3a8"),14,1,0,12))
	head.add_child(state)
	head.add_spacer(false)
	var dismiss := _button("×",false,true)
	dismiss.tooltip_text="关闭"
	dismiss.custom_minimum_size=Vector2(44,40)
	dismiss.pressed.connect(close)
	head.add_child(dismiss)
	var rule := ColorRect.new()
	rule.color=RIM
	rule.custom_minimum_size=Vector2(0,2)
	rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	stack.add_child(scroll)
	var cards := VBoxContainer.new()
	cards.add_theme_constant_override("separation",12)
	cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(cards)
	for section in sections:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel",_skin(Color("f8f1e5d9"),RIM,12,1,2,18))
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cards.add_child(card)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation",9)
		card.add_child(inner)
		var caption := HBoxContainer.new()
		caption.add_theme_constant_override("separation",10)
		inner.add_child(caption)
		var mark := ColorRect.new()
		mark.color=LEAF
		mark.custom_minimum_size=Vector2(5,22)
		mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
		caption.add_child(mark)
		var heading := Label.new()
		_type(heading,19,INK)
		heading.text=section.title
		caption.add_child(heading)
		if section.has("hint"):
			var hint := Label.new()
			_type(hint,14,MUTED)
			hint.text=section.hint
			hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			caption.add_child(hint)
		var grid := GridContainer.new()
		grid.columns=section.get("columns",3)
		grid.add_theme_constant_override("h_separation",8)
		grid.add_theme_constant_override("v_separation",8)
		inner.add_child(grid)
		for item in section.items:
			grid.add_child(_option(item))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation",8)
	stack.add_child(foot)
	for i in footer.size():
		var b := _option(footer[i],i==footer.size()-1)
		foot.add_child(b)

func _option(item:Array,main:=false) -> Button:
	var active:bool=item.size()>2 and item[2]
	var b := _button(("● " if active else "")+String(item[0]),main or active,true)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if active:
		b.add_theme_stylebox_override("normal",_skin(LEAF,DEEP,14,2,2,12))
	b.pressed.connect(choose.bind(_choices.size()))
	_choices.append(item)
	return b

func chat(title:String,body:String,buttons:Array) -> void:
	_present(title,body,buttons,clampi(buttons.size(),1,3),true)

func town_map(buttons:Array,town:Dictionary,homes:Array,player:Vector2,season:String) -> void:
	var guide := preload("res://ui/town_map.gd").new()
	guide.configure(town,homes,player,season,buttons,_font)
	guide.destination.connect(choose)
	_present("小镇地图","点地图或右侧地名出发，手动移动可随时接管。",buttons,2,false,guide)

func show_calendar(title:String,summary:String,cells:Array,buttons:Array) -> void:
	var sheet:=preload("res://ui/calendar.gd").new()
	sheet.configure(cells,_font)
	sheet.date_selected.connect(_choose_action)
	_present(title,summary,buttons,2,false,sheet)

func show_bonds(title:String,summary:String,nodes:Array,buttons:Array) -> void:
	var graph:=preload("res://ui/bonds.gd").new()
	graph.configure(nodes,_font)
	graph.selected.connect(_choose_action)
	_present(title,summary,buttons,2,false,graph)

func _choose_action(action:Callable) -> void:
	close()
	if action.is_valid():
		action.call()

func _present(title:String,body:String,buttons:Array,columns:int,talking:bool,guide:Control=null) -> void:
	close()
	_chat=talking
	_reset_stick()
	_stick_bg.hide()
	_sprint.hide()
	_action.hide()
	_toast.hide()
	_choices=buttons.duplicate()
	var shade := ColorRect.new()
	_modal=shade
	_ui.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color=Color(0,0,0,0) if talking else Color("271b1559")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",_skin(PAPER,EDGE,18,1,8,22))
	var w := 744 if talking else clampi(380+columns*147,558,940)
	var h := 212 if talking else 585
	if guide:
		w=1166
		h=659
	_place(frame,shade,-w*0.5,-h-25 if talking else -h*0.5,w,h,0.5,1 if talking else 0.5)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",10)
	frame.add_child(stack)
	var row := HBoxContainer.new()
	stack.add_child(row)
	var speaker := Label.new()
	_type(speaker,19 if talking else 24,PAPER if talking else INK)
	speaker.text=title
	speaker.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if talking:
		speaker.add_theme_stylebox_override("normal",_skin(LEAF,DEEP,14,1,1,12))
	row.add_child(speaker)
	row.add_spacer(false)
	var dismiss := _button("×",false,true)
	dismiss.tooltip_text="关闭"
	dismiss.pressed.connect(close)
	row.add_child(dismiss)
	var host:Container=stack
	if guide:
		var split := HBoxContainer.new()
		split.add_theme_constant_override("separation",18)
		split.size_flags_vertical=Control.SIZE_EXPAND_FILL
		stack.add_child(split)
		split.add_child(guide)
		host=split
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.follow_focus=true
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	host.add_child(scroll)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",13)
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	if not body.is_empty():
		var words := Label.new()
		_type(words,19 if talking else 18,INK if talking else MUTED)
		words.text=body
		words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		words.add_theme_constant_override("line_spacing",5)
		content.add_child(words)
	var grid := GridContainer.new()
	grid.columns=columns
	grid.add_theme_constant_override("h_separation",9)
	grid.add_theme_constant_override("v_separation",8)
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if talking and buttons.size()<=3:
		stack.add_child(grid)
	else:
		content.add_child(grid)
	for i in buttons.size():
		var words:String=buttons[i][0]
		var choice := _button(words,(talking or guide!=null) and i==0,guide!=null)
		choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		choice.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		choice.pressed.connect(choose.bind(i))
		grid.add_child(choice)
	if not talking and not guide:
		_fit_panel.call_deferred(frame,w,columns,buttons.size())

func _fit_panel(frame:PanelContainer,w:int,columns:int,n:int) -> void:
	if not is_instance_valid(frame) or not frame.is_visible_in_tree():
		return
	var stack := frame.get_child(0)
	var scroll:ScrollContainer=stack.get_child(1)
	var content:VBoxContainer=scroll.get_child(0)
	var estimate := 155+ceili(float(n)/columns)*54
	var h:=clampi(maxi(estimate,ceili(content.get_combined_minimum_size().y)+110),216,620)
	frame.offset_left=-w*0.5
	frame.offset_right=w*0.5
	frame.offset_top=-h*0.5
	frame.offset_bottom=h*0.5
