extends SceneTree
const Turn=preload("res://scripts/equipment/hero_turn.gd")
var g
var av
var checks:=0
var failures:=0
var capture:=""
func _initialize()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if ok:print("PASS ",msg)
 else:failures+=1;printerr("FAIL ",msg)
func snap(name:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 ck(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK,"native frame "+name)
func ticks(n:int)->void:
 for i in n:await physics_frame
func pose(room,label:String,clear:Callable,large:=false)->void:
 var span:=24 if large else 22
 var start:=Vector2.INF
 for y in range(60,540,4):
  for x in range(45,955,4):
   var c:=Vector2(x,y)
   if clear.call(c) and Turn.BEARINGS.all(func(d):return clear.call(c+d*span)):
    start=c;break
  if start.is_finite():break
 ck(start.is_finite(),label+" unobstructed physical space")
 if not start.is_finite():return
 ck(room.motion==g.player.locomotion,label+" same PlayerMotion instance")
 for i in 8:
  room.avatar=start
  if label=="home":room.last_clear=start
  g.player.locomotion.velocity=Vector2.ZERO
  g.controls.left_id=0;g.controls.movement=Turn.BEARINGS[i]
  var d0:float=av.hero_turn.distance_walked
  await ticks(8)
  ck(av.hero_turn.bearing==i and av.hero_turn.frame>0 and room.avatar.distance_to(start)>5,label+" real travel and directional stride "+str(i))
  ck(absf(av.hero_turn.distance_walked-d0-room.avatar.distance_to(start)*room.WORLD_PER_UNIT)<.1,label+" stride tracks collision-resolved movement "+str(i))
  if i in [2,4]:await snap(label+str(i))
 g.controls.movement=Vector2.ZERO;await ticks(16)
 ck(av.hero_turn.frame==0,label+" idle stops footsteps")
 g.equipment.combat=true;g.equipment.select_classic();g.equipment.coat=1;g.equipment.hat=2
 g.controls.right_id=1;g.controls.aiming=Vector2.UP
 g.controls.movement=Vector2.RIGHT
 room.avatar=start
 if label=="home":room.last_clear=start
 await ticks(9)
 ck(av.hero_turn.legs!=av.hero_turn.upper and g.equipment.held_id()=="classic_log",label+" shared independent aim and equipment")
 await snap(label+"-armed")
 g.equipment.combat=false;g.controls.reset()
 await ticks(12)
 ck(g.equipment.held_id()=="",label+" peace stows equipment")
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):capture=arg.get_slice("=",1)
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 g=load("res://scenes/main.tscn").instantiate();root.add_child(g)
 var deadline:=Time.get_ticks_msec()+150000
 while (not is_instance_valid(g.player) or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.player):ck(false,"world loaded");quit(2);return
 g.resume();g.sound.muted=true;g.immortal=true;g.set_player_look(g.CLASSIC_LOOK)
 av=g.player.kit_avatar
 var p=g.player;var world_motion=p.locomotion
 var door:Vector2=g.level.home_site.door
 p.position=door;g.level.stream_at(door,true);g.camera.reset_smoothing();await ticks(4)
 ck(g.can_enter_home(),"public home entrance available")
 await snap("surface")
 g.enter_home()
 await ticks(3)
 if not is_instance_valid(g.home_room):ck(false,"opened real home");quit(2);return
 var room=g.home_room
 ck(p.kit_avatar==av,"home retains same directional avatar")
 await pose(room,"home",Callable(room,"_can_step"))
 room.avatar=room.cell_center(room.Layout.ENTRY)
 room.interact();await ticks(3)
 ck(g.mode=="playing" and g.player.locomotion==world_motion,"home exits to original street state")
 var portals=g.building_portals
 var target:Dictionary={}
 for row in portals.by_id.values():
  if str(row.kind) not in ["shop","tavern"]:continue
  g.player.position=row.approach
  g.level.stream_at(row.approach,true)
  await physics_frame
  g.enter_building()
  await process_frame
  if g.mode=="building":target=row;break
 if target.is_empty():ck(false,"public shop entry");quit(2);return
 ck(g.mode=="building" and av==p.kit_avatar,"real public premises retain same directional avatar")
 root.size=Vector2i(1170,540);root.content_scale_size=root.size
 await pose(g.separated,"shop",Callable(g.separated,"_clear"),true)
 g.separated.avatar=g.separated._centre(g.separated.plan.entry)
 g.separated.interact();await ticks(4)
 ck(g.mode=="playing" and g.player.locomotion==world_motion,"public shop exits to original street state")
 print("SHARED HERO ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
