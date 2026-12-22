extends "res://tests/district_pilot_walk.gd"
## Saturated rush in the real large atlas. Freeze density time at 08:00;
## normal trains/doors/reversals and commuters still advance at 30 Hz.
## Walk the actual U 12 times to reload offscreen platforms at peak density.
const DT:=1./30.
var whole:=PackedInt32Array();var high:=PackedInt32Array();var work:=PackedInt32Array();var seam:=PackedInt32Array()
var max_platform:=0;var max_total:=0;var max_movers:=0;var max_transfer:=0;var border_rows:=0;var exchange:=0
var active_flow
func _n(a:PackedInt32Array,q:float)->int:return a[clampi(floori(a.size()*q),0,a.size()-1)] if not a.is_empty() else 0
func _print_result(key:String,vals:PackedInt32Array)->void:
 vals.sort();print("RUSH ",key," n=",vals.size()," p50=",_n(vals,.5)," p95=",_n(vals,.95)," p99=",_n(vals,.99)," max=",_n(vals,1.))
func _frame(look:Vector2)->void:
 var f=active_flow;var n:=0;var total:=0;var movers:=0;var links:=0
 station.clock_epoch=690.-station.phase
 if f!=null:
  for w in f.residents:
   if not w.aboard:n+=1
   if w.state=="transfer":links+=1
  total=f.residents.size()+station.gallery.riders.people.size()
  movers=f.walkers.size()
 else:
  var c=station.gallery.riders
  n=c.rush_visible()
  for a in c.ambiance:
   if a.active:n+=1
  total=n+c.people.size()
  for w in c.people:
   if w.state not in ["wait","ride"]:movers+=1
 max_platform=maxi(n,max_platform);max_total=maxi(total,max_total);max_movers=maxi(movers,max_movers);max_transfer=maxi(links,max_transfer)
 var ref:int=station.handover_count;var prev:int=station.gallery.riders.boarded+station.gallery.riders.alighted
 var next:=look.limit_length(minf(look.length()*2.2,1.0))
 station.stick=next.rotated(station.yaw)
 var t:=Time.get_ticks_usec();station._advance(DT);var usecs:=Time.get_ticks_usec()-t
 station.stick=Vector2.ZERO;whole.append(usecs)
 if n>=120:high.append(usecs)
 if n>=120 and movers>=6:work.append(usecs)
 if station.handover_count!=ref:seam.append(usecs)
 exchange+=int(station.gallery.riders.boarded+station.gallery.riders.alighted>prev)
func _to(world:Vector2)->bool:
 for i in 1150:
  var d:Vector2=world-(Vector2(station.pose)+Vector2(station.gallery.origin,0.))
  if d.length()<.13:return true
  _frame(d)
 return false
func _run()->void:
 Input.emulate_mouse_from_touch=true;root.size=Vector2i(960,540)
 g=Game.new();game=g;root.add_child(g);await process_frame
 var until:=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if g.level==null or g.mode=="loading":quit(1);return
 var pick:Dictionary=g.transit_network.stop("metro:zone-4-3")
 g.resume();g.money=400;g.sound.muted=true;g.strategy.state.time=690.
 var street:Vector2=pick.get("street_entrance",pick.position)
 g.player.position=street;g.level.stream_at(street,true);g.camera.reset_smoothing();g.camera.force_update_scroll();g.external_action_age=0.
 await _frames();await _tap(g.view.hud.transit_button,"station via real street HUD");await _frames();station=g.separated
 if not station:quit(1);return
 station.set_process(false);camera_id=station.camera.get_instance_id();active_flow=station.gallery.riders.get("flow")
 if not _walk(Vector2(0.,.1)) or not _walk(Vector2(-3.55,-1.23)):quit(1);return
 await _tap(station.action,"fare")
 if not station.ticket or not _walk(Vector2(0.,.1)) or not _walk(Vector2(0.,4.7)) or not _walk(Vector2(0.,20.1)):quit(1);return
 for i in 12:
  var si:int=1 if station.services_plan.hall==0 else -1
  var x0:float=station.gallery.origin
  for c in station.rail_clocks:
   for row in c.entries:
    if row.get("alight_only",false):border_rows+=1
  # Alternate service at the same territory boundary, both directions, no spawn injection.
  for j in 870:_frame(Vector2.ZERO)
  for point in [Vector2(si*20.,20.05),Vector2(si*20.,10.),Vector2(si*40.,10.),Vector2(si*40.,20.05),Vector2(si*60.,20.05)]:
   if not _to(Vector2(x0,0.)+point):print("stuck ",i,station.pose,point);quit(1);return
 _print_result("complete",whole);_print_result(">=120 on platform",high);_print_result(">=120 plus 6+ moving",work);_print_result("individual streamed hall switches",seam)
 print("PEAK platform=",max_platform," total=",max_total," walkers=",max_movers," interline=",max_transfer," seam=",seam.size()," frontier services=",border_rows," service completions=",exchange)
 quit(0 if max_platform>=120 and seam.size()==12 and border_rows>0 else 1)
