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
  if attempts>12:end(1);return
  game.start_level(attempts);visited_keeper=false
 if ticks>24000:print("BOT TIMEOUT pos=",game.player.position," seed=",game.world_seed," visited_keeper=",visited_keeper);end(1);return
 if game.mode=="comic":game.finale.advance();return
 if game.mode=="cutscene":return
 if game.mode=="trade":
  if game.money>=15 and game.player.hp<75:game.purchase("heal")
  if game.money>=25:game.purchase("damage")
  visited_keeper=true;game.resume();return
 if game.mode!="playing":return
 var npc=game.trump if visited_keeper else game.keeper
 if game.player.hp<52 and game.money>=15:
  var best=650.0
  for chunk in game.level.loaded.values():
   for trader in chunk.npcs:
    var dist=trader.position.distance_to(game.player.position)
    if dist<best:best=dist;npc=trader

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
  game.controls.aiming=(delta+threat.velocity*(delta.length()/720.0)).normalized()
  if distance<165:move=(-delta.normalized()+move*.35).normalized()
  elif (threat.windup>0 or threat.charge_phase>0) and distance<360:
   var side=delta.normalized().rotated(PI/2)
   if side.dot(move)<0:side=-side
   move=(move*.35+side).normalized()
 for a in game.combatants:
  if not is_instance_valid(a) or a.kind!="lumberjack" or a.charge_phase not in [1,2]:continue
  var rel=game.player.position-a.position
  if rel.length()<430 and absf(rel.cross(a.charge_direction))<65:
   var side=a.charge_direction.orthogonal()
   if side.dot(move)<0:side=-side
   if not game.level.blocked(game.player.position+side*65,18):move=side
 for field in game.fields.get_children():
  if field.kind not in ["fire","strike","shell","car"]:continue
  var rel=game.player.position-field.position
  if field.kind=="car":
   if rel.length()<300 and absf(rel.cross(field.direction))<65:move=field.direction.orthogonal()
  elif rel.length()<field.radius+45:
   var escape=rel.normalized() if rel.length()>1 else Vector2.UP
   if not game.level.blocked(game.player.position+escape*60,18):move=escape
 for shot in game.shots.get_children():
  if shot.friendly:continue
  var rel=game.player.position-shot.position
  if rel.length()<250 and shot.direction.dot(rel.normalized())>.8:
   var side=shot.direction.rotated(PI/2)
   if side.dot(move)<0:side=-side
   move=(move*.1+side).normalized()
 # Predictive controller: evaluate movement against real incoming projectiles and telegraphs.
 var best_move=Vector2.ZERO
 var best_score=-INF
 var desired=move
 for i in range(16):
  var candidate=Vector2.from_angle(i*TAU/16) if i<16 else Vector2.ZERO
  var next=game.player.position+candidate*60
  if game.level.blocked(next,18) or not game.line_clear(game.player.position,next):continue
  var score=candidate.dot(desired)*2
  for enemy in game.combatants:
   if not is_instance_valid(enemy) or enemy.dead:continue
   var rel=next-enemy.position
   if rel.length()<110 and game.line_clear(enemy.position,next):score-=(110-rel.length())*.06
   if enemy.charge_phase in [1,2] and rel.dot(enemy.charge_direction)>0 and rel.dot(enemy.charge_direction)<400:
    score-=maxf(0,85-absf(rel.cross(enemy.charge_direction)))*.14
  for shot in game.shots.get_children():
   if shot.friendly:continue
   var rel=game.player.position-shot.position
   var relative=shot.direction*shot.speed-candidate*230
   var t=clampf(rel.dot(relative)/maxf(1,relative.length_squared()),0,.42)
   var miss=(rel-relative*t).length()
   if miss<43:score-=(43-miss)*.22
  for field in game.fields.get_children():
   if field.kind in ["fire","strike","shell"]:
    var miss=next.distance_to(field.position)
    if miss<field.radius+28:score-=(field.radius+28-miss)*.14
  if score>best_score:best_score=score;best_move=candidate
 move=best_move
 game.controls.left_id=0;game.controls.right_id=1;game.controls.movement=move
 if ticks%1800==0:print("BOT time=",game.elapsed," pos=",game.player.position," hp=",game.player.hp," objective=",npc.kind)
func end(code):
 finishing=true;physics_frame.disconnect(step);game.queue_free();call_deferred("close",code)
func close(code):
 await create_timer(.6).timeout;OS.delay_msec(250);await process_frame;quit(code)
