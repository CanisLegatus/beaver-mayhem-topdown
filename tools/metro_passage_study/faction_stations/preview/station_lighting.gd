extends RefCounted
## One render policy for the real walkthrough and for optical inspection.
## Scene contains at most six real omni nodes, rather than one node per authored fixture.
const MAX_LAMPS:=6
const RESAMPLE_M:=.18
var marks:Array=[]
var lamps:Array[OmniLight3D]=[]
var selections:PackedInt32Array=[]
var last:=Vector3.INF
var refreshes:=0
static func views_path()->String:
	var p:=OS.get_environment("RUIN_VIEWS")
	return p if not p.is_empty() else OS.get_environment("RUIN_MODELS").get_base_dir().path_join("views.json")
static func read_views()->Dictionary:
	var file:=FileAccess.open(views_path(),FileAccess.READ)
	if not file:push_error("No faction lamp/camera plan: "+views_path());return {}
	var plan=JSON.parse_string(file.get_as_text())
	return plan if plan is Dictionary else {}
func install(parent:Node3D,style:String,views:Dictionary)->void:
	var world:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#151a1d")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#c5cac8");env.ambient_light_energy=.50 if style=="spacex" else .42
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED;world.environment=env;parent.add_child(world)
	for m in views.get("lights",[]):
		var p:Array=m[0]
		marks.append([Vector3(p[0],p[1],p[2]),Color("#"+m[2]),float(m[1])*.0105,float(m[3])])
	for i in mini(MAX_LAMPS,marks.size()):
		var l:=OmniLight3D.new();l.omni_attenuation=1.36;l.shadow_enabled=false;l.visible=false;parent.add_child(l);lamps.append(l);selections.append(-1)
func update(eye:Vector3,forced:=false)->void:
	if not forced and last.is_finite() and last.distance_squared_to(eye)<RESAMPLE_M*RESAMPLE_M:return
	last=eye;refreshes+=1
	var rank:=range(marks.size())
	rank.sort_custom(func(i,j):
		var a:float=eye.distance_squared_to(marks[i][0]);var b:float=eye.distance_squared_to(marks[j][0]);return i<j if a==b else a<b)
	# Keep existing selected lamps in their slots; only move otherwise unused slots.
	var need:Array=rank.slice(0,lamps.size());var free:Array[int]=[]
	for i in lamps.size():
		if selections[i] in need:need.erase(selections[i])
		else:free.append(i)
	for ii in free.size():
		var i:=free[ii];var idx:int=need[ii];var m:Array=marks[idx];var l:=lamps[i]
		l.position=m[0];l.light_color=m[1];l.light_energy=m[2];l.omni_range=m[3];l.visible=true;selections[i]=idx
