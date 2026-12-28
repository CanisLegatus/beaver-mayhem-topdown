extends "res://scripts/transit/personal_car.gd"
## One driver/controller. A claimed ambient record is removed atomically; its real
## appearance/dimensions move to the controller, not an overlapping personal truck.
const Traffic=preload("res://scripts/transit/street_traffic.gd")
const OWN="owned"
const FleetModels=preload("res://scripts/strategy/war_balance.gd").MODELS
const SERVICE_MODELS=["beaver_infantry","redneck_infantry","spacex_infantry"]
const MAX_PARKED=24
const PURSUIT_SPEED:=806.86 # Existing NPC pursuit balance; not a player speed cap.
var current_id:=OWN
var skin:=-1
var parked:Dictionary={}
var locked:Dictionary={}
var pending_id:=""
var pending_dialog:ConfirmationDialog
var park_art:Node2D
var restore_ledger:Dictionary={}
var motor_owner:=""
var ram_lock:=0.0
var serial:=0
var admission:Dictionary={}
var search_frame:=-1
var search_pos:=Vector2.INF
var search_result:Dictionary={}

func setup(owner,data:Variant={})->void:
 super.setup(owner,data)
 if data is Dictionary and data.get("civilian_rides") is Dictionary:
  restore_ledger=data.civilian_rides
 park_art=Node2D.new();park_art.name="ParkedCivilianRides"
 game.world.add_child(park_art);_refresh_parked()

func _exit_tree()->void:
 if is_instance_valid(park_art):park_art.queue_free()
 if is_instance_valid(pending_dialog):pending_dialog.queue_free()
 super._exit_tree()

func _locate()->bool:
 if not super._locate():return false
 if not restore_ledger.is_empty():
  var l:=restore_ledger;restore_ledger={}
  serial=clampi(int(l.get("serial",0)),0,2147480000)
  for key in l.get("rows",{}):
   if parked.size()>=MAX_PARKED:break
   var r=l.rows[key]
   if (str(key).begins_with("road:") or (str(key).begins_with("fleet:") and str(key)==str(l.get("selected","")) and not _leased_record(str(key)).is_empty())) and _valid_row(r):parked[str(key)]=r.duplicate()
  for key in l.get("locks",{}):
   if key==OWN or parked.has(key) or str(key).begins_with("fleet:"):locked[key]=clampf(float(l.locks[key]),0.,10.)
  if is_instance_valid(game.street_traffic):game.street_traffic.next_token=maxi(game.street_traffic.next_token,int(l.get("next_token",0)))
  var id:=str(l.get("selected",OWN))
  if parked.has(id):
   var before:=_row();var row:Dictionary=parked[id]
   parked.erase(id);parked[OWN]=before;_apply(id,row)
   if bool(l.get("occupied",false)) and hp>0. and game.player.position.distance_squared_to(position)<64.:
    _mount()
    motor_owner=str(l.get("motor_owner",""))
  _refresh_parked()
 return true

func _valid_row(r)->bool:
 return r is Dictionary and r.get("at") is Vector2 and r.at.is_finite() and Rect2(Vector2.ZERO,Vector2.ONE*game.level.model.world_size()).has_point(r.at) and int(r.get("skin",-2)) in [0,1,2,3,4,5,6,7] and is_finite(float(r.get("yaw",INF))) and is_finite(float(r.get("hp",INF))) and float(r.get("hp",-1))>=0. and float(r.hp)<=HP

func _row()->Dictionary:return {"at":position,"yaw":rotation,"hp":hp,"skin":skin}
func snapshot()->Dictionary:
 var result:=super.snapshot()
 if result.is_empty():return result
 var rows:=parked.duplicate(true)
 if current_id!=OWN and rows.has(OWN):
  var own:Dictionary=rows[OWN];rows.erase(OWN);rows[current_id]=_row()
  result.at=own.at;result.yaw=own.yaw;result.hp=own.hp;result.wrecked=float(own.hp)<=0.;result.driving=false;result.exit_hint=UNSET
 result["civilian_rides"]={"rows":rows,"locks":locked.duplicate(),"selected":current_id,"occupied":driving,"motor_owner":motor_owner,"next_token":game.street_traffic.next_token if is_instance_valid(game.street_traffic) else 0,"serial":serial}
 return result

