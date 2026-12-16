extends Control

# The map and the destination list use the same bound travel callbacks.
signal destination(index:int)

const PAPER := Color("fff7e2")
const PINE := Color("32664d")
const RIVER := Color("357b8a")
const INK := Color("51372a")
const RED := Color("df5944")
const SHORT := {0:"山风磨坊",1:"面包店",2:"杂货铺",3:"金色麦田",4:"咖啡馆",5:"邮局",25:"小橘的家",27:"风铃湖",29:"锦鱼河",50:"瑞幸",51:"邮筒",66:"旧站长椅"}
const ROOFS := [0xb5533c,0xbd543b,0xb76b2d,0xc38138,0x35816d,0x4c678a]
var _town:Dictionary
var _places := {}
var _player := Vector2.ZERO
var _season := "spring"
var _font:Font
var _turf:Color
var _water:Color
var _tree:Color

# Compress the stretch north of the bridge to leave room for the streets.
func _point(x:float,z:float) -> Vector2:
	var y := 198.0+(z+23.0)*(3.12 if z < -23.0 else 5.67)
	return Vector2(360.0+x*6.78,y)

func configure(town:Dictionary,homes:Array,player:Vector2,season:String,buttons:Array,font:Font) -> void:
	custom_minimum_size=Vector2(720,550)
	size_flags_vertical=Control.SIZE_SHRINK_CENTER
	clip_contents=true
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	_town=town
	_season=season
	_font=font if font else ThemeDB.fallback_font
	_player=_point(player.x,player.y)
	_turf=Color({"winter":"e6f0f0","autumn":"eddb9d","summer":"bfdb97"}.get(season,"d3e7aa"))
	_water=Color("b1dce9" if season=="winter" else "80cace")
	_tree=Color({"winter":"91bcb6","autumn":"d68c3f","summer":"5c9961"}.get(season,"79ae62"))
	for id in 6:
		var spot:Dictionary=town.spots[id]
		_places[id]=[_point(spot.x,spot.z),ROOFS[id]]
	for home:Dictionary in homes:
		_places[int(home.id)]=[_point(home.x,home.z),int(home.color)]
	_places[25]=[_point(town.villa.x,town.villa.z),0xb45036]
	_places[50]=[_point(town.kiosk.x,town.kiosk.z),0x345793]
	_places[51]=[_point(town.kiosk.mail[0],town.kiosk.mail[1]),0x345793]
	_places[27]=[_point(10.7,-54),0x327484]
	_places[29]=[_point(25,-14.65),0x327484]
	for i in buttons.size():
		var callback:Callable=buttons[i][1]
		var args := callback.get_bound_arguments()
		if args.is_empty() or not _places.has(args[0]):
			continue
		var id:int=args[0]
		_pin(id,i,buttons[i][0])
	var pin:=Control.new()
	pin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(pin)
	pin.position=_player
	pin.draw.connect(_draw_player.bind(pin))

