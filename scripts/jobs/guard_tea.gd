extends Node3D
## Cosmetic. Does not advance or pause the shift or affect wages or cards.
signal heating_started
signal sipped
signal coffee_sipped(final:bool)
signal coffee_view_requested(view:String)
signal supplies_changed
signal refill_started
const Supply=preload("res://scripts/jobs/guard_supply.gd")
var stock:Dictionary={}
var drink_save:Dictionary={}
var save_timer:=0.
const Coffee:=preload("res://scripts/jobs/guard_coffee.gd")
var coffee:Coffee
var wallet_spend:Callable
var wallet_balance:Callable
var power_available:=true:
 set(value):
  power_available=value
  if is_instance_valid(kettle_indicator) and is_instance_valid(coffee):_update_kettle_indicator()
const DrinkSound:=preload("res://scripts/jobs/guard_drink_sound.gd")
const CUPS_PER_KETTLE:=3
const POUR_HEAT:=.9
# From boiling to the .9 pour threshold takes three minutes, not one.
const KETTLE_COOL_SECONDS:=1800.
const KETTLE:=Vector3(1.42,.790,-4.082)
const CUP:=Vector3(1.42,.790,-3.826)
var kettle:Node3D
var kettle_indicator:StandardMaterial3D
var cup:Node3D
var drink_camera:Camera3D
var fill:MeshInstance3D
var stream:MeshInstance3D
var steam_nodes:Array[MeshInstance3D]=[]
var steam_materials:Array[ShaderMaterial]=[]
var steam_initialized:=false
var liquid:StandardMaterial3D
var water:StandardMaterial3D
var chosen:="tea"
var served:="tea"
var heat:=0.
var amount:=0.
var cups_left:=CUPS_PER_KETTLE
var heated_once:=false
var heating:=false
var phase:=""
var elapsed:=0.
var timer:=0.
var foley:DrinkSound
const REFILL_TIME:=2.72
const REFILL_CONTACT:=.82
var refill_committed:=false

func setup()->void:
 kettle=preload("res://assets/jobs/guard/keeper-enamel-kettle.glb").instantiate();add_child(kettle);kettle.position=KETTLE
 _bind_kettle_indicator()
 cup=preload("res://assets/jobs/guard/keeper-glazed-mug.glb").instantiate();add_child(cup);cup.position=CUP
 liquid=StandardMaterial3D.new();liquid.albedo_color=Color("#935021");liquid.roughness=.17;liquid.metallic_specular=.53
 fill=_cylinder(cup,.037,.008,liquid)
 (fill.mesh as CylinderMesh).radial_segments=48
 water=StandardMaterial3D.new();water.albedo_color=Color("#b9c9c7");water.roughness=.18
 water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;water.albedo_color.a=.69
 stream=_cylinder(self,.006,1.,liquid)
 coffee=Coffee.new();add_child(coffee);coffee.setup()
 for i in range(4):
  var material:=ShaderMaterial.new()
  material.shader=preload("res://scripts/jobs/guard_steam.gdshader")
  material.set_shader_parameter("variation",float(i)*3.81)
  var puff:=MeshInstance3D.new();var mesh:=QuadMesh.new();mesh.size=Vector2(.029,.051)
  puff.mesh=mesh;puff.rotation.y=-.31+.51*float(i)
  puff.material_override=material;puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(puff);steam_nodes.append(puff);steam_materials.append(material)
 advance(0.)

func _bind_kettle_indicator()->void:
 var parts:=kettle.find_children("*","MeshInstance3D",true,false)
 if kettle is MeshInstance3D:parts.push_front(kettle)
 for part:MeshInstance3D in parts:
  for i:int in part.mesh.get_surface_count():
   var source:=part.mesh.surface_get_material(i) as StandardMaterial3D
   if source!=null and source.resource_name=="Cherry switch":
    kettle_indicator=source.duplicate() as StandardMaterial3D
    part.set_surface_override_material(i,kettle_indicator)
    return

func _update_kettle_indicator()->void:
 if not is_instance_valid(kettle_indicator):return
 var on:=power_available and (heating or phase=="pour" or coffee.showing_qte())
 kettle_indicator.albedo_color=Color("#b90516") if on else Color("#69191f")
 kettle_indicator.emission_enabled=on
 kettle_indicator.emission=Color("#ff101c")
 kettle_indicator.emission_energy_multiplier=1.15 if on else 0.0

func enable_audio(audible:Callable,outside:Callable,warning:=Callable())->void:
 if is_instance_valid(foley):return
 foley=DrinkSound.new()
 add_child(foley)
 foley.setup(audible,outside,warning)