func _apply(id:String,row:Dictionary)->void:
 current_id=id;skin=int(row.skin);position=row.at;rotation=float(row.yaw);hp=float(row.hp);wrecked=hp<=0.
 speed=0.;velocity=Vector2.ZERO;impact_lock=0.;impact_power=0.;_boarding_ground=UNSET
 set_power_profile(skin)
 var dim:=_dimensions(skin)
 if has_method("_configure_hull"):call("_configure_hull",dim)
 else:
  var hull:=shape.shape as CapsuleShape2D
  hull.radius=dim.x*.5-1.;hull.height=dim.y-8.
 chassis.queue_redraw();search_frame=-1

func _dimensions(n:int)->Vector2:
 if n>=5:return FleetModels[SERVICE_MODELS[n-5]].size
 return Vector2(BODY_WIDTH,BODY_LENGTH) if n<0 else Traffic.traffic_dimensions(n)

func _target(force:=false)->Dictionary:
 if not eligible() or not visible or game.mode!="playing" or driving or game.player.dead or game.inventory.reviving>0.:return {}
 var p:Vector2=game.player.position
 var frame:=Engine.get_process_frames()
 if not force and frame==search_frame and p==search_pos:return search_result
 var result:Dictionary={};var best:=ENTER_DISTANCE*ENTER_DISTANCE
 if not wrecked and not locked.has(current_id) and p.distance_squared_to(position)<best and game.line_clear(p,position,true):
  best=p.distance_squared_to(position);result={"id":current_id}
 for id:String in parked:
  var r:Dictionary=parked[id]
  var d:=p.distance_squared_to(r.at)
  if float(r.hp)>0. and not locked.has(id) and d<best and game.line_clear(p,r.at,true):best=d;result={"id":id}
 if is_instance_valid(game.street_traffic):
  for c in game.street_traffic.cars:
   var id:="road:%d"%c.token
   var d:=p.distance_squared_to(c.pos)
   if d<best and not locked.has(id) and game.line_clear(p,c.pos,true):best=d;result={"id":id,"new":true}
 if is_instance_valid(game.strategy):
  # Runtime owns a capped set of physical vehicles; no entire-fleet scans for interaction.
  for vid:String in game.strategy.vehicle_nodes:
   var node=game.strategy.vehicle_nodes[vid]
   var id:="fleet:"+vid
   var row:Dictionary=game.strategy.state.fleet.vehicles.get(vid,{})
   if locked.has(id) or not _service_available(node,row):continue
   var d:float=p.distance_squared_to(node.position)
   if d<best and game.line_clear(p,node.position,true):best=d;result={"id":id,"new":true}
 search_frame=frame;search_pos=p;search_result=result
 return result

func can_board()->bool:return not _target().is_empty()
func board_caption()->String:
 var row:=_target()
 return "СЕСТЬ В CYBERTRUCK  ·  E" if row.get("id","")==OWN else ("УГНАТЬ МАШИНУ  ·  E" if row.get("new",false) else "СЕСТЬ В МАШИНУ  ·  E")
func ride_name()->String:
 if skin>=5:return "СЛУЖЕБНЫЙ ТРАНСПОРТ"
 if skin<0:return "CYBERTRUCK"
 return "ПИКАП" if skin==4 else ("УНИВЕРСАЛ" if skin%2 else "СЕДАН")
func jurisdiction(p:Vector2)->String:
 var s=game.strategy.state
 var zone:String=s.key(Vector2i((p/800.).floor()))
 var faction:String=s.territories.get(zone,{}).get("owner","")
 return faction if faction in ["beaver","redneck","spacex","outcast","neutral"] else "neutral"

