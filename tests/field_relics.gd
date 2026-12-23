extends SceneTree
const Core=preload("res://scripts/equipment/relic_field.gd")
class Domain:
 var p:=Vector2.ZERO
 var wall:=INF
 var people:Dictionary={}
 var hits:Dictionary={}
 var pushes:Dictionary={}
 var events:Array=[]
 func origin():return p
 func targets(_o,_r):return people.keys()
 func resolve_echo(token,_at):return token if people.has(token) else null
 func key(t):return t
 func where(t):return people[t]
 func radius(_t):return 7.
 func clear(a,b):return (a.x<wall)==(b.x<wall)
 func clip(a,b):return b if clear(a,b) else a.lerp(b,(wall-a.x)/(b.x-a.x))
 func pull(delta):
  if not clear(p,p+delta):return false
  p+=delta;return true
 func hit(t,n,v):
  hits[t]=int(hits.get(t,0))+n;pushes[t]=v
  return true
 func fx(id,o,v,r,l):events.append([id,o,v,r,l])

var failed:=0
var checks:=0
func check_it(b:bool,label:String):
 checks+=1
 if not b:failed+=1;printerr("FAIL ",label)
func ticks(c,d,n):for i in n:c.step(1./60.,d)
func setup():return [Core.new(),Domain.new()]
func _initialize():
 var c=Core.new();var d=Domain.new();var f:=Vector2.RIGHT
 d.people={1:Vector2(70,0),2:Vector2(90,17),3:Vector2(220,0)}
 check_it(c.cast("stump",f,d) and c.active.size()==5,"five distinct trajectories")
 ticks(c,d,25);check_it(d.hits.has(1) and d.hits.has(2) and not d.hits.has(3),"short fan spreads and expires")
 c.reset();d.hits.clear();d.people.clear();d.wall=126
 c.cast("willow",f,d);ticks(c,d,25);check_it(c.anchor!=null and c.anchor.x<126,"anchor on near wall face")
 c.cast("willow",f,d);ticks(c,d,35);check_it(d.p.x>80 and d.p.x<126,"second cast pulls player without crossing wall")
 c.reset();d.p=Vector2.ZERO;d.wall=INF;d.people={1:Vector2(46,8),2:Vector2(116,0)};d.hits.clear()
 c.cast("shift",f,d);ticks(c,d,20);var outbound:float=c.active[0].pos.x
 ticks(c,d,9);check_it(c.active[0].pos.x<outbound,"throw arcs back toward holder")
 ticks(c,d,20);check_it(c.active.is_empty() and d.hits.has(2),"return completes, long target hit")
 c.reset();d.hits.clear();d.people={1:Vector2(125,10),2:Vector2(95,90)}
 c.cast("horn",f,d);check_it(d.pushes[1].length()>100 and not d.hits.has(2),"sonic cone shoves, sides clear")
 c.reset();d.hits.clear();d.people={1:Vector2(80,0),2:Vector2(110,40),3:Vector2(140,106)}
 c.cast("arc",f,d);check_it(d.hits.size()==2 and d.hits.has(1) and d.hits.has(2),"chain strictly one neighbor")
 c.reset();d.wall=100;d.hits.clear();c.cast("arc",f,d);check_it(d.hits.size()==1,"wall blocks chained arc")
 c.reset();d.hits.clear();d.wall=INF;d.people={1:Vector2(6,-80),2:Vector2(6,80),3:Vector2(-80,0)}
 c.cast("perigee",f,d);ticks(c,d,4);check_it(d.hits.has(1) and not d.hits.has(2),"sweep reaches upper flank first")
 ticks(c,d,24);check_it(d.hits.has(2) and not d.hits.has(3),"semicircle excludes rear")
 c.reset();d.hits.clear();d.people={1:Vector2(58,90),2:Vector2(135,0),3:Vector2(212,-85),4:Vector2(95,0),5:Vector2(135,120)}
 c.cast("choir",f,d);ticks(c,d,16);check_it(d.hits.is_empty(),"warning before choir")
 ticks(c,d,17);check_it(d.hits.size()==1,"first band only")
 ticks(c,d,48);check_it(d.hits.size()==3 and not d.hits.has(4) and not d.hits.has(5),"three bands leave real safe gaps")
 c.reset();d.hits.clear();d.people={1:Vector2(80,0)}
 c.cast("widow",f,d);check_it(c.marks.has(1),"first hit writes mark")
 ticks(c,d,24);d.people[1]=Vector2(70,80);c.cast("widow",f,d);check_it(not c.marks.has(1) and d.hits[1]==44,"second consumes mark once")
 c.reset();d.hits.clear();d.people={};c.cast("can13",f,d);ticks(c,d,10)
 var before:Vector2=c.active[0].dir;c.cast("perigee",Vector2(1,.4),d);check_it(c.active[0].dir!=before,"can batted by ordinary field attack")
 ticks(c,d,18);check_it(c.active[0].speed<415.0,"ricochet loses speed");ticks(c,d,50)
 d.people={1:c.active[0].pos+Vector2(8,0)};ticks(c,d,25);check_it(d.hits.has(1) and c.active.is_empty(),"telegraphed bite resolves")
 c.reset();d.people={1:Vector2(88,0)};d.hits.clear()
 var n:=0
 while not c.cooling and n<12:
  c.cast("furnace",f,d);ticks(c,d,9);n+=1
 check_it(c.cooling and not c.cast("furnace",f,d),"overheat is a hard stop")
 ticks(c,d,140);check_it(not c.cooling and c.cast("furnace",f,d),"can restart when cooled")
 c.reset();check_it(not c.cast("unknown",f,d) and not c.cast("stump",Vector2.ZERO,d),"invalid input has no side effects")
 print("FIELD RELICS: ",checks-failed,"/",checks)
 quit(1 if failed else 0)

