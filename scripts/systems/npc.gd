extends Node2D
var kind="trump"
var game
var frames=[]
var visual:Sprite2D
var age=0.0
var talking=false
var walking=false
func setup(g,type:String,pos:Vector2):
 game=g;kind=type;position=pos;z_index=80
 for i in range(3):
  var path="res://assets/"+kind+"_"+str(i)+".png"
  if ResourceLoader.exists(path):frames.append(game.assets.get_texture(kind+"_"+str(i)))
 visual=Sprite2D.new()
 if not frames.is_empty():visual.texture=frames[0];visual.scale=Vector2.ONE*(110.0/maxi(visual.texture.get_width(),visual.texture.get_height()))
 add_child(visual)
func _process(dt):
 age+=dt
 if frames.size()==3:
  visual.texture=frames[int(age*3)%3] if talking else frames[0]
  visual.scale=Vector2(1+sin(age*3)*.02,1-sin(age*3)*.02)*(110.0/maxi(visual.texture.get_width(),visual.texture.get_height()))
 visual.rotation=sin(age*12)*.07 if walking else 0
 visual.position.y=sin(age*12)*2 if walking else 0
 queue_redraw()
func _draw():
 draw_circle(Vector2(0,14),20,Color(0,0,0,.25))
 if is_instance_valid(game.player) and position.distance_to(game.player.position)<140:
  draw_string(ThemeDB.fallback_font,Vector2(-30,-57),"E / TALK",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("f6d58d"))
