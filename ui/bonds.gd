extends Control

signal selected(action:Callable)

const CENTER := Vector2(360,254)
const RADII := Vector2(262,197)
const CREAM := Color("fff9e8")
const PINE := Color("225b4a")
const INK := Color("493727")
const ROSE := Color("bb5161")
const GREEN := Color("3a886a")
const TAN := Color("a88753")
const GOLD := Color("ffcf62")
const COLORS := ["47699d","985c27","af4d32","31788b","a17119","528349","347259","946c48","6a5689"]
var _font:Font
var _links:Array[Dictionary]=[]
var _hover:=-1

func configure(nodes:Array,font:Font) -> void:
	custom_minimum_size=Vector2(720,550)
	size_flags_vertical=Control.SIZE_SHRINK_CENTER
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	_font=font if font else ThemeDB.fallback_font
	var outer:Array[Dictionary]=[]
	for entry:Dictionary in nodes:
		if entry.center:
			_card(entry,CENTER)
		else:
			outer.append(entry)
	outer.sort_custom(func(a:Dictionary,b:Dictionary):return int(a.id)<int(b.id))
	for i in outer.size():
		var entry:=outer[i]
		var point:=(CENTER+RADII*Vector2.UP.rotated(TAU*i/outer.size())).round()
		_links.append({"point":point,"tone":_tone(entry),"score":entry.score,"id":entry.id})
		_card(entry,point)
	for i in 3:
		_text(self,["伴侣","好友","邻居"][i],Vector2(55+i*100,508),Vector2(45,26),15,INK)
	_text(self,"线越粗，交情越深",Vector2(518,508),Vector2(172,26),15,PINE)

func _tone(entry:Dictionary)->Color:
	if entry.partner:return ROSE
	return GREEN if entry.score>=45. else TAN

func _style(fill:Color,rim:Color,edge:int,radius:int)->StyleBoxFlat:
	var panel:=StyleBoxFlat.new()
	panel.bg_color=fill
	panel.border_color=rim
	panel.set_border_width_all(edge)
	panel.set_corner_radius_all(radius)
	return panel

func _text(host:Control,words:String,pos:Vector2,area:Vector2,points:int,color:Color):
	var label:=Label.new()
	label.add_theme_font_override("font",_font)
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",color)
	label.clip_text=true
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.position=pos
	label.size=area
	label.text=words
	host.add_child(label)

func _mark(id:int):
	_hover=id
	queue_redraw()

func _card(entry:Dictionary,pos:Vector2):
	var b:=Button.new()
	var chosen:bool=entry.center
	var tone:=_tone(entry)
	var size_px:=Vector2(198,110) if chosen else Vector2(154,84)
	b.size=size_px
	b.position=pos-size_px*.5
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var fill:=PINE if chosen else (Color("ffefea") if entry.partner else CREAM)
	var rim:=Color("f1bc5d") if chosen else tone
	var normal:=_style(fill,rim,3 if chosen else 2,28 if chosen else 19)
	normal.shadow_color=Color("38402928")
	normal.shadow_size=4
	normal.shadow_offset=Vector2(0,3)
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",_style(fill.lightened(.10),Color("f1ac3b"),3,21))
	b.add_theme_stylebox_override("pressed",_style(fill.darkened(.09),rim,3,21))
	b.mouse_entered.connect(_mark.bind(int(entry.id)))
	b.mouse_exited.connect(_mark.bind(-1))
	var action:Callable=entry.action
	b.pressed.connect(func():selected.emit(action))
	b.draw.connect(_details.bind(b,entry))
	add_child(b)
	if chosen:
		_text(b,entry.name,Vector2(49,9),Vector2(115,33),22,CREAM)
		_text(b,"与小橘的好感  %.1f"%entry.score,Vector2(5,45),Vector2(188,32),16,CREAM)
	else:
		_text(b,entry.name,Vector2(45,6),Vector2(98,28),18,INK)
		_text(b,"%s  %.1f"%[entry.label,entry.score],Vector2(4,32),Vector2(146,29),15,ROSE if entry.partner else PINE)

