extends Control
## Separate cockpit touch targets. Each finger owns its control until release;
## the steering finger can roll across both arrows without releasing the gas.
const MAIN=Color("efe5ce")
const WARM=Color("e8bc78")
const SUB=Color("a8b7b1")
const DARK=Color("162023f4")
const PANEL_WIDTH:=400.
const FONT:Font=preload("res://assets/ui/front_menu/menu-bold.ttf")
const FACE={"left":"‹","right":"›","gas":"ГАЗ","brake":"ТОРМОЗ","toggle":"Выйти","pause":"Ⅱ","map":"Карта"}
var car
var regions:Dictionary={}
var touches:Dictionary={}
var steering_touches:Dictionary={}
var pointer:=""
var prompt:=false
var cockpit:=false
var design_size:=Vector2.ZERO
var note:=""
var note_clock:=0.0
var frame_speed:=-99
var frame_health:=-99
var frame_keys:={}
var held:={}
var frame_gear:=""
var job_caption:=""
var job_clock:=0.
var shell=StyleBoxFlat.new()
var key_idle=StyleBoxFlat.new()
var key_live=StyleBoxFlat.new()

func setup(owner)->void:
 car=owner
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 z_index=20
 _skin(shell,DARK,Color("3f6169"),13)
 _skin(key_idle,Color(.044,.075,.09,.92),Color("567379"),12)
 _skin(key_live,Color(.14,.23,.22,.97),WARM,12)
 hide()

func _skin(s:StyleBoxFlat,fill:Color,edge:Color,radius:int)->void:
 s.bg_color=fill;s.border_color=edge;s.set_border_width_all(1);s.set_corner_radius_all(radius)
 s.shadow_color=Color(0,0,0,.39);s.shadow_size=4;s.shadow_offset=Vector2(0,3)

func _process(dt:float)->void:
 if not is_instance_valid(car):queue_free();return
 var area:=get_viewport_rect()
 if OS.has_feature("android"):
  var safe:=area.intersection(get_viewport().get_screen_transform().affine_inverse()*Rect2(DisplayServer.get_display_safe_area()))
  if safe.has_area():area=safe
 var win:=area.size
 var factor:=minf(win.x/960.,win.y/540.)
 var desired:=win/maxf(.25,factor)
 if not desired.is_equal_approx(design_size) or not position.is_equal_approx(area.position):
  position=area.position
  scale=Vector2.ONE*factor;size=desired;design_size=desired;_layout();queue_redraw()
 var was_on:=visible
 var was_cockpit:=cockpit
 cockpit=car.driving and car.game.mode=="playing"
 prompt=not cockpit and car.can_board()
 visible=cockpit or prompt
 if not visible:
  if was_on:clear_holds()
  return
 job_clock-=dt
 if cockpit and (job_clock<=0. or not was_cockpit):
  job_clock=.15
  var next_job:String=car.game.work_board.navigation_caption(car.position)
  if next_job!=job_caption:job_caption=next_job;queue_redraw()
 elif not cockpit:job_caption=""
 note_clock=maxf(0.,note_clock-dt)
 if note_clock<=0. and not note.is_empty():note="";queue_redraw()
 var kmh:=roundi(absf(car.speed*car.DASH_KMH))
 var health:=ceili(car.hp)
 var gear:="R" if car.speed<-.5 else "D" if car.speed>.5 else "P"
 if not was_on or cockpit!=was_cockpit or kmh!=frame_speed or health!=frame_health or held!=frame_keys or gear!=frame_gear:
  frame_speed=kmh;frame_health=health;frame_keys=held.duplicate();frame_gear=gear;queue_redraw()

func _layout()->void:
 var w:=design_size.x;var h:=design_size.y
 regions={
  "left":Rect2(24.,h-129.,74.,66.),"right":Rect2(109.,h-129.,74.,66.),
  "brake":Rect2(w-222.,h-129.,102.,66.),"gas":Rect2(w-108.,h-129.,84.,66.),
  "toggle":Rect2(w*.5-77.,h-180.,154.,44.),"board":Rect2(w*.5-142.,h-180.,284.,48.),
  "pause":Rect2(w-69.,14.,52.,46.),"map":Rect2(w-133.,14.,57.,46.)
 }

func clear_holds()->void:
 touches.clear();steering_touches.clear();held.clear();pointer="";queue_redraw()

func message(line:String)->void:
 note=line;note_clock=1.6;queue_redraw()

func consume(event:InputEvent)->bool:
 if not visible:return false
 if event is InputEventScreenTouch:
  var id:int=event.index
  if not event.pressed or event.canceled:
   if not touches.has(id):return false
   var key:String=touches[id];touches.erase(id);steering_touches.erase(id);_sync_holds()
   if not event.canceled and _at(event.position)==key:_click(key)
   return true
  var key:=_at(event.position)
  if key.is_empty():return false
  touches[id]=key
  if key in ["left","right"]:steering_touches[id]=true
  _sync_holds();return true
 if event is InputEventScreenDrag:
  if not touches.has(event.index):return false
  if steering_touches.has(event.index):
   var key:=_steering_at(event.position)
   if touches[event.index]!=key:
    touches[event.index]=key;_sync_holds()
  return true
 if event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT:
  if event.pressed:
   pointer=_at(event.position)
   _sync_holds()
   return not pointer.is_empty()
  if pointer.is_empty():return false
  var old:=pointer;pointer="";_sync_holds()
  if _at(event.position)==old:_click(old)
  return true
 return false

