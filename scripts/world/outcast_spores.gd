extends Node2D
# A few low-cost wisps for one authored district, drawn below the roofs.
const POCKETS=[Vector2(268,635),Vector2(303,115),Vector2(430,293),Vector2(657,706),Vector2(755,287)]
var game
var cell:Vector2i
var texture:Texture2D
var sites:Array=POCKETS
var clock=0.0
var step=0.0

func setup(g,key:Vector2i):
 game=g;cell=key;position=Vector2(cell)*800
 texture=game.assets.get_texture("fx_mist_trap")
 var data:Dictionary=game.level.model.chunks[cell]
 if data.has("campaign_district"):
  sites=[]
  for b in data.buildings:sites.append(b.rect.get_center()-position+Vector2(b.rect.size.x*.29,0))
 z_index=2

func _process(dt):
 var enabled=is_instance_valid(game.strategy) and game.strategy.state.has_outcast_occupation(game.level.model.province(cell))
 visible=enabled
 if not enabled:return
 step+=dt
 if step<.09:return
 clock+=step;step=0.0
 queue_redraw()

func _draw():
 if not texture:return
 var max_sites=mini(3,sites.size()) if game.low_quality else sites.size()
 for i in max_sites:
  for wisp in (1 if game.low_quality else 2):
   var phase=clock*.65+i*1.41+wisp*2.7
   var p:Vector2=sites[i]+Vector2(sin(phase)*15+wisp*13,cos(phase*.71)*8-wisp*18)
   var extent=Vector2(134-wisp*31,77-wisp*13)
   draw_set_transform(p,wisp*.48+i*.6+clock*.07)
   var opacity=.25+.048*cos(phase)
   draw_texture_rect(texture,Rect2(-extent*.5,extent),false,Color(.74,.87,.40,opacity))
 draw_set_transform(Vector2.ZERO)
