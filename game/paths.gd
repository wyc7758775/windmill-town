extends RefCounted

# 坐标使用世界平面 (x,z)。室内地图单独建网，居民在玩家进屋后仍能按室外路线回家。
const LAKE := Vector2(10.7, -54.0)
const ISLANDS := [Vector3(0,-53,3.4),Vector3(24,-60,4.5),Vector3(16,-43,2.7)]
const RADIUS := 0.30
const BUCKET := 4.0
const OUTDOORS := Rect2i(-98,-160,197,231)
const INDOORS := Rect2i(-19,-16,39,33)
var _town_grid := AStarGrid2D.new()
var _room_grid := AStarGrid2D.new()
var _zones := {}
var _furniture: Array[Rect2] = []
var _winter := false
var _room := -1
var _bridge := Vector2(10.7,-14.631)

func setup(town: Dictionary, homes: Array) -> void:
	_room = -1
	_bridge = Vector2(town.bridgeX,town.bridgeZ)
	_zones.clear()
	for o in town.solid:
		var center := Vector2(o.x,o.z)
		if o.has("r"):
			_add(center,Vector2.ZERO,0.0,float(o.r))
		else:
			_add(center,Vector2(o.w,o.d),float(o.get("a",0.0)),0.0)
	for h in homes:
		var half := Vector2(1.5,0.6) if h.street else Vector2(3.5,2.75)
		_add(Vector2(h.x,h.z),half,float(h.a),0.0)
	_build_grid(_town_grid,OUTDOORS,0.50)

func _add(center: Vector2, half: Vector2, yaw: float, radius: float) -> void:
	var wide := Vector2(cos(yaw),-sin(yaw))
	var deep := Vector2(-wide.y,wide.x)
	var bounds := Vector2.ONE*radius if radius>0.0 else wide.abs()*half.x+deep.abs()*half.y
	bounds += Vector2.ONE*(RADIUS+0.15)
	var lo := Vector2i(((center-bounds)/BUCKET).floor())
	var hi := Vector2i(((center+bounds)/BUCKET).floor())
	var o := {"center":center,"wide":wide,"deep":deep,"half":half,"radius":radius}
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key := Vector2i(x,z)
			if not _zones.has(key):
				_zones[key] = []
			_zones[key].append(o)

func enter(id: int, boxes: Array=[]) -> void:
	_room = id
	_furniture.clear()
	if id < 0:
		return
	if id>=60 and id<70 and id!=66:
		_furniture.assign([
			Rect2(4.02,-0.46,0.8,1.5),
			Rect2(-2.155,-4.393,4.31,1.25),
			Rect2(2.761,-4.07,2.0,3.60),
			Rect2(-4.855,-4.375,1.95,0.75),
			Rect2(-4.82,-1.33,1.60,3.62)
		])
	for box in boxes:
		_furniture.append(box)
	_build_grid(_room_grid,INDOORS,0.25)

func set_winter(value: bool) -> void:
	if value == _winter:
		return
	_winter = value
	if _town_grid.region.has_area():
		for y in range(-38,-20):
			for x in range(-17,99):
				var id := Vector2i(x,y)
				_town_grid.set_point_solid(id,not _open(Vector2(id)*0.50,true,0.056))

func _build_grid(grid: AStarGrid2D, area: Rect2i, pitch: float) -> void:
	grid.region = area
	grid.cell_size = Vector2.ONE*pitch
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var id := Vector2i(x,y)
			grid.set_point_solid(id,not _open(Vector2(id)*pitch,grid==_town_grid,pitch*0.112))

func _lake(p: Vector2, inset: float) -> bool:
	if p.y > -28.0 or ((p-LAKE)/Vector2(32.0-inset,26.0-inset)).length_squared()>1.0:
		return false
	for island in ISLANDS:
		if p.distance_squared_to(Vector2(island.x,island.y)) < (island.z+inset)*(island.z+inset):
			return false
	return true

func lake(p: Vector2) -> bool:
	return _room < 0 and _lake(p,0.0)

func _bridge_deck(p: Vector2) -> bool:
	return absf(p.x-_bridge.x)<1.1 and absf(p.y-_bridge.y)<3.84

func _river_distance(p: Vector2) -> float:
	var x := maxf(-4.4,p.x)
	var y := -14.65 + 0.49*sin(0.29*x)
	return p.distance_to(Vector2(x,y))-2.88

func river(p: Vector2) -> bool:
	return _room < 0 and _river_distance(p)<0.0 and not _bridge_deck(p)

