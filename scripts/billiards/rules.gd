extends RefCounted
## Free pyramid scoring based on FBS fixed 2026 rules, pp. 16–21.
## https://www.fbsrf.ru/sites/default/files/redakciya_pravil_piramidy_2026-03.pdf
## Digital adaptations: no jump/miscue/physical referee; referee auto-spots
## fouled pockets and selects a penalty ball when adjudicate() is used.
const HALF_LENGTH:=1.75
const HALF_WIDTH:=.875
const RADIUS:=.034
const WIN_AT:=8
const POCKETS: Array[Vector2] = [
 Vector2(-HALF_WIDTH,-HALF_LENGTH),Vector2(HALF_WIDTH,-HALF_LENGTH),
 Vector2(-HALF_WIDTH,0),Vector2(HALF_WIDTH,0),
 Vector2(-HALF_WIDTH,HALF_LENGTH),Vector2(HALF_WIDTH,HALF_LENGTH)]
var scores:Array[int]=[0,0]
var turn:=0
var winner:=-1
var opening:=true
var busy:=false
var cue:=0
var penalty_pending:=false
var _contact:=false
var _legal_finish:=false
var _off:=false
var _pockets:Array[int]=[]
var _rails:Dictionary={}
var _break_rails:Dictionary={}
var _crossed:Dictionary={}
var _last_half:Dictionary={}

func reset(first:=0)->void:
 scores=[0,0];turn=clampi(first,0,1);winner=-1
 opening=true;busy=false;penalty_pending=false;cue=0

func _ball(id:int,balls:Array)->Dictionary:
 for b:Dictionary in balls:
  if int(b.id)==id:return b
 return {}

func can_strike(id:int,balls:Array)->bool:
 if busy or penalty_pending or winner>=0 or (opening and id!=0):return false
 var b:=_ball(id,balls)
 return not b.is_empty() and bool(b.active)

func begin_shot(id:int,balls:Array)->bool:
 if not can_strike(id,balls):return false
 cue=id;busy=true;_contact=false;_legal_finish=false;_off=false
 _pockets.clear();_rails.clear();_break_rails.clear();_crossed.clear();_last_half.clear()
 _sample(balls)
 return true

func _sample(balls:Array)->void:
 for b:Dictionary in balls:
  if not b.active:continue
  var id:=int(b.id)
  var p:Vector2=b.position
  if absf(p.y)<.00001:continue
  var half:=1 if p.y>0.0 else -1
  if _contact and _last_half.has(id) and int(_last_half[id])!=half:
   if _rails.has(id):_legal_finish=true
   _crossed[id]=true
  _last_half[id]=half

func _side(p:Vector2)->int:
 if HALF_WIDTH-absf(p.x)<HALF_LENGTH-absf(p.y):return 0 if p.x<0.0 else 1
 return 2 if p.y<0.0 else 3

func observe(events:Array,balls:Array=[])->void:
 if not busy:return
 for e:Dictionary in events:
  var id:=int(e.get("ball",-1))
  var other:=int(e.get("other",-1))
  match str(e.get("kind","")):
   "ball":
    if id==cue or other==cue:_contact=true
   "rail":
    if not _contact:continue
    var p:Vector2=e.get("position",Vector2.ZERO)
    var side:=int(e.get("side",_side(p)))
    if _crossed.has(id) or (_rails.has(id) and int(_rails[id])!=side):_legal_finish=true
    _rails[id]=side
    if id!=cue:_break_rails[id]=true
   "pocket":
    if id>=0 and id not in _pockets:_pockets.append(id)
   "off_table":
    _off=true
    if id>=0 and id not in _pockets:_pockets.append(id)
 _sample(balls)

func finish_shot(balls:Array=[])->Dictionary:
 if not busy:return {}
 _sample(balls)
 var was_opening:=opening
 var made:=not _pockets.is_empty()
 var legit:=made or _legal_finish
 if opening:
  var object_crossed:=false
  for id:int in _crossed:
   if id!=cue:object_crossed=true
  legit=made or _break_rails.size()>=3 or (_break_rails.size()>=2 and object_crossed)
 var foul:=_off or not _contact or not legit
 var reason:=""
 if _off:reason="off_table"
 elif not _contact:reason="no_contact"
 elif not legit:reason="illegal_break" if was_opening else "illegal_finish"
 var points:=0 if foul else _pockets.size()
 var respot:Array[int]=[]
 if foul:respot.assign(_pockets)
 busy=false;opening=false
 if points>0:
  scores[turn]+=points
  if scores[turn]>=WIN_AT:winner=turn
 else:
  turn=1-turn
 penalty_pending=foul
 return {"foul":foul,"reason":reason,"points":points,"turn":turn,"winner":winner,
  "cue":cue,"respot":respot,"penalty_pending":penalty_pending}