func _pin(id:int,index:int,full_name:String) -> void:
	var pt:Vector2=_places[id][0]
	var center := pt+Vector2(0,27)
	match id:
		27,29: center=pt
		3: center=_point(19,22)
		50: center=pt+Vector2(-8,-27)
		51: center=pt+Vector2(-11,32)
		66: center=pt+Vector2(22,27)
	var caption:String=SHORT.get(id,full_name)
	var b := Button.new()
	b.text=caption
	b.tooltip_text=full_name
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",_font)
	b.add_theme_font_size_override("font_size",15)
	var water := id in [27,29]
	var private_home := id>=60 and id<66
	var tone := RIVER if water else (PINE if private_home else INK)
	for mode in ["normal","hover","pressed"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=PAPER if mode=="normal" else Color("ffdf90")
		if water:
			style.bg_color=RIVER if mode=="normal" else Color("285963")
		style.border_color=Color("fff9ef") if water else Color(tone,0.5)
		style.set_corner_radius_all(12)
		style.set_border_width_all(1)
		style.shadow_color=Color("4e472c29")
		style.shadow_offset=Vector2(0,2)
		style.shadow_size=2
		b.add_theme_stylebox_override(mode,style)
		var prop:String = "font_color" if mode=="normal" else "font_"+mode+"_color"
		b.add_theme_color_override(prop,PAPER if water else tone)
	b.size=Vector2(maxf(52,caption.length()*16+12),29)
	b.position=(center-b.size*0.5).round()
	b.pressed.connect(func():destination.emit(index))
	add_child(b)
	if not water:
		var target := Button.new()
		target.flat=true
		target.focus_mode=Control.FOCUS_NONE
		target.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		target.tooltip_text=full_name
		target.size=Vector2(38,28)
		target.position=pt-Vector2(19,15)
		target.pressed.connect(func():destination.emit(index))
		add_child(target)

func _draw_player(pin:Control) -> void:
	pin.draw_circle(Vector2.ZERO,13,Color("c7433340"),true,-1,true)
	pin.draw_circle(Vector2.ZERO,9.3,PAPER,true,-1,true)
	pin.draw_circle(Vector2.ZERO,6.5,RED,true,-1,true)
	pin.draw_circle(Vector2(-1,-1),2.1,PAPER,true,-1,true)

func _patch(rect:Rect2,color:Color,radius:int) -> void:
	var paper:=StyleBoxFlat.new()
	paper.bg_color=color
	paper.set_corner_radius_all(radius)
	draw_style_box(paper,rect)

func _foliage(pos:Vector2,r:float) -> void:
	draw_circle(pos+Vector2(0,2),r,Color("416c4844"),true,-1,true)
	draw_circle(pos,r,_tree,true,-1,true)
	draw_circle(pos-Vector2(r*0.27,r*0.26),r*0.63,_tree.lightened(0.24),true,-1,true)

func _building(pos:Vector2,roof:Color) -> void:
	_patch(Rect2(pos+Vector2(-13,-5),Vector2(27,19)),Color("553d2942"),4)
	_patch(Rect2(pos+Vector2(-12,-7),Vector2(24,19)),Color("ffedbc"),3)
	draw_rect(Rect2(pos+Vector2(-3,2),Vector2(6,10)),Color("976340"))
	for side in [-1,1]:
		draw_rect(Rect2(pos+Vector2(side*7.5-2,2),Vector2(4,5)),RIVER)
	draw_colored_polygon(PackedVector2Array([pos+Vector2(-16,0),pos+Vector2(-11,-11),pos+Vector2(11,-11),pos+Vector2(16,0)]),roof)
	draw_line(pos+Vector2(-11,-11),pos+Vector2(11,-11),Color("fffaf3") if _season=="winter" else roof.darkened(.25),3,true)

func _draw() -> void:
	if _town.is_empty():
		return
	_patch(Rect2(0,0,720,550),Color("89a474"),23)
	_patch(Rect2(2,2,716,546),_turf,21)
	for j in 75:
		var x:=float(26+(j*211)%664)
		var y:=float(24+(j*383)%502)
		draw_circle(Vector2(x,y),2.8,Color("fffbe578"))
		draw_circle(Vector2(x+4,y-3),1.7,Color("fffbe589"))
	# The lake, three islands, river bed and plank crossing use town coordinates.
	var lake:=_point(10.7,-54)
	var edge:=PackedVector2Array()
	for j in 80:
		var a:=j*TAU/80
		edge.append(lake+Vector2(216*cos(a),81*sin(a))*(1+0.021*cos(7*a)+0.017*sin(11*a)))
	draw_colored_polygon(edge,_water)
	edge.append(edge[0])
	draw_polyline(edge,Color("589b91"),3,true)
	for island in [Vector3(0,-53,3.4),Vector3(24,-60,4.5),Vector3(16,-43,2.7)]:
		var ip:=_point(island.x,island.y)
		draw_circle(ip,island.z*4.6,_turf,true,-1,true)
		_foliage(ip,7)
	for j in 14:
		var center := lake+Vector2(164*cos(j*2.4),54*sin(j*1.18))
		draw_line(center-Vector2(6,0),center+Vector2(6,0),Color("ffffff9c"),1.7,true)
	var river:=PackedVector2Array()
	for j in range(-4,53):
		river.append(_point(j,-14.65+0.49*sin(j*0.29)))
	draw_polyline(river,Color("589b91"),32,true)
	draw_polyline(river,_water,28,true)
	draw_circle(river[0],14,_water)
	for route:Array in _town.paths:
		var line:=PackedVector2Array()
		for at in route:
			line.append(_point(at[0],at[1]))
		draw_polyline(line,Color("e0be81"),11,true)
		draw_polyline(line,Color("ffedbf"),8.5,true)
	var bridge:=_point(_town.bridgeX,_town.bridgeZ)
	for j in range(-4,5):
		draw_line(bridge+Vector2(-9,j*5),bridge+Vector2(9,j*5),Color("ae6443"),4)
	for s in [-1,1]:
		draw_line(bridge+Vector2(s*8,-21),bridge+Vector2(s*8,21),Color("793e32"),2)
	for tree in _town.trees:
		_foliage(_point(tree[0],tree[1]),6.4*tree[2])
	for home in _places.keys():
		if home<60:
			continue
		var spot:Vector2=_places[home][0]
		if home==66:
			continue
		var street_x:=spot.x+38 if spot.x<360 else spot.x-38
		draw_polyline(PackedVector2Array([spot,Vector2(street_x,spot.y),Vector2(street_x,370)]),Color("f9e6b2"),6,true)
	var field:=_point(10,13)
	_patch(Rect2(field,Vector2(109,79)),Color("d9ae52"),8)
	for j in 10:
		draw_line(field+Vector2(9+j*10,6),field+Vector2(9+j*10,73),Color("f4d578"),4)
	for key in _places:
		if key in [27,29]:
			continue
		var pos:Vector2=_places[key][0]
		var rgb:int=_places[key][1]
		if key==51:
			_patch(Rect2(pos+Vector2(-7,-9),Vector2(14,19)),Color("345793"),4)
			draw_line(pos+Vector2(-4,-2),pos+Vector2(4,-2),PAPER,2)
		else:
			_building(pos,Color.hex((rgb<<8)|255))
		if key==0:
			for j in 4:
				var a:=Vector2.RIGHT.rotated(j*PI/2+0.52)
				draw_line(pos+Vector2(0,-9),pos+Vector2(0,-9)+a*21,INK,4,true)
				draw_line(pos+Vector2(0,-9)+a*5,pos+Vector2(0,-9)+a*20,PAPER,2,true)
			draw_circle(pos+Vector2(0,-9),3,INK)
	_patch(Rect2(21,20,154,76),Color("fffcf0dd"),14)
	draw_circle(Vector2(43,43),8,PAPER,true,-1,true)
	draw_circle(Vector2(43,43),5.5,RED,true,-1,true)
	draw_string(_font,Vector2(60,49),"小橘在这里",HORIZONTAL_ALIGNMENT_LEFT,-1,16,INK)
	draw_circle(Vector2(43,73),5.5,PINE,true,-1,true)
	draw_string(_font,Vector2(60,79),"邻居的家",HORIZONTAL_ALIGNMENT_LEFT,-1,16,PINE)
	draw_string(_font,Vector2(667,41),"北",HORIZONTAL_ALIGNMENT_LEFT,-1,16,PINE)
	draw_colored_polygon(PackedVector2Array([Vector2(675,49),Vector2(666,76),Vector2(675,69),Vector2(684,76)]),PINE)
