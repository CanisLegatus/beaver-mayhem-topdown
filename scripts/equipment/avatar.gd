extends Node2D
const Proportions=preload("res://scripts/visual/actor_proportions.gd")
const HeroTurn=preload("res://scripts/equipment/hero_turn.gd")
var hero_turn:=HeroTurn.new()
var actor
func uses_directional_art()->bool:
 return actor.game.player_look_id==actor.game.CLASSIC_LOOK and not actor.outfit_texture
func track_motion(displacement:Vector2,dt:float)->void:
 if uses_directional_art():
  hero_turn.advance(displacement,dt,actor.aim,actor.game.equipment.combat)
func paint_directional(canvas:CanvasItem,view:Transform2D,units:float,tint:=Color.WHITE)->bool:
 if not uses_directional_art():return false
 var scale:=Proportions.target_extent("player")/(126.0*units)
 hero_turn.paint(canvas,actor.game.equipment,actor.aim,view*Transform2D(0.0,Vector2.ONE*scale,0.0,Vector2.ZERO),tint)
 return true
func _draw()->void:
 if not is_instance_valid(actor) or not is_instance_valid(actor.visual):return
 if uses_directional_art():
  hero_turn.paint(self,actor.game.equipment,actor.aim)
  return
 var tex:Texture2D=actor.visual.texture
 if not tex:return
 if not actor.outfit_texture and actor.frames.size()==6:
  if tex==actor.frames[3] or tex==actor.frames[4] or tex==actor.frames[5]:tex=actor.frames[0]
 var stride:bool=actor.velocity.length_squared()>100 and not actor.dead
 var step:int=1+int(actor.age*9)%2 if stride else 0
 var phase:float=actor.age*(15 if actor.velocity.length_squared()>100 else 3)
 var angle:float=actor.aim.angle()-actor.visual.rotation-PI*.5
 var rect:=Rect2(actor.visual.offset-tex.get_size()*.5,tex.get_size())
 actor.game.equipment.paint(self,rect,tex,angle,phase,Color.WHITE,step,actor.game.player_look_id==actor.game.CLASSIC_LOOK and not actor.outfit_texture)
