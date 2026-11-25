extends SceneTree
## Physical comparison of every troop and boss kind. Run with --fixed-fps 60.
## Shards split the scenario list. --line-only omits elite and boss tiers.
const Game=preload("res://scripts/game.gd")
const Balance=preload("res://scripts/balance.gd")
const KINDS=["beaver","lumberjack","engineer","outcast","outcast_leader","elder","raskolnikov","musk"]
const LIMIT=1800
var game
var center=Vector2(10800,12390)
var cover=[]
var actors=[]

func _initialize():run.call_deferred()

func run():
 var shard=0
 var shards=1
 var rounds=2
 var kinds=KINDS
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--shard="):
   var split=arg.trim_prefix("--shard=").split("/")
   shard=int(split[0]);shards=maxi(1,int(split[1]))
  if arg.begins_with("--rounds="):rounds=maxi(1,int(arg.trim_prefix("--rounds=")))
  if arg=="--line-only":kinds=KINDS.slice(0,4)
 game=Game.new()
 root.add_child(game)
 game.start_level(42,1)
 game.resume()
 game.sound.muted=true
 game.player.set_physics_process(false)
 game.player.position=center+Vector2(0,850)
 game.player.collision_layer=0
 game.pursuit.set_process(false)
 game.pursuit.set_physics_process(false)
 game.strategy.set_process(false)
 game.level.set_process(false)
 game.level.stream_at(center,true)
 for chunk in game.level.loaded.values():
  for child in chunk.get_children():child.free()
  chunk.props.clear();chunk.buildings.clear()
 for child in game.level.get_children():
  if child is StaticBody2D:child.free()
 game.level.river_cells.clear()
 for enemy in game.combatants.duplicate():
  if is_instance_valid(enemy):enemy.free()
 game.combatants.clear()
 game.strategy.state.treaties.clear()
 var arena=Rect2(center-Vector2(920,360),Vector2(1840,720))
 for wall in [Rect2(arena.position-Vector2(30,30),Vector2(arena.size.x+60,30)),Rect2(arena.position+Vector2(-30,arena.size.y),Vector2(arena.size.x+60,30)),Rect2(arena.position-Vector2(30,0),Vector2(30,arena.size.y)),Rect2(arena.position+Vector2(arena.size.x,0),Vector2(30,arena.size.y))]:
  game.level.solid(wall)
 await physics_frame
 var scenario=0
 for layout in ["open","cover"]:
  set_layout(layout)
  await physics_frame
  for size in [1,3,9]:
   for ai in range(kinds.size()):
    for bi in range(ai,kinds.size()):
     for repetition in range(rounds):
      for mirror in [false,true]:
       if posmod(scenario,shards)==shard:await fight(kinds[ai],kinds[bi],size,layout,repetition,mirror)
       scenario+=1
 game.queue_free()
 await process_frame
 await process_frame
 print("MATRIX_END ",shard,"/",shards," total=",scenario)
 quit()

func set_layout(layout:String):
 for node in cover:node.free()
 cover.clear()
 if layout!="cover":return
 var blocks=[Rect2(center+Vector2(-36,-108),Vector2(72,216)),Rect2(center+Vector2(-168,-284),Vector2(44,104)),Rect2(center+Vector2(124,180),Vector2(44,104))]
 for rect in blocks:
  game.level.solid(rect)
  cover.append(game.level.get_child(-1))

func fight(first:String,second:String,size:int,layout:String,repetition:int,mirror:bool):
 seed(1701+repetition)
 game.elapsed=0.0
 var teams=[[],[]]
 var faction=["redneck","spacex"]
 for slot in range(size):
  for team in range(2):
   var side=1 if (team==1)!=mirror else -1
   var kind=first if team==0 else second
   var row=floori(slot/3.0)
   var column=slot%3
   var y=(column-1)*105.0 if size>1 else 0.0
   var position=center+Vector2(side*(178+row*78),y+(repetition*2-1)*13)
   var actor=game.create_enemy(kind,position)
   actor.faction=faction[team]
   actor.strategic_id="matrix-%s-%s-%s"%[repetition,team,slot]
   actor.patrol_origin=position if layout=="open" else center+Vector2(-side*96,signf(y+1)*165)
   actor.strategic_ai_clock=.012*(1+posmod(slot+int(mirror),6))
   actor.aim=Vector2(-side,0)
   teams[team].append(actor)
   actors.append(actor)
 var counts=[size,size]
 var tick=0
 while tick<LIMIT and counts[0]>0 and counts[1]>0:
  await physics_frame
  tick+=1
  if tick%12!=0:continue
  counts=[alive(teams[0]),alive(teams[1])]
 var winner="A" if counts[0]>0 and counts[1]==0 else "B" if counts[1]>0 and counts[0]==0 else "draw"
 print("MATRIX ",first," ",second," ",size," ",layout," ",repetition," ",int(mirror)," ",winner," ",counts[0]," ",counts[1]," ",tick)
 for actor in actors:
  if is_instance_valid(actor):actor.queue_free()
 actors.clear()
 for container in [game.shots,game.fields]:
  for child in container.get_children():child.queue_free()
 game.combatants.clear()
 game.particles.clear()
 await process_frame
 await physics_frame

func alive(team:Array)->int:
 var total=0
 for actor in team:
  if is_instance_valid(actor) and not actor.dead:total+=1
 return total