func toggle()->void:
 if driving:leave();return
 var target:=_target(true)
 if target.is_empty() or not pending_id.is_empty():return
 var id:=str(target.id)
 if target.get("new",false):
  var f:=jurisdiction(game.player.position)
  if f.is_empty() or not game.strategy.state.civic_enabled:return
  if game.strategy.state.civic_law.level(f)==0:
   pending_id=id;game.controls.reset();game._cancel_hud_gestures();game.mode="ride_confirm"
   pending_dialog=ConfirmationDialog.new();pending_dialog.title="Чужой автомобиль";pending_dialog.dialog_text="Автомобиль принадлежит другому владельцу.\nПосле угона местная полиция объявит розыск."
   pending_dialog.ok_button_text="Угнать";pending_dialog.cancel_button_text="Не угонять"
   game.view.add_child(pending_dialog)
   var style=preload("res://scripts/systems/service_menu_style.gd")
   var modal_theme:=game.view.hud.menu_theme() as Theme
   modal_theme.default_font=style.TEXT;modal_theme.default_font_size=18
   var surface:=style.box(style.INK,style.EDGE)
   surface.content_margin_top=20.;surface.content_margin_bottom=16.
   surface.content_margin_left=22.;surface.content_margin_right=22.
   modal_theme.set_stylebox("panel","AcceptDialog",surface)
   modal_theme.set_stylebox("panel","ConfirmationDialog",surface)
   var frame:=style.box(style.INK,style.AMBER)
   frame.border_width_top=32;frame.content_margin_top=32.
   modal_theme.set_stylebox("embedded_border","Window",frame)
   modal_theme.set_stylebox("embedded_unfocused_border","Window",frame)
   modal_theme.set_font("title_font","Window",style.TITLE)
   modal_theme.set_font_size("title_font_size","Window",20)
   modal_theme.set_color("title_color","Window",style.PAPER)
   modal_theme.set_constant("title_height","Window",33)
   modal_theme.set_constant("buttons_separation","AcceptDialog",18)
   modal_theme.set_constant("buttons_separation","ConfirmationDialog",18)
   modal_theme.set_color("font_color","Label",style.PAPER)
   pending_dialog.theme=modal_theme
   pending_dialog.get_label().autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
   pending_dialog.get_label().custom_minimum_size=Vector2(436,74)
   pending_dialog.get_label().add_theme_font_size_override("font_size",19)
   for b:Button in [pending_dialog.get_ok_button(),pending_dialog.get_cancel_button()]:
    b.custom_minimum_size=Vector2(176,52)
    style.action(b,b==pending_dialog.get_ok_button())
    # Dialog container can reset custom minimums during popup/translation.
    # Padding is part of the intrinsic button minimum in every theme state.
    for state:String in ["normal","hover","pressed","disabled","focus"]:
     var pad:=b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
     pad.content_margin_top=16.;pad.content_margin_bottom=16.
     pad.content_margin_left=36.;pad.content_margin_right=36.
     b.add_theme_stylebox_override(state,pad)

   pending_dialog.min_size=Vector2i(490,190)
   pending_dialog.confirmed.connect(_answer.bind(true));pending_dialog.canceled.connect(_answer.bind(false));pending_dialog.popup_centered()
   return
 _take(id)

func _answer(yes:bool)->void:
 var id:=pending_id;pending_id=""
 if is_instance_valid(pending_dialog):pending_dialog.queue_free();pending_dialog=null
 if game.mode!="ride_confirm":return
 game.mode="playing";search_frame=-1
 if yes:_take(id)

