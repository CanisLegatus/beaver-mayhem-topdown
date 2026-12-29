extends SceneTree
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const Team=preload("res://scripts/jobs/guard_raccoon_service_team.gd")
var checks:=0
var bad:=0
var capture:=""
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL response: ",msg)
func snap(table:Control,name:String,eye:Vector3,target:Vector3)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 var old:Transform3D=table.camera.global_transform;var fov:float=table.camera.fov
 table.camera.global_transform=Transform3D(Basis.looking_at(target-eye),eye);table.camera.fov=65.
 table.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
 await process_frame;RenderingServer.force_draw(false);await process_frame;RenderingServer.force_draw(false)
 ck(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK,"native Godot frame "+name)
 table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 table.camera.global_transform=old;table.camera.fov=fov
func _test()->void:
 root.size=Vector2i(960,540)
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=")
 var hand:=Watch.create_shift(0,23)
 hand.night.raids=[];hand.night.radio={};hand.night.chatter=[]
 hand.night.raccoons=R.seed_state(int(hand.night.seed),8,2.)
 var t:=Table.new();t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true])
 root.add_child(t);t.setup(hand,func(_action):pass,false);t.set_process(false);await process_frame
 ck(Context.checked_in(t),"actual paid shift fixture")
 if not capture.is_empty():t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 var c=t.raccoons
 var team:Team
 # Use installed instance if the root integration has landed; otherwise the
 # same real runtime controller drives this isolated visual module.
 for child:Node in c.get_children():
  if child is Team:team=child
 var integrated:=is_instance_valid(team)
 if not integrated:team=Team.new();c.add_child(team);team.setup(t,c.van)
 ck(team.cast.size()==5 and team.warm_bodies().size()>=17,"five authored rigs and bounded preallocated FX")
 for row:Dictionary in team.cast:ck(row.rig.get_bone_count()==18 and row.prop.get_node_or_null("CartoonFlashPoint")!=null,"actual courier anatomy and prop")
 # Simulate the real infestation first; schedule an arriving service using
 # a shortened clock solely for a repeatable service-runtime test.
 var stock_before:Dictionary={}
 for i in range(1,240):
  t.night.seconds=i*.125;c.advance(.125)
 c.state.service_due=30.
 stock_before=c.state.damage.duplicate()
 var had_five:=false;var had_entrance:=false;var had_flash:=false;var all_gone:=false;var max_step:=0.;var prevpos:Dictionary={}
 for i in range(240,800):
  t.night.seconds=i*.125;c.advance(.125)
  if not integrated:team.advance(t.night.seconds,c.state,.125)
  var elapsed:float=t.night.seconds-30.
  var visible:int=0
  for j in team.cast.size():
   var body:Node3D=team.cast[j].body
   if body.visible:
    visible+=1
    if prevpos.has(j):max_step=maxf(max_step,body.position.distance_to(prevpos[j]))
    prevpos[j]=body.position
   else:prevpos.erase(j)
   if body.visible and body.position.z< -18.0 and body.position.z> -21.6:had_entrance=true
  had_five=had_five or visible==5
  had_flash=had_flash or team.effects.any(func(r):return r.sprite.visible)
  all_gone=all_gone or c.state.phase=="done"
  if is_equal_approx(elapsed,3.0):await snap(t,"service-van-exit",Vector3(1.7,1.98,-21.6),Vector3(5.1,.8,-20.3))
  if is_equal_approx(elapsed,11.125):await snap(t,"service-comedy-action",Vector3(2.4,1.96,-11.3),Vector3(4.4,.75,-15.7))
  if is_equal_approx(elapsed,12.5):await snap(t,"service-comedy-smoke",Vector3(-.25,2.0,-11.1),Vector3(3.2,.7,-15.8))
 ck(had_five and had_entrance,"crew walks in and spreads out")
 ck(had_flash and team.current_shots>=12 and team.current_blasts==2 and team.current_radios>=3,"one-shot cosmetic FX/audio timeline")
 ck(all_gone,"actual infestation completes")
 ck(c.state.damage==stock_before,"response causes no stock damage")
 ck(max_step<1.6,"bounded motion frame delta (including tumble)")
 ck(team.cast.all(func(row):return not row.body.visible),"crew leaves and hides after boarding")
 print("SERVICE TEAM ",checks-bad,"/",checks," integrated=",integrated," shots=",team.current_shots," blasts=",team.current_blasts," radio=",team.current_radios," max frame distance=",max_step)
 t.queue_free();await process_frame;quit(int(bad>0))
