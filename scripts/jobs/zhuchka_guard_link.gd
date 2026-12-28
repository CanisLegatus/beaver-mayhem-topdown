extends Node
## Translates real watch/room events; animation and gameplay remain independent.
const Behavior=preload("res://scripts/jobs/zhuchka_behavior.gd")
const DurakTray=preload("res://scripts/jobs/guard_durak_tray.gd")

signal performance_cue(name: StringName,strength:float)

var behavior: Node
var driver: Node3D
var gaze_marks: Dictionary[ StringName,Vector3 ]={}
var route_marks: Dictionary[ StringName,Vector3 ]={}
var _last_kettle:=false
var _last_lamp:=false
var _last_intruder:=false
var _last_stage:=""
var _route_in_progress: StringName=&""
var _queued_route: StringName=&""
var _arrival_pose: StringName=&""

func setup(night:Dictionary,rig:Node3D,marks:Dictionary[ StringName,Vector3 ],valid_routes:Dictionary[ StringName,Vector3 ]={})->void:
 driver=rig
 gaze_marks=marks
 route_marks=valid_routes
 behavior=Behavior.new()
 add_child(behavior)
 behavior.cue_requested.connect(_render_cue)
 behavior.pose_requested.connect(_render_pose)
 behavior.gaze_requested.connect(_render_gaze)
 behavior.route_requested.connect(_render_route)
 behavior.paw_slot_requested.connect(_point_paw)
 behavior.cue_cancelled.connect(_cancel_cue)
 if is_instance_valid(driver):
  if driver.has_method("cue_duration"):behavior.cue_length=driver.cue_duration
  if driver.has_signal("cue_finished"):driver.connect(&"cue_finished",behavior.cue_finished)
  if driver.has_signal("mark_reached"):driver.connect(&"mark_reached",_mark_reached)
 behavior.idle_approach=route_marks.has(&"player")
 behavior.ambient_patrol=route_marks.has(&"sniff") and route_marks.has(&"watch")
 behavior.setup(int(night.get("seed",0)))
 _last_lamp=true
 behavior.event(&"player_near")

func bind_durak(panel:Control)->void:
 panel.connect(&"action_committed",_durak_action)
 panel.connect(&"round_started",_new_round)
 panel.connect(&"closed",_end_game)

func enter_durak()->void:behavior.event(&"durak_enter")
func player_near()->void:behavior.event(&"player_near")
func pet()->bool:
 if behavior.playing or behavior.alert or not behavior.live:return false
 behavior.event(&"pet")
 return true

func door_opened()->void:behavior.event(&"door_open")

func feeding(at:Vector3)->void:
 gaze_marks[&"bowl"]=at
 var away:bool=route_marks.has(&"bed") and (not driver.is_processing() or driver.global_position.distance_to(route_marks[&"bed"])>.02 or driver.travel_active())
 behavior.event(&"feeding",{"away":away})

func observe(night:Dictionary,kettle_heating:bool,lamp_on:bool,dt:float)->void:
 if not behavior.live:return
 if night.get("finished",false):behavior.event(&"shift_end");return
 if kettle_heating and not _last_kettle:behavior.event(&"kettle_on")
 if lamp_on and not _last_lamp:behavior.event(&"lamp_on")
 _last_kettle=kettle_heating;_last_lamp=lamp_on
 var stage:String=night.get("stage","")
 var intruder:=stage in ["approach","carry"]
 var profile:=preload("res://scripts/jobs/guard_night.gd").visitor_style(night)
 var cue_ready:bool=profile=="rush" and stage=="approach" and float(night.seconds)-float(night.started)>=.65
 if cue_ready and _last_stage!="rush_cue":
  behavior.event(&"outdoor_rustle");behavior.event(&"stranger")
 if cue_ready:stage="rush_cue"
 if not intruder and _last_intruder:behavior.event(&"yard_clear")
 _last_intruder=intruder;_last_stage=stage
 if _route_in_progress==&"" and _queued_route!=&"" and driver.is_processing():
  var next:=_queued_route;_queued_route=&"";_render_route(next)
 behavior.advance(dt)

func _durak_action(by_dog:bool,action:StringName,slot:int,advantage:bool,result:StringName,waiting_on_player:bool)->void:
 behavior.event(&"durak_action",{
  "by_dog":by_dog,"action":action,"slot":slot,"advantage":advantage,"result":result,"waiting_on_player":waiting_on_player})

func _new_round()->void:behavior.event(&"durak_round")
# The deal is retained by its rules; Zhuchka need not stay at the table.
func _end_game()->void:behavior.event(&"durak_exit")

func _point_paw(slot:int)->void:
 if is_instance_valid(driver) and driver.has_method("set_paw_target") and gaze_marks.has(&"paw"):
  # Six slots across a short fan directly across the edge of the tabletop.
  driver.call("set_paw_target",gaze_marks[&"paw"]+Vector3(gaze_marks.get(&"paw_axis",Vector3.BACK))*DurakTray.slot_offset(slot))

func _render_cue(name:StringName,strength:float)->void:
 if is_instance_valid(driver) and driver.has_method("play_cue"):
  if name==&"card_paw" and driver.has_signal("cue_finished"):
   behavior.hold_paw_until_contact_finished(float(driver.call("cue_duration",name)) if driver.has_method("cue_duration") else 1.38)
  driver.call("play_cue",name,strength)
 performance_cue.emit(name,strength)

func _cancel_cue(name:StringName)->void:
 if is_instance_valid(driver) and driver.has_method("cancel_cue"):driver.call("cancel_cue",name)

func _render_pose(name:StringName)->void:
 if _route_in_progress!=&"":
  _arrival_pose=name;return
 if is_instance_valid(driver) and driver.has_method("set_pose"):driver.call("set_pose",name)

func _render_gaze(name:StringName)->void:
 if is_instance_valid(driver) and driver.has_method("look_at_target") and gaze_marks.has(name):
  driver.call("look_at_target",gaze_marks[name])

func _render_route(name:StringName)->void:
 # No unauthored movement through the solid desk or teleporting a static mesh.
 if not is_instance_valid(driver) or not driver.has_method("go_to_mark") or not route_marks.has(name):return
 if not driver.is_processing():
  _queued_route=name;return
 if _route_in_progress!=&"" and not behavior.playing:
  _queued_route=name;return
 if behavior.playing:_queued_route=&""

 # go_to_mark may finish synchronously if the dog is already at the mark.
 _route_in_progress=name
 behavior.travel_started()
 if not bool(driver.call("go_to_mark",name,route_marks[name])):
  _route_in_progress=&""
  behavior.travel_finished()

func _mark_reached(name:StringName)->void:
 if name!=_route_in_progress:return
 _route_in_progress=&""
 if _queued_route!=&"" and _queued_route!=name:
  var next:=_queued_route;_queued_route=&""
  _render_route(next)
  if _route_in_progress!=&"":return
 else:_queued_route=&""
 behavior.travel_finished()
 var desired:=_arrival_pose
 _arrival_pose=&""
 if desired!=&"":_render_pose(desired)
 behavior.event(&"route_arrived",{"mark":name})
