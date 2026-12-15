extends "res://scripts/chess/stage.gd"
const SURFACE:=1.161
const SPAN:=1.88
const GO_COLS:="ABCDEFGHJKLMNOPQRST"
var grid:Node3D
var size_go:=9
var player_black:=true
var stone_mesh:SphereMesh
var last_cue:Material
var stones:Dictionary={}
var last_marker:MeshInstance3D

func _room()->void:
 var plaster:=_material("#485553")
 var floor:=_material("#48342b")
 _box(self,Vector3(0,-.13,0),Vector3(9,.22,9),floor)
 for x in range(-10,11):
  var plank:=_box(self,Vector3(float(x)*.40,0,0),Vector3(.391,.027,8.0),_material("#604837" if x%3==0 else "#553d31"))
  if x%2==0:plank.position.z=.06
 _box(self,Vector3(0,1.78,-3.1),Vector3(8.7,3.56,.19),plaster)
 _box(self,Vector3(-3.8,1.7,-.3),Vector3(.19,3.4,5.7),plaster)
 _box(self,Vector3(3.8,1.7,-.3),Vector3(.19,3.4,5.7),plaster)
 _box(self,Vector3(0,.41,-2.98),Vector3(8,.81,.11),darkwood)
 for i in range(-7,8):
  _box(self,Vector3(float(i)*.56,.42,-2.9),Vector3(.041,.81,.04),lightwood)
 var window_glass:=_material("#192b45")
 window_glass.emission_enabled=true;window_glass.emission=Color("#283c56")
 _box(self,Vector3(-1.9,2.09,-2.94),Vector3(1.56,1.63,.045),window_glass)
 for x in [-2.7,-1.9,-1.1]:
  _box(self,Vector3(x,2.09,-2.88),Vector3(.07,1.72,.10),darkwood)
 for y in [1.24,2.10,2.94]:
  _box(self,Vector3(-1.9,y,-2.88),Vector3(1.65,.07,.10),darkwood)
 for i in range(10):
  var x:float=1.44+float(i)*.135
  var h:float=.32+float(i%3)*.06
  var shade:=_material(["#72513c","#775044","#4d5a48","#777148"][i%4])
  _box(self,Vector3(x,1.42+h*.5,-2.72),Vector3(.103,h,.18),shade)
  _box(self,Vector3(x,1.45,-2.618),Vector3(.085,.021,.006),brass)
 _box(self,Vector3(2.1,1.42,-2.74),Vector3(1.62,.08,.42),darkwood)
 _box(self,Vector3(0,.02,.1),Vector3(3.98,.024,3.40),_material("#552e31"))
 var amber:=_material("#ffc776")
 amber.emission_enabled=true;amber.emission=Color("#ffb650")
 _box(self,Vector3(2.40,.89,-2.61),Vector3(.72,.07,.63),darkwood)
 _lathe(self,Vector3(2.40,.98,-2.64),.12,.17,.10,brass)
 _lathe(self,Vector3(2.40,1.28,-2.64),.48,.028,.028,brass)
 _lathe(self,Vector3(2.40,1.57,-2.64),.34,.27,.15,amber)
 var lamp:=OmniLight3D.new()
 add_child(lamp);lamp.position=Vector3(2.40,1.46,-2.49)
 lamp.light_color=Color("#ffd19a");lamp.light_energy=.78;lamp.omni_range=2.2
 for x in [-1.85,1.85]:
  _box(self,Vector3(x,.038,.1),Vector3(.035,.008,3.29),brass)
 for z in [-1.50,1.70]:
  _box(self,Vector3(0,.038,z),Vector3(3.73,.008,.035),brass)
 for x in [-1.02,1.02]:
  for z in [-1.03,1.03]:
   _lathe(self,Vector3(x,.53,z),1.01,.087,.12,darkwood)
   _lathe(self,Vector3(x,.16,z),.065,.105,.105,brass)
 _box(self,Vector3(0,1.015,0),Vector3(2.77,.16,2.77),darkwood)
 _box(self,Vector3(0,1.100,0),Vector3(2.81,.041,2.81),lightwood)
 _box(self,Vector3(0,TOP+.012,0),Vector3(2.12,.053,2.12),_material("#c99b61",.78))
 for side in [-1,1]:
  _lathe(self,Vector3(1.206*side,1.182,.45*side),.102,.105,.125,darkwood)
 board_root=Node3D.new();add_child(board_root)
 last_cue=_material("#ff9054")
 rebuild(9,true)