## A UI may instead let the incoming player pick the penalty ball. Awarding
## marks and removes a real ball in the physics array, never a phantom point.
func award_penalty(id:int,balls:Array)->bool:
 if not penalty_pending or winner>=0:return false
 var b:=_ball(id,balls)
 if b.is_empty() or not b.active:return false
 b.active=false;b.velocity=Vector2.ZERO;b.spin=Vector3.ZERO
 scores[turn]+=1;penalty_pending=false
 if scores[turn]>=WIN_AT:winner=turn
 return true

func adjudicate(table)->Dictionary:
 var result:=finish_shot(table.balls)
 if result.is_empty() or not result.foul:return result
 for id:int in result.respot:
  var b:=_ball(id,table.balls)
  for n in range(53):
   var p:=Vector2(0, .875 + float(n >> 1)*.069*(1 if n%2==0 else -1))
   if absf(p.y)>HALF_LENGTH-RADIUS:continue
   if not _clear(p,p,table.balls,id,-1):continue
   b.position=p;b.velocity=Vector2.ZERO;b.spin=Vector3.ZERO;b.active=true
   break
 # Automated referee chooses the lowest-numbered available object ball.
 for i in range(1,17):
  if award_penalty(i,table.balls):break
 if penalty_pending:award_penalty(0,table.balls)
 result["penalty_pending"]=penalty_pending
 result["winner"]=winner
 return result

func _clear(a:Vector2,b:Vector2,balls:Array,skip:int,skip2:int)->bool:
 for o:Dictionary in balls:
  if not o.active or o.id==skip or o.id==skip2:continue
  var p:Vector2=o.position
  var nearest:=Geometry2D.get_closest_point_to_segment(p,a,b) if a!=b else a
  if p.distance_squared_to(nearest)<pow(2.0*RADIUS+.001,2.0):return false
 return true

## Enumerate geometric (ghost-ball) shots. Difficulty controls angular error
## and selection among candidates. Only inputs differ, never the solver.
func plan(balls:Array,difficulty:float,seed_value:int=-1)->Dictionary:
 var skill:=clampf(difficulty,0.0,1.0)
 var rng:=RandomNumberGenerator.new()
 if seed_value<0:rng.randomize()
 else:rng.seed=seed_value
 var options:Array[Dictionary]=[]
 var fallback:Dictionary={}
 var best_distance:=INF
 for b:Dictionary in balls:
  var id:=int(b.id)
  if not can_strike(id,balls):continue
  var a:Vector2=b.position
  for target:Dictionary in balls:
   if not target.active or int(target.id)==id:continue
   var t:Vector2=target.position
   var distance:=a.distance_to(t)
   if distance<best_distance and _clear(a,t,balls,id,int(target.id)):
    best_distance=distance
    fallback={"ball":id,"direction":a.direction_to(t),"speed":4.65 if opening else clampf(2.8+distance,3.0,4.4),"english":Vector2.ZERO}
   if opening:continue
   for pocket:Vector2 in POCKETS:
    var approach:=t.direction_to(pocket)
    if approach==Vector2.ZERO:continue
    var impact:=t-approach*(2.0*RADIUS)
    if absf(impact.x)>HALF_WIDTH-RADIUS or absf(impact.y)>HALF_LENGTH-RADIUS:continue
    var aim:=a.direction_to(impact)
    var cut:=aim.dot(approach)
    if cut<.35 or not _clear(a,impact,balls,id,int(target.id)) or not _clear(t,pocket,balls,id,int(target.id)):continue
    var run:=t.distance_to(pocket)
    var score:=cut*2.0 - run*.35 - distance*.38
    options.append({"ball":id,"direction":aim,"speed":clampf((.77+.89*run+.53*distance)/cut,1.25,4.5),"english":Vector2.ZERO,"score":score})
 if options.is_empty():return fallback
 options.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.score)>float(b.score))
 var choice:=options[rng.randi_range(0,mini(options.size()-1,roundi((1.0-skill)*4.0)))].duplicate()
 var direction:Vector2=choice.direction
 choice.direction=direction.rotated(rng.randf_range(-1.0,1.0)*lerpf(.022,.0004,skill))
 choice.speed=float(choice.speed)*rng.randf_range(1.0-(1.0-skill)*.12,1.0+(1.0-skill)*.12)
 return choice