func _take(id:String)->void:
 var candidate:=_target(true)
 if candidate.get("id","")!=id or not pending_id.is_empty():return
 var old:=_row();var acquired:=false;var entry_speed:=0.
 if id!=current_id:
  var row:Dictionary={}
  if parked.has(id):row=parked[id];parked.erase(id)
  elif id.begins_with("fleet:"):
   if not _can_keep_old():return
   row=_claim_service(id);acquired=not row.is_empty()
  else:
   var t=game.street_traffic
   for c in t.cars:
    if id!="road:%d"%c.token:continue
    if not _can_keep_old():return
    row={"at":c.pos,"yaw":c.angle,"hp":HP,"skin":c.skin};entry_speed=c.speed
    t.cars.erase(c);t.queue_redraw();acquired=true;break
  if row.is_empty():return
  if current_id.begins_with("fleet:"):_release_service()
  else:parked[current_id]=old
  _apply(id,row);_refresh_parked()
 _mount()
 if acquired:
  speed=entry_speed;serial+=1
  var s=game.strategy.state;var zone:String=s.key(Vector2i((position/800.).floor()))
  motor_owner=jurisdiction(position)
  var incident:Dictionary=s.record_player_crime(zone,"theft",true,true,motor_owner,"vehicle:%s:%d"%[id,serial],position)
  if not incident.is_empty():
   hud.message("Угон · розыск %d"%incident.level)
 else:motor_owner=jurisdiction(position)
 search_frame=-1

func _can_keep_old()->bool:
 if parked.size()<MAX_PARKED:return true
 var oldest:="";var dist:=0.
 for id:String in parked:
  var at:Vector2=parked[id].at
  var d:=at.distance_to(game.player.position)
  if id!=OWN and not locked.has(id) and d>WRECK_DISTANCE and d>dist and not game.visible_actor(at):dist=d;oldest=id
 if oldest.is_empty():return false
 parked.erase(oldest);return true

func _physics_process(dt:float)->void:
 if is_instance_valid(game) and game.mode=="playing":
  ram_lock=maxf(0.,ram_lock-dt)
  for id in locked.keys():
   locked[id]-=dt
   if locked[id]<=0.:locked.erase(id);search_frame=-1
 if is_instance_valid(game) and is_instance_valid(game.strategy):
  var s=game.strategy.state
  var owner_faction:=jurisdiction(position) if driving and game.mode=="playing" else ""
  s.set_meta("road_motor_owner",owner_faction if not owner_faction.is_empty() and s.civic_law.level(owner_faction)>0 else "")
 super._physics_process(dt)
 if current_id.begins_with("fleet:"):
  var row:Dictionary=_leased_record(current_id)
  if not row.is_empty():
   row.position=position;row.heading=rotation+PI*.5;row.hp=maxf(.001,hp*FleetModels[row.model].hp/HP)
   if not driving and not locked.has(current_id) and _away_from_wreck():_replace()

func _replace()->void:
 # Restore original owned car only; never turn a destroyed civilian compact into a home pickup.
 if current_id.begins_with("fleet:"):_release_service()
 if current_id!=OWN and parked.has(OWN):
  var home:Dictionary=parked[OWN];parked.erase(OWN);_apply(OWN,home);_refresh_parked();return
 super._replace()

func _unmount(at:Vector2)->void:
 super._unmount(at);search_frame=-1

func eject(officer)->bool:
 if not driving or not is_instance_valid(officer) or not officer.get_meta("policing",false) or officer.dead:return false
 if officer.faction!=jurisdiction(position) or game.strategy.state.civic_law.level(officer.faction)<=0:return false
 if officer.position.distance_squared_to(position)>92.*92. or not game.line_clear(officer.position,position,true):return false
 var heading:=Vector2.RIGHT.rotated(rotation)
 for offset:Vector2 in [heading.orthogonal()*56.,-heading.orthogonal()*56.,heading*83.,-heading*83.]:
  if not _clear_exit(position+offset):continue
  var id:=current_id
  _unmount(position+offset);locked[id]=10.;search_frame=-1
  game.player.damage(12);game.sound.play_sfx("door");return true
 return false

func _paint()->void:
 if skin<0:super._paint();return
 _draw_vehicle(chassis,skin,hp)
 _paint_active_lamps()
func _draw_vehicle(node:Node2D,n:int,health:float)->void:
 var d:=_dimensions(n);var rect:=Rect2(-d*.5,d);var tint:=Color.WHITE.lerp(Color("58443a"),(1.-health/HP)*.76)
 if n<0:
  if picture:node.draw_texture_rect_region(picture,rect,CAR_FRAME,tint)
 elif n>=5:
  var art:Texture2D=game.assets.get_texture(FleetModels[SERVICE_MODELS[n-5]].asset)
  if art:node.draw_texture_rect(art,rect,false,tint)
 elif is_instance_valid(game.street_traffic):
  var t=game.street_traffic
  if n==4:node.draw_texture_rect_region(t.pickup,rect,Traffic.PICKUP_REGION,tint)
  elif n<t.textures.size():node.draw_texture_rect(t.textures[n],rect,false,tint)
