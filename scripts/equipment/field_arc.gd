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
var last_context:=""
var press_origin:=Vector2.ZERO
var aimed:=Vector2.ZERO
var press_usec:=0
var continued:=false
var aim_inside:=true
const CLASSIC_HOLD_USEC:=180000
const ARC_DEGREES=[-177.,-140.,-103.,-66.]
const SUPPRESS=-99999
func setup(owner_hud)->void:
 hud=owner_hud;game=hud.game;mouse_filter=Control.MOUSE_FILTER_IGNORE
 visibility_changed.connect(func():
  if not is_visible_in_tree():cancel();wardrobe=false)
func cancel()->void:
 for key in decisions:swallowed[key]=true
 decisions.clear();aiming_id=-99;aimed=Vector2.ZERO;continued=false;aim_inside=true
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
 centers.mode=Vector2(hud.width-66,hud.height-shoulder-r-maxf(73.,pill))
 centers.classic=Vector2(centers.mode)-Vector2(_pill("mode").size.x+8.,0.)
 centers.kit=hud.quick_slots[2].position+hud.quick_slots[2].size*.5
 var pane_size:=Vector2(maxf(264.,215./factor),maxf(186.,152./factor))
 box=Rect2(Vector2(centers.kit)-Vector2(pane_size.x*.5,pane_size.y+32.),pane_size)
 queue_redraw()
func _pill(key:String)->Rect2:
 if key=="kit":return Rect2(hud.quick_slots[2].position,hud.quick_slots[2].size)
 var sz:=Vector2(maxf(115.,90./hud.scale.x),maxf(41.,40./hud.scale.y))
 return Rect2(centers[key]-sz*.5,sz)
func _row(i:int)->Rect2:
 return Rect2(box.position+Vector2(9,34.+i*(box.size.y-44.)/3.),Vector2(box.size.x-18.,(box.size.y-44.)/3.-3.))
func hit(p:Vector2)->String:
 if centers.is_empty():return ""
 if wardrobe and box.has_point(p):
  for i in 3:
   if _row(i).has_point(p):return ["coat","hat","item"][i]
  return "kit"
 for key:String in ["mode","kit"]:
  if _pill(key).has_point(p):return key
 if game.equipment.combat and _pill("classic").has_point(p):return "classic"
 if p.distance_to(centers.primary)<=r:return "primary"
 if game.equipment.combat:
  for i in 4:
   if p.distance_to(centers["s%d"%i])<=small:return "s%d"%i
 return ""
