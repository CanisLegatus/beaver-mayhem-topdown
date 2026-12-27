extends SceneTree
# Drive the actual HUD attached to the main scene; force legacy full-layout
# branch only in the timing comparison, not in production.
const Game=preload("res://scenes/main.tscn")
const Octants=preload("res://scripts/visual/octant_art.gd")
var checks:=0
var failures:=0
func verify(value:bool,msg:String)->void:
 checks+=1
 if not value:failures+=1;printerr("FAIL ",msg)
func _initialize():run.call_deferred()
func run():
 root.size=Vector2i(960,540)
 var g=Game.instantiate();root.add_child(g)
 while g.level==null or g.mode=="loading":await process_frame
 assert(g.level.model.generation==12)
 g.resume()
 var h=g.view.hud
 var arc=h.arc
 var area:=Rect2(0,0,960,540)
 h.layout(area)
 var initial:Vector2=arc.centers.primary
 h.layout(Rect2(10,20,1160,540))
 verify(arc.centers.primary!=initial and g.controls.touch_area==Rect2(10,20,1160,540),"safe-area/viewport resize updates arc and touch geometry")
 h.layout(area)
 verify(arc.centers.primary==initial,"return to original viewport")
 g.controls.left_id=3;g.controls.left_origin=Vector2(12,18)
 h.layout(area)
 verify(g.controls.left_origin==Vector2(12,18),"live gesture preserved with unchanged layout")
 g.controls.left_id=-1;h.layout(area)
 verify(g.controls.left_origin==h.position+h.stick_home(false)*h.scale.x,"released stick recentres on unchanged layout")
 arc.refresh_context()
 var prior: Array=arc.last_context.duplicate(true)
 h.interact.text="E · ОТКРЫТЬ";h.interact.visible=true;arc.refresh_context()
 verify(prior!=arc.last_context,"context label invalidates arc")
 prior=arc.last_context.duplicate(true)
 g.equipment.combat=not g.equipment.combat;arc.refresh_context()
 verify(prior!=arc.last_context,"combat mode invalidates arc")
 prior=arc.last_context.duplicate(true)
 g.equipment.quick[0]=6;arc.refresh_context()
 verify(prior!=arc.last_context,"in-place quick slot change invalidates arc")
 prior=arc.last_context.duplicate(true)
 g.equipment.coat=(g.equipment.coat+1)%g.equipment.COATS.size();arc.refresh_context()
 verify(prior!=arc.last_context,"outfit invalidates arc")
 for key in Octants.COMMON_SURFACE:
  verify(Octants.sheets.has(key) and not Octants.surface_requests.has(key),"surface sheet available by first playable frame "+key)
 var a:Array=[];var b:Array=[]
 for i in 2000:
  var t:=Time.get_ticks_usec()
  h._layout_area=Rect2();h.layout(area);a.append(Time.get_ticks_usec()-t)
  t=Time.get_ticks_usec()
  h.layout(area);b.append(Time.get_ticks_usec()-t)
 a.sort();b.sort()
 print("HUD_LAYOUT_DIFF p95_us=",a[int(a.size()*.95)]," → ",b[int(b.size()*.95)]," median=",a[a.size()/2]," → ",b[b.size()/2])
 print("WORLD HUD BUDGET ",checks-failures,"/",checks)
 g.queue_free();await process_frame;quit(0 if failures==0 else 1)
