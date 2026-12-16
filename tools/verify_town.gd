extends SceneTree

# Headless resource contract check. This script deliberately never enters the
# tree and never starts a scene. It only loads and instantiates resources.
const REQUIRED_SCENE_NODES := {
	"Outdoors/Landscape":"Node3D",
	"Outdoors/HighStreet":"Node3D",
	"Outdoors/Homes":"Node3D",
	"Residents":"Node3D",
	"Orange":"Node3D",
	"Tangdou":"Node3D",
	"FollowCamera":"Camera3D",
	"Interface":"CanvasLayer",
	"Music":"AudioStreamPlayer",
	"Effects":"AudioStreamPlayer"
}
const REQUIRED_WORLD_KEYS := ["solid","trees","lamps","paths","villa","spots","mill","kiosk","houses","rails","bridgeZ","bridgeX"]
const REQUIRED_RESIDENT_KEYS := ["name","job","kind","x","z","height","partner","trait","wish","lines","choices","schedule","arrival"]
const REQUIRED_HOME_KEYS := ["name","x","z","members","color","wall","a","street","id","goal"]
const REQUIRED_JOB_KEYS := ["visitors","orders"]
const REQUIRED_SHADERS := [
	"res://world/shaders/vault.gdshader",
	"res://world/shaders/meadow.gdshader",
	"res://world/shaders/stream.gdshader",
	"res://world/shaders/flurry.gdshader"
]
const REQUIRED_ASSETS := [
	"res://assets/grain.res","res://assets/lunar.res","res://assets/icon.svg",
	"res://assets/town.json","res://assets/homes.json","res://assets/residents.json",
	"res://assets/jobs.json","res://assets/models/blouse.res","res://assets/models/hat.res",
	"res://assets/models/skirt.res","res://assets/models/xiaojv.res",
	"res://assets/models/villa25.res","res://assets/models/villa26.res"
]

var _errors: Array[String] = []
var _warnings: Array[String] = []
var _counts := {"gd":0,"gdshader":0,"res":0,"mp3":0,"json":0}
var _loaded := {}
var _parts := {
	".":"game/town.gd",
	"Outdoors/Landscape":"world/landscape.gd",
	"Outdoors/HighStreet":"world/shops.gd",
	"Outdoors/Homes":"world/dwellings.gd",
	"Orange":"actors/orange.gd",
	"Tangdou":"actors/kitten.gd",
	"FollowCamera":"game/camera.gd",
	"Interface":"ui/hud.gd"
}

func _fail(message:String) -> void:
	_errors.append(message)
func _warn(message:String) -> void:
	_warnings.append(message)

func _json(path:String):
	if not FileAccess.file_exists(path):
		_fail("missing JSON: "+path)
		return null
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed == null:
		_fail("invalid JSON: "+path)
	return parsed

func _keys(value,required:Array,label:String) -> void:
	if not value is Dictionary:
		_fail(label+" is not an object")
		return
	for key in required:
		if not value.has(key):
			_fail(label+" missing field "+key)

func _resource_exists(path:String) -> void:
	if _loaded.has(path):
		return
	_loaded[path] = true
	var ext := path.get_extension()
	if not FileAccess.file_exists(path):
		_fail("missing resource "+path)
		return
	if _counts.has(ext):
		_counts[ext] += 1
	match ext:
		"svg":
			if not FileAccess.get_file_as_string(path).contains("<svg"):
				_fail("not an SVG "+path)
			return
		"json":
			_json(path)
			return
		"mp3":
			var stream := AudioStreamMP3.load_from_file(path)
			if not stream or stream.get_length()<=0.:
				_fail("bad audio stream "+path)
			return
	var resource := ResourceLoader.load(path)
	if resource == null:
		_fail("unable to load resource "+path)
		return
	if ext=="gd" and (not resource is Script or not resource.can_instantiate()):
		_fail("not a compiled script "+path)
	elif ext=="gdshader":
		if not resource is Shader:
			_fail("shader did not load "+path)
		elif resource.get_shader_uniform_list().is_empty() and resource.code.contains("uniform "):
			_fail("shader uniforms not available "+path)
	elif ext=="res":
		if path.contains("/folk/") or path.contains("/models/"):
			if not resource is Mesh or resource.get_surface_count()<1:
				_fail("empty mesh "+path)
		elif path.get_file() in ["grain.res","lunar.res"] and (not resource is Image or resource.is_empty()):
			_fail("empty image "+path)
	if ext in ["gd","res","tscn","gdshader"]:
		for ref in ResourceLoader.get_dependencies(path):
			var dependency := ref.get_slice("::",0)
			if ref.contains("::") and ref.get_slice("::",2).begins_with("res://"):
				dependency = ref.get_slice("::",2)
			if dependency.begins_with("res://"):
				_resource_exists(dependency)

