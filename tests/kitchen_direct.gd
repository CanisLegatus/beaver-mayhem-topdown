extends "res://tests/kitchen_input_e2e.gd"
const Field=preload("res://tests/field_hud_tap.gd")

func test(_args):
 print("ENTERED real home kitchen ",desktop)
 await point_at("bowl")
 await direct()
 check(room.holding=="bowl","direct world input picks up bowl")
 check(not room.exact_row.visible,"holding bowl does not show sliders by default")
 await point_at("scales")
 await direct()
 check(room.scale_id=="bowl" and room.holding=="","direct placement onto kitchen scale")
 var bowl=stage.get_prop("bowl")
 var tray=stage.anchors["scales"]
 var foot:float=bowl.global_position.y+stage._rendered_y_range(bowl).x
 var tray_top:float=tray.global_position.y+stage._rendered_y_range(tray).y
 print("CONTACT world y foot/tray ",foot," / ",tray_top," gap mm ",(foot-tray_top)*1000.0)
 check(absf(foot-tray_top)<.00025,"actual rendered bowl and scale tray touch")
 stage.camera.position.y=.34
 var target:=Vector3(bowl.global_position.x,tray_top+.012,bowl.global_position.z)
 await view_at(target,Vector3(.25,-.2,.72))
 await capture("contact")
 stage.camera.position.y=.76
 await point_at("egg")
 await direct()
 check(room.holding=="egg","picked egg with no button")
 await point_at("bowl")
 var before:float=sim.mass("bowl")
 await direct()
 check(sim.mass("bowl")-before>49.9,"egg added to bowl via world input")
 await waitf(22)
 await capture("egg")
 room._drop("")
 await point_at("knob_pan")
 await direct()
 check(float(room.burners.burner_pan)>.0,"unlit knob ignites on first touch")
 await point_at("pan")
 await direct()
 check(room.holding=="pan","remove pan to reveal flame")
 await view_at(Vector3(0,.84,.05),Vector3(0,.0,1.05))
 room._drop("",true)
 await waitf(14)
 await view_at(stage.position_of("burner_pan"),Vector3(.20,-.41,.63))
 await waitf(24)
 await capture("flame")
 await point_at("knob_pan")
 await direct()
 check(float(room.burners.burner_pan)==.0,"lit knob turns off")
 print("DIRECT UX: ",checks," checks, ",failures," failures")

func view_at(t:Vector3,offset:Vector3):
 stage.player.global_position=t+offset
 var vec=t-(stage.player.global_position+Vector3.UP*stage.camera.position.y)
 stage.yaw=atan2(-vec.x,-vec.z);stage.pitch=atan2(vec.y,Vector2(vec.x,vec.z).length())
 await waitf(6)

func point_at(id:String):
 var t:Vector3=stage.position_of(id)
 if id in ["egg","scales","bowl"]:
  await view_at(t,Vector3(0,.82,-1.163333)-t)
 else:
  await view_at(t,Vector3(0,-.17,.77))
 print("AIM ",id," -> ",room._aim(room.size*.5,true))

func direct():
 var q:Vector2=room.size*.5
 if desktop:
  hover(q);click(q,true);await waitf(1);click(q,false)
 else:
  touch(q,true);await waitf(1);touch(q,false)
 await waitf(5)
 print("Applied: ",room.focus_id," in hand ",room.holding," hob ",room.burners)
