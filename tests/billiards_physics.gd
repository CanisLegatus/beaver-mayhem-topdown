extends SceneTree

const Sim=preload("res://scripts/billiards/physics.gd")
var checks:=0
var failures:=0
var history:Array[Dictionary]=[]

func _initialize()->void:
 _run.call_deferred()

func _check(passed:bool,what:String)->void:
 checks+=1
 if not passed:
  failures+=1
  printerr("FAIL billiards physics: ",what)

func _advance(sim:Sim, seconds:float, fps:int=60)->void:
 for i in roundi(seconds*fps):
  sim.step(1.0/float(fps))
  history.append_array(sim.events)

func _count(kind:String)->int:
 var count:=0
 for event in history:
  if event.kind==kind:count+=1
 return count

func _energy(sim:Sim)->float:
 var joules:=0.0
 for b in sim.balls:
  if not b.active:continue
  joules+=0.5*Sim.MASS*(Vector2(b.velocity).length_squared()+0.4*Sim.RADIUS*Sim.RADIUS*Vector3(b.spin).length_squared())
 return joules

func _shot_at_pocket(pocket_index:int,offset:float=0.0,speed:float=2.2)->Sim:
 history.clear()
 var model:=Sim.new()
 var pocket:Vector2=Sim.POCKET_CENTERS[pocket_index]
 var aim:=Vector2(signf(pocket.x),signf(pocket.y)).normalized()
 var side:=Vector2(-aim.y,aim.x)
 model.add_ball(pocket-aim*0.52+side*offset,0)
 model.strike(0,aim,speed)
 _advance(model,0.55)
 return model

