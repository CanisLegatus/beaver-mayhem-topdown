extends SceneTree
const Quarter=preload("res://scripts/world/quarter_dressing.gd")
const Catalog=preload("res://scripts/world/building_theme_catalog.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
var checked:=0
var failed:=0

class LocalRoads:
 var edges:=[{"a":Vector2(0.,435.),"b":Vector2(410.,435.),"width":83.},
  {"a":Vector2(410.,435.),"b":Vector2(800.,435.),"width":83.},
  {"a":Vector2(410.,435.),"b":Vector2(410.,800.),"width":68.}]
 func nearby_segments(_cell):return edges

class SiteFixture:
 var world_seed:=13
 var generation:=9
 var faction:="redneck"
 var country:=LocalRoads.new()
 var bases={}
 var spawn:=Vector2(-900.,-500.)
 var tavern={"position":Vector2(-1000.,-400.)}
 var trump={"position":Vector2(-1100.,-300.)}
 var chunks={Vector2i.ZERO:{"cell":Vector2i.ZERO,"props":[],"buildings":[]}}
 var district_plans={"zone":{"parcels":[]}}
 func owner_at(_c):return faction
 func province(_c):return "zone"
 func flooded(_r):return false
 func cell_seed(cell,n):return world_seed*1378907+cell.x*15237+cell.y*7751+n*23711

func _check(ok:bool,label:String)->void:
 checked+=1
 if not ok:
  failed+=1
  if failed<=20:printerr("FAIL district dressing: ",label)

func _initialize():run.call_deferred()

func run()->void:
 for f:String in Quarter.PALETTES:
  var counts:={"kiosk":0,"garden":0,"pavement":0}
  for seed_ in range(33):
   for role:String in ["exchange","civic","centre","workers"]:
    var fixture:=SiteFixture.new()
    fixture.faction=f;fixture.world_seed=seed_
    var stop:={"position":Vector2(666.,212.),"mode":"bus"}
    var sites:=Quarter.mark(fixture,Vector2i.ZERO,role,[stop])
    var bins:=0
    for s:Dictionary in sites:
     var kind:String=s.render_variant
     _check(s.faction==f and Quarter.fits(fixture,Vector2i.ZERO,s,[stop]),"dry art placement before street "+f+"/"+kind)
     for row:Dictionary in Quarter.prop_rows(s):
      _check(s.rect.encloses(Obstacles.prop_bounds(row)),"art object uses portrait footprint")
     if kind=="trash":bins+=1
     if counts.has(kind):counts[kind]+=1
     if kind=="kiosk":
      _check(role=="exchange" and not Catalog.footprint(f,"kiosk").has_entry,"open kiosk is not a spoof portal")
    _check(bins<=1,"single bin")
    var native:=Quarter.install(fixture,Vector2i.ZERO,role,[stop])
    var data:Dictionary=fixture.chunks[Vector2i.ZERO]
    var stable_count:int=data.props.size()
    _check(native==Quarter.install(fixture,Vector2i.ZERO,role,[stop]) and data.props.size()==stable_count,"repeat hook keeps native prop count")
   var reserve:=SiteFixture.new()
   reserve.faction=f;reserve.world_seed=seed_
   reserve.district_plans.zone.parcels=[{"id":"known-bin-other-chunk","use":"trash","cell":Vector2i.ONE,"footprint":Rect2(100.,110.,37.,37.)}]
   _check(not Quarter.mark(reserve,Vector2i.ZERO,"centre").any(func(r):return r.render_variant=="trash"),"planned bin in another same quarter chunk prevents extra")
   reserve.district_plans.zone={"cell":Vector2i.ONE,"parcels":[]}
   _check(not Quarter.mark(reserve,Vector2i.ZERO,"centre").any(func(r):return r.render_variant=="trash"),"non-primary parcel cell cannot allocate a second fallback")
  print("Themed exterior ",f," ",counts)
  _check(counts.kiosk>=30 and counts.garden>=57 and counts.pavement>=60,"three characterful typical settings legal")
 print("Dressing shapes ",checked," checks, ",failed," failures")
 quit(1 if failed else 0)
