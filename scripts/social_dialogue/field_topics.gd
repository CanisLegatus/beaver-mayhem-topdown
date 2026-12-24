extends RefCounted
# A single conversation on first interaction; existing services remain separate.
const Life=preload("res://scripts/strategy/civilian_life.gd")
const Person=preload("res://scripts/social_dialogue/profile.gd")
const Places=preload("res://scripts/social_dialogue/placements.gd")
const Sheet=preload("res://scripts/social_dialogue/dialogue_panel.gd")
var trigger:Button
var mask:PanelContainer
var sheet
var room_ref:WeakRef
var field_panel:WeakRef
var direct_game:WeakRef
var underlying:Array[WeakRef]=[]
func _local_context(g,p:Dictionary,cell:Vector2i)->Dictionary:
 var pack=g.level.model.get("world_pack")
 return g.social_dialogue.bind_ambient(p,cell,pack.layout_id) if pack!=null else p
func get_actor(g,id:String,mode:String)->Dictionary:
 if not is_instance_valid(g.level) or g.social_dialogue.topics.is_empty() or g.player.dead:return {}
 var cases=g.level.model.investigation
 if mode=="interior":
  if g.mode!="building" or not is_instance_valid(g.separated) or not g.separated.can_talk_to(id) or g.separated.speaking_to!=id:return {}
 elif mode=="street":
  var n=g.merchant
  if g.mode not in ["trade","dialogue","greet"] or not is_instance_valid(n) or n.case_id!=id or not n.is_visible_in_tree() or n.is_queued_for_deletion() or n.afraid or g.player.position.distance_squared_to(n.position)>=93.*93. or not g.line_clear(g.player.position,n.position):return {}
 else:return {}
 var here:String=cases.district(g.active_portal.cell if mode=="interior" else Vector2i((g.player.position/800.).floor()))
 if cases.people.has(id):
  var profile:=Person.registry(g.world_seed,cases.people[id],cases,mode,here,{},g.level.model.generation)
  var pack=g.level.model.get("world_pack")
  if pack!=null and g.social_dialogue.has_method("bind_local"):
   var cell:Vector2i=g.active_portal.cell if mode=="interior" else Vector2i((g.player.position/800.).floor())
   return g.social_dialogue.bind_local(profile,cases.people[id],cell,pack.layout_id)
  return profile
 if mode=="street":
  # The crowd intentionally has no case registry entry. Its active physical
  # instance owns an ephemeral profile; never bind an old or nearby substitute.
  var n=g.merchant
  var profile_id:String=str(n.get_meta("ambient_dialogue_id","ambient-street-%s-%s"%[g.world_seed,n.get_instance_id()]))
  var cell:=Vector2i((n.position/800.).floor())
  var faction:String=str(n.get_meta("civilian_origin",g.level.model.owner_at(cell)))
  var record:Dictionary={"id":profile_id,"name":"Прохожий" if n.role=="passerby" else "Местный житель","faction":faction,"occupation":"resident"}
  var profile:=Person.resolve(g.world_seed,record,"ambient","street",cases.district(cell))
  var pack=g.level.model.get("world_pack")
  return g.social_dialogue.bind_ambient(profile,cell,pack.layout_id) if pack!=null else profile
 var placed:=Places.at_site("interior",str(g.active_portal.id))
 if placed.get("id","")==id:return _local_context(g,Places.profile(g,placed),g.active_portal.cell)
 for row:Dictionary in g.separated.people:
  if row.id!=id:continue
  if id.begins_with("duty-"):
   var duty:=row.duplicate()
   duty.occupation={"civil_admin":"clerk","police":"guard","hospital":"resident","hq":"clerk"}.get(g.active_portal.kind,"resident")
   return _local_context(g,Person.resolve(g.world_seed,duty,"room_duty",mode,here),g.active_portal.cell)
  if id.begins_with("local-"):return _local_context(g,Person.resolve(g.world_seed,row,"room_local",mode,here),g.active_portal.cell)
 return {}
