extends Node2D
var kind="trump"
var game
var frames=[]
var visual:Sprite2D
var age=0.0
var talking=false
var walking=false
var role="merchant"
var room
var home=Vector2.ZERO
var roam_target=Vector2.ZERO
var roam_clock=0.0
var art_size=80.0
func setup(g,type:String,pos:Vector2):
 game=g;kind=type;position=pos;z_index=80
 for i in range(3):
  var path="res://assets/"+kind+"_"+str(i)+".png"
  if ResourceLoader.exists(path):frames.append(game.assets.get_texture(kind+"_"+str(i)))
 visual=Sprite2D.new()
 if not frames.is_empty():visual.texture=frames[0];visual.scale=Vector2.ONE*(art_size/maxi(visual.texture.get_width(),visual.texture.get_height()))
 add_child(visual)
func _process(dt):
 if game.mode not in ["playing","cutscene"]:return
 age+=dt
 if is_instance_valid(room) and role!="merchant" and not talking:
  roam_clock-=dt
  if roam_clock<=0:
   roam_clock=3.5+fmod(age,2)
   if room.resident_positions.size()>0:
    var candidate=room.position+room.resident_positions[int(age*.8)%room.resident_positions.size()]
    if candidate.distance_to(home)<140 and game.line_clear(position,candidate):roam_target=candidate
  walking=position.distance_to(roam_target)>6
  if walking:
   var next=position.move_toward(roam_target,dt*24)
   if not room.blocked(next,18):position=next

 if frames.size()==3:
  visual.texture=frames[int(age*3)%3] if talking else frames[0]
  visual.scale=Vector2(1+sin(age*3)*.02,1-sin(age*3)*.02)*(art_size/maxi(visual.texture.get_width(),visual.texture.get_height()))
 visual.rotation=sin(age*12)*.07 if walking else 0
 visual.position.y=sin(age*12)*2 if walking else 0
 queue_redraw()
func _draw():
 draw_circle(Vector2(0,14),20,Color(0,0,0,.25))
 if is_instance_valid(game.player) and position.distance_to(game.player.position)<140:
  draw_string(ThemeDB.fallback_font,Vector2(-30,-57),("E / TALK" if role=="merchant" or kind=="trump" else "E / GREET"),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("f6d58d"))

func set_art(identity:String):
 frames.clear()
 for i in range(3):
  var texture=game.assets.get_texture(identity+"_"+str(i))
  if texture:frames.append(texture)
 art_size=68.0
 if not frames.is_empty():visual.texture=frames[0]
