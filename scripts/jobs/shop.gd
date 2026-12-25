extends Control
const SceneResolution=preload("res://scripts/systems/scene_resolution.gd")
const Craft=preload("res://scripts/visual/interior_craft.gd")
## ShopWindow. All hit targets are projected out of the same SubViewport
## camera as the goods, no duplicated 2-D inventory overlay.
const M=preload("res://scripts/jobs/market.gd")
const C=preload("res://scripts/jobs/catalog.gd")
const COLORS=["72c0c6","db8b36","be4435"]
const SCREEN=Vector2(636,350)
var world:SubViewport
var stage:Node3D
var cam:Camera3D
var content:Node3D
var client:Sprite3D
var targets=[]
var queued=[]
var sale=-1
var moved=false
var details:Dictionary
var visual_key=[]
var station=""
var source:Transform3D
var destination:Transform3D
var travel:=0.0
const SLIDE:=.22
const LOADING:=-11.2
var materials={}
var dispatch:Callable

func box(parent:Node3D,pos:Vector3,dims:Vector3,paint:String)->MeshInstance3D:
 var mesh=MeshInstance3D.new()
 var shape=BoxMesh.new();shape.size=dims;mesh.mesh=shape
 if not materials.has(paint):
  var mat=StandardMaterial3D.new()
  mat.albedo_color=Color(paint);mat.roughness=.68
  materials[paint]=mat
 mesh.material_override=materials[paint];mesh.position=pos;parent.add_child(mesh)
 return mesh

func sign_at(parent:Node3D,p:Vector3,words:String,scale_factor:float=.006)->void:
 var l=Label3D.new()
 l.text=words;l.position=p;l.pixel_size=scale_factor;l.font_size=40;l.outline_size=7
 l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 parent.add_child(l)

func setup(cmd:Callable,low:bool)->void:
 dispatch=cmd;size=SCREEN
 world=SubViewport.new()
 world.own_world_3d=true;world.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 world.msaa_3d=Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
 add_child(world)
 var img=TextureRect.new()
 img.texture=world.get_texture();img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 img.size=SCREEN;img.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(img)
 SceneResolution.watch(img,world,true,Viewport.MSAA_2X if low else -1)
 stage=Node3D.new();world.add_child(stage)
 var env=Environment.new()
 env.background_mode=Environment.BG_COLOR;env.background_color=Color("2d6c68")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("ebefef");env.ambient_light_energy=.55
 cam=Camera3D.new();stage.add_child(cam);cam.environment=env
 cam.position=Vector3(0,4.0,8.5);cam.fov=34
 cam.look_at(Vector3(0,1.56,0));cam.current=true
 var sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-56,-30,0)
 sun.light_color=Color("fff1dc");sun.light_energy=1.3;sun.shadow_enabled=not low
 sun.directional_shadow_max_distance=18;stage.add_child(sun)
 box(stage,Vector3(0,2.4,-3.0),Vector3(16,6,.2),"326762")
 for i in 12:
  box(stage,Vector3(-5.4+i*.98,2.45,-2.86),Vector3(.048,5,.06),"417975")
 # A single batched floor instead of a draw call per tile.
 var floor_mesh=PlaneMesh.new()
 floor_mesh.size=Vector2(24,10)
 var tiles=MeshInstance3D.new();tiles.mesh=floor_mesh
 var checkers=Image.create(4,4,false,Image.FORMAT_RGBA8)
 for x in 4:
  for y in 4:checkers.set_pixel(x,y,Color("b09267" if (x+y)%2 else "795042"))
 var mat=StandardMaterial3D.new();mat.albedo_texture=ImageTexture.create_from_image(checkers)
 mat.uv1_scale=Vector3(6,2.5,1);mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
 tiles.material_override=mat;tiles.position=Vector3(-5,.05,1)
 stage.add_child(tiles)
 _loading_bay()
 Craft.mount(stage,"shop_shelf")
 sign_at(stage,Vector3(-1.85,3.17,-.41),"Щ Е П К А    /    07",.009)
 box(stage,Vector3(2.94,2.86,-2.7),Vector3(3.2,2.9,.13),"c4e8eb")
 for x in [1.36,2.94,4.52]:box(stage,Vector3(x,2.86,-2.57),Vector3(.13,2.97,.2),"f8d4a0")
 Craft.mount(stage,"shop_counter")
 Craft.mount(stage,"shop_register",Vector3(2.77,1.073,2.33))
 client=Sprite3D.new();stage.add_child(client)
 client.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 client.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
 client.alpha_cut=SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
 client.pixel_size=.0086
 client.position=Vector3(2.51,1.84,.32)
 for i in 2:
  var bystander=client.duplicate()
  bystander.position=Vector3(3.41+i*.94,1.63,-1.39-i*.49)
  bystander.pixel_size=.0076
  stage.add_child(bystander);queued.append(bystander)