func offer(g,id:String,location:String)->void:
 var actor=get_actor(g,id,location)
 if actor.is_empty():return
 if is_instance_valid(trigger) and not trigger.is_queued_for_deletion():
  if trigger.get_parent()!=null:trigger.get_parent().remove_child(trigger)
  trigger.queue_free()
 var parent:Control=g.separated if location=="interior" else g.view.panel
 if location=="interior" and is_instance_valid(g.separated.speech):parent=g.separated.speech
 trigger=Button.new();trigger.name="OtherTopics";trigger.text="Поговорить"
 parent.add_child(trigger)
 trigger.position=Vector2(12,102) if location=="interior" else Vector2(347,470)
 trigger.size=Vector2(250,44);trigger.set_meta("person_id",id)
 trigger.pressed.connect(open.bind(g,id,location))
func meeting_actor(g,actor_ref:WeakRef)->Dictionary:
 var n:Node2D=actor_ref.get_ref()
 if g.mode!="playing" or g.player.dead or not is_instance_valid(n) or not is_instance_valid(g.social_cast) or not g.social_cast.owns(n):return {}
 if n.position.distance_squared_to(g.player.position)>=93.*93. or not g.line_clear(g.player.position,n.position):return {}
 var placement:=Places.by_id(n.case_id)
 return _local_context(g,Places.profile(g,placement),Vector2i((n.position/800.).floor())) if not placement.is_empty() else {}
func open_meeting(g,n:Node2D)->bool:
 if opened():return false
 var p:Control=g.view.panel
 var hide_after:=not p.visible
 if hide_after:
  # Resume hides the previous ordinary menu without destroying it. Direct
  # encounters start on the real road, never over the previous menu artwork.
  for old:Node in p.get_children():p.remove_child(old);old.queue_free()
  p.show()
 var ok:=_mount(g,meeting_actor.bind(g,weakref(n)))
 if hide_after:
  if ok:field_panel=weakref(p)
  else:p.hide()
 return ok
func open_direct(g,id:String)->void:
 open(g,id,"street")
 if opened():direct_game=weakref(g)
func opened()->bool:return is_instance_valid(mask) and mask.is_inside_tree()
func open(g,id:String,location:String)->void:
 if opened() or get_actor(g,id,location).is_empty():return
 if _mount(g,get_actor.bind(g,id,location)) and location=="interior":
  room_ref=weakref(g.separated);g.separated.set_physics_process(false)
func _mount(g,resolver:Callable)->bool:
 var p:Control=g.view.panel
 g.controls.reset()
 mask=PanelContainer.new();mask.name="OtherQuestions";p.add_child(mask)
 Sheet.mount_frame(mask)
 sheet=Sheet.new();mask.add_child(sheet)
 var contextual:=func()->Dictionary:
  var actor:Dictionary=resolver.call()
  if not actor.is_empty():actor.hour=int(Life.clock_text(g.strategy.state.time).get_slice(":",0))
  return actor
 var service_label:="К делу" if g.mode=="dialogue" else ""
 if not sheet.setup(g.social_dialogue,contextual,service_label):
  close();return false
 var room:Control=g.separated if g.mode=="building" and g.separated is Control else null
 if is_instance_valid(room) and is_instance_valid(room.speech) and room.speech.visible:
  underlying.append(weakref(room.speech));room.speech.hide()
 for child in p.get_children():
  if child!=mask and child!=room and child is Control and child.visible:
   underlying.append(weakref(child));child.hide()
 sheet.service_requested.connect(close)
 sheet.closed.connect(func():
  var exit_conversation:bool=g.mode=="dialogue"
  close()
  if exit_conversation:g.resume()
 )
 return true
func close()->void:
 if is_instance_valid(mask):
  if mask.get_parent()!=null:mask.get_parent().remove_child(mask)
  mask.queue_free()
 for ref in underlying:
  var node:Control=ref.get_ref()
  if is_instance_valid(node):node.show()
 underlying.clear()
 if room_ref!=null and is_instance_valid(room_ref.get_ref()):room_ref.get_ref().set_physics_process(true)
 if field_panel!=null and is_instance_valid(field_panel.get_ref()):field_panel.get_ref().hide()
 var return_game=direct_game.get_ref() if direct_game!=null else null
 field_panel=null;room_ref=null;mask=null;sheet=null;direct_game=null
 if is_instance_valid(return_game) and return_game.mode=="greet":return_game.resume()
func block_game_pos(pos:Vector2)->bool:
 return is_instance_valid(trigger) and trigger.is_visible_in_tree() and trigger.get_global_rect().has_point(pos)
