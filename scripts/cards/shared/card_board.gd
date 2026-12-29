extends Control
## Universal real rules-driven surface. Card movement uses physical IDs,
## while hidden cards are represented by per-zone opaque slots. Never expose
## the underlying state or certificate to a Control or AI view.
const Face=preload("res://scripts/cards/shared/card_face.gd")
signal action_requested(action:Dictionary)
signal selection_changed(zone:String,card:int)
var observation:Dictionary={}
var cards:Dictionary={}
var placeholders:Dictionary={}
var zone_rects:Dictionary={}
var selected_zone:=""
var selected_card:=-2
var _last_key:=""
var _last_input:=0
var _layout_pending:=false
var _motions:Dictionary={}
var _new_deal:=false
var _layout_epoch:=0
func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_STOP
 custom_minimum_size=Vector2(260,200)
func show_view(value:Dictionary,deal:=false)->void:
 observation=value.duplicate(true);_new_deal=deal
 selected_zone="";selected_card=-2
 _layout()
func _notification(what:int)->void:
 if what==NOTIFICATION_RESIZED and is_inside_tree() and not _layout_pending:
  _layout_pending=true;_relayout.call_deferred()
func _relayout()->void:
 _layout_pending=false
 if not observation.is_empty():_layout()
func _visible_zones()->Array:
 var out:Array=[]
 for z in observation.get("zones",[]):
  if z is Dictionary and (z.get("id") is String or z.get("id") is StringName):out.append(z)
 return out
func _is_table(z:Dictionary)->bool:return z.get("layout","")=="fan" and not z.has("seat")
func _is_grid(z:Dictionary)->bool:return z.get("layout","")=="grid"
func _geometry(zones:Array)->Dictionary:
 var result:Dictionary={}
 var seats:Array=[];var grid:Array=[];var fan:Array=[];var trays:Array=[];var middle:Array=[]
 for z:Dictionary in zones:
  if z.has("seat"):seats.append(z)
  elif _is_grid(z):grid.append(z)
  elif _is_table(z):fan.append(z)
  elif not seats.is_empty() and z.get("layout")=="row":middle.append(z)
  else:trays.append(z)
 var margin:=8.;var available:=maxf(100.,size.x-2.*margin)
 if not seats.is_empty():
  # Seat 0 is human, seats rotate left/right/top. A row is horizontal,
  # retaining human card information while all opponent cards are backs.
  var me:=int(observation.get("seat",0));var n:=seats.size()
  var w:=minf(57.,minf(available/12.,size.y/(7.0 if n==4 else 5.3)))
  var h:=w*1.40
  for z:Dictionary in seats:
   var rel:=posmod(int(z.seat)-me,n)
   var center:=Vector2(size.x*.5,size.y-h*.56-18.) if rel==0 else Vector2(size.x*.5,h*.55+16.)
   if n==3 and rel>0:center=Vector2(size.x*(.27 if rel==1 else .73),h*.55+16.)
   elif n==4 and rel in [1,3]:center=Vector2(size.x*(.24 if rel==1 else .76),h*1.65+22.)
   elif n>=5 and rel>0:center=Vector2(margin+available*(float(rel)-.5)/float(n-1),h*.55+16.+(h*.32 if rel%2==0 else 0.))
   var span:=available*.92 if rel==0 else available/float(n-1)*.92 if n>=5 else available*.40
   result[String(z.id)]={"rect":Rect2(Vector2(center.x-span*.5,center.y-h*.5),Vector2(span,h)),"card":Vector2(w,h),"horizontal":true,"stack":false}
  var rest:=trays+middle
  for i in rest.size():
   var z:Dictionary=rest[i];var span:=available/maxi(1,rest.size())
   result[String(z.id)]={"rect":Rect2(Vector2(margin+i*span,size.y*.50-h*.45),Vector2(span,h)),"card":Vector2(w,h),"horizontal":true,"stack":z.get("layout")=="pile"}
  return result
 var max_cols:=maxi(1,maxi(fan.size(),trays.size()))
 var w:=clampf(available/max_cols-6.,16.,70.)
 w=minf(w,maxf(16.,size.y*.22))
 if not grid.is_empty():w=minf(w,minf(available/9.5,size.y*.21))
 var h:=w*1.40
 var top_span:=minf(available/maxi(1,trays.size()),w+10.)
 var top_x:=(size.x-top_span*trays.size())*.5
 for i in trays.size():
  var z:Dictionary=trays[i]
  result[String(z.id)]={"rect":Rect2(top_x+i*top_span,24.,w,h),"card":Vector2(w,h),"horizontal":false,"stack":true}
 if not fan.is_empty():
  var stride:=available/fan.size()
  for i in fan.size():
   var z:Dictionary=fan[i]
   result[String(z.id)]={"rect":Rect2(margin+i*stride+(stride-w)*.5,h+58.,w,maxf(h,size.y-h-65.)),"card":Vector2(w,h),"horizontal":false,"stack":false}
 if not grid.is_empty():
  var mode:=String(observation.get("game",""))
  var y0:=h+45.;var d:=maxf(8.,minf(h*.46,(size.y-y0-h)/6.))
  # Grid indices are top-down per rules model; retain empty holes.
  for z:Dictionary in grid:
   var idx:=int(String(z.id).substr(1));var row:=0;var col:=0;var total:=1
   if mode=="pyramid":
    while idx>=total:idx-=total;row+=1;total+=1
    col=idx
   else:
    # TriPeaks: 3 top, 6 next, 9 third, 10 exposed bottom.
    for count:int in [3,6,9,10]:
     total=count
     if idx<count:col=idx;break
     idx-=count;row+=1
   var x:=(size.x-(total-1)*w*.78)*.5+col*w*.78-w*.5
   if mode=="tripeaks":
    var columns:Array=[[1.5,4.5,7.5],[1.,2.,4.,5.,7.,8.],[.5,1.5,2.5,3.5,4.5,5.5,6.5,7.5,8.5],[0.,1.,2.,3.,4.,5.,6.,7.,8.,9.]]
    x=size.x*.5+(float(columns[row][col])-4.5)*w*.88-w*.5
   result[String(z.id)]={"rect":Rect2(x,y0+row*d,w,h),"card":Vector2(w,h),"horizontal":false,"stack":true}
 return result
