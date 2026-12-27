extends Control
## Relics commit when a held pointer releases; the classic primary also fires on a deliberate hold.
## During a mode/item change all owned fingers must lift; none can become an attack.
var hud
var game
var aiming_id:=-99
var decisions:Dictionary={}
var swallowed:Dictionary={}
var centers:Dictionary={}
var r:=39.
var small:=27.
var shoulder:=106.
var box:=Rect2()
var wardrobe:=false
var last_context:Array=[]
var press_origin:=Vector2.ZERO
var aimed:=Vector2.ZERO
var press_usec:=0
var continued:=false
var aim_inside:=true
var fps_touch_room:WeakRef
const CLASSIC_HOLD_USEC:=180000
const ARC_DEGREES=[-177.,-140.,-103.,-66.]
const SUPPRESS=-99999
func setup(owner_hud)->void:
 hud=owner_hud;game=hud.game;mouse_filter=Control.MOUSE_FILTER_IGNORE
 set_physics_process(false);set_process_input(false)
 visibility_changed.connect(func():
  if not is_visible_in_tree():cancel();wardrobe=false)
func cancel()->void:
 for key in decisions:swallowed[key]=true
 decisions.clear();aiming_id=-99;aimed=Vector2.ZERO;continued=false;aim_inside=true
 fps_touch_room=null;set_physics_process(false);set_process_input(false)
 if game:game.arc_aim=Vector2.ZERO;game.arc_shot=false
 queue_redraw()
func update_layout()->void:
 size=hud.size
 var factor:=maxf(.1,hud.scale.x)
 small=maxf(27.,24./factor);r=maxf(38.,32./factor)
 shoulder=maxf(106.,(2.*small+4.)/(2.*sin(deg_to_rad(37.)*.5)))
 var anchor:=Vector2(hud.width-maxf(86.,r+shoulder*.407+small+8.),hud.height-maxf(69.,r+10.))
 centers={"primary":anchor}
 for i in 4:centers["s%d"%i]=anchor+Vector2.from_angle(deg_to_rad(ARC_DEGREES[i]))*shoulder
 var pill:=maxf(48.,41./factor)
 centers.mode=Vector2(hud.width-37,hud.height-maxf(69.,r+10.)-shoulder-small-39.)
 centers.context=Vector2(centers.mode)-Vector2(57.,0.)
 centers.classic=centers.context
 centers.kit=hud.quick_slots[2].position+hud.quick_slots[2].size*.5
 var pane_size:=Vector2(maxf(264.,215./factor),maxf(186.,152./factor))
 box=Rect2(Vector2(centers.kit)-Vector2(pane_size.x*.5,pane_size.y+32.),pane_size)
 queue_redraw()
func _pill(key:String)->Rect2:
 if key=="kit":return Rect2(hud.quick_slots[2].position,hud.quick_slots[2].size)
 var sz:=Vector2(maxf(48.,40./hud.scale.x),maxf(44.,40./hud.scale.y))
 return Rect2(centers[key]-sz*.5,sz)
func _row(i:int)->Rect2:
 return Rect2(box.position+Vector2(9,34.+i*(box.size.y-44.)/3.),Vector2(box.size.x-18.,(box.size.y-44.)/3.-3.))
func hit(p:Vector2)->String:
 if centers.is_empty():return ""
 if wardrobe and box.has_point(p):
  for i in 3:
   if _row(i).has_point(p):return ["coat","hat","inventory"][i]
  return "kit"
 for key:String in ["mode","kit"]:
  if _pill(key).has_point(p):return key
 if game.equipment.combat and _pill("context").has_point(p):return "context"
 if p.distance_to(centers.primary)<=r:return "primary"
 if game.equipment.combat:
  for i in 4:
   if p.distance_to(centers["s%d"%i])<=small:return "s%d"%i
 return ""
func _combat_supported()->bool:
 var room=game.shared_3d_field_room()
 if not is_instance_valid(room):return true
 if room.has_method("field_combat_available"):return room.field_combat_available()
 return game.equipment.uses_classic()
