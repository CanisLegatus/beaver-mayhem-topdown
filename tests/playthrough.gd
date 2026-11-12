extends SceneTree
const Game=preload("res://scripts/game.gd")
var game
var count=0
var attempts=1
var cooldown=0.0
var closest_distance=0.0
func _initialize(): call_deferred("start")
func start():
 game=Game.new();root.add_child(game);game.restart()
 game.sound.muted=true;game.sound.music_player.stop()
 physics_frame.connect(step)
func step():
 count+=1
 if game.mode=="victory":
  print("PLAYTHROUGH WIN time=",game.elapsed," hp=",game.player.hp," attempts=",attempts)
  finish(0);return
 if game.mode=="dead":
  print("PLAYTHROUGH DEATH kills=",game.kills," time=",game.elapsed)
  attempts+=1
  if attempts>5: finish(1);return
  game.restart()
 if count>24000: print("PLAYTHROUGH TIMEOUT kills=",game.kills," pos=",game.player.position);finish(1);return
 var player=game.player
 var target=null
 var score=INF
 for actor in game.world.get_children():
  if actor is CharacterBody2D and actor!=player and not actor.dead:
   var distance=player.position.distance_to(actor.position)
   var value=distance+(0 if game.line_clear(player.position,actor.position) else 500)
   if value<score: score=value;target=actor
 var move=Vector2.ZERO
 if target:
  var delta=target.position-player.position
  var clear=game.line_clear(player.position,target.position)
  game.aim_vector=delta.normalized()
  if clear:
   if delta.length()>340: move=delta.normalized()
   elif delta.length()<220: move=-delta.normalized()
   else: move=delta.normalized().rotated(PI/2)*sin(count*.013)
  else:
   var a=Vector2i(clampi(int(player.position.x/30),0,35),clampi(int(player.position.y/30),0,82))
   var b=Vector2i(clampi(int(target.position.x/30),0,35),clampi(int(target.position.y/30),0,82))
   if not game.nav.is_point_solid(a) and not game.nav.is_point_solid(b):
    var path=game.nav.get_point_path(a,b)
    if path.size()>1: move=(path[1]-player.position).normalized()
   else: move=delta.normalized()
  for p in game.shots.get_children():
   if p.friendly: continue
   var rel=player.position-p.position
   if rel.length()<200 and p.direction.dot(rel.normalized())>.86:
    var dodge=Vector2(-p.direction.y,p.direction.x)
    if dodge.dot(move)<0: dodge=-dodge
    move=(move*.2+dodge).normalized()
  if game.level.blocked(player.position+move*40,18):
   move=move.rotated(PI/2)
   if game.level.blocked(player.position+move*40,18): move=-move
 else:
  move=(Vector2(540,110)-player.position).normalized()
  game.aim_vector=Vector2.ZERO
 game.touch_move=0;game.touch_aim=1;game.move_vector=move
 if count%1800==0:print("BOT t=",game.elapsed," kills=",game.kills," hp=",player.hp," pos=",player.position)
func finish(code):
 physics_frame.disconnect(step)
 game.queue_free()
 call_deferred("quit",code)