func rebuild(n:int,black:bool)->void:
 size_go=n
 player_black=black
 if is_instance_valid(grid):remove_child(grid);grid.queue_free()
 grid=Node3D.new();add_child(grid)
 var ink:=_material("#453127",.9)
 var step:=SPAN/(n-1)
 for i in n:
  var d:=float(i)*step-SPAN*.5
  _box(grid,Vector3(0,SURFACE,d),Vector3(SPAN,.006,.006),ink)
  _box(grid,Vector3(d,SURFACE,0),Vector3(.006,.006,SPAN),ink)
  var col:=i if black else n-1-i
  var row:=n-i if black else i+1
  _grid_label(GO_COLS[col],Vector3(d,SURFACE+.003,1.001))
  _grid_label(str(row),Vector3(-1.002,SURFACE+.003,d))
 var rows:Array=[2,4,6] if n==9 else ([3,6,9] if n==13 else [3,9,15])
 for x:int in rows:
  for y:int in rows:
   if n==9 and ((x==4)!=(y==4)):continue
   _lathe(grid,Vector3(x*step-SPAN*.5,SURFACE+.004,y*step-SPAN*.5),.006,.013,.013,ink)
 _clear_stones()
 stone_mesh=SphereMesh.new()
 stone_mesh.radius=step*.45;stone_mesh.height=step*.28
 stone_mesh.radial_segments=18;stone_mesh.rings=10

func _grid_label(text:String,site:Vector3)->void:
 var mark:=Label3D.new()
 mark.text=text;mark.modulate=Color("#503328");mark.outline_size=0
 mark.font_size=24;mark.pixel_size=.00155
 grid.add_child(mark);mark.position=site;mark.rotation_degrees.x=-90

func stone_position(p:Vector2i)->Vector3:
 var q:=p if player_black else Vector2i(size_go-1,size_go-1)-p
 return Vector3(q.x*SPAN/(size_go-1)-SPAN*.5,SURFACE,q.y*SPAN/(size_go-1)-SPAN*.5)

func _clear_stones()->void:
 for child in board_root.get_children():
  board_root.remove_child(child);child.queue_free()
 stones.clear();last_marker=null

func show_review_position(pos)->void:
 _clear_stones()
 update_stones(pos,false)

func update_stones(pos,animate:=true)->void:
 if is_instance_valid(last_marker):last_marker.hide();last_marker.queue_free()
 for point in stones.keys():
  if int(pos.at(point))>0:continue
  var taken:Node3D=stones[point]
  stones.erase(point)
  var fade:=create_tween().set_parallel()
  fade.tween_property(taken,"scale",Vector3.ONE*.08,.18)
  fade.tween_property(taken,"position:y",taken.position.y+.07,.18)
  fade.chain().tween_callback(taken.queue_free)
 for y in pos.width:
  for x in pos.width:
   var p:=Vector2i(x,y)
   var c:int=pos.at(p)
   if c==0 or stones.has(p):continue
   var site:=stone_position(p)+Vector3.UP*stone_mesh.height*.5
   var stone:=_mesh(board_root,stone_mesh,site,obsidian if c==1 else ivory)
   stones[p]=stone
   if animate and p==pos.recent:
    var fall:=create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    stone.position.y+=.15
    fall.tween_property(stone,"position",site,.17)
 if pos.inside(pos.recent):
  var world:=stone_position(pos.recent)+Vector3.UP*(stone_mesh.height+.002)
  last_marker=_lathe(board_root,world,.008,.013,.013,last_cue)

func pick(pointer:Vector2)->Vector2i:
 var pt=Plane(Vector3.UP,SURFACE).intersects_ray(camera.project_ray_origin(pointer),camera.project_ray_normal(pointer))
 if pt==null:return Vector2i(-1,-1)
 var step:=SPAN/(size_go-1)
 var x:=roundi((pt.x+SPAN*.5)/step)
 var y:=roundi((pt.z+SPAN*.5)/step)
 if x<0 or y<0 or x>=size_go or y>=size_go:return Vector2i(-1,-1)
 return Vector2i(x,y) if player_black else Vector2i(size_go-1-x,size_go-1-y)