func _details(b:Button,entry:Dictionary):
	var chosen:bool=entry.center
	var tint:=Color(COLORS[int(entry.id)%COLORS.size()])
	var mid:=Vector2(39,27) if chosen else Vector2(27,21)
	var a:=Vector2(23,87) if chosen else Vector2(16,69)
	var length:=b.size.x-a.x*2.
	b.draw_circle(mid,15.,CREAM,true,-1,true)
	b.draw_circle(mid,13.,tint,true,-1,true)
	# Each resident's small crest uses the same colour and symbol in every view.
	var id:=int(entry.id)
	match id:
		0:
			b.draw_rect(Rect2(mid-Vector2(8,5),Vector2(16,11)),CREAM)
			b.draw_polyline(PackedVector2Array([mid+Vector2(-8,-5),mid+Vector2(0,1),mid+Vector2(8,-5)]),tint,1.4,true)
		1:
			b.draw_style_box(_style(CREAM,CREAM,0,6),Rect2(mid-Vector2(9,6),Vector2(18,12)))
			for x in [-4,0,4]:b.draw_line(mid+Vector2(x,-6),mid+Vector2(x-1,-2),tint,1.7,true)
		2:
			b.draw_line(mid+Vector2(-5,5),mid+Vector2(7,-7),CREAM,3.8,true)
			b.draw_circle(mid+Vector2(-5,5),3.5,GOLD,true,-1,true)
		3:
			b.draw_circle(mid+Vector2(-2,0),5.8,CREAM,true,-1,true)
			b.draw_colored_polygon(PackedVector2Array([mid,mid+Vector2(8,-5),mid+Vector2(8,5)]),CREAM)
			b.draw_circle(mid+Vector2(-4,-1),1.2,tint)
		4:
			var corners:=PackedVector2Array()
			for k in 10:corners.append(mid+Vector2.UP.rotated(PI*k/5.)*(9.5 if k%2==0 else 4.6))
			b.draw_colored_polygon(corners,CREAM)
		5:
			for k in 5:b.draw_circle(mid+Vector2.UP.rotated(TAU*k/5.)*5.,3.7,CREAM,true,-1,true)
			b.draw_circle(mid,3.,GOLD,true,-1,true)
		6:
			b.draw_arc(mid+Vector2(5,0),3.6,-PI*.5,PI*.5,10,CREAM,1.8,true)
			b.draw_style_box(_style(CREAM,CREAM,0,3),Rect2(mid+Vector2(-8,-4),Vector2(13,10)))
			b.draw_line(mid+Vector2(-7,8),mid+Vector2(5,8),CREAM,1.5,true)
		7:
			b.draw_arc(mid,8,0,TAU,30,CREAM,1.6,true)
			b.draw_polyline(PackedVector2Array([mid+Vector2(0,-5),mid,mid+Vector2(4,2)]),CREAM,1.8,true)
		8:
			b.draw_circle(mid,8,CREAM,true,-1,true)
			b.draw_circle(mid+Vector2(4,-3),7,tint,true,-1,true)
	b.draw_line(a,a+Vector2.RIGHT*length,Color("53937f") if chosen else Color("eadfc9"),5,true)
	var ratio:=clampf(float(entry.score)/100.,0.,1.)
	if ratio>0.:
		b.draw_line(a,a+Vector2.RIGHT*length*ratio,GOLD if chosen else _tone(entry),5,true)

func _draw():
	draw_style_box(_style(Color("e8edda"),Color("bbccab"),2,22),Rect2(0,0,720,550))
	for k in 80:
		var pt:=Vector2(12+(k*113)%695,14+(k*167)%471)
		draw_circle(pt,1.2+(k%3)*.55,Color("fffffbbb"),true,-1,true)
	for link in _links:
		var end:Vector2=link.point
		var tone:Color=link.tone
		var width:=1.65+float(link.score)*.049
		if _hover==link.id:
			tone=tone.darkened(.2)
			width+=2.
		var line:=PackedVector2Array()
		var offset:=(end-CENTER).orthogonal().normalized()*13.
		for k in 21:
			var t:=k/20.
			line.append(CENTER.lerp(end,t)+offset*sin(PI*t))
		draw_polyline(line,Color("fffdf0"),width+3.,true)
		draw_polyline(line,tone,width,true)
		draw_circle(line[11],width*.5+3.,tone,true,-1,true)
		draw_circle(line[11],2.2,CREAM,true,-1,true)
	for i in 3:
		var start:=Vector2(26+i*100,521)
		draw_line(start,start+Vector2(26,0),[ROSE,GREEN,TAN][i],4.5,true)
