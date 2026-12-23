extends RefCounted
## Deterministic, bounded state for fictional field relics, shared by street and room.
## All positions are in street units. A domain supplies collisions and legal damage.
const IDS=["stump","willow","shift","horn","arc","perigee","choir","widow","can13","furnace"]
const GAP={"stump":0.40,"willow":0.23,"shift":0.55,"horn":0.83,"arc":0.52,"perigee":0.40,"choir":1.40,"widow":0.34,"can13":1.25,"furnace":0.14}
var active:Array=[]
var heat:=0.0
var cooling:=false
var clock:=0.0
var ready_at:Dictionary={}
var marks:Dictionary={}
var anchor:Variant=null
var anchor_until:=0.0
var pulling:=false

func reset():
 active.clear();ready_at.clear();marks.clear()
 heat=0.0;cooling=false;anchor=null;pulling=false;clock=0.0

func cast(id:String,aim:Vector2,d)->bool:
 if id not in IDS or aim.is_zero_approx() or clock<float(ready_at.get(id,0.0)):return false
 var origin:Vector2=d.origin()
 var dir:=aim.normalized()
 if id=="furnace" and cooling:return false
 if id=="shift" and active.any(func(q):return q.type=="shift"):return false
 if id=="willow" and active.any(func(q):return q.type=="willow"):return false
 ready_at[id]=clock+float(GAP[id])
 # A close strike bats away a live can before its warning ring resolves.
 if id in ["perigee","shift","stump","widow"]:
  for p in active:
   if p.type=="can13" and _arc(origin,dir,p.pos,95,1.15) and d.clear(origin,p.pos):
    p.dir=dir;p.speed=415.0;p.timer=maxf(p.timer,0.42)
 match id:
  "stump":
   for spread in [-0.24,-0.12,0.0,0.12,0.24]:
    _launch(id,origin,dir.rotated(spread),.30,540)
  "willow":
   if anchor!=null:
    pulling=true
    d.fx("tether",origin,anchor,14.0,.22)
   else:_launch(id,origin,dir,.37,625)
  "shift":
   _strike(d,origin,dir,85,1.12,14,30)
   _launch(id,origin,dir,.59,470)
  "horn":
   _strike(d,origin,dir,212,.50,5,170)
   d.fx(id,origin,dir,212.0,.37)
  "arc":
   var a=_first(d,origin,dir,235,.30)
   if a!=null:
    var at:Vector2=d.where(a)
    if d.hit(a,19,Vector2.ZERO):
     d.fx(id,origin,at,2.0,.2)
     var next=_closest(d,at,104,a)
     if next!=null and d.hit(next,11,Vector2.ZERO):d.fx(id,at,d.where(next),1.0,.25)
   else:d.fx(id,origin,d.clip(origin,origin+dir*72),1.0,.14)
  "perigee":
   _launch(id,origin,dir,.35,0)
  "choir":
   _launch(id,origin,dir,1.22,0)
  "widow":
   d.fx(id,origin,dir,132.0,.27)
   # The reflection stays where it was cast. Aim there, not at a moving silhouette.
   var echo_key:Variant=null
   var nearest:=INF
   for k in marks:
    var at:Vector2=marks[k].at
    var distance:=origin.distance_squared_to(at)
    if distance<nearest and _arc(origin,dir,at,132,.72) and d.clear(origin,at):
     nearest=distance;echo_key=k
   if echo_key!=null:
    var mark:Dictionary=marks[echo_key]
    marks.erase(echo_key)
    d.fx("echo",mark.at,-dir,38.0,.28)
    var original=d.resolve_echo(echo_key,mark.at)
    if original!=null and d.clear(mark.at,d.where(original)):d.hit(original,32,Vector2.ZERO)
   else:
    var victim=_first(d,origin,dir,132,.72)
    if victim!=null and d.hit(victim,12,Vector2.ZERO):
     marks[d.key(victim)]={"until":clock+2.55,"at":d.where(victim)}
  "can13":
   _launch(id,origin,dir,1.55,270)
  "furnace":
   heat=minf(1,heat+.245)
   cooling=heat>=.999
   _strike(d,origin,dir,161,.43,8,7)
   d.fx(id,origin,dir,161.0,.17)
   if cooling:d.fx("vent",origin,-dir,31.0,.60)
 return true

func _launch(id,origin,dir,duration,speed):
 if active.size()>=24:return
 active.append({"type":id,"pos":origin,"start":origin,"dir":dir,"timer":duration,"age":0.0,"speed":float(speed),"seen":{},"stage":-1})

func step(dt:float,d):
 if dt<=0:return
 # No huge catch-up on resume; game time freezes while paused.
 var remaining:=minf(dt,.10)
 while remaining>.000001:
  var h:=minf(remaining,1.0/60)
  _step(h,d);remaining-=h