func _loading_bay()->void:
 var x=LOADING
 box(stage,Vector3(x,2.6,-3),Vector3(11.25,5.4,.15),"193239")
 for i in 12:box(stage,Vector3(x,1.66+.231*i,-2.79),Vector3(9.64,.204,.062),"3b555b")
 box(stage,Vector3(x,3.8,-2.1),Vector3(8.7,.74,.15),"22444c")
 sign_at(stage,Vector3(x,3.79,-1.98),"П Р И Ё М К А   /   Щ Е П К А",.007)
 for j in [-1,1]:
  box(stage,Vector3(x+4.71*j,2.1,-2.36),Vector3(.35,4.35,.53),"e1b556")
  for i in 7:box(stage,Vector3(x+4.71*j,.27+.58*i,-2.075),Vector3(.34,.28,.05),"282634")
 for i in 3:
  var cx=x+(i-1)*2.77
  Craft.mount(stage,"dock_pallet",Vector3(cx,0,2.19))

func _receiving(s:Dictionary)->void:
 var x=LOADING
 var d=s.ledger
 var arrived=d.orders.any(func(o):return o.eta==0)
 if arrived:
  # Van and local supplier, behind the unloading pads.
  box(content,Vector3(x-.85,1.72,-1.19),Vector3(5.89,2.09,2.09),"f3dfb2")
  box(content,Vector3(x+2.99,1.42,-1.14),Vector3(1.7,1.65,2.17),"d45137")
  box(content,Vector3(x+2.98,1.85,-.03),Vector3(1.38,.6,.06),"253e4a")
  box(content,Vector3(x-.8,1.87,-.085),Vector3(5.74,.65,.1),"25716a")
  sign_at(content,Vector3(x-.8,1.88,.008),"Р Е Ч Н О Й   О П Т",.007)
  for off in [-2.75,2.9]:
   var wheel=MeshInstance3D.new();var tire=CylinderMesh.new()
   tire.top_radius=.51;tire.bottom_radius=.51;tire.height=.36;tire.radial_segments=18
   wheel.mesh=tire;wheel.rotation.x=PI*.5;wheel.material_override=materials["282634"]
   content.add_child(wheel);wheel.position=Vector3(x+off,.57,-.2)
 else:
  sign_at(content,Vector3(x,2.31,-1.94),"Фургон в пути" if not d.orders.is_empty() else "Выбери товар на поддоне",.008)
 for i in 3:
  var p=Vector3(x+(i-1)*2.77,.6,2.05)
  var o=M.shipment(d,i)
  var ready=not o.is_empty() and o.eta==0
  var selected=s.sku==i
  if selected:box(content,p,Vector3(2.62,.08,1.71),"ffcd59")
  if ready:
   Craft.mount(content,"slat_crate",p,Vector3(1.48,1.97,1.40))
   box(content,p+Vector3.UP*.95,Vector3(.23,.05,1.18),"f6d990")
   box(content,p+Vector3(0,.47,.59),Vector3(.23,.91,.05),"f6d990")
   sign_at(content,p+Vector3(0,.57,.67),"Принять №"+str(o.id),.0053)
   hotspot(p+Vector3.UP*.62,"receive",o.id)
  else:
   product(p+Vector3.UP*.05,i)
   hotspot(p+Vector3.UP*.46,"sku",i)
  var status="заказ" if o.is_empty() else ("у ворот" if ready else "едет • %d х."%o.eta)
  sign_at(content,p+Vector3(0,1.42,0),C.GOODS[i]+" • "+status,.0054)
  sign_at(content,p+Vector3(0,-.27,1.0),"Зал %d • склад %d"%[s.stock[i],s.reserve[i]],.0048)

func product(p:Vector3,kind:int,shelf:bool=false)->void:
 var ids=["dairy_bottle","bakers_loaf","orchard_juice"]
 var height=[1.11,1.67,1.08][kind]*(.58 if shelf else 1.)
 Craft.mount(content,ids[kind],p,Vector3(1.,height,1.))

func hotspot(pos:Vector3,action:String,i:int)->void:
 var p=cam.unproject_position(pos)*SCREEN/Vector2(world.size)
 targets.append([p,action,i])

