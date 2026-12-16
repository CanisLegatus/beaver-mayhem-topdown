extends SceneTree
const Quarter=preload("res://scripts/world/quarter_dressing.gd")
const Original=preload("res://tests/quarter_dressing_styles.gd")
const Game=preload("res://scripts/game.gd")
var checks:=0
var fails:=0

# Synthetic terrain models a bank at x=190 while the same legal reservations
# from the native fitter still apply. Generate the identical seeds on control.
class CreekFixture extends Original.SiteFixture:
 var dry_control:=false
 func flooded(r):return not dry_control and r.position.x<190.

func _initialize():run.call_deferred()

func _check(ok:bool,label:String):
 checks+=1
 if not ok:
  fails+=1
  if fails<25:printerr("FAIL green ground: ",label)

func _baseline()->void:
 var preferred:=0
 var dry:=0
 var boxes:=0
 for seed_ in 29:
  var fixture:=CreekFixture.new();fixture.world_seed=seed_;fixture.faction="beaver"
  for p:Dictionary in Quarter.mark(fixture,Vector2i.ZERO,"civic"):
   if p.render_variant not in ["garden","flowerbed"]:continue
   _check(not fixture.flooded(p.rect.grow(8.)),"wet draw still on dry land")
   if p.get("moist_margin",false):
    preferred+=1
    _check(fixture.flooded(p.rect.grow(80.)),"moist flag comes from terrain, not RNG")
   _check(Quarter.prop_rows(p).is_empty(),"damp greens do not create obstacles")
  fixture.dry_control=true
  for p:Dictionary in Quarter.mark(fixture,Vector2i.ZERO,"civic"):
   if p.render_variant not in ["garden","flowerbed"]:continue
   dry+=1
   _check(not p.get("moist_margin",false),"dry control never claims river plants")
  fixture.faction="spacex"
  var b:Dictionary={"type":"workshop","rect":Rect2(309,155,160,160),"id":"work-real"}
  fixture.chunks[Vector2i.ZERO].buildings=[b]
  for p:Dictionary in Quarter.mark(fixture,Vector2i.ZERO,"research"):
   if p.render_variant!="work_box":continue
   boxes+=1
   _check(p.host_id==b.id and p.host_rect==b.rect,"one real workshop host")
   _check(Quarter.fits(fixture,Vector2i.ZERO,p) and Quarter.prop_rows(p).is_empty(),"shallow side box is passable")
  fixture.chunks[Vector2i.ZERO].buildings=[]
  _check(Quarter.mark(fixture,Vector2i.ZERO,"research").is_empty(),"no tech planters materialize without workplace")
  fixture.faction="redneck"
  var centre:=Quarter.mark(fixture,Vector2i.ZERO,"centre").filter(func(r):return r.render_variant=="flowerbed")
  var suburb:=Quarter.mark(fixture,Vector2i.ZERO,"suburb").filter(func(r):return r.render_variant=="flowerbed")
  _check(centre.size()==2 and suburb.size()<=1,"centre is deliberately more planted than suburb")
 _check(preferred>=45 and dry==58 and boxes==58,"wet greens/ecology and tech shade on fixture")
 print("Green fixtures planted=",preferred," dry control=",dry," boxes=",boxes)

func _native()->void:
 root.size=Vector2i(960,540)
 var g=Game.new();root.add_child(g);await process_frame
 var m=g.level.model
 var covered:Dictionary={"beaver_wet":0,"beaver_dry":0,"spacex_boxes":0}
 for id:String in m.district_plans:
  var plan:Dictionary=m.district_plans[id]
  var cells:Dictionary={plan.cell:true}
  for parcel in plan.parcels:
   if parcel.get("cell") is Vector2i:cells[parcel.cell]=true
  for cell:Vector2i in cells:
   var chunk:Dictionary=m.chunks[cell]
   for at:Dictionary in chunk.get("quarter_art_sites",[]):
    if at.faction=="beaver" and at.render_variant in ["garden","flowerbed"]:
     var key:="beaver_wet" if at.get("moist_margin",false) else "beaver_dry"
     covered[key]+=1
     _check(not m.flooded(at.rect.grow(8.)) and Quarter.prop_rows(at).is_empty(),"native beaver garden stays dry/passable")
     if key=="beaver_wet":_check(m.flooded(at.rect.grow(80.)),"native moist garden near real river")
    if at.render_variant=="work_box":
     covered.spacex_boxes+=1
     _check(at.faction=="spacex" and Quarter.prop_rows(at).is_empty(),"native tech planting shallow")
     _check(chunk.buildings.any(func(p):return p.get("id","")==at.host_id and p.rect==at.host_rect),"native workplace actually owns narrow box")
 print("Native green seed=",g.world_seed," sites=",covered)
 _check(covered.beaver_wet+covered.beaver_dry>0,"generated beaver green area exists")
 _check(covered.spacex_boxes>0,"generated tech workplace got planters")
 g.queue_free();await process_frame

func run()->void:
 _baseline()
 if "--native" in OS.get_cmdline_user_args():await _native()
 print("Quarter greenery ",checks," checks, ",fails," failures")
 quit(1 if fails else 0)