func _refresh_parked()->void:
 # Static, independently culled CanvasItems; distant cars cannot inflate one canvas AABB.
 for child in park_art.get_children():park_art.remove_child(child);child.queue_free()
 for id:String in parked:
  var r:Dictionary=parked[id]
  var item:=Node2D.new();item.position=r.at;item.rotation=float(r.yaw)+PI*.5;item.z_index=clampi(int((item.position.y+12.)/64.)+20,-4096,4096)
  park_art.add_child(item);item.draw.connect(_draw_vehicle.bind(item,int(r.skin),float(r.hp)))

# Empty, idle physical passenger vehicle only. A moving or occupied police
# car remains governed by its own crew/mission, including unloading, custody,
# or the separate tactical-pursuit vehicle manager.
func _service_available(node,v:Dictionary)->bool:
 return is_instance_valid(node) and not node.is_queued_for_deletion() and not v.is_empty() and v.model in SERVICE_MODELS and (v.has("station") or v.model=="spacex_infantry") and v.hp>0. and v.status in ["Parked","Returning"] and str(v.task).is_empty() and not v.has("officers") and v.passengers.is_empty() and float(v.cargo)==0. and node.velocity.length_squared()<12.*12.

func _leased_record(id:String)->Dictionary:
 if not is_instance_valid(game.strategy) or not id.begins_with("fleet:"):return {}
 var row:Dictionary=game.strategy.state.fleet.vehicles.get(id.trim_prefix("fleet:"),{})
 return row if row.get("status","")=="Leased" and row.get("task","")=="player:street_ride" else {}

func _claim_service(id:String)->Dictionary:
 var vid:=id.trim_prefix("fleet:");var rt=game.strategy
 var row:Dictionary=rt.state.fleet.vehicles.get(vid,{})
 var node=rt.vehicle_nodes.get(vid)
 if not _service_available(node,row):return {}
 # Transfer ownership before removing presentation. The strategic row continues
 # consuming its original fleet slot and cannot be selected by the dispatcher.
 var result:Dictionary={"at":node.position,"yaw":node.rotation-PI*.5,"hp":float(row.hp)/FleetModels[row.model].hp*HP,"skin":5+SERVICE_MODELS.find(row.model)}
 row.status="Leased";row.task="player:street_ride";row.physical=false;row.route=[];row.index=0;row.erase("far_trip")
 rt.vehicle_nodes.erase(vid);node.hide();node.set_physics_process(false);node.set_deferred("collision_layer",0);node.queue_free()
 game.level.nav_revision+=1
 return result

func _release_service()->void:
 var row:=_leased_record(current_id)
 if row.is_empty():return
 row.position=position;row.heading=rotation+PI*.5;row.hp=hp*FleetModels[row.model].hp/HP
 row.task="";row.physical=false
 # Resume at the actual abandoned position. A destroyed hull keeps its fleet
 # identity and uses the ordinary replacement procurement cycle.
 if row.hp<=0.:game.strategy.state.fleet.damage(row.id,1.)
 else:row.status="Disabled";row.wait=2.
 game.level.nav_revision+=1

func _destroy()->void:
 if current_id.begins_with("fleet:"):
  var row:=_leased_record(current_id)
  if not row.is_empty():
   # Keep the lease through the visible wreck. Ordinary fleet destruction
   # is recorded only when the wreck is retired, preventing a second body.
   row.hp=.001
 super._destroy()