func _at(p:Vector2)->String:
 var q:Vector2=get_global_transform_with_canvas().affine_inverse()*p
 var keys:=["left","right","brake","gas","toggle","pause","map"] if cockpit else ["board"] if prompt else []
 for key:String in keys:
  if regions[key].has_point(q):return key
 return ""

func _steering_at(p:Vector2)->String:
 var q:Vector2=get_global_transform_with_canvas().affine_inverse()*p
 var left:Rect2=regions.left
 var right:Rect2=regions.right
 if not left.merge(right).grow(18.).has_point(q):return ""
 var centre:float=(left.end.x+right.position.x)*.5
 if absf(q.x-centre)<4.:return ""
 return "left" if q.x<centre else "right"

func _click(key:String)->void:
 match key:
  "toggle","board":car.toggle()
  "pause":
   clear_holds();car.game.show_screen("paused")
  "map":
   clear_holds();car.game.view.toggle_map()
func _sync_holds()->void:
 held.clear()
 for key in touches.values():
  if not key.is_empty():held[key]=true
 if not pointer.is_empty():held[pointer]=true
 queue_redraw()

func _key(k:Key)->bool:
 return Input.is_physical_key_pressed(k) or Input.is_key_pressed(k)
func axes()->Vector3:
 var gas:=held.has("gas") or _key(KEY_W) or _key(KEY_UP) or _key(KEY_SPACE)
 var brake:=held.has("brake") or _key(KEY_S) or _key(KEY_DOWN) or _key(KEY_SPACE)
 var left:=held.has("left") or _key(KEY_A) or _key(KEY_LEFT)
 var right:=held.has("right") or _key(KEY_D) or _key(KEY_RIGHT)
 return Vector3(float(gas),float(brake),float(right)-float(left))

func _draw()->void:
 if regions.is_empty():return
 if not cockpit:
  if prompt:
   var box:Rect2=regions.board
   draw_style_box(key_live if held.has("board") else shell,box)
   var caption:String=car.board_caption() if car.has_method("board_caption") else "СЕСТЬ В CYBERTRUCK  ·  E"
   if OS.has_feature("mobile"):caption=caption.trim_suffix("  ·  E")
   _text(caption,box.get_center()+Vector2(0.,6.),17,MAIN,true)
  return
 var centre:=design_size.x*.5
 if not job_caption.is_empty():
  var caption_size:=clampf(FONT.get_string_size(job_caption,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+32.,250.,design_size.x-270.)
  var plaque:=Rect2(centre-caption_size*.5,12.,caption_size,42.)
  draw_style_box(shell,plaque)
  draw_string(FONT,plaque.position+Vector2(12.,27.),job_caption,HORIZONTAL_ALIGNMENT_LEFT,plaque.size.x-24.,18,WARM)
 var deck:=Rect2(centre-PANEL_WIDTH*.5,design_size.y-128.,PANEL_WIDTH,101.)
 draw_style_box(shell,deck)
 var title:=deck.position+Vector2(17.,22.)
 _text(car.ride_name() if car.has_method("ride_name") else "CYBERTRUCK",title,13,MAIN)
 var point:=deck.position+Vector2(155.,74.)
 _text("%03d"%maxi(0,frame_speed),point,46,MAIN)
 _text("км/ч",point+Vector2(98.,-2.),14,SUB)
 _text(frame_gear,deck.position+Vector2(129.,76.),15,WARM)
 var strip:=Rect2(deck.end.x-117.,deck.position.y+57.,98.,5.)
 var color:=Color("ec8861") if frame_health<28 else Color("8bddb3")
 draw_rect(strip,Color("243d48"))
 draw_rect(Rect2(strip.position,Vector2(strip.size.x*clampf(float(frame_health)/100.,0.,1.),strip.size.y)),color)
 _text("КУЗОВ  %d%%"%maxi(0,frame_health),strip.position-Vector2(0.,10.),13,color)
 var traced:=clampf(float(frame_speed)/maxf(1.,car.top_speed()*car.DASH_KMH),0.,1.)
 for i in 23:
  var x:=deck.position.x+17.+float(i)*16.4
  var y:=deck.end.y-11.
  draw_line(Vector2(x,y),Vector2(x+10.6,y),WARM.lerp(Color("ee7055"),float(i)/22.) if float(i)/22.<=traced else Color("34505a"),2.5,true)
 for key:String in FACE:
  var r:Rect2=regions[key]
  draw_style_box(key_live if held.has(key) else key_idle,r)
  var font_size:=38 if key in ["left","right"] else 17 if key in ["gas","brake"] else 15
  var caption:String=FACE[key]
  if key=="brake" and held.has("gas"):caption="ЗАНОС"
  if key=="toggle" and not OS.has_feature("mobile"):caption+="  ·  E"
  _text(caption,r.get_center()+Vector2(0.,font_size*.29),font_size,MAIN,true)
 if not note.is_empty():_text(note,Vector2(centre,design_size.y-187.),15,WARM,true)

func _text(text:String,at:Vector2,px:int,color:Color,center:=false)->void:
 var x:=at.x-FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5 if center else at.x
 draw_string(FONT,Vector2(x,at.y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
