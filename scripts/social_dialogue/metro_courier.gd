extends RefCounted
# Small explicit *meeting*, never turn a moving serial/crowd sprite into a persistent named resident.
const Person=preload("res://scripts/social_dialogue/profile.gd")
const Sheet=preload("res://scripts/social_dialogue/dialogue_panel.gd")
const Places=preload("res://scripts/social_dialogue/placements.gd")
const STOP="metro:zone-3-3"
const ID="metro.plotina.courier.dunya"
const AT=Vector2(2.85,-2.4)
var visual:Sprite3D
var sheet
var mask:PanelContainer
var record:Dictionary={}
var actor:Dictionary={}
var named_record:Dictionary={}
var target_id:=""
var target_row:Dictionary={}
var target_kind:=""

func mount(s)->void:
 if not s.current_stop.get("id","")==STOP or not s.game.has_method("social_metro_fare_paid") or not Places.supported(s.game):return
 if not s.game.social_personas.has("v.dunya"):return
 var a:Dictionary=s.game.social_personas["v.dunya"]
 named_record={"id":ID,"name":str(a.display_name_ru),"faction":str(a.faction),"occupation":str(a.role)}
 record=named_record
 actor={ID:{"voice":a.id,"view":a.view_ru,"personal_fact":a.personal_fact_ru,"knows":a.get("knows",[])}}
 visual=s._beaver(Vector3(AT.x,s._floor(AT)+.70,AT.y),1)
 visual.name="NamedDunya";visual.set_meta("person_id",ID)
 visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func here(s)->bool:
 return is_instance_valid(visual) and s.current_stop.get("id","")==STOP and not s.boarding and not s.in_direct_link and (not s.services_plan.enabled or s.services_plan.hall==0)
func tick(s)->void:
 if is_instance_valid(visual):visual.visible=here(s)
 if opened() and not near(s):close()

func _near_named(s)->bool:
 if not here(s):return false
 var delta:Vector2=AT-s.pose
 return delta.length_squared()<1.45*1.45 and delta.length_squared()>.04 and delta.normalized().dot(Vector2(-sin(s.yaw),-cos(s.yaw)))>.20

func _candidate(s,r:Dictionary,kind:String)->bool:
 if not r.has("p") or r.state in ["done","in","out","board","alight"]:return false
 var aboard:bool=r.get("aboard",r.get("on_train",false))
 if aboard!=s.boarding:return false
 if aboard and int(r.get("ride_side",r.side))!=s.track_side:return false
 if kind=="flow" and int(r.ix)<0:return false
 if kind=="physical" and (not is_instance_valid(r.node) or not r.node.is_visible_in_tree()):return false
 var p:Vector2=r.p
 var delta:=p-Vector2(s.pose)
 var radius:=2.05 if opened() else 1.65
 if delta.length_squared()>radius*radius or delta.length_squared()<.015:return false
 if absf(s._rider_floor(p)-s._rider_floor(s.pose))>.55:return false
 if not opened() and delta.normalized().dot(Vector2(-sin(s.yaw),-cos(s.yaw)))<.12:return false
 for i in [1,2,3]:
  if not s._can_move(Vector2(s.pose).lerp(p,float(i)/4.)):return false
 return true

func near(s)->bool:
 if s._can_buy() or s._top_exit() or s._organ_available() or s._near_door()>=0 or s.in_direct_link:return false
 if opened():
  if target_kind=="named":return _near_named(s)
  var living:Array=s.gallery.riders.flow.residents if target_kind=="flow" else s.gallery.riders.people
  return target_row in living and _candidate(s,target_row,target_kind)
 target_row={};target_id="";target_kind="";record={}
 if _near_named(s):
  record=named_record;target_kind="named";target_id=ID;return true
 var best:=1.65*1.65
 for kind in ["flow","physical"]:
  var people:Array=s.gallery.riders.flow.residents if kind=="flow" else s.gallery.riders.people
  for r in people:
   var p:Vector2=r.p
   var distance:=p.distance_squared_to(s.pose)
   if distance>=best or not _candidate(s,r,kind):continue
   best=distance;target_row=r;target_kind=kind
 if target_row.is_empty():return false
 target_id="ambient-metro-%d-%s-%s-%s"%[s.game.world_seed,s.get_instance_id(),target_kind,target_row.id]
 record={"id":target_id,"name":"Пассажир","faction":str(target_row.origin),"occupation":"resident"}
 return true

func profile(s)->Dictionary:
 if not near(s):return {}
 var cell:Vector2i=s.current_stop.get("cell",Vector2i((Vector2(s.current_stop.get("position",Vector2.ZERO))/800.).floor()))
 var here_name:String=s.game.level.model.investigation.district(cell)
 var p:=Person.resolve(s.game.world_seed,record,"metro_named","metro",STOP,actor) if target_kind=="named" else Person.resolve(s.game.world_seed,record,"ambient","metro",here_name)
 var pack=s.game.level.model.get("world_pack")
 return s.game.social_dialogue.bind_ambient(p,cell,pack.layout_id) if pack!=null else p
func opened()->bool:return is_instance_valid(mask)
func open(s)->bool:
 if opened() or not near(s) or s.game.social_dialogue.topics.is_empty():return false
 mask=PanelContainer.new();mask.name="MetroConversation";s.add_child(mask)
 mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mask.mouse_filter=Control.MOUSE_FILTER_STOP
 # Keep the actual speaker/scene in view in landscape; the station itself
 # suspends movement and input while this panel owns the conversation.
 if s.size.x>=710. and s.size.x>1.3*s.size.y:
  mask.anchor_left=.54;mask.offset_left=0.
  mask.offset_right=-12.;mask.offset_top=17.;mask.offset_bottom=-17.
 sheet=Sheet.new();mask.add_child(sheet)
 if not sheet.setup(s.game.social_dialogue,profile.bind(s)):
  close();return false
 sheet.closed.connect(close)
 s.clear_controls()
 return true
func close()->void:
 if is_instance_valid(mask):
  mask.get_parent().remove_child(mask);mask.queue_free()
 mask=null;sheet=null;target_row={};target_id="";target_kind=""