# For FPS touch, the original finger owns the gesture until release/cancel,
# including over other controls. It turns the camera and retries the ordinary
# scene fire call; that call owns the weapon cooldown and its effects.
func _fps_touch_valid()->bool:
 if fps_touch_room==null or not decisions.has(aiming_id) or not is_visible_in_tree() or not game.equipment.combat:return false
 var state:Dictionary=decisions[aiming_id]
 var room=fps_touch_room.get_ref()
 return is_instance_valid(room) and room==game.shared_3d_field_room() and state.plane==game.mode and state.rev==game.equipment.revision and _combat_supported()

func _stop_fps_touch(suppress_release:bool)->void:
 if suppress_release:
  swallowed[aiming_id]=true
  decisions.erase(aiming_id)
 aiming_id=-99;fps_touch_room=null
 set_physics_process(false);set_process_input(false)
 queue_redraw()

func _physics_process(_dt:float)->void:
 if not _fps_touch_valid():
  _stop_fps_touch(true)
  return
 fps_touch_room.get_ref().field_combat_press()

func _input(e:InputEvent)->void:
 # Own the release before a modal or sibling HUD control can consume it.
 if fps_touch_room==null or not (e is InputEventScreenDrag or e is InputEventScreenTouch):return
 if e.index==aiming_id and (e is InputEventScreenDrag or not e.pressed or e.canceled):
  route(e)
  get_viewport().set_input_as_handled()

func classic_trigger(consume:=false)->bool:
 if fps_touch_room!=null:return false
 if not game.equipment.uses_classic() or not is_visible_in_tree() or not aim_inside or not decisions.has(aiming_id):return false
 var state:Dictionary=decisions[aiming_id]
 if state.plane!=game.mode or state.rev!=game.equipment.revision:return false
 if aimed==Vector2.ZERO and Time.get_ticks_usec()-press_usec<CLASSIC_HOLD_USEC:return false
 if consume:continued=true
 return true
func route(e:InputEvent)->bool:
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode==KEY_TAB:game.change_kit("mode");wardrobe=false;return true
  if e.keycode==KEY_V:cancel();wardrobe=not wardrobe;queue_redraw();return true
  if e.keycode==KEY_ESCAPE and wardrobe:cancel();wardrobe=false;return true
 if not (e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventMouseButton or e is InputEventMouseMotion):return false
 var mouse:=e is InputEventMouseButton or e is InputEventMouseMotion
 if mouse and e.device==InputEvent.DEVICE_ID_EMULATION:return false
 if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return false
 var id:int=-1 if mouse else e.index
 var local:Vector2=get_global_transform().affine_inverse()*e.position
 if e is InputEventScreenDrag or e is InputEventMouseMotion:
  if swallowed.has(id):return true
  if id!=aiming_id:return decisions.has(id)
  if fps_touch_room!=null:
   if not _fps_touch_valid():_stop_fps_touch(true)
   else:fps_touch_room.get_ref().field_look(e.relative)
   return true
  var offset:=local-press_origin
  aim_inside=offset.length()<=shoulder*1.65
  if offset.length()>7. and aim_inside:
   aimed=offset.normalized();game.arc_aim=aimed
  else:
   aimed=Vector2.ZERO;game.arc_aim=Vector2.ZERO
  queue_redraw();return true
 if e.pressed and not e.canceled:
  swallowed.erase(id)
  var key:=hit(local)
  if key.is_empty():
   return false
  decisions[id]={"key":key,"rev":game.equipment.revision,"plane":game.mode,"target":hud._capture_context(hud.interact) if (key=="primary" and not game.equipment.combat) or key=="context" else {},"caption":hud.interact.text,"usable":hud.interact.visible}
  if key=="primary" and game.equipment.combat:
   if aiming_id!=-99:decisions[id].key="noop"
   else:
    aiming_id=id;press_origin=local;aimed=Vector2.ZERO
    press_usec=Time.get_ticks_usec();continued=false;aim_inside=true
    game.controls.mouse_active=false
    var room=game.shared_3d_field_room() if not mouse else null
    if is_instance_valid(room) and room.has_method("field_look") and room.has_method("field_combat_press"):
     if _combat_supported():
      fps_touch_room=weakref(room)
      set_process_input(true);set_physics_process(true)
      queue_redraw()
      room.field_combat_press()
     else:
      decisions[id].key="noop";aiming_id=-99
  return true
 if swallowed.erase(id):return true
 if not decisions.has(id):return false
 var entry:Dictionary=decisions[id];decisions.erase(id)
 var action:String=entry.key
 var attacking:=aiming_id==id
 if attacking and fps_touch_room!=null:
  # Unlike the 2D thumbstick, an FPS drag has no release-shot or drag radius.
  _stop_fps_touch(false)
  return true
 if attacking:aiming_id=-99
 if e.canceled or entry.rev!=game.equipment.revision or entry.plane!=game.mode or (not attacking and hit(local)!=action) or (attacking and local.distance_to(press_origin)>shoulder*1.65):
  if attacking:game.arc_aim=Vector2.ZERO;aimed=Vector2.ZERO;continued=false
  queue_redraw();return true
 if action=="primary":
  if attacking:
   if aimed.length_squared()>.01:game.player.aim=aimed
   var shared=game.shared_3d_field_room()
   game.arc_aim=Vector2.ZERO
   if is_instance_valid(shared) and shared.has_method("field_combat_press"):shared.field_combat_press();game.arc_shot=false
   else:game.arc_shot=not continued
   continued=false
   game.controls.mouse_active=false
   aimed=Vector2.ZERO
  elif not game.equipment.combat and entry.usable and hud.interact.visible and entry.caption==hud.interact.text:
   hud._run_context(hud.interact,entry.target)
 elif action=="mode":
  wardrobe=false;game.change_kit("mode")
 elif action=="context":
  if entry.usable and hud.interact.visible and entry.caption==hud.interact.text:hud._run_context(hud.interact,entry.target)
 elif action=="kit":cancel();wardrobe=not wardrobe
 elif action=="inventory":wardrobe=false;game.field_menu(hud.view.weapon_inventory)
 elif action in ["coat","hat"]:game.change_kit(action)
 elif action in ["s0","s1","s2","s3"]:
  var index:=int(action.substr(1))
  game.change_kit("select");game.equipment.select_quick(index)
  if is_instance_valid(game.player):game.player._sync_kit()
 queue_redraw();return true