func _step(dt:float,d):
 clock+=dt;heat=maxf(0,heat-dt*(.48 if cooling else .32))
 if cooling and heat<.12:cooling=false
 for k in marks.keys():
  if marks[k].until<clock:marks.erase(k)
 if anchor!=null:
  var start:Vector2=d.origin()
  if clock>anchor_until or start.distance_to(anchor)<17:anchor=null;pulling=false
  elif pulling:
   var delta:=start.direction_to(anchor)*minf(start.distance_to(anchor),dt*530.0)
   if not d.pull(delta):anchor=null;pulling=false
 for i in range(active.size()-1,-1,-1):
  var p:Dictionary=active[i]
  var before:float=p.age
  p.age+=dt;p.timer-=dt
  var old:Vector2=p.pos
  var dir:Vector2=p.dir
  match p.type:
   "stump","willow","shift","can13":
    if p.type=="shift" and p.age>.30:
     dir=old.direction_to(d.origin());p.dir=dir;p.speed=570.
     if old.distance_to(d.origin())<18:p.timer=0
    var end:=old+dir*float(p.speed)*dt
    var clipped:Vector2=d.clip(old,end)
    var wall:=clipped.distance_squared_to(end)>.05
    p.pos=clipped
    if p.type=="can13":
     var bounce:=int(floor(float(p.age)/.23))
     if wall: p.dir=-dir;p.speed*=.68
     elif bounce>int(floor(before/.23)):p.dir=dir.rotated(.23 if bounce%2 else -.36);p.speed*=.67
     if p.timer<=0:
      _radial(d,p.pos,65,29);d.fx("bite",p.pos,dir,65.0,.34)
    else:
     var radius:=18.0 if p.type=="shift" else 9.0
     for t in d.targets(old,radius+old.distance_to(clipped)+30):
      var key=d.key(t)
      if p.seen.has(key):continue
      var at:Vector2=d.where(t)
      var near:Vector2=old if old.is_equal_approx(clipped) else Geometry2D.get_closest_point_to_segment(at,old,clipped)
      if at.distance_to(near)>radius+d.radius(t) or not d.clear(old,at):continue
      p.seen[key]=true
      if d.hit(t,6 if p.type=="stump" else 15,dir*18) and p.type!="shift":p.timer=0;break
     if wall:
      if p.type=="shift" and p.age<.30:p.age=.301
      elif p.type!="shift":p.timer=0
     if p.type=="willow" and p.timer<=0:anchor=old if wall else clipped;anchor_until=clock+2.2
   "perigee":
    var frac:=clampf(p.age/.35,0,1)
    var sweep:Vector2=dir.rotated(lerpf(-PI*.5,PI*.5,frac))
    for t in d.targets(p.start,125):
     var key=d.key(t);var at:Vector2=d.where(t)
     if not p.seen.has(key) and _arc(p.start,sweep,at,111+d.radius(t),.28) and d.clear(p.start,at):
      p.seen[key]=true;d.hit(t,24,sweep*53)
   "choir":
    var stage:int=mini(2,int(floor((float(p.age)-.30)/.37)))
    if stage>=0 and stage>int(p.stage):
     p.stage=stage
     var center:Vector2=p.start+dir*(58+stage*77)
     for t in d.targets(center,110):
      var at:Vector2=d.where(t)
      var relative:=at-center
      if absf(relative.dot(dir))<=14 and absf(relative.cross(dir))<=99 and d.clear(p.start,at):d.hit(t,20,dir*30)
     d.fx("band",center,dir,98.,.23)
  if p.timer<=0:active.remove_at(i)

func _arc(o:Vector2,dir:Vector2,at:Vector2,r:float,a:float)->bool:
 var off:=at-o
 return off.length_squared()<=r*r and (off.is_zero_approx() or dir.dot(off.normalized())>=cos(a))
func _first(d,o,dir,r,a):
 var best=null;var distance:=INF
 for t in d.targets(o,r):
  var at:Vector2=d.where(t);var n:float=o.distance_squared_to(at)
  if n<distance and _arc(o,dir,at,r,a) and d.clear(o,at):distance=n;best=t
 return best
func _closest(d,o:Vector2,r:float,source):
 var best=null;var distance:=r*r
 for t in d.targets(o,r):
  if d.key(t)==d.key(source):continue
  var at:Vector2=d.where(t);var n:=o.distance_squared_to(at)
  if n<distance and d.clear(o,at):distance=n;best=t
 return best
func _strike(d,o,dir,r,a,amount,impulse):
 for t in d.targets(o,r):
  var at:Vector2=d.where(t)
  if _arc(o,dir,at,r,a) and d.clear(o,at):d.hit(t,amount,dir*impulse)
func _radial(d,o:Vector2,r:float,amount:int):
 for t in d.targets(o,r):
  var at:Vector2=d.where(t)
  if at.distance_squared_to(o)<=r*r and d.clear(o,at):d.hit(t,amount,o.direction_to(at)*74)

