extends Node2D
## Bounded immediate VFX; no per-frame particles/nodes or accumulating sprites.
const Parts=preload("res://scripts/equipment/relic_regions.gd").PARTS
const Atlas=preload("res://assets/equipment/relics.png")
var driver
func _sprite(id:String,at:Vector2,rot:float,h:float):
 var src:=Rect2(Parts[id][0]);var size:=src.size*h/maxf(src.size.x,src.size.y)
 draw_set_transform(at,rot,Vector2.ONE)
 draw_texture_rect_region(Atlas,Rect2(size*-.5,size),src)
 draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
func _fan(o:Vector2,v:Vector2,r:float,half:float,inner:float,col:Color):
 var points:=PackedVector2Array()
 # Triangulate in effect-local space: the x30 world's six-digit coordinates
 # otherwise collapse small arcs at float precision and produce bad polygons.
 draw_set_transform(o,v.angle(),Vector2.ONE)
 for i in 17:points.append(Vector2.from_angle(-half+2.*half*i/16.)*r)
 for i in range(16,-1,-1):points.append(Vector2.from_angle(-half+2.*half*i/16.)*inner)
 draw_colored_polygon(points,col)
 draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
func _draw():
 if not is_instance_valid(driver):return
 var c=driver.core
 if c.anchor!=null:
  var o:Vector2=driver.origin();var a:Vector2=c.anchor
  draw_line(o,a,Color("#95764c"),2.,true);draw_arc(a,8,0,TAU,20,Color("#a8d661"),2,true)
 for row in c.marks.values():draw_arc(row.at,20,-2.7,.45,16,Color("#f3629c"),2.0,true)
 for p in c.active:
  var o:Vector2=p.pos;var d:Vector2=p.dir;var age:float=p.age
  match p.type:
   "stump":
    draw_line(o-d*14,o,Color("#cdab68"),2.5,true)
    draw_circle(o,4.2,Color("#8b4e24"));draw_line(o-d*2,o+d*2,Color("#ffce78"),2.,true)
   "willow":
    draw_line(p.start,o,Color("#b7975a"),3.,true);draw_circle(o,5.,Color("#aace6d"))
   "shift":_sprite("shift",o,age*16.,51.)
   "can13":
    var z:=absf(sin(age*PI/.23))*maxf(0,14.-age*10)
    draw_circle(o,11,Color(0,0,0,.27));_sprite("can13",o+Vector2.UP*z,sin(age*8.)*.25,31.)
    if p.timer<.54:draw_arc(o,65,0,TAU,36,Color(1,.38,.16,.7),2.5,true)
   "perigee":
    var a:=d.rotated(-PI*.5+PI*clampf(age/.35,0,1))
    _fan(o,a,109,.17,78,Color(.42,.89,1,.75));draw_arc(o,110,a.angle()-.17,a.angle()+.17,10,Color.WHITE,2.,true)
   "choir":
    for j in 3:
     if j<=p.stage:continue
     var center:Vector2=p.start+d*(58+j*77)
     draw_line(center-d.orthogonal()*98,center+d.orthogonal()*98,Color(.7,.57,.99,.44),2,true)
 for e in driver.recent:
  var f:float=clampf(e.left/e.life,0,1);var o:Vector2=e.o;var v:Vector2=e.v;var r:float=e.r
  match e.kind:
   "horn":draw_arc(o,r*lerpf(.18,1.,1.-f),v.angle()-.50,v.angle()+.50,20,Color(1,.76,.35,f),3.,true)
   "furnace":_fan(o,v,r,.43,3.,Color(1,.37,.09,f*.32));_fan(o,v,r*.77,.27,2.,Color(1,.8,.25,f*.60))
   "widow","echo":_fan(o,v,r,.66,r*.74,Color(.95,.16,.31,f))
   "arc":
    var dx:=v-o;var perp:=dx.orthogonal().normalized()*7.
    draw_polyline(PackedVector2Array([o,o+dx*.32+perp,o+dx*.60-perp,v]),Color(.56,.94,1,f),3.,true)
   "band":draw_line(o-v.orthogonal()*r,o+v.orthogonal()*r,Color(.81,.57,1,f*.75),20.*f+2,true)
   "bite","vent":draw_arc(o,r*(1.05-f*.4),-PI*.92,PI*.92,32,Color(1,.43,.21,f),4.,true)
   "tether":draw_line(o,v,Color(.84,.9,.42,f),3,true)