func _font(s:String,at:Vector2,w:float,pt:int,color:Color)->void:
 draw_string(ThemeDB.fallback_font,at,s,HORIZONTAL_ALIGNMENT_CENTER,w,pt,color)
func _panel(rect:Rect2,bg:Color,edge:Color)->void:
 var style:=StyleBoxFlat.new();style.bg_color=bg;style.border_color=edge
 style.set_border_width_all(1);style.set_corner_radius_all(7)
 draw_style_box(style,rect)
func _draw()->void:
 if not game or centers.is_empty():return
 var gold:=Color("eec27c");var dim:=Color("7d9996");var ice:=Color("99e7d5")
 var mode:bool=game.equipment.combat
 var mid:Vector2=centers.primary
 if mode:
  draw_arc(mid,shoulder,deg_to_rad(ARC_DEGREES[0]),deg_to_rad(ARC_DEGREES[-1]),40,Color("74888b92"),2.,true)
  for i in 4:
   var p:Vector2=centers["s%d"%i]
   var edge:=gold if i==game.equipment.active_slot else dim
   draw_circle(p,small,Color("122526d9"),true,-1,true);draw_arc(p,small-1,0,TAU,48,edge,2.,true)
   var rect:=Rect2(p-Vector2.ONE*small*.65,Vector2.ONE*small*1.3)
   game.equipment.icon(self,rect,game.equipment.quick[i])
   _font(str(i+1),p+Vector2(-small,small-3),2.*small,10,gold)
 draw_circle(mid,r,Color("384037ed") if fps_touch_room!=null else Color("142b2ddd"),true,-1,true)
 var edge:=gold if mode else ice if hud.interact.visible else dim
 draw_arc(mid,r-1,0,TAU,64,edge,3.,true);draw_arc(mid,r-6,PI*.95,PI*1.85,30,Color(edge,.5),1.,true)
 if mode:
  game.equipment.icon(self,Rect2(mid-Vector2(r*.56,r*.56),Vector2(r*1.12,r*.92)),-1 if game.equipment.classic_selected else game.equipment.item)
  _font(("ОГОНЬ" if game.equipment.classic_selected else "АТАКА") if _combat_supported() else "НЕДОСТ.",mid+Vector2(-r,r*.61),r*2,12,gold if _combat_supported() else dim)
 else:
  var label:String=hud.interact.text.trim_prefix("E · ") if hud.interact.visible else "ДЕЙСТВИЕ"
  var u:=Vector2(mid.x,mid.y-7)
  draw_arc(u,10,-PI*.85,PI*.7,22,edge,2.,true)
  draw_polyline(PackedVector2Array([u+Vector2(4,8),u+Vector2(1,13),u+Vector2(-2,10)]),edge,2.,true)
  _font(label.left(12),mid+Vector2(-r,r*.53),r*2,10,edge)
 if aiming_id!=-99 and aimed!=Vector2.ZERO:draw_line(mid+aimed*(r+3),mid+aimed*(r+15),gold,3,true)
 var controls:Array[String]=["mode","kit"]
 if mode:controls.append("context")
 for key:String in controls:
  var rect:=_pill(key);var p:=rect.get_center()
  var tone:=ice if key!="classic" or game.equipment.classic_selected else dim
  draw_circle(p,19.,Color("112324db"),true,-1,true);draw_arc(p,18.,0,TAU,40,Color(tone,.60),1.,true)
  if key=="kit":
   var poly:=PackedVector2Array([Vector2(-6,-8),Vector2(-3,-9),Vector2(-1,-6),Vector2(2,-6),Vector2(5,-9),Vector2(8,-7),Vector2(11,-2),Vector2(7,1),Vector2(5,-1),Vector2(5,9),Vector2(-5,9),Vector2(-5,-1),Vector2(-7,1),Vector2(-11,-2),Vector2(-6,-8)])
   for i in poly.size():poly[i]+=p
   draw_polyline(poly,tone,1.6,true)
  elif key=="context":
   draw_arc(p-Vector2(0,3),8,-PI*.85,PI*.7,22,tone,2.,true)
   draw_polyline(PackedVector2Array([p+Vector2(4,4),p+Vector2(1,9),p+Vector2(-2,6)]),tone,2.,true)
   _font("ДЕЙСТВИЕ" if hud.interact.visible else "—",p+Vector2(-32,31),64,9,tone)
   if hud.interact.visible:
    var verb:String=hud.interact.text.trim_prefix("E · ")
    var text_span:float=clampf(float(verb.length())*6.+22.,88.,190.)
    var prompt:=Rect2(Vector2(p.x-text_span+24.,p.y-48.),Vector2(text_span,20.))
    _panel(prompt,Color("112324db"),Color(ice,.35))
    _font(verb,prompt.position+Vector2(0,14),prompt.size.x,11,ice)

  else:
   _font("МИР" if mode else "В БОЙ",p+Vector2(-28.,31.),56,9,tone)
   var s:=1. if mode else -1.
   for off in [-4.,4.]:
    draw_polyline(PackedVector2Array([p+Vector2(-7,-3*s+off),p+Vector2(0,3*s+off),p+Vector2(7,-3*s+off)]),tone,2.,true)
 if wardrobe:
  _panel(box,Color("17252af8"),gold)
  _font("ПОЛЕВОЙ ГАРДЕРОБ",box.position+Vector2(0,24),box.size.x,15,gold)
  var rows:Array=["Костюм: "+game.equipment.COATS[game.equipment.coat],"Шапка: "+game.equipment.HATS[game.equipment.hat],"Оружие · инвентарь"]
  for i in 3:
   var rect:=_row(i);_panel(rect,Color("283d40"),dim);_font(rows[i]+"  ›",rect.position+Vector2(0,rect.size.y*.65),rect.size.x,14,ice)
func refresh_context()->void:
 # Layout only changes with the viewport. The remaining draw commands
 # depend on current equipment and interactions, not on frame time.
 var eq=game.equipment
 var ctx:Array=[hud.interact.visible,hud.interact.text,eq.combat,eq.active_slot,eq.classic_selected,eq.item,eq.quick.duplicate(),eq.coat,eq.hat,_combat_supported() if eq.combat else false,fps_touch_room!=null,wardrobe]
 if ctx!=last_context:last_context=ctx;queue_redraw()