func classic_trigger(consume:=false)->bool:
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
  var offset:=local-press_origin
  aim_inside=offset.length()<=shoulder*1.65
  if offset.length()>7. and aim_inside:
   aimed=offset.normalized();game.arc_aim=aimed
  else:
   aimed=Vector2.ZERO;game.arc_aim=Vector2.ZERO
  queue_redraw();return true
 if e.pressed:
  swallowed.erase(id)
  var key:=hit(local)
  if key.is_empty():
   return false
  decisions[id]={"key":key,"rev":game.equipment.revision,"plane":game.mode,"target":hud._capture_context(hud.interact) if key=="primary" and not game.equipment.combat else {},"caption":hud.interact.text,"usable":hud.interact.visible}
  if key=="primary" and game.equipment.combat:
   if aiming_id!=-99:decisions[id].key="noop"
   else:
    aiming_id=id;press_origin=local;aimed=Vector2.ZERO
    press_usec=Time.get_ticks_usec();continued=false;aim_inside=true
    game.controls.mouse_active=false
  return true
 if swallowed.erase(id):return true
 if not decisions.has(id):return false
 var entry:Dictionary=decisions[id];decisions.erase(id)
 var action:String=entry.key
 var attacking:=aiming_id==id
 if attacking:aiming_id=-99
 if e.canceled or entry.rev!=game.equipment.revision or entry.plane!=game.mode or (not attacking and hit(local)!=action) or (attacking and local.distance_to(press_origin)>shoulder*1.65):
  if attacking:game.arc_aim=Vector2.ZERO;aimed=Vector2.ZERO;continued=false
  queue_redraw();return true
 if action=="primary":
  if attacking:
   if aimed.length_squared()>.01:game.player.aim=aimed
   game.arc_aim=Vector2.ZERO;game.arc_shot=not continued;continued=false
   game.controls.mouse_active=false
   aimed=Vector2.ZERO
  elif not game.equipment.combat and entry.usable and hud.interact.visible and entry.caption==hud.interact.text:
   hud._run_context(hud.interact,entry.target)
 elif action=="mode":
  wardrobe=false;game.change_kit("mode")
 elif action=="classic":
  wardrobe=false;game.change_kit("classic")
 elif action=="kit":cancel();wardrobe=not wardrobe
 elif action in ["coat","hat","item"]:game.change_kit(action)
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
 var gold:=Color("e2be78");var dim:=Color("68858a");var ice:=Color("b8e4de")
 var mode:bool=game.equipment.combat
 var mid:Vector2=centers.primary
 if mode:
  draw_arc(mid,shoulder,deg_to_rad(ARC_DEGREES[0]),deg_to_rad(ARC_DEGREES[-1]),40,Color("74888b92"),2.,true)
  for i in 4:
   var p:Vector2=centers["s%d"%i]
   var edge:=gold if not game.equipment.classic_selected and i==game.equipment.active_slot else dim
   draw_circle(p,small,Color("162226ef"),true,-1,true);draw_arc(p,small-1,0,TAU,48,edge,2.,true)
   var rect:=Rect2(p-Vector2.ONE*small*.65,Vector2.ONE*small*1.3)
   game.equipment.icon(self,rect,game.equipment.quick[i])
   _font(str(i+1),p+Vector2(-small,small-3),2.*small,10,gold)
 draw_circle(mid,r,Color("25353cec"),true,-1,true)
 var edge:=gold if mode else ice if hud.interact.visible else dim
 draw_arc(mid,r-1,0,TAU,64,edge,3.,true);draw_arc(mid,r-6,PI*.95,PI*1.85,30,Color(edge,.5),1.,true)
 if mode:
  game.equipment.icon(self,Rect2(mid-Vector2(r*.56,r*.56),Vector2(r*1.12,r*.92)),-1 if game.equipment.classic_selected else game.equipment.item)
  _font("ОГОНЬ" if game.equipment.classic_selected else "АТАКА",mid+Vector2(-r,r*.61),r*2,12,gold)
 else:
  var label:String=hud.interact.text.trim_prefix("E · ") if hud.interact.visible else "ДЕЙСТВИЕ"
  var u:=Vector2(mid.x,mid.y-7)
  draw_arc(u,10,-PI*.85,PI*.7,22,edge,2.,true)
  draw_polyline(PackedVector2Array([u+Vector2(4,8),u+Vector2(1,13),u+Vector2(-2,10)]),edge,2.,true)
  _font(label.left(12),mid+Vector2(-r,r*.53),r*2,10,edge)
 if aiming_id!=-99 and aimed!=Vector2.ZERO:draw_line(mid+aimed*(r+3),mid+aimed*(r+15),gold,3,true)
 var controls:Array[String]=["mode","kit"]
 if mode:controls.append("classic")
 for key:String in controls:
  var rect:=_pill(key);_panel(rect,Color("18282dec"),gold if key=="mode" or (key=="classic" and game.equipment.classic_selected) else dim)
  if key=="mode":_font("УБРАТЬ" if mode else "ДОСТАТЬ",rect.position+Vector2(0,rect.size.y*.61),rect.size.x,13,gold)
  elif key=="classic":_font("ПОЛЕНОМЁТ",rect.position+Vector2(0,rect.size.y*.61),rect.size.x,13,gold if game.equipment.classic_selected else ice)
  else:
   var part:Array=game.equipment.PARTS[game.equipment.SHELL[game.equipment.coat]]
   draw_texture_rect_region(game.equipment.ATLAS,Rect2(rect.position+Vector2(7,6),Vector2(49,39)),Rect2(part[0]))
   _font("ГАРДЕРОБ",rect.position+Vector2(55,23),rect.size.x-61,13,ice)
   _font(game.equipment.COATS[game.equipment.coat],rect.position+Vector2(54,39),rect.size.x-60,10,dim)
 if wardrobe:
  _panel(box,Color("17252af8"),gold)
  _font("ПОЛЕВОЙ ГАРДЕРОБ",box.position+Vector2(0,24),box.size.x,15,gold)
  var rows:Array=["Костюм: "+game.equipment.COATS[game.equipment.coat],"Шапка: "+game.equipment.HATS[game.equipment.hat],"Доп. оружие: "+game.equipment.ITEMS[game.equipment.item]]
  for i in 3:
   var rect:=_row(i);_panel(rect,Color("283d40"),dim);_font(rows[i]+"  ›",rect.position+Vector2(0,rect.size.y*.65),rect.size.x,14,ice)
func refresh_context()->void:
 var ctx:String=str(hud.interact.visible)+hud.interact.text
 if ctx!=last_context:last_context=ctx;queue_redraw()