func respond_vehicle(node,v:Dictionary,dt:float)->bool:
 if not driving or game.mode!="playing" or game.strategy.state.civic_law.level(v.faction)<=0:return false
 var f:=jurisdiction(position);var s=game.strategy.state
 if f!=v.faction or jurisdiction(node.position)!=f:
  node.velocity=Vector2.ZERO;node.drive_speed=0.;s.fleet.stop_to_unload(v);return true
 if node.position.distance_squared_to(position)>900.*900.:return false
 # Follow the physical hull using the fleet's static-geometry navigation;
 # sample a short-lived target, instead of invalidating the path every frame.
 if not node.has_meta("pursuit_at") or Vector2(node.get_meta("pursuit_at")).distance_squared_to(position)>140.*140.:
  node.set_meta("pursuit_at",position)
 var dest:Vector2=node.get_meta("pursuit_at")
 if node.position.distance_squared_to(dest)<65.*65.:dest=position;node.set_meta("pursuit_at",dest)
 var heading:Vector2=node.navigation.direction(node,dest,dt) if not node.navigation.clear(node,node.position,dest) else node.position.direction_to(dest)
 var max_v:=minf(PURSUIT_SPEED,absf(speed)*1.13+185.)
 node.drive_speed=move_toward(node.drive_speed,max_v if not heading.is_zero_approx() else 0.,dt*440.)
 node.velocity=heading*node.drive_speed
 if jurisdiction(node.position+node.velocity*dt)!=f:
  node.velocity=Vector2.ZERO;node.drive_speed=0.;s.fleet.stop_to_unload(v);return true
 var yaw:=rotate_toward(float(node.rotation),heading.angle()+PI*.5,dt*2.7)
 if node.navigation.orientation_clear(node,yaw):node.rotation=yaw
 var old:Vector2=node.position;node.move_and_slide()
 v.position=node.position;v.heading=node.rotation
 if old!=node.position:node.runtime.battle.vehicle_targets.moved(node)
 var dims:=_dimensions(skin);var spec:Dictionary=s.fleet.model(v)
 var push:=Motion.hull_contact(position,rotation,dims,node.position,node.rotation-PI*.5,spec.size)
 if not push.is_zero_approx():
  var normal:=push.normalized()
  var m1:=Motion.relative_mass(dims);var m2:=Motion.relative_mass(spec.size)
  var closing:float=(Vector2(node.velocity)-velocity).dot(normal)
  if closing>35. and ram_lock<=0.:
   _apply_car_contact(node,normal,Motion.contact_delta(closing,m1,m2),closing)
  # Resolve persistent geometric overlap even while effects are debounced.
  # Real static colliders constrain each translation, so a car cannot be
  # teleported through a building when pressed between the two hulls.
  var correction:=push.limit_length(28.)
  var node_before:Vector2=node.position
  move_and_collide(correction*(m2/(m1+m2)))
  node.move_and_collide(-correction*(m1/(m1+m2)))
  if node.position!=node_before:node.runtime.battle.vehicle_targets.moved(node);v.position=node.position
  if absf(speed)<150.:s.fleet.stop_to_unload(v)
 return true


func _apply_car_contact(other,normal:Vector2,dv:Vector2,closing:float)->void:
 # Symmetric fictional bumpy contact, not a fixed haircut to driver speed.
 # Preserve tangential motion. The signed impulse works from ahead, behind or side.
 ram_lock=1.5
 var heading:=Vector2.from_angle(rotation)
 var shove:=normal*dv.x
 speed=clampf(speed+shove.dot(heading),-MAX_REVERSE,top_speed()*1.25)
 contact_drift=(contact_drift+shove.slide(heading)).limit_length(230.)
 velocity+=shove
 last_speed=speed;last_heading=rotation
 other.velocity-=normal*dv.y
 other.drive_speed=clampf(other.velocity.dot(Vector2.from_angle(other.rotation-PI*.5)),0.,PURSUIT_SPEED)
 var heft:=clampf(dv.x/240.,0.,1.)
 impact_normal=normal;impact_power=lerpf(3.,16.,heft);impact_lock=maxf(impact_lock,.26)
 hp=maxf(0.,hp-clampf(closing*.045,4.,27.))
 game.sound.play_sfx("collision",position);game.impact(position-normal*ride_dimensions.x*.35);chassis.queue_redraw()
 if hp<=0.:_destroy()