func _open(p: Vector2, outdoors: bool, extra: float=0.0) -> bool:
	var distance := RADIUS+extra
	if not outdoors:
		if absf(p.x)>4.75 or absf(p.y)>4.22 or (_room<=5 and p.y < -1.75):
			return false
		if _room>=60 and _room<70 and _room!=66 and p.distance_to(Vector2(3.723,1.632))<0.8+distance:
			return false
		for box in _furniture:
			if box.grow(distance).has_point(p):
				return false
		return true
	if p.y < -23.0:
		return (absf(p.x-LAKE.x)<2.4-extra and p.y>-33.0) or _lake(p,distance)
	if absf(p.x)>49.0 or p.y>35.0:
		return false
	if not _winter and p.y < -10.0 and _river_distance(p)<distance and not _bridge_deck(p):
		return false
	var bucket := Vector2i((p/BUCKET).floor())
	if not _zones.has(bucket):
		return true
	for obstacle in _zones[bucket]:
		var delta: Vector2 = p-obstacle.center
		if obstacle.radius>0.0:
			var rad: float = obstacle.radius+distance
			if delta.length_squared()<rad*rad:
				return false
		else:
			var local: Vector2 = Vector2(delta.dot(obstacle.wide),delta.dot(obstacle.deep)).abs()-obstacle.half
			if maxf(local.x,local.y)<distance:
				return false
	return true

func valid(p: Vector2) -> bool:
	return _open(p,_room<0)

func cat_valid(p: Vector2) -> bool:
	# 小橘能在湖边自动登船，糖豆独自探索时得等在岸上。
	return valid(p) and (_winter or not lake(p))

func outdoor_valid(p: Vector2) -> bool:
	return _open(p,true)

func nearest(p: Vector2) -> Vector2:
	if valid(p):
		return p
	if _room<0:
		p = p.clamp(Vector2(-49,-80),Vector2(49,35))
	else:
		p = p.clamp(Vector2(-4.75,-4.22),Vector2(4.75,4.22))
	if valid(p):
		return p
	for ring in range(1,83):
		var ray := Vector2(0.145*ring,0.0)
		for i in 32:
			var q := p+ray.rotated(TAU*i/32.0)
			if valid(q):
				return q
	# Beyond the far side of the lake, choose the nearest point on the shore.
	if _room<0 and p.y< -23:
		var ellipse := Vector2(31.25,25.25)
		var bank := LAKE+((p-LAKE)/ellipse).normalized()*ellipse
		if valid(bank):
			return bank
	return Vector2(0,14.6) if _room<0 else Vector2(0,2.7)

func move(p: Vector2, delta: Vector2) -> Vector2:
	if not valid(p):
		p = nearest(p)
	var steps := maxi(1,ceili(delta.length()/0.12))
	var d := delta/steps
	for i in steps:
		if valid(p+d):
			p += d
			continue
		# Rotate toward the nearest open tangent at curved banks and angled walls.
		if d.x!=0.0 and valid(p+Vector2(d.x,0.0)):
			p.x+=d.x
			continue
		if d.y!=0.0 and valid(p+Vector2(0.0,d.y)):
			p.y+=d.y
			continue
		var slide := Vector2.ZERO
		for a in [0.39,-0.39,0.78,-0.78,1.17,-1.17]:
			var projected := d.rotated(a)*cos(a)
			if valid(p+projected):
				slide = projected
				break
		if slide == Vector2.ZERO:
			break
		p += slide
	return p

func _clear(a: Vector2,b: Vector2,outdoors: bool) -> bool:
	var count := maxi(1,ceili(a.distance_to(b)/0.08))
	for i in range(1,count+1):
		var margin := minf(0.049,mini(i,count-i)*0.015)
		if not _open(a.lerp(b,float(i)/count),outdoors,margin):
			return false
	return true

func _node(grid: AStarGrid2D,p: Vector2,outdoors: bool) -> Vector2i:
	var around := Vector2i((p/grid.cell_size).round())
	var best := Vector2i(999,999)
	var distance := INF
	for j in range(-2,3):
		for i in range(-2,3):
			var index := around+Vector2i(i,j)
			if not grid.is_in_boundsv(index) or grid.is_point_solid(index):
				continue
			var q := Vector2(index)*grid.cell_size
			var d := p.distance_squared_to(q)
			if d<distance and _clear(p,q,outdoors):
				best = index
				distance = d
	return best

func _find(a: Vector2,b: Vector2,outdoors: bool) -> PackedVector2Array:
	var result := PackedVector2Array()
	if not _open(a,outdoors) or not _open(b,outdoors):
		return result
	if _clear(a,b,outdoors):
		return PackedVector2Array([b])
	var grid := _town_grid if outdoors else _room_grid
	var start := _node(grid,a,outdoors)
	var goal := _node(grid,b,outdoors)
	if not grid.is_in_boundsv(start) or not grid.is_in_boundsv(goal):
		return result
	var points := grid.get_point_path(start,goal)
	if points.is_empty():
		return result
	points.append(b)
	# Remove grid zigzags, retaining turning points around walls and islands.
	var anchor := a
	var index := 0
	while index < points.size():
		var far := index
		if not _clear(anchor,points[far],outdoors):
			return PackedVector2Array()
		var stride := 1
		while far+stride < points.size() and _clear(anchor,points[far+stride],outdoors):
			far += stride
			stride *= 2
		while stride>1:
			stride >>= 1
			if far+stride < points.size() and _clear(anchor,points[far+stride],outdoors):
				far += stride
		anchor = points[far]
		result.append(anchor)
		index = far+1
	return result

func pathfind(a: Vector2,b: Vector2) -> PackedVector2Array:
	return _find(a,b,_room<0)

func outdoor_pathfind(a: Vector2,b: Vector2) -> PackedVector2Array:
	return _find(a,b,true)