func _sweep(path:String) -> void:
	for d in DirAccess.get_directories_at(path):
		if not d.begins_with("."):
			_sweep(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		if _counts.has(f.get_extension()):
			_resource_exists(path.path_join(f))

# Some scripts hold unparented nodes until their _ready method. Reclaim
# these in the standalone resource probe without invoking lifecycle hooks.
func _cleanup(node:Node) -> void:
	for child in node.get_children():
		_cleanup(child)
	var pending: Array[Node] = []
	for prop in node.get_property_list():
		if (int(prop.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE)==0 or prop.type!=TYPE_OBJECT:
			continue
		var value = node.get(prop.name)
		if value is Node and is_instance_valid(value) and value.get_parent()==null and value!=node:
			pending.append(value)
	for extra in pending:
		if is_instance_valid(extra):
			_cleanup(extra)
			extra.free()

func _scene_contract(scene:PackedScene) -> void:
	var root := scene.instantiate(PackedScene.GEN_EDIT_STATE_DISABLED)
	if root == null:
		_fail("town.tscn instantiate returned null")
		return
	for path:String in REQUIRED_SCENE_NODES:
		var node := root.get_node_or_null(NodePath(path))
		if node == null:
			_fail("scene node missing "+path)
			continue
		var expected:String = REQUIRED_SCENE_NODES[path]
		if not node.is_class(expected):
			_fail("%s is %s, expected %s" % [path,node.get_class(),expected])
	if root.is_inside_tree():
		_fail("unexpected live scene")
	for path:String in _parts:
		var part := root.get_node_or_null(NodePath(path))
		if not part or not part.get_script() or part.get_script().resource_path!="res://"+_parts[path]:
			_fail("missing script on "+path)
	_cleanup(root)
	root.free()

func _check_scripts() -> void:
	_sweep("res://")
	var files := [
		"res://game/town.gd","res://game/camera.gd","res://game/life.gd","res://game/paths.gd",
		"res://ui/hud.gd","res://actors/folk.gd","res://actors/orange.gd","res://actors/kitten.gd",
		"res://world/architecture.gd","res://world/landscape.gd","res://world/shops.gd",
		"res://world/dwellings.gd","res://world/room.gd","res://world/transport.gd"
	]
	for path:String in files:
		_resource_exists(path)
	for path:String in REQUIRED_SHADERS:
		_resource_exists(path)

func _check_data() -> void:
	var town = _json("res://assets/town.json")
	var homes = _json("res://assets/homes.json")
	var residents = _json("res://assets/residents.json")
	var jobs = _json("res://assets/jobs.json")
	if town != null:
		_keys(town,REQUIRED_WORLD_KEYS,"town.json")
		for i in town.get("paths",[]):
			if not i is Array or i.size()<2:
				_fail("town path has fewer than two points")
		for i in town.get("lamps",[]):
			if not i is Array or i.size()!=2:
				_fail("town lamp must be [x,z]")
	if homes is Array:
		for i in homes.size():
			_keys(homes[i],REQUIRED_HOME_KEYS,"homes[%d]"%i)
			if not homes[i].goal is Array or homes[i].goal.size()!=2:
				_fail("home goal must be [x,z] at %d"%i)
	else:
		_fail("homes.json is not an array")
	if residents is Array:
		for i in residents.size():
			_keys(residents[i],REQUIRED_RESIDENT_KEYS,"residents[%d]"%i)
			if not residents[i].lines is Array or residents[i].lines.size()<2:
				_fail("resident needs dialogue lines at %d"%i)
			if not residents[i].choices is Array or residents[i].choices.size()<1:
				_fail("resident needs dialogue choices at %d"%i)
			if residents[i].partner != null and (int(residents[i].partner)<0 or int(residents[i].partner)>=residents.size()):
				_fail("resident partner out of range at %d"%i)
	else:
		_fail("residents.json is not an array")
	if jobs is Dictionary:
		_keys(jobs,REQUIRED_JOB_KEYS,"jobs.json")
	else:
		_fail("jobs.json is not an object")

func _check_cross_references() -> void:
	for path:String in REQUIRED_ASSETS:
		_resource_exists(path)
	for i in 9:
		for prefix in ["head","trade"]:
			_resource_exists("res://assets/folk/"+prefix+str(i)+".res")
		if i in [1,2,4,5,6,7]:
			_resource_exists("res://assets/folk/prop%d.res"%i)
	for name in ["arrive","success","newday","click","bgm","save"]:
		_resource_exists("res://assets/audio/"+name+".mp3")
	var data = _json("res://assets/residents.json")
	var homes = _json("res://assets/homes.json")
	if data is Array and homes is Array:
		var assigned := {}
		for j in homes.size():
			var home:Dictionary = homes[j]
			if int(home.id)!=60+j:
				_fail("home id mismatch at %d"%j)
			for index in home.members:
				var i := int(index)
				if i < 0 or i >= data.size() or assigned.has(i):
					_fail("invalid or repeated resident id %d"%i)
					continue
				if home.street!=(data[i].kind=="prince"):
					_fail("incorrect street assignment %d"%i)
				assigned[i] = j
		for i in data.size():
			var r:Dictionary = data[i]
			if not assigned.has(i):
				_fail("resident %d has no address"%i)
			if r.partner!=null:
				var spouse := int(r.partner)
				if not assigned.has(spouse) or assigned.get(i)!=assigned[spouse] or data[spouse].partner!=i:
					_fail("household mismatch %d"%i)
			if r.kind!="bat" and r.schedule.is_empty():
				_fail("empty schedule %d"%i)
			for row in r.schedule:
				if not row is Array or row.size()!=4:
					_fail("invalid schedule %d"%i)
			for key in r.get("winterStops",{}):
				if int(key)>=r.schedule.size() or r.winterStops[key].size()!=3:
					_fail("invalid winter slot for %d"%i)
			for choice in r.choices:
				if not choice is Array or choice.size()!=2:
					_fail("invalid dialogue %d"%i)
	var jobs = _json("res://assets/jobs.json")
	if jobs is Dictionary and jobs.orders is Array:
		var town = _json("res://assets/town.json")
		if jobs.orders.size()!=jobs.visitors.size() or jobs.orders.size()!=town.spots.size():
			_fail("visitors, orders and shops count mismatch")
		for i in jobs.orders.size():
			if not jobs.orders[i] is Array or jobs.orders[i].is_empty():
				_fail("job order %d is empty"%i)
				continue
			for row in jobs.orders[i]:
				_keys(row,["type","label","point","goal","seconds"],"job %d"%i)
				if row.get("point",[]).size()!=3 or row.get("goal",[]).size()!=2 or row.get("seconds",0)<=0:
					_fail("invalid order step in %d"%i)

func _init() -> void:
	print("Windmill Town resource contract check")
	if ProjectSettings.get_setting("application/run/main_scene")!="res://scenes/town.tscn":
		_fail("unexpected project main scene")
	_resource_exists("res://scenes/town.tscn")
	var packed := load("res://scenes/town.tscn") as PackedScene
	if packed == null:
		_fail("unable to load res://scenes/town.tscn")
	else:
		_scene_contract(packed)
	_check_scripts()
	_check_data()
	if _errors.is_empty():
		_check_cross_references()
	for warning:String in _warnings:
		print("WARNING: ",warning)
	for error:String in _errors:
		printerr("ERROR: ",error)
	print("checked ",_counts," errors=",_errors.size())
	quit(1 if not _errors.is_empty() else 0)
