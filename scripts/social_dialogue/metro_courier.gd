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

func mount(s)->void:
 if not s.current_stop.get("id","")==STOP or not s.game.has_method("social_metro_fare_paid") or not Places.supported(s.game):return
 if not s.game.social_personas.has("v.dunya"):return
 var a:Dictionary=s.game.social_personas["v.dunya"]
 record={"id":ID,"name":str(a.display_name_ru),"faction":str(a.faction),"occupation":str(a.role)}
 actor={ID:{"voice":a.id,"view":a.view_ru,"personal_fact":a.personal_fact_ru,"knows":a.get("knows",[])}}
 visual=s._beaver(Vector3(AT.x,s._floor(AT)+.70,AT.y),1)
 visual.name="NamedDunya";visual.set_meta("person_id",ID)
 visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func here(s)->bool:
 return is_instance_valid(visual) and s.current_stop.get("id","")==STOP and not s.boarding and not s.in_direct_link and (not s.services_plan.enabled or s.services_plan.hall==0)
func tick(s)->void:
 if not is_instance_valid(visual):return
 visual.visible=here(s)
 if opened() and not near(s):close()
func near(s)->bool:
 if not here(s) or s._can_buy() or s._top_exit() or s._organ_available():return false
 var delta:Vector2=AT-s.pose
 return delta.length_squared()<1.45*1.45 and delta.length_squared()>.04 and delta.normalized().dot(Vector2(-sin(s.yaw),-cos(s.yaw)))>.20
func profile(s)->Dictionary:
 if not near(s):return {}
 return Person.resolve(s.game.world_seed,record,"metro_named","metro",STOP,actor)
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
 mask=null;sheet=null