func _placeholder(id:String,label:String,box:Rect2)->Control:
 var node:Control=placeholders.get(id)
 if node==null:
  var b:=Panel.new();b.mouse_filter=Control.MOUSE_FILTER_STOP
  var style:=StyleBoxFlat.new();style.bg_color=Color(0,0,0,.17);style.border_color=Color("#788979");style.set_border_width_all(1);style.set_corner_radius_all(7)
  b.add_theme_stylebox_override("panel",style);add_child(b);move_child(b,0)
  var caption:=Label.new();caption.name="Caption";caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;caption.mouse_filter=Control.MOUSE_FILTER_IGNORE;caption.add_theme_font_size_override("font_size",11);b.add_child(caption)
  b.gui_input.connect(func(event:InputEvent):_gui_zone(event,id,-2,b))
  node=b;placeholders[id]=node
 node.position=box.position;node.size=box.size
 var l:Label=node.get_node("Caption");l.position=Vector2(0,-18);l.size=Vector2(box.size.x,17);l.text=label;l.visible=not label.is_empty()
 return node
func _layout()->void:
 if not is_inside_tree() or size.x<=0. or size.y<=0.:return
 _layout_epoch+=1
 var zones:=_visible_zones();var geo:=_geometry(zones);zone_rects.clear()
 var seen:Dictionary={};var seen_zones:Dictionary={};var sequence:=0
 for z:Dictionary in zones:
  var id:=String(z.id)
  if not geo.has(id):continue
  var g:Dictionary=geo[id];var rect:Rect2=g.rect;var card_size:Vector2=g.card
  zone_rects[id]=rect;seen_zones[id]=true
  var list:Array=z.get("cards",[]);var visible_cards:Array=z.get("display_cards",list)
  var pile:bool=g.stack;var horizontal:bool=g.horizontal
  var indices:Array=range(list.size())
  if pile and list.size()>1:
   var count:=1
   if id=="waste" and list.size()>2 and int(list[list.size()-2])>=0:count=mini(3,list.size())
   indices=range(list.size()-count,list.size())
  var label:="" if _is_grid(z) else String(z.get("label",id))
  if pile and list.size()>1:label+=" · %d"%list.size()
  _placeholder(id,label,Rect2(rect.position,card_size if not horizontal else rect.size))
  var step:=0.
  if horizontal:step=minf(card_size.x*.63,maxf(0.,(rect.size.x-card_size.x)/maxi(1,indices.size()-1)))
  elif pile:step=card_size.x*.12
  else:step=minf(card_size.y*.32,maxf(5.,(rect.size.y-card_size.y)/maxi(1,indices.size()-1)))
  var x0:=(rect.size.x-card_size.x-maxf(0.,indices.size()-1)*step)*.5 if horizontal else 0.
  for j in indices.size():
   var i:int=indices[j];var card:int=int(list[i]);var display:int=int(visible_cards[i]) if i<visible_cards.size() else card
   var key:="c%d"%card if card>=0 else "h:%s:%d"%[id,i]
   var pos:=rect.position+Vector2(x0+step*j if horizontal or pile else 0.,0. if horizontal or pile else step*j)
   var node:Control=cards.get(key)
   var previous_hidden:="h:%s:%d"%[id,i]
   if node==null and card>=0 and cards.has(previous_hidden):
    node=cards[previous_hidden];cards.erase(previous_hidden);cards[key]=node
    var prior_motion:Tween=_motions.get(previous_hidden)
    if is_instance_valid(prior_motion):prior_motion.kill()
    _motions.erase(previous_hidden)
   var fresh:=node==null
   if fresh:
    node=Face.make(card,card<0,display);node.mouse_filter=Control.MOUSE_FILTER_STOP;add_child(node);node.size=card_size;node.position=Vector2(size.x*.5,-card_size.y) if _new_deal else pos
    node.gui_input.connect(func(event:InputEvent):_gui_card(event,node))
    cards[key]=node
   node.set_meta("zone",id);node.set_meta("card",card);node.size=card_size
   if node.get("card_id")!=card or node.get("display_id")!=display or node.get("down")!=(card<0):node.flip_to(card,card<0,display)
   if node.position.distance_to(pos)>.5:
    var old:Tween=_motions.get(key)
    if is_instance_valid(old):old.kill()
    var tween:=create_tween();_motions[key]=tween
    if fresh and _new_deal:tween.tween_interval(minf(.45,sequence*.012))
    tween.tween_property(node,"position",pos,.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
   node.z_index=1+int(id.substr(1)) if _is_grid(z) else 1+i;node.highlight(selected_zone==id and selected_card==card)
   seen[key]=true;sequence+=1
 for key in cards.keys():
  if seen.has(key):continue
  var old:Tween=_motions.get(key)
  if is_instance_valid(old):old.kill()
  var node:Control=cards[key];cards.erase(key);_motions.erase(key)
  node.mouse_filter=Control.MOUSE_FILTER_IGNORE
  var t:=create_tween();t.tween_property(node,"modulate:a",0.,.10);t.tween_callback(node.queue_free)
 for id in placeholders.keys():
  if not seen_zones.has(id):placeholders[id].queue_free();placeholders.erase(id)
 _new_deal=false
func available_actions()->Array:
 var out:Array=[]
 for a in observation.get("actions",[]):
  if not a is Dictionary:continue
  if selected_zone.is_empty() or String(a.get("from",""))==selected_zone and (selected_card<0 or int(a.get("card",selected_card))==selected_card) or not a.has("from"):out.append(a)
 return out
func choose_zone(id:String,card:int)->void:
 var actions:Array=observation.get("actions",[])
 # If source selected, a click on the destination commits only an unambiguous
 # legal action. Multi-choice (draw, exchange, bid amounts) remains explicit.
 if not selected_zone.is_empty():
  var matches:Array=[]
  for a in available_actions():
   if String(a.get("to",""))==id and not String(a.get("from","")).is_empty():matches.append(a)
  if matches.size()==1:action_requested.emit(matches[0]);return
 var source:Array=[]
 for a:Dictionary in actions:
  if String(a.get("from",""))==id and (card<0 or int(a.get("card",card))==card):source.append(a)
 if source.size()==1 and (String(source[0].get("to","")).is_empty() or source[0].get("type") in ["draw","deal","recycle","take"]):action_requested.emit(source[0]);return
 if selected_zone==id and selected_card==card:selected_zone="";selected_card=-2
 else:selected_zone=id;selected_card=card
 for node:Control in cards.values():node.highlight(node.get_meta("zone","")==selected_zone and int(node.get_meta("card",-2))==selected_card)
 selection_changed.emit(selected_zone,selected_card)
func _gui_card(event:InputEvent,node:Control)->void:_gui_zone(event,String(node.get_meta("zone","")),int(node.get_meta("card",-2)),node)
func _gui_zone(event:InputEvent,id:String,card:int,node:Control)->void:
 var released:bool=(event is InputEventScreenTouch and not event.pressed) or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed)
 if not released:return
 var key:="%s:%d"%[id,card];var now:=Time.get_ticks_msec()
 if _last_key==key and now-_last_input<65:return
 _last_key=key;_last_input=now;node.accept_event();choose_zone(id,card)
