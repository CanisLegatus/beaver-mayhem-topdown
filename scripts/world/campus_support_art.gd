extends RefCounted

const ART="district_streets/"
const Layouts=preload("res://scripts/world/layouts.gd")

static func decorate(g,keep_existing:bool):
 # Keep quest and store furniture collision positions. Supply purpose-built
 # furniture for the small campus houses and stores with no authored plan.
 if keep_existing and not g.furniture.is_empty():return
 var data:Dictionary=g.data
 var bounds=Rect2(Vector2.ZERO,data.rect.size).grow(-12)
 var slots=[]
 var occupations=["campus_bunk","campus_counter","campus_locker","campus_console"] if data.type in ["house","cabin","mansion"] else ["campus_counter","campus_locker","campus_console","campus_counter"]
 for size in [Vector2(35,51),Vector2(56,29),Vector2(29,40),Vector2(39,26)]:
  var placed=false
  for axis in [12.0,86.0,145.0]:
   for side in [0,1]:
    var x:float=bounds.position.x+8 if side==0 else bounds.end.x-size.x-8
    var y:float=bounds.position.y+axis
    var r=Rect2(x,y,size.x,size.y)
    if not bounds.encloses(r) or r.grow(20).has_point(g.door_position):continue
    if data.cells.size()>0 and not [r.position,r.end-Vector2.ONE,r.get_center()].all(func(p):return Layouts.contains(data,p)):continue
    if g.walls.any(func(w):return w.grow(10).intersects(r)):continue
    if slots.any(func(f):return f.rect.grow(19).intersects(r)):continue
    slots.append({"rect":r,"type":occupations[slots.size()]})
    placed=true
    break
   if placed:break
 if slots.size()>=2:g.furniture=slots

static func roof(c,data:Dictionary,bank)->bool:
 var service=data.type not in ["house","cabin","mansion"]
 var asset=bank.get_texture(ART+("sx_support_cargo" if service else "sx_support_module"))
 var area=Rect2(Vector2.ZERO,data.rect.size)
 if not asset:return false
 if data.get("cells",[]).is_empty():
  c.draw_texture_rect(asset,area,false)
 else:
  for cell in data.cells:
   var tile=Rect2(Vector2(cell)*40,Vector2.ONE*40)
   c.draw_texture_rect_region(asset,tile,Rect2(tile.position/area.size*asset.get_size(),tile.size/area.size*asset.get_size()))
 return true

static func interior(c,data:Dictionary,plan_walls:Array,fixtures:Array,bank):
 var bounds=Rect2(Vector2.ZERO,data.rect.size)
 var tiles=data.get("cells",[])
 if tiles.is_empty():
  floor_tile(c,bounds,Color("586872"))
  for row in range(24,int(bounds.size.y),24):c.draw_line(Vector2(0,row),Vector2(bounds.end.x,row),Color("354951"),1)
 else:
  for cell in tiles:
   var tile=Rect2(Vector2(cell)*40,Vector2.ONE*40)
   floor_tile(c,tile,Color("586872").lightened(float(posmod(cell.x*13+cell.y*9,6))*.022))
 for wall in plan_walls:
  c.draw_rect(wall,Color("243239"))
  c.draw_rect(wall.grow(-1),Color("a1aeaf"))
 for item in fixtures:
  var r:Rect2=item.rect
  c.draw_rect(Rect2(r.position+Vector2(3,3),r.size),Color(.08,.15,.19,.50))
  var key:String=item.type
  var deck=bank.get_texture(ART+("sx_support_bunk" if key in ["bed","campus_bunk"] else "sx_support_counter"))
  if key in ["wardrobe","campus_locker"]:
   c.draw_rect(r,Color("879c9f"))
   c.draw_rect(r.grow(-2),Color("435b66"),false,1)
   c.draw_line(r.position+Vector2(4,5),r.end-Vector2(4,r.size.y-5),Color("84d2cf"),1.4)
  elif deck:c.draw_texture_rect(deck,r,false)

static func floor_tile(c,r:Rect2,ink:Color):
 c.draw_rect(r,ink)
 c.draw_rect(r.grow(-.8),Color(.14,.25,.28,.53),false,1)
 c.draw_line(r.position+Vector2(4,3),r.position+Vector2(12,3),Color(.56,.72,.74,.34),1)
