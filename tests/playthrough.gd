extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
var ticks=0
var visited_keeper=false
var attempts=1
var finishing=false
func _initialize():call_deferred("start")
func start():
 game=Game.new();root.add_child(game);game.start_level(1);game.view.panel.hide();game.sound.muted=true
 game.controls.left_origin=Vector2(117,820);game.controls.right_origin=Vector2(423,820)
 physics_frame.connect(step)
func step():
 if finishing:return
 ticks+=1
 if game.mode=="victory":
  print("INPUT PLAYTHROUGH WIN seed=",game.world_seed," seconds=",game.elapsed," hp=",game.player.hp," kills=",game.kills," explored=",game.level.explored.size()," attempts=",attempts)
  end(0);return
 if game.mode=="dead":
  print("BOT DEATH at=",game.player.position," time=",game.elapsed," kills=",game.kills)
  attempts+=1
  if attempts>4:end(1);return
  game.restart();visited_keeper=false
 if ticks>24000:print("BOT TIMEOUT pos=",game.player.position," seed=",game.world_seed," visited_keeper=",visited_keeper);end(1);return
 if game.mode=="comic":game.finale.advance();return
 if game.mode=="cutscene":return
 if game.mode=="trade":
  if game.money>=15 and game.player.hp<75:game.purchase("heal")
  visited_keeper=true;game.resume();return
 if game.mode!="playing":return
 var npc=game.trump if visited_keeper else game.keeper
 if game.nearby_npc()==npc:game.interact();return
 var goal=npc.position+Vector2(0,50)
 var move=game.navigate_to(game.player.position,goal)
 var threat=null
 var distance=INF
 for enemy in game.level.active_enemies:
  if not is_instance_valid(enemy) or enemy.dead:continue
  var d=enemy.position.distance_to(game.player.position)
  if d<distance and game.line_clear(game.player.position,enemy.position):distance=d;threat=enemy
 game.controls.aiming=Vector2.ZERO
 if threat and distance<600:
  var delta=threat.position-game.player.position
  game.controls.aiming=delta.normalized()
  if distance<165:move=(-delta.normalized()+move*.35).normalized()
  elif threat.windup>0 and distance<360:
   var side=delta.normalized().rotated(PI/2)
   if side.dot(move)<0:side=-side
   move=(move*.35+side).normalized()
 for shot in game.shots.get_children():
  if shot.friendly:continue
  var rel=game.player.position-shot.position
  if rel.length()<250 and shot.direction.dot(rel.normalized())>.8:
   var side=shot.direction.rotated(PI/2)
   if side.dot(move)<0:side=-side
   move=(move*.1+side).normalized()
 if game.level.blocked(game.player.position+move*32,17):
  move=game.level.direction_to(game.player.position,goal)
 game.controls.left_id=0;game.controls.right_id=1;game.controls.movement=move
 if ticks%1800==0:print("BOT time=",game.elapsed," pos=",game.player.position," hp=",game.player.hp," objective=",npc.kind)
func end(code):
 finishing=true;physics_frame.disconnect(step);game.queue_free();call_deferred("close",code)
func close(code):
 await create_timer(.6).timeout;OS.delay_msec(250);await process_frame;quit(code)
