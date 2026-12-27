extends SceneTree
const Coast=preload("res://scripts/world/north_coast.gd")
const Geometry=preload("res://scripts/world/chunk_geometry.gd")
var total:=0
var failed:=0
func check(ok:bool,message:String)->void:
 total+=1
 if not ok:failed+=1;printerr("FAIL ",message)
func _initialize()->void:
 var ids:={}
 for row:Dictionary in Coast.ports():
  check(not ids.has(row.id),"unique service id")
  ids[row.id]=true
  check(Coast.port(row.id)==row,"stable lookup")
  check(not Coast.water(row.entry,18.),"entry dry")
  check(not Coast.water(row.berth,8.),"berth deck walkable")
  check(Coast.water(row.berth+Vector2(210,-55),8.),"water next to deck")
  var cell:=Vector2i((row.berth/800.).floor())
  var bodies:=Coast.barriers(cell)
  var blocked:=false
  for poly:PackedVector2Array in bodies:blocked=blocked or Geometry2D.is_point_in_polygon(row.berth,poly)
  check(not blocked,"deck not blocked by physical sea collider")
 check(ids.size()==5 and Coast.port("north-harbor-authority").berth==Vector2(103200,-1360),"five harbors and shared berth")
 check(Coast.water(Vector2(1000,-10000)),"open ocean")
 check(Coast.page(Vector2i(16,-12)).coastal and Coast.page(Vector2i(16,-12)).buildings.is_empty(),"sea page has no buildings")
 check(Coast.NORTH==-22400. and Coast.BERTH_WORLD.y-Coast.OFFSHORE_RANGE>Coast.NORTH,"20km maritime range has 1.04km atlas buffer")
 for deck:Rect2 in Coast.decks():check(deck.position.y>Coast.OPEN_WATER_END,"deep water shortcut cannot swallow a pier")
 for x in [0,26,64,129,192,234,256]:
  for y in range(Coast.MIN_ROW,-3):
   var cell:=Vector2i(x,y)
   var at:=Vector2(cell)*800.+Vector2(400.,400.)
   var page:=Coast.page(cell)
   check(page.water_only and page.props.is_empty() and page.enemy_spawns.is_empty() and page.buildings.is_empty(),"sea page generated without land resources")
   var polygons:=Coast.barriers(cell)
   check(polygons.size()==1 and polygons[0].size()==4 and Geometry2D.is_point_in_polygon(at,polygons[0]),"single deep sea barrier rectangle")
   var geometry=Geometry.prepare(page,0)
   check(geometry.reachable.is_empty() and geometry.decorations.is_empty() and geometry.nav.is_point_solid(Vector2i(0,0)) and geometry.nav.is_point_solid(Vector2i(19,19)),"deep sea uses filled nav, no generated decoration")
 var offshore:=Coast.BERTH_WORLD-Vector2(0,Coast.OFFSHORE_RANGE)
 check(Coast.water(offshore) and Coast.page(Vector2i((offshore/Coast.CHUNK).floor())).water_only,"20km offshore actual ocean")
 for x in range(0,205600,800):
  var y:=int(floorf(Coast.coast_y(x)/800.))
  var left:=Vector2(float(x)-.02,Coast.coast_y(x)+30.)
  var right:=left+Vector2(.04,0.)
  check(not Coast.water(left) and not Coast.water(right),"dry coast at page seam")
  var dry_deck:=false
  for deck:Rect2 in Coast.decks():dry_deck=dry_deck or deck.has_point(right-Vector2(0,60))
  if not dry_deck:check(Coast.water(left-Vector2(0,60)) and Coast.water(right-Vector2(0,60)),"wet coast at page seam")
  else:check(not Coast.water(right-Vector2(0,60)),"pier remains dry at page seam")
  var covered:=false
  var at:=Vector2(x+100.,Coast.coast_y(x+100.)-25.)
  var cell:=Vector2i((at/800.).floor())
  for poly:PackedVector2Array in Coast.barriers(cell):covered=covered or Geometry2D.is_point_in_polygon(at,poly)
  check(covered==Coast.water(at),"physical collision agrees on coast raster")
 var features=Coast.landmarks()
 for i in features.size():
  var row:Dictionary=features[i]
  var lot:Rect2=row.lot
  for at:Vector2 in [lot.position,lot.position+Vector2(lot.size.x,0),lot.end,lot.position+Vector2(0,lot.size.y)]:
   check(not Coast.water(at),"landmark "+row.id+" footprint dry")
  check(Coast.structure_blocked(lot.get_center()) and not Coast.structure_blocked(row.door,3.),"physical footprint and door "+row.id)
  for j in range(i):check(not lot.intersects(features[j].lot),"nonintersecting authored footprints")
 print("NORTH COAST: ",total-failed,"/",total)
 quit(int(failed>0))
