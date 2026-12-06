extends SceneTree

const Game=preload("res://scripts/game.gd")
const Resident=preload("res://scripts/systems/npc.gd")
const Nav=preload("res://scripts/world/agent_route.gd")
const Panic=preload("res://scripts/strategy/panic_routes.gd")
const ROAD=Vector2(2800,11600)
const STEP=1.0/60
var checks=0
var failures=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
 checks+=1
 if ok:print("PASS ",msg)
 else:failures+=1;push_error("FAIL "+msg)
func frames(n:int):
 for i in n:await physics_frame
func build_resident(game,at:Vector2,id:String):
 var npc=Resident.new();npc.setup(game,"keeper",at);npc.case_id=id
 var data=game.level.model.investigation
 data.register_resident(id,Vector2i(at/800),at,"Resident")
 game.world.add_child(npc);npc.set_process(false);return npc

func run():
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 var game=Game.new();root.add_child(game);game.resume()
 game.sound.muted=true;game.immortal=true;game.player.set_physics_process(false)
 game.strategy.set_process(false);game.strategy.set_physics_process(false)
 game.player.position=ROAD;game.camera.reset_smoothing();game.level.stream_at(ROAD,true)
 game.level.set_process(false)
 var s=game.strategy.state
 var level=game.level
 for chunk in level.loaded.values():
  for child in chunk.npcs:child.set_process(false)
 var threat=ROAD-Vector2(64,0)
 var zone:String=s.key(Vector2i(threat/800))
 var base=s.territories[zone]
 await frames(3)
 var panic=game.strategy.panic
 var agents=[]
 var starts=[]
 for i in range(5):
  var point=ROAD+Vector2(13*i,0)
  var npc=build_resident(game,point,"panic-fixture-"+str(i))
  agents.append(npc);starts.append(point)
 # An actual projectile triggers the local alarm, rather than faking fear.
 game.launch(threat,Vector2.UP,"log",true,"player")
 for npc in agents:npc.street_routine(level.model.investigation.people[npc.case_id],STEP)
 var group:Dictionary=agents[0].shelter_group
 check(base.shot_until>s.time and agents.all(func(n):return n.afraid),"a real gunshot makes all five sampled neighbors react on their first step")
 check(agents.size()==5 and not group.is_empty() and agents.all(func(n):return is_same(n.shelter_group,group)),"nearby neighbors on the same street share one escape corridor")
 var endpoints={}
 for i in range(agents.size()):endpoints[agents[i].roam_target]=true
 check(endpoints.size()==5 and agents[0].position!=starts[0] and agents[4].position!=starts[4],"first step is immediate and the five civilians choose separate destinations")
 check(panic.shelter_searches==1 and panic.group_joins==4,"five residents perform one ranked shelter search instead of five")
 print("PANIC_FIXTURE shelter searches=",panic.shelter_searches," blocked tests=",panic.shelter_checks," shared joins=",panic.group_joins)
 if not group.is_empty():
  var cached_path:PackedVector2Array=group.path
  var member_nav=Nav.new()
  check(not cached_path.is_empty() and panic.reuse(level,member_nav,starts[3],group.anchor,group) and member_nav.points==cached_path,"follower safely reuses the actual computed route without another request")
  var leader_cursor:int=agents[0].navigation.index
  member_nav.index+=1
  check(agents[0].navigation.index==leader_cursor,"residents do not share their waypoint cursor")
  member_nav.points.clear()
  check(not group.path.is_empty() and not agents[0].navigation.points.is_empty(),"a stalled follower can clear its route without clearing the shared corridor")
  level.nav_revision+=1
  check(not panic.reuse(level,Nav.new(),starts[3],group.anchor,group),"geometry revision discards the old route")
 # Compare a true obstruction with two equally close open street positions.
 var isolated=Panic.new()
 var from=ROAD+Vector2(0,0)
 var next=ROAD+Vector2(75,0)
 var test_group=isolated.assign(level,s.streets,zone,threat,s.time,base.shot_until,from,"a",true).group
 level.solid(Rect2(ROAD+Vector2(32,-55),Vector2(8,110)))
 await frames(3)
 var across=isolated.assign(level,s.streets,zone,threat,s.time,base.shot_until,next,"b",true).group
 check(not test_group.is_empty() and not level.planner.clear_body(level,from,next) and not is_same(test_group,across),"near neighbors separated by a wall do not join the same corridor")
 var inside=isolated.assign(level,s.streets,zone,threat,s.time,base.shot_until,next,"inside",false)
 check(inside.group.is_empty() and inside.goal.is_finite(),"indoor/ineligible resident still selects a personal retreat")
 # Compare behavior outside the original radius and after the original alarm duration.
 var far=build_resident(game,threat+Vector2(680,0),"panic-far")
 far.street_routine(level.model.investigation.people[far.case_id],STEP)
 check(not far.afraid,"unaware residents outside the alarm radius keep their schedule")
 base.shot_until=s.time
 for npc in agents:npc.street_routine(level.model.investigation.people[npc.case_id],7.1)
 check(agents.all(func(n):return not n.afraid and n.shelter_group.is_empty()),"fear expires and normal schedules resume without permanent squads")
 print("PANIC_ROUTES checks=",checks," failures=",failures)
 game.queue_free();await frames(3);quit(failures)
