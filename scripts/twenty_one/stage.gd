extends Node3D
const Rules=preload("res://scripts/twenty_one/rules.gd")
const FELT_Y:=1.11
var camera:Camera3D
var dealer_art:Sprite3D
var player_cards:Array[Node3D]=[]
var dealer_cards:Array[Node3D]=[]
var art:Dictionary={}
var _lights:Array[OmniLight3D]=[]
var _t:=0.0
var _chips:Node3D

func _mat(color:String,metal:=0.0,emit:=0.0)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_color=Color(color);m.metallic=metal;m.roughness=.42 if metal>0 else .76
 if emit>0:
  m.emission_enabled=true;m.emission=Color(color);m.emission_energy_multiplier=emit
 return m

func _mesh(parent:Node3D,mesh:Mesh,p:Vector3,mat:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 n.mesh=mesh;n.material_override=mat
 parent.add_child(n);n.position=p
 return n

func _box(parent:Node3D,p:Vector3,dim:Vector3,mat:Material)->MeshInstance3D:
 var m:=BoxMesh.new();m.size=dim
 return _mesh(parent,m,p,mat)

func _cyl(parent:Node3D,p:Vector3,h:float,r:float,mat:Material,upper:=-1.0)->MeshInstance3D:
 var m:=CylinderMesh.new()
 m.height=h;m.bottom_radius=r;m.top_radius=r if upper<0 else upper
 m.radial_segments=24;m.rings=0
 return _mesh(parent,m,p,mat)

func _label(parent:Node3D,value:String,p:Vector3,scale_px:float,ink:Color,flat:=true)->Label3D:
 var n:=Label3D.new()
 n.text=value;n.font_size=54;n.pixel_size=scale_px;n.outline_size=0;n.modulate=ink
 n.no_depth_test=false
 parent.add_child(n);n.position=p
 if flat:n.rotation_degrees.x=-90
 return n

func setup()->void:
 art.wood=_mat("#351923")
 art.burl=_mat("#63302c")
 art.gold=_mat("#c6a05f",.63)
 art.felt=_mat("#46182c")
 art.shadow=_mat("#181527")
 art.velvet=_mat("#65243f")
 art.cream=_mat("#f6e6c8")
 art.back=_mat("#343062")
 art.milk=_mat("#e3d9bf",0,.1)
 art.lamp=_mat("#ffca7f",0,1.7)
 var env:=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color("#1f1526")
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color("#d2a2b7")
 env.environment.ambient_light_energy=.52
 add_child(env)
 _salon()
 _table()
 _seat()
 _lamp(Vector3(0,3.3,.6),Color("#ffd095"),3.4,5.0)
 _lamp(Vector3(-2.2,1.85,-2.0),Color("#d69781"),1.25,4.2)
 _lamp(Vector3(2.4,1.75,-1.6),Color("#80a3f2"),1.2,3.9)
 camera=Camera3D.new()
 camera.fov=50;camera.near=.05
 add_child(camera);camera.position=Vector3(0,2.61,2.64)
 camera.look_at(Vector3(0,1.36,-.52))
 camera.current=true

func _salon()->void:
 _box(self,Vector3(0,-.05,0),Vector3(9,.1,9),art.shadow)
 for i in range(-11,12):
  var w:=_mat("#492c2e" if i%2==0 else "#563338")
  _box(self,Vector3(i*.36,.003,0),Vector3(.35,.022,7),w)
 _box(self,Vector3(0,1.65,-3.02),Vector3(8.9,3.3,.16),art.shadow)
 for x in [-3.8,3.8]:
  _box(self,Vector3(x,1.65,-.1),Vector3(.16,3.3,6),art.wood)
 _box(self,Vector3(0,.58,-2.90),Vector3(8.0,1.1,.08),art.wood)
 for x in [-3.05,-2.20,2.20,3.05]:
  _box(self,Vector3(x,1.82,-2.88),Vector3(.8,2.4,.12),art.velvet)
  _box(self,Vector3(x-.41,1.82,-2.80),Vector3(.022,2.4,.035),art.gold)
  _box(self,Vector3(x+.41,1.82,-2.80),Vector3(.022,2.4,.035),art.gold)
  for k in range(-2,3):
   _cyl(self,Vector3(x+.16*k,1.88,-2.80),2.1,.045,art.velvet)
 _box(self,Vector3(0,1.07,-2.84),Vector3(7.9,.055,.085),art.gold)
 _box(self,Vector3(0,2.78,-2.87),Vector3(2.13,.63,.075),art.wood)
 _box(self,Vector3(0,2.80,-2.815),Vector3(1.98,.52,.055),art.felt)
 _label(self,"САЛОН  ·  XXI",Vector3(0,2.80,-2.78),.0027,Color("#ffdd99"),false)
 for x in [-2.55,2.55]:
  _box(self,Vector3(x,.73,-2.62),Vector3(.11,.95,.11),art.gold)
  _cyl(self,Vector3(x,1.24,-2.62),.13,.20,art.gold,.13)
  _cyl(self,Vector3(x,1.43,-2.62),.31,.24,art.lamp,.14)
 _cyl(self,Vector3(0,3.25,-.3),.17,.43,art.gold,.34)
 for i in range(8):
  var a:=i*TAU/8.0
  _cyl(self,Vector3(cos(a)*.33,3.10,-.3+sin(a)*.33),.19,.062,art.lamp,.035)

func _table()->void:
 var pedestal:=_cyl(self,Vector3(0,.55,.17),1.04,.56,art.burl,.45)
 pedestal.scale.x=1.3
 var edge:=_cyl(self,Vector3(0,1.045,0),.13,1.0,art.gold)
 edge.scale=Vector3(1.95,1,1.25)
 for p in [[1.076,1.90,1.20,art.wood],[1.103,1.80,1.10,art.felt]]:
  var t:=_cyl(self,Vector3(0,p[0],0),.025,1.0,p[3]);t.scale=Vector3(p[1],1,p[2])
 _label(self,"О Ч К О",Vector3(0,FELT_Y+.012,.04),.00155,Color("#a87868"))
 for at in [Vector3(-1.36,FELT_Y+.008,-.18),Vector3(1.36,FELT_Y+.008,-.18)]:
  var tray:=_cyl(self,at,.012,.155,art.gold)
  tray.scale.z=.8
 _chips=Node3D.new();add_child(_chips)
 _box(self,Vector3(-1.06,FELT_Y+.036,-.71),Vector3(.30,.05,.42),art.back)
 _box(self,Vector3(-1.06,FELT_Y+.067,-.71),Vector3(.28,.012,.40),art.gold)
 _box(self,Vector3(-1.06,FELT_Y+.078,-.71),Vector3(.26,.014,.37),art.back)

func _seat()->void:
 _box(self,Vector3(0,.88,-1.76),Vector3(1.18,.15,.85),art.wood)
 _box(self,Vector3(0,1.62,-2.20),Vector3(1.27,1.52,.15),art.gold)
 _box(self,Vector3(0,1.64,-2.09),Vector3(1.17,1.46,.12),art.velvet)
 dealer_art=Sprite3D.new()
 dealer_art.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
 dealer_art.alpha_scissor_threshold=.4
 add_child(dealer_art)
 dealer_art.position=Vector3(-.09,1.52,-1.75)
 dealer_art.rotation_degrees.x=-8
 set_dealer(0)

func set_dealer(which:int)->void:
 var row:Dictionary=Rules.DEALERS[which]
 dealer_art.texture=load("res://assets/family/portraits/%02d.png"%int(row.portrait))
 if dealer_art.texture:dealer_art.pixel_size=1.72/maxf(dealer_art.texture.get_width(),dealer_art.texture.get_height())

func _lamp(p:Vector3,tint:Color,energy:float,reach:float)->void:
 var n:=OmniLight3D.new()
 add_child(n);n.position=p
 n.light_color=tint;n.omni_range=reach;n.light_energy=energy
 n.set_meta("strength",energy)
 _lights.append(n)

func set_bank(chips:int)->void:
 for c in _chips.get_children():_chips.remove_child(c);c.queue_free()
 if chips<=0:return
 var count:=clampi(3+floori(chips/12.0),3,12)
 var red:=_mat("#ac3957")
 for i in range(count):
  var x:=1.30 if i%2==0 else 1.47
  var y:=FELT_Y+.02+floori(i/2.0)*.025
  _cyl(_chips,Vector3(x,y,.10),.025,.064,red if i%2==0 else art.gold)
  _cyl(_chips,Vector3(x,y+.013,.10),.003,.039,art.milk)

func clear_cards()->void:
 for row in [player_cards,dealer_cards]:
  for card:Node3D in row:
   card.hide();card.queue_free()
  row.clear()

func deal(value:int,to_dealer:bool,covered:bool)->void:
 var row:=dealer_cards if to_dealer else player_cards
 var index:=row.size()
 var item:=_make_card(value,covered)
 row.append(item)
 item.position=Vector3(-1.06,FELT_Y+.086,-.71)
 item.rotation.y=.13
 var target:=Vector3(-.63+index*.245,FELT_Y+.016+index*.002,-.66 if to_dealer else .23)
 var tw:=create_tween()
 tw.tween_property(item,"position",target+Vector3(0,.15,0),.12)
 tw.parallel().tween_property(item,"rotation:y",-.09+index*.027,.23)
 tw.tween_property(item,"position",target,.12)

func reveal(value:int,index:int)->void:
 if index<0 or index>=dealer_cards.size():return
 var card:=dealer_cards[index]
 var tw:=create_tween()
 tw.tween_property(card,"scale:x",.015,.11)
 tw.tween_callback(func():
  for n in card.get_children():card.remove_child(n);n.queue_free()
  _paint_card(card,value,false))
 tw.tween_property(card,"scale:x",1.0,.12)

func _make_card(value:int,covered:bool)->Node3D:
 var item:=Node3D.new();add_child(item)
 _paint_card(item,value,covered)
 return item

func _paint_card(item:Node3D,value:int,covered:bool)->void:
 _box(item,Vector3.ZERO,Vector3(.265,.012,.375),art.cream)
 if covered:
  _box(item,Vector3(0,.007,0),Vector3(.241,.007,.351),art.back)
  var sun:=_box(item,Vector3(0,.012,0),Vector3(.102,.003,.102),art.gold)
  sun.rotation.y=PI*.25
  _label(item,"21",Vector3(0,.015,0),.00101,Color("#46315c"))
  return
 var rank:String=Rules.FACES[value%9]
 var suit:int=floori(value/9.0)
 var glyph:String=Rules.SUITS[suit]
 var ink:=Color("#9d2c48") if suit in [1,2] else Color("#282537")
 _label(item,rank,Vector3(-.066,.009,-.116),.00105,ink)
 _label(item,glyph,Vector3(0,.009,.027),.00216,ink)
 _label(item,rank,Vector3(.070,.009,.12),.00091,ink)

func _process(dt:float)->void:
 _t+=dt
 for i in range(_lights.size()):
  var n:=_lights[i];n.light_energy=float(n.get_meta("strength"))*(1.0+.018*sin(_t*4.1+i*2))
 if is_instance_valid(dealer_art):dealer_art.position.y=1.52+sin(_t*1.6)*.009