func update_shop(s:Dictionary,n:int)->void:
 details=s
 var d=s.ledger
 var key=[s.phase,s.area,s.active,s.hand,s.stock,s.reserve,d.orders,d.rack,d.scanner,s.get("walkin",-1),s.scanned,s.queue,s.total,s.sku]
 if visual_key==key:return
 visual_key=key.duplicate(true)
 world.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 if is_instance_valid(content):stage.remove_child(content);content.queue_free()
 content=Node3D.new();stage.add_child(content);targets.clear()
 var change="till" if s.phase!="stock" else "bay" if s.area=="dock" else "hall"
 var current=cam.transform
 if station!=change:
  travel=SLIDE if station!="" else 0.0
  source=current;station=change
  var origin=Vector3(LOADING,4.0,9.8) if station=="bay" else Vector3(.35,4.0,7.36) if station=="till" else Vector3(0,5.3,9)
  var target=Vector3(LOADING,1.5,0) if station=="bay" else Vector3(.35,1.65,1.52) if station=="till" else Vector3(0,1.30,0)
  cam.position=origin;cam.look_at(target)
  destination=cam.transform
 cam.transform=destination
 if station=="bay":_receiving(s)
 var queue=s.queue.duplicate();queue.erase(s.active)
 for i in 2:
  queued[i].visible=i<queue.size()
  if queued[i].visible:queued[i].texture=load("res://assets/family/portraits/%02d.png"%C.PORTRAITS[(n+queue[i])%6])
 var current_client=6 if M.visitor(s) else int(s.active)
 if sale!=current_client:
  sale=current_client
  client.texture=load("res://assets/family/portraits/%02d.png"%(25 if sale==6 else C.PORTRAITS[(n+sale)%6]))
  client.position.x=5.8
 if moved!=(s.phase!="stock"):moved=not moved
 var till="Касса" if s.phase=="stock" else "$%d"%s.total
 var display:=Label3D.new();display.text=till.to_upper();display.font_size=42;display.pixel_size=.00245
 display.modulate=Color("#b9e5a5");display.outline_size=0;display.position=Vector3(2.77,1.85,2.188)
 display.alpha_cut=Label3D.ALPHA_CUT_DISCARD
 content.add_child(display)
 if d.scanner:
  for x in [-2.82,1.56]:box(content,Vector3(x,1.64,2.47),Vector3(.093,1.09,.12),"3baba6")
  box(content,Vector3(-.63,2.19,2.47),Vector3(4.44,.14,.12),"91e5cd")
 if d.rack:box(content,Vector3(-1.85,1.87,-.86),Vector3(6,.09,.92),"b86832")
 if station=="hall" and s.area=="floor":hotspot(Vector3(2.77,1.75,2.38),"checkout",0)
 for i in 3:
  var p=Vector3(-3.82+2*i,1.2,-.81)
  for j in s.stock[i]:
   if j>=3:product(p+Vector3((j-3.5)*.57,.72,.08),i,true)
   else:product(p+Vector3((j-1)*.57,0,0),i,true)
  var need=s.orders[s.active].count(i)>s.stock[i] and s.phase=="stock"
  sign_at(content,p+Vector3(0,-.08,.56),"%s  $%d"%[C.GOODS[i],C.PRICE[i]],.0057)
  if station=="hall" and s.area=="floor":
   hotspot(p+Vector3.UP*.30,"shelf",i)
   if need:sign_at(content,p+Vector3(0,.84,.56),"↓",.01)
   var pack=Vector3(-2.39+1.69*i,1.15,2.41)
   Craft.mount(content,"slat_crate",pack)
   if s.hand==i:box(content,pack+Vector3.UP*.484,Vector3(1.40,.028,.79),"ffa849")
   else:box(content,pack+Vector3.UP*.484,Vector3(1.40,.028,.79),COLORS[i])
   box(content,pack+Vector3.UP*.505,Vector3(.19,.012,.792),"f2d394")
   var o=M.shipment(d,i)
   var status="Заказ" if o.is_empty() else ("В пути" if o.eta>0 else "Принять")
   var label=C.GOODS[i]+" ×"+str(s.reserve[i]) if s.reserve[i]>0 else status+" · "+C.GOODS[i]
   sign_at(content,pack+Vector3(0,.24,.43),label,.0044 if s.reserve[i]<=0 else .005)
   hotspot(pack+Vector3(0,.28,.31),"take",i)
 if s.phase=="scan":
  for i in s.belt.size():
   if i in s.scanned:continue
   var p=Vector3(-1.99+i*1.54,1.17,2.44)
   product(p,s.belt[i]);hotspot(p+Vector3.UP*.36,"scan",i)
 if s.phase=="cash":
  box(content,Vector3(-.52,1.21,2.31),Vector3(1.22,.06,.65),"44996a")
  sign_at(content,Vector3(-.52,1.56,2.43),"КАРТА" if M.payment_card(s) else "$%d"%s.cash,.008)

 if travel>0:cam.transform=current

func _process(dt:float)->void:
 if travel>0:
  travel=maxf(0,travel-dt)
  cam.transform=source.interpolate_with(destination,smoothstep(0,1,1-travel/SLIDE))
  return
 if client:
  var x=2.32 if moved else 1.95
  if not is_equal_approx(client.position.x,x):client.position.x=move_toward(client.position.x,x,dt*6.0)
  elif world.render_target_update_mode==SubViewport.UPDATE_ALWAYS:world.render_target_update_mode=SubViewport.UPDATE_ONCE

func pick(at:Vector2)->void:
 if travel>0:return
 var best=[]
 var distance=55.0
 for target in targets:
  var d=at.distance_to(target[0])
  if d<distance:best=target;distance=d
 if not best.is_empty():dispatch.call(best[1],best[2])

func _gui_input(event:InputEvent)->void:
 if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
  pick(event.position);accept_event()
 elif event is InputEventScreenTouch and event.pressed and not event.canceled:
  pick(event.position);accept_event()
