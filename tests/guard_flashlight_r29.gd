extends "res://tests/guard_walk_runtime.gd"
const Context=preload("res://tests/guard_context_fixture.gd")

func model_geometry(model:Node3D)->Array[int]:
 var nodes:Array[Node]=model.find_children("*","MeshInstance3D",true,false)
 if model is MeshInstance3D:nodes.push_front(model)
 var surfaces:=0
 var triangles:=0
 var blend:=0
 for n:MeshInstance3D in nodes:
  for i in n.mesh.get_surface_count():
   surfaces+=1
   triangles+=int(n.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3)
   var m=n.get_active_material(i) as StandardMaterial3D
   if m!=null and m.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:blend+=1
 return [nodes.size(),surfaces,triangles,blend]

func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 while table.has_meta("guard_warming"):await process_frame
 head=table.head_look;flow=table.supply;walker=head.walk
 check(not table.flashlight.visible and not table.flashlight_on and flow.stock.battery_seconds==60.,"prewarm leaves light off and installed cell untouched")
 check(Context.checked_in(table),"normal paid entry")
 check(is_instance_valid(table.flashlight) and is_instance_valid(table.flashlight_model) and is_instance_valid(flow.props.flashlight_shelf),"actual mounted authored hand model, shelf model and spot")
 check(model_geometry(table.flashlight_model)==[2,8,23444,1] and model_geometry(flow.props.flashlight_shelf)==[2,8,23444,1],"identical batched authored geometry in hand and on shelf, separate blended lens")
 check(table.flashlight.shadow_enabled and table.flashlight.spot_range==18. and table.flashlight.spot_angle==24. and is_equal_approx(table.flashlight.light_energy,2.4),"beam quality and real shadow caster settings unchanged")
 for count in [0,1,3]:
  flow.stock.battery=count;flow.stock.battery_seconds=60.;flow.sync();table._refresh_flashlight_button()
  check(flow.props.visible_stock_count("battery")==count and flow.props.shelves.battery.get_child_count()==3 and flow.props.shelves.battery.get_children().filter(func(node):return node.visible).size()==count,"bounded and exact shelf count "+str(count))
  check(not table.flashlight_button.disabled,"button state "+str(count))
 flow.stock.battery=3;flow.stock.battery_seconds=60.;flow.sync()
 for i in 12:
  var on:=i%2==0
  await button(table.flashlight_button)
  check(table.flashlight_on==on and table.flashlight.visible==on and table.flashlight_model.visible==on and flow.props.flashlight_shelf.visible!=on and flow.stock.battery==3,"repeated real toggle "+str(i))
 flow.stock.battery_seconds=60.;table._refresh_flashlight_button()
 await button(table.flashlight_button)
 check(table.flashlight_on and table.flashlight.visible and table.flashlight_model.visible and not table.salt.aimed,"touch on, real spot and held model")
 var started:float=table.night.seconds
 await wait(60.1)
 check(table.night.seconds-started>=59.9 and table.night.seconds-started<=60.3,"one elapsed minute of normal shift clock")
 var remain:float=flow.stock.battery_seconds
 check(flow.stock.battery==3 and flow.stock.battery_seconds==0. and not table.flashlight_on,"one installed cell exhausted, spares unchanged")
 flow.stock.battery_seconds=60.;table._refresh_flashlight_button();await button(table.flashlight_button)
 await button(table.salt.toggle);await wait(.58)
 check(not table.flashlight_on and not table.flashlight.visible and table.salt.aimed and not table.flashlight_model.visible,"rifle draw releases flashlight")
 remain=flow.stock.battery_seconds;await wait(1.)
 check(is_equal_approx(flow.stock.battery_seconds,remain),"no drain with rifle")
 await button(table.flashlight_button);await wait(.1)
 check(table.flashlight_on and table.flashlight_model.visible and not table.salt.aimed and not table.salt.model.visible,"flashlight draw fully releases rifle")
 table._flashlight_tick(120.)
 check(flow.stock.battery==3 and flow.stock.battery_seconds==0. and not table.flashlight_on and not table.flashlight.visible,"exhaustion switches off even with three spares, no automatic replacement")
 var stored:=Ledger.restore({"schema":1,"battery":2,"battery_seconds":17.})
 check(stored.battery==2 and stored.battery_seconds==17.,"partial charge survives save normalization")
 check(Ledger.restore({"schema":1}).battery==1,"legacy save gets first cell")
 # Manual replacement is only available in physical reach.
 flow.show_mode("battery")
 check(flow.mode!="battery","cannot replace from seated desk")
 flow.stock.battery_seconds=40.;table._refresh_flashlight_button();await button(table.flashlight_button)
 await button(walker.button);await wait(1.11)
 check(walker.active,"stand through actual touch control")
 check(await walk_to(Vector3(.05,0.,-2.45)),"reach the aisle")
 check(await walk_to(Vector3(1.70,0.,-3.48)),"walk near battery shelf")
 await align_target(Props.BATTERY_AT+Vector3.UP*.04)
 check(head.tool=="battery","physical shelf target")
 await button(head.primary);await wait(.7)
 check(flow.mode=="battery" and table.flashlight.visible and table.flashlight_on and table.flashlight_button.visible,"physical battery shelf remains lit during inspection")
 await button(flow.action)
 check(flow.stock.battery==2 and flow.stock.battery_seconds>=59.9 and flow.props.visible_stock_count("battery")==2,"manual replacement consumes one physical cell and restores 100%")
 flow.stock.battery_seconds=13.
 await button(flow.action)
 check(flow.stock.battery==1 and flow.stock.battery_seconds>=59.9,"partial charge is discarded, never added")
 await button(flow.action)
 check(flow.stock.battery==0 and flow.action.disabled and flow.props.visible_stock_count("battery")==0,"last replacement leaves empty tray")
 print("FLASHLIGHT R29 ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