func _run()->void:
 var s:=Sim.new()
 s.setup_rack()
 _check(s.balls.size()==16 and s.ball(0).position==Sim.START_SPOT,"rack: cue plus fifteen object balls")
 var sep:=INF
 for i in s.balls.size():
  for j in range(i+1,s.balls.size()):
   sep=minf(sep,Vector2(s.balls[i].position).distance_to(s.balls[j].position))
 _check(sep>Sim.DIAMETER and sep<Sim.DIAMETER+0.001,"no overlap and tight rack")
 _check(s.can_place(Vector2.ZERO) and not s.can_place(Sim.RACK_APEX),"placement respects existing spheres")
 _check(not s.can_place(Vector2(0,10)) and not s.can_place(Vector2.INF),"no off-table or invalid placement")
 _check(not s.strike(-1,Vector2.UP,3) and not s.strike(0,Vector2.ZERO,3) and not s.strike(0,Vector2.UP,-1),"invalid strikes rejected")
 _check(s.strike(0,Vector2.UP,7.0) and not s.strike(0,Vector2.UP,7.0),"only stationary legal strike")
 var rack_started:=_energy(s)
 history.clear()
 _advance(s,1.5)
 _check(_count("ball")>=7,"break distributes real impacts across rack")
 _check(_energy(s)<rack_started,"break does not inject energy")
 _check(s.balls.any(func(b):return b.id>2 and Vector2(b.velocity).length()>0.10),"motion propagates past apex")
 for event in history:
  _check(float(event.impulse)>=0 and Vector2(event.position).is_finite(),"impact carries sound-ready physical data")
 s.clear()
 s.add_ball(Vector2(-.35,0),0);s.add_ball(Vector2(-.16,0),1)
 history.clear()
 s.strike(0,Vector2.RIGHT,8.0)
 _advance(s,1.0/30.0)
 _check(_count("ball")==1 and float(s.ball(1).velocity.x)>7.55,"no high-speed tunnelling; head-on transfer")
 _check(absf(float(s.ball(0).velocity.y))<1e-5 and absf(float(s.ball(1).velocity.y))<1e-5,"head-on motion purely along center line")
 _check(_energy(s)<0.5*Sim.MASS*8.0*8.0,"collision and drag do not create energy")
 # A thin, very brief contact is still found by the swept quadratic.
 s.clear()
 s.add_ball(Vector2(-.03,0.06795),0);s.add_ball(Vector2.ZERO,1)
 history.clear()
 s.strike(0,Vector2.RIGHT,7.8)
 _advance(s,0.04,240)
 _check(_count("ball")==1 and float(s.ball(1).velocity.y)<-0.15,"true swept grazing contact")
 _check(float(s.ball(0).velocity.x)>7.5,"grazed ball mostly keeps original axis")
 # Cushion rebounds shouldn't count as a score.
 s.clear();s.add_ball(Vector2(.66,.36),0)
 history.clear()
 s.strike(0,Vector2.RIGHT,4.0)
 _advance(s,.10)
 _check(_count("rail")==1 and float(s.ball(0).velocity.x)<-2.8 and _count("pocket")==0,"rubber rail rebounds normal hit, not a pot")
 for n in Sim.POCKET_CENTERS.size():
  s=_shot_at_pocket(n)
  _check(not s.ball(0).active and _count("pocket")==1 and _count("rail")==0,"clean shot into pocket %d"%n)
  var actual:=-1
  for event in history:
   if event.kind=="pocket":actual=event.pocket
  _check(actual==n,"correct pocket identity %d"%n)
 # Slightly more than 7 mm lateral error clips the middle jaw, rather than snapping in.
 s=_shot_at_pocket(3,.015,4.5)
 _check(_count("rail")>=1 and _count("pocket")==0 and s.ball(0).active,"outside clear throat clips the middle jaw")
 # A tighter rattle can find the throat after a genuine physical rebound.
 s=_shot_at_pocket(3,.009,4.5)
 _check(_count("rail")>=1 and _count("pocket")==1 and not s.ball(0).active,"jaw rattle can pot without magnetic capture")
 s=_shot_at_pocket(5,.008,4.5)
 _check(_count("rail")>=1 and _count("pocket")==0 and s.ball(0).active,"outside narrow corner clips the jaw")
 # A ball drifting next to the mouth but still on slate never falls from proximity alone.
 s.clear();s.add_ball(Vector2(.835,.0),0)
 history.clear()
 _advance(s,.4)
 _check(s.ball(0).active and _count("pocket")==0,"no proximity-based pot")
 # Rotation responds to English and chalk-tip top/back offsets.
 var plain:=Sim.new();plain.add_ball(Vector2.ZERO,0)
 var draw:=Sim.new();draw.add_ball(Vector2.ZERO,0)
 plain.strike(0,Vector2.UP,2)
 draw.strike(0,Vector2.UP,2,Vector2(0,-.8))
 _advance(plain,.43);_advance(draw,.43)
 _check(float(draw.ball(0).velocity.y)>float(plain.ball(0).velocity.y),"backspin consumes more forward rolling impulse")
 _check(not Quaternion(draw.ball(0).rotation).is_equal_approx(Quaternion.IDENTITY),"balls rotate in world coordinates")
 s.clear();s.add_ball(Vector2.ZERO,0)
 s.strike(0,Vector2.UP,.43)
 _advance(s,7.0)
 _check(not s.moving() and s.ball(0).velocity==Vector2.ZERO,"finite physical rest and exact stop")
 # Same real elapsed time yields same hit history and state at different framerates.
 var a:=Sim.new();var b:=Sim.new()
 a.setup_rack();b.setup_rack()
 a.strike(0,Vector2(-.012,-1),7.2,Vector2(.33,-.1))
 b.strike(0,Vector2(-.012,-1),7.2,Vector2(.33,-.1))
 history.clear();_advance(a,2.4,30);var first:=history.duplicate()
 history.clear();_advance(b,2.4,120)
 _check(history.size()==first.size(),"same event count at 30 and 120 fps")
 for i in range(mini(first.size(),history.size())):
  var left:Dictionary=first[i]
  var right:Dictionary=history[i]
  _check(left.kind==right.kind and left.ball==right.ball and left.other==right.other and left.pocket==right.pocket and absf(float(left.impulse)-float(right.impulse))<1e-8,"deterministic event ordering and impulses")
 for i in a.balls.size():
  _check(Vector2(a.balls[i].position).distance_to(b.balls[i].position)<1e-7 and Vector2(a.balls[i].velocity).distance_to(b.balls[i].velocity)<1e-7 and a.balls[i].active==b.balls[i].active,"same final ball state at different render cadences")
 print("Billiards physics: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
