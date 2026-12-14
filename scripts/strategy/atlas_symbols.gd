extends RefCounted

const PLAYER=Color("81e5ff")
const TARGET=Color("ffd249")
const HQ=Color("ffe09c")
const BATTLE=Color("ff6b52")
const RESERVE=Color("a6ffb8")
const SERVICE=Color("f0bd76")
const OPEN=Color("85f1b4")
const CLOSED=Color("e9a459")
const RESIDENT=Color("dfb9f0")
const SUPPLY=Color("80efd7")

static func draw_mark(canvas:CanvasItem,kind:String,point:Vector2):
 match kind:
  "player":
   canvas.draw_circle(point,5,PLAYER)
  "target":
   canvas.draw_circle(point,4,TARGET)
  "home":
   canvas.draw_circle(point,8,Color("#173438"))
   canvas.draw_colored_polygon(PackedVector2Array([point+Vector2(-6,0),point+Vector2(0,-6),point+Vector2(6,0),point+Vector2(4,0),point+Vector2(4,5),point+Vector2(-4,5),point+Vector2(-4,0)]),Color("#8df7d4"))
  "hq":
   canvas.draw_rect(Rect2(point-Vector2(3,3),Vector2(6,6)),HQ)
  "battle":
   canvas.draw_rect(Rect2(point-Vector2(6,6),Vector2(12,12)),Color(BATTLE,.22))
   canvas.draw_rect(Rect2(point-Vector2(6,6),Vector2(12,12)),BATTLE,false,2)
  "reserve":
   canvas.draw_line(point-Vector2(10,0),point+Vector2(7,0),RESERVE,2,true)
   canvas.draw_polyline(PackedVector2Array([point+Vector2(3,-4),point+Vector2(8,0),point+Vector2(3,4)]),RESERVE,1.4,true)
  "service":
   canvas.draw_rect(Rect2(point-Vector2(3,3),Vector2(6,6)),SERVICE,false,1)
  "open","closed":
   canvas.draw_colored_polygon(PackedVector2Array([point+Vector2(0,-4),point+Vector2(4,0),point+Vector2(0,4),point+Vector2(-4,0)]),OPEN if kind=="open" else CLOSED)
  "resident":
   canvas.draw_circle(point,2,RESIDENT)
  "supply":
   canvas.draw_rect(Rect2(point-Vector2(3,2),Vector2(6,4)),SUPPLY)
  "attacker":
   canvas.draw_colored_polygon(PackedVector2Array([point+Vector2(-4,-2),point+Vector2(7,-2),point+Vector2(10,0),point+Vector2(7,2),point+Vector2(-4,2)]),Color("ecf4ff"))
   canvas.draw_line(point+Vector2(-4,-5),point+Vector2(-4,5),Color("ffc94e"),2,true)
   canvas.draw_line(point+Vector2(-7,0),point+Vector2(-4,0),Color("a67839"),3,true)
  "defender":
   canvas.draw_polyline(PackedVector2Array([point+Vector2(-6,-6),point+Vector2(6,-6),point+Vector2(5,2),point+Vector2(0,7),point+Vector2(-5,2),point+Vector2(-6,-6)]),HQ,1.5,true)
