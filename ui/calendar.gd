extends Control

signal date_selected(action:Callable)

const WEEK := ["周一","周二","周三","周四","周五","周六","周日"]
const INK := Color("523925")
const MOSS := Color("286849")
const RUST := Color("a34731")
const GOLD := Color("edb446")
const MILK := Color("fffcf3")
const DIM := Color("8a7965")
const BORDER := Color("e0c89c")
const STEP := Vector2(100,112)
const BOX := Vector2(94,106)
var _font:Font

func configure(cells:Array,font:Font) -> void:
	custom_minimum_size=Vector2(720,550)
	size_flags_vertical=Control.SIZE_SHRINK_CENTER
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	_font=font if font else ThemeDB.fallback_font
	for col in WEEK.size():
		_write(self,WEEK[col],Vector2(13+col*STEP.x,8),Vector2(BOX.x,32),17,RUST if col>=5 else MOSS)
	for i in mini(cells.size(),28):
		var cell:Dictionary=cells[i]
		_add_day(cell,i)
	_write(self,"今天",Vector2(42,500),Vector2(42,36),16,MOSS)
	_write(self,"生日",Vector2(143,500),Vector2(42,36),16,RUST)
	_write(self,"节日",Vector2(243,500),Vector2(42,36),16,INK)
	_write(self,"点选日期查看当天安排",Vector2(501,500),Vector2(194,36),16,DIM)

func _write(parent:Control,words:String,pos:Vector2,bounds:Vector2,points:int,tint:Color) -> void:
	var label:=Label.new()
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",_font)
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",tint)
	label.position=pos
	label.size=bounds
	label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.text=words
	parent.add_child(label)

func _card(bg:Color,edge:Color,width:int) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.set_corner_radius_all(12)
	style.bg_color=bg
	style.border_color=edge
	style.set_border_width_all(width)
	return style

func _add_day(cell:Dictionary,index:int) -> void:
	var day:=int(cell.day)
	var label:=str(cell.label).strip_edges()
	var today:=bool(cell.today)
	var past:=bool(cell.past)
	var festival:=bool(cell.festival)
	var birthday:=label.contains("生日")
	var col:=index%7
	var row:=floori(index/7.)
	var b:=Button.new()
	b.position=Vector2(13,46)+Vector2(col,row)*STEP
	b.size=BOX
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.tooltip_text="%d 日　%s"%[day,label] if not label.is_empty() else "%d 日"%day
	var bg:=Color("f2ebdc") if past else MILK
	var edge:=BORDER
	if birthday:
		bg=Color("ffebe0")
		edge=Color("e8a992")
	if festival:
		bg=Color("fff0bf")
		edge=GOLD
	if today:
		bg=MOSS
		edge=Color("195238")
	b.add_theme_stylebox_override("normal",_card(bg,edge,2 if today or festival else 1))
	b.add_theme_stylebox_override("hover",_card(bg.lightened(.14),GOLD,3))
	b.add_theme_stylebox_override("pressed",_card(bg.darkened(.09),MOSS,2))
	var action:Callable=cell.action
	b.pressed.connect(func():date_selected.emit(action))
	add_child(b)
	var tone:=DIM if past else (RUST if col>=5 else INK)
	_write(b,str(day),Vector2(3,3),Vector2(43,35),23,MILK if today else tone)
	if today:
		_write(b,"今天",Vector2(48,5),Vector2(38,30),14,Color("ffdfa0"))
	if not label.is_empty():
		var lines:=label.replace(" · ","\n").replace("、","\n").split("\n",false)
		var caption:="\n".join(lines.slice(0,2))
		var tint:=RUST if birthday else (INK if festival else MOSS)
		_write(b,caption,Vector2(3,46),Vector2(88,54),14,MILK if today else tint)
	if birthday or festival:
		b.draw.connect(_draw_badge.bind(b,birthday,today))
	if past and not today:
		b.modulate=Color("f4f0e8")

func _draw_badge(b:Button,birthday:bool,today:bool) -> void:
	var pt:=Vector2(69,43) if today else Vector2(71,21)
	if birthday:
		_draw_cake(b,pt)
	else:
		_draw_flower(b,pt)

func _draw_cake(canvas:Control,p:Vector2) -> void:
	canvas.draw_style_box(_card(Color("dd795e"),RUST,1),Rect2(p+Vector2(-11,-2),Vector2(22,12)))
	canvas.draw_line(p+Vector2(-8,2),p+Vector2(8,2),MILK,2.5,true)
	for x in [-5,0,5]:
		canvas.draw_line(p+Vector2(x,-2),p+Vector2(x,-7),RUST,1.8,true)
		canvas.draw_circle(p+Vector2(x,-8),1.75,GOLD,true,-1,true)

func _draw_flower(canvas:Control,p:Vector2) -> void:
	for j in 6:
		canvas.draw_circle(p+Vector2.UP.rotated(j*PI/3.)*6.5,4.3,GOLD,true,-1,true)
	canvas.draw_circle(p,4.3,RUST,true,-1,true)

func _draw() -> void:
	draw_style_box(_card(Color("f6e9ce"),BORDER,1),Rect2(0,0,720,550))
	draw_circle(Vector2(30,518),9,MOSS,true,-1,true)
	draw_circle(Vector2(30,518),3.5,MILK,true,-1,true)
	_draw_cake(self,Vector2(128,518))
	_draw_flower(self,Vector2(228,518))