func _cylinder(parent:Node3D,radius:float,height:float,material:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new();var mesh:=CylinderMesh.new()
 mesh.top_radius=radius;mesh.bottom_radius=radius*.81;mesh.height=height;mesh.radial_segments=12
 n.mesh=mesh;n.material_override=material;parent.add_child(n);return n

func connect_supplies(store:Dictionary,watch:Dictionary)->void:
 stock=store;cups_left=int(stock.kettle)
 if not watch.get("drink") is Dictionary:watch.drink={}
 drink_save=watch.drink
 chosen=String(drink_save.get("chosen","tea")) if drink_save.get("chosen") in ["tea","coffee"] else "tea"
 served=String(drink_save.get("served","tea")) if drink_save.get("served") in ["tea","coffee"] else "tea"
 heat=_saved_number(drink_save,"heat",1.)
 amount=_saved_number(drink_save,"amount",1.)
 elapsed=_saved_number(drink_save,"elapsed",DrinkSound.SIP_TOTAL)
 heated_once=drink_save.get("heated_once",false)==true
 heating=drink_save.get("heating",false)==true and cups_left>0
 phase=String(drink_save.get("phase","")) if drink_save.get("phase","") in ["","refill","pour","sip"] else ""
 refill_committed=drink_save.get("refill_committed",false)==true
 if served=="coffee":liquid.albedo_color=Color("#503123")
 var brew:Variant=drink_save.get("brew",{})
 if brew is Dictionary:
  var cp:=String(brew.get("phase","idle"))
  var rounds:Variant=brew.get("finished",0)
  if cp in ["idle","setup","pour","drain","ready","spoiled","discard"] and rounds is int and rounds>=0 and rounds<=Coffee.ROUNDS:
   if rounds==Coffee.ROUNDS and cp in ["setup","pour","drain"]:cp="spoiled"
   coffee.phase=cp
   coffee.finished_pours=rounds
   coffee.elapsed=_saved_number(brew,"elapsed",Coffee.WET)
   coffee.amount=_saved_number(brew,"amount",1.)
   coffee.accurate=clampi(int(brew.get("accurate",0)),0,3) if brew.get("accurate") is int else 0
   coffee.locked=clampi(int(brew.get("locked",0)),-1,2) if brew.get("locked") is int else 0
   coffee.locked_needle=_saved_number(brew,"needle",1.)
   coffee.ending_reason="Заваривание не удалось." if cp=="spoiled" else ""
 advance(0.)

func _saved_number(keys:Dictionary,key:String,cap:float)->float:
 var val:Variant=keys.get(key,0.)
 return clampf(float(val),0.,cap) if (val is int or val is float) and is_finite(float(val)) else 0.

func save_serving()->void:
 if stock.is_empty():return
 drink_save.chosen=chosen;drink_save.served=served
 drink_save.heat=heat;drink_save.amount=amount;drink_save.elapsed=elapsed
 drink_save.heated_once=heated_once;drink_save.heating=heating
 drink_save.phase=phase;drink_save.refill_committed=refill_committed
 drink_save.brew={"phase":coffee.phase,"finished":coffee.finished_pours,"elapsed":coffee.elapsed,
  "amount":coffee.amount,"accurate":coffee.accurate,"locked":coffee.locked,"needle":coffee.locked_needle}

func waiting_supply()->String:
 if stock.is_empty() or amount>.05 or busy() or coffee.spoiled() or heating:return ""
 if cups_left==0 and Supply.fill_count(stock)==0:return "Нет воды: закажи баклажку."
 if cups_left>0 and heat>=POUR_HEAT and int(stock.get(chosen,0))==0:return "Нет дрипов: закажи кофе." if chosen=="coffee" else "Нет пакетиков: закажи чай."
 return ""

func busy()->bool:return not phase.is_empty() or coffee.active() or coffee.disposing()

func can_choose()->bool:return amount<=.05 and not busy() and not coffee.spoiled()

func toggle_drink()->bool:
 if not can_choose():return false
 chosen="coffee" if chosen=="tea" else "tea"
 return true

func drink_caption()->String:return "Кофе" if chosen=="coffee" else "Чай"

func coffee_affordable()->bool:
 return int(stock.coffee)>0 if not stock.is_empty() else wallet_balance.is_valid() and wallet_spend.is_valid() and int(wallet_balance.call())>=Coffee.PRICE

func caption()->String:
 if coffee.active():return "Завариваем…"
 if coffee.spoiled():return "Вылить в окно"
 if coffee.disposing():return "Выливаем…"
 if phase=="refill":return "Доливаем воду…"
 if phase=="pour":return "Наливаем…"
 if phase=="sip":return "Глоток…"
 if amount>.05:return "Пить кофе" if served=="coffee" else "Пить чай"
 if not power_available and heat<POUR_HEAT:return "Нет питания"
 if heating:return "Нагрев %d%%"%floori(heat*100.)
 if cups_left==0:return "Долить и греть"
 if heat>=POUR_HEAT:
  if not stock.is_empty():return "Дрип-кофе" if chosen=="coffee" else "Налить чай"
  return ("Дрип-кофе · $%d"%Coffee.PRICE) if chosen=="coffee" else "Налить чай"
 return "Подогреть" if heated_once else "Чайник"

func act()->void:
 if busy():return
 if coffee.spoiled():
  if coffee.discard():coffee_view_requested.emit("discard")
  return
 if amount>.05:phase="sip";elapsed=0.
 elif heating:heating=false
 elif cups_left>0 and heat>=POUR_HEAT:
  if not stock.is_empty():
   if chosen=="coffee" and coffee.phase!="idle":return
   if not Supply.use_drink(stock,chosen):return
   supplies_changed.emit()
  if chosen=="coffee":
   if stock.is_empty() and (not coffee_affordable() or not wallet_spend.call(-Coffee.PRICE)):return
   if not coffee.begin():return
   cups_left-=1
   served="coffee";liquid.albedo_color=Color("#503123")
   if cups_left==0:heat=0.
   coffee_view_requested.emit("coffee")
   return
  cups_left-=1 # One serving per pour, not per sip.
  served="tea";liquid.albedo_color=Color("#935021")
  stream.material_override=liquid
  phase="pour";elapsed=0.
 else:
  if not power_available:return
  if cups_left==0:
   if not stock.is_empty():
    if Supply.fill_count(stock)<=0:return
    phase="refill";elapsed=0.;refill_committed=false;refill_started.emit()
    return
   cups_left=CUPS_PER_KETTLE
   heat=0.
  heating=true;heating_started.emit()

func try_touch(camera:Camera3D,at:Vector2)->bool:
 if busy():return false
 var kettle_target:=KETTLE+Vector3(0,.11,0)
 var cup_target:=CUP+Vector3(0,.06,0)
 if not coffee.spoiled() and amount<=.05 and not camera.is_position_behind(kettle_target) and camera.unproject_position(kettle_target).distance_to(at)<=24.:
  act();return true
 if amount>.05 and not camera.is_position_behind(cup_target) and camera.unproject_position(cup_target).distance_to(at)<=24.:
  act();return true
 return false

func advance(dt:float)->void:
 timer+=dt
 if heating:
  heat=minf(1.,heat+dt/18.)
  if heat>=1.:heating=false;heated_once=true
 else:heat=maxf(0.,heat-dt/KETTLE_COOL_SECONDS)
 var before:=elapsed
 elapsed+=dt
 kettle.position=KETTLE;kettle.rotation=Vector3.ZERO
 cup.position=CUP;cup.rotation=Vector3.ZERO
 stream.hide()
 if phase=="refill":
  kettle.rotation.y=PI*smoothstep(0.,.56,elapsed)*(1.-smoothstep(1.86,2.52,elapsed))
  if elapsed>=REFILL_CONTACT and not refill_committed:
   refill_committed=true
   Supply.fill_kettle(stock);cups_left=int(stock.kettle);heat=0.;supplies_changed.emit()
  if elapsed>=REFILL_TIME:
   phase=""
   if power_available and cups_left>0:
    heating=true;heating_started.emit()
 elif phase=="pour":
  var tilt:=smoothstep(0.,.31,elapsed)*(1.-smoothstep(1.0,1.35,elapsed))
  kettle.position=KETTLE+Vector3(-.08,.12,.10)*tilt;kettle.rotation.z=-.66*tilt
  if elapsed>=DrinkSound.POUR_START and elapsed<DrinkSound.POUR_END:
   amount=smoothstep(DrinkSound.POUR_START,DrinkSound.POUR_END,elapsed)
   var start:=kettle.position+kettle.basis*Vector3(.12,.148,0.)
   var end:=CUP+Vector3(0.,.055,0.)
   stream.position=(start+end)*.5
   var delta:=start-end
   stream.quaternion=Quaternion(Vector3.UP,delta.normalized());stream.scale.y=delta.length();stream.show()
  if elapsed>=1.35:
   phase="";amount=1.
   if cups_left==0:heat=0.
 elif phase=="sip":
  if elapsed>=DrinkSound.SIP_TOTAL:
   phase="";amount=clampf(amount-.34,0.,1.)
   if served=="coffee":
    coffee_sipped.emit(amount<=.05)
    if amount<=.05:coffee._phase("idle")
   else:sipped.emit()
 fill.visible=amount>.05;fill.position.y=.019+.045*amount
 update_sip_pose()
 var hot:=smoothstep(.81,.98,heat)
 for i in range(steam_nodes.size()):
  var progress:=fposmod(timer*.73+float(i)*.23,1.)
  var alpha:=sin(progress*PI)*hot*.27
  var shown:=alpha>.015
  steam_nodes[i].visible=shown
  # Preserve true time and first visible sample. Once initially placed for
  # startup prewarm, cold/transparent puffs need no transform or shader writes.
  if not shown and steam_initialized:continue
  steam_nodes[i].position=kettle.position+kettle.basis*Vector3(.111,.139,0)+Vector3(sin(progress*3.2+float(i))*.027,progress*.145,.013*cos(progress*4.+float(i)))
  steam_nodes[i].scale=Vector3.ONE.lerp(Vector3(1.82,2.03,1.82),progress)
  steam_materials[i].set_shader_parameter("opacity",alpha*.65)
  steam_materials[i].set_shader_parameter("drift_time",timer)
 steam_initialized=true

 var previous:=coffee.phase
 coffee.advance(dt)
 _update_kettle_indicator()
 save_timer+=dt
 if save_timer>=.12 or previous!=coffee.phase:
  save_timer=0.;save_serving()
 if is_instance_valid(foley):
  if coffee.showing_qte():foley.coffee_water(dt,coffee.elapsed,coffee.WET)
  else:foley.advance(dt,heat,heating,phase,before,elapsed)
 if previous=="drain" and coffee.phase=="ready":amount=1.0
 if previous=="discard" and coffee.phase=="idle":coffee_view_requested.emit("yard")
 if coffee.active() or coffee.spoiled() or coffee.disposing() or (coffee.phase=="ready" and coffee.elapsed<.65 and phase!="sip"):
  coffee.render(kettle,cup,fill,KETTLE,CUP,timer)
 elif coffee.bag.visible or coffee.clean.get_surface_count()>0 or coffee.extract.get_surface_count()>0:
  coffee.warm_preview(CUP,false)

## Real mug geometry moves from the worktop into the current eye rig.
## No second cup, camera cut, zoom or simulated hand. Head rotation remains
## free; the same mug returns smoothly to its physical tabletop position.
func update_sip_pose()->void:
 if phase!="sip":return
 var rise:=smoothstep(0.,DrinkSound.SIP_CONTACT,elapsed)
 var lower:=smoothstep(DrinkSound.SIP_RELEASE,DrinkSound.SIP_TOTAL,elapsed)
 var lift:=rise*(1.-lower)
 var tilt:=smoothstep(.26,DrinkSound.SIP_CONTACT+.25,elapsed)*(1.-smoothstep(DrinkSound.SIP_RELEASE,DrinkSound.SIP_TOTAL,elapsed))
 var resting:=Transform3D(Basis.IDENTITY,CUP)
 if is_instance_valid(drink_camera) and is_inside_tree() and drink_camera.is_inside_tree():
  var eye:=global_transform.affine_inverse()*drink_camera.global_transform
  # The lip of the cup is below the eyes, not inside the near clip plane.
  # Handle on the left, gently pitched toward the mouth as drinking begins.
  var near_mouth:=eye*Transform3D(Basis(Vector3.RIGHT,.63*tilt),Vector3(.028,-.112,-.300))
  var pose:=resting.interpolate_with(near_mouth,lift)
  pose.origin+=Vector3.UP*.055*sin(PI*lift)
  cup.transform=pose
 else:
  cup.position=CUP+Vector3(-.09,.22,.07)*lift;cup.rotation.x=.63*tilt
 var visible_amount:=maxf(0.,amount-.34*smoothstep(DrinkSound.SIP_CONTACT,DrinkSound.SIP_RELEASE,elapsed))
 fill.visible=visible_amount>.05
 fill.position.y=.019+.045*visible_amount

func cancel_sip()->void:
 if phase!="sip":return
 phase="";elapsed=0.
 cup.position=CUP;cup.rotation=Vector3.ZERO
 fill.visible=amount>.05;fill.position.y=.019+.045*amount
 if is_instance_valid(foley):foley.cancel_sip()
 save_serving()
