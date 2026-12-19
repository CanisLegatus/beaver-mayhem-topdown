extends Node2D
# A pilot-only static canvas. Visual yard markings never add colliders or alter
# the existing south entrance, terminal interaction, fort, or three fleet bays.
var base_data:Dictionary
var wall_rects:Array
var plank:Texture2D
var gravel:Texture2D
var roof_art:Texture2D
var cutaway:Node2D
var roof_alpha:=1.0

const IVORY=Color("f0dbaf")
const RUST=Color("934a34")
const INK=Color("473b2b")

func setup(base:Dictionary,origin:Vector2,walls:Array,assets):
 base_data=base;wall_rects=walls
 plank=assets.get_texture("floor_wood")
 gravel=assets.get_texture("road_redneck")
 roof_art=load("res://assets/district_lumber_dispatch_roof.svg")
 cutaway=Node2D.new();cutaway.name="DispatchRoof"
 cutaway.z_as_relative=false;cutaway.z_index=3480
 add_child(cutaway);cutaway.draw.connect(draw_roof)
 texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
 z_as_relative=false;z_index=5
 assert(base_data.rect.position==origin)

func tick(dt:float,player_local:Vector2):
 var reveal=Rect2(-12,-12,204,115).has_point(player_local) or player_local.distance_squared_to(Vector2(90,65))<82.0*82.0
 var alpha=move_toward(roof_alpha,0.0 if reveal else 1.0,dt*4.4)
 if alpha==roof_alpha:return
 roof_alpha=alpha
 cutaway.modulate.a=alpha
 cutaway.visible=alpha>.002

func _draw():
 draw_workyard()
 draw_station()

func draw_workyard():
 var owner_origin:Vector2=base_data.rect.position
 var parking=Rect2(base_data.parking.position-owner_origin,base_data.parking.size)
 var drive=Rect2(base_data.driveway.position-owner_origin,base_data.driveway.size)
 # Stop painted surface south of the street edge. The game still uses its
 # existing full clearance polygon and actual route to the street.
 var approach=Rect2(Vector2(drive.position.x,drive.position.y+48),Vector2(drive.size.x,drive.size.y-48))
 var new_pads:Array=base_data.get("metropolis_driveways",[])
 var approaches=[approach]
 if not new_pads.is_empty():
  approaches.clear()
  for plot:Rect2 in new_pads:approaches.append(Rect2(plot.position-owner_origin,plot.size))
  approach=approaches[1]
 for strip:Rect2 in approaches:
  draw_rect(strip,Color("84735a"))
  if gravel:draw_texture_rect_region(gravel,strip,Rect2(0,0,strip.size.x*.62,strip.size.y*.62),Color(.77,.74,.66),false,false)
 draw_rect(parking.grow(3),Color("645b46"))
 draw_rect(parking,Color("99846a"))
 if gravel:
  draw_texture_rect_region(gravel,parking,Rect2(0,0,parking.size.x*.72,parking.size.y*.72),Color(.83,.78,.70),false,false)
 draw_rect(parking.grow(-5),Color(.90,.77,.57,.53),false,1.1)
 draw_rect(Rect2(parking.position+Vector2(7,7),Vector2(148,24)),Color("564936"))
 draw_rect(Rect2(parking.position+Vector2(7,7),Vector2(148,24)),Color("a48054"),false,1)
 draw_string(ThemeDB.fallback_font,parking.position+Vector2(14,24),"TIMBER DISPATCH",HORIZONTAL_ALIGNMENT_LEFT,136,15,IVORY)
 # Large, readable fleet stall paint and worn ruts underneath, never walls.
 for i in range(base_data.slots.size()):
  var p:Vector2=base_data.slots[i]-owner_origin
  var lot=Rect2(p-Vector2(36,84),Vector2(72,159))
  draw_rect(lot,Color(.29,.25,.18,.12))
  for side in [-16,16]:
   draw_line(p+Vector2(side,-65),p+Vector2(side,66),Color(.28,.22,.16,.17),7)
   draw_line(p+Vector2(side+4,-60),p+Vector2(side+4,65),Color(.30,.24,.18,.12),2)
  for corner in [Vector2(0,0),Vector2(72,0),Vector2(0,159),Vector2(72,159)]:
   var a=lot.position+corner
   var along=1.0 if is_zero_approx(corner.x) else -1.0
   var across=1.0 if is_zero_approx(corner.y) else -1.0
   draw_line(a,a+Vector2(along*19,0),IVORY,2)
   draw_line(a,a+Vector2(0,across*25),IVORY,2)
  draw_string(ThemeDB.fallback_font,p+Vector2(-12,63),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_CENTER,24,16,Color("e9cf9f"))
 # A painted loading band beside, not across, the active approach.
 var marker=Vector2(parking.end.x-12,parking.position.y+40)
 for i in range(5):draw_line(marker+Vector2(-12,-i*6),marker+Vector2(0,-i*6-7),Color("c49b58"),1.8)
 # Road-facing stencil advertises the entrance, within the drive shoulders.
 var mouth=approach.get_center()-Vector2(0,approach.size.y*.5-21)
 draw_polyline(PackedVector2Array([mouth+Vector2(-9,-5),mouth+Vector2(0,4),mouth+Vector2(9,-5)]),Color(.94,.82,.59,.65),2,true)

func draw_station():
 var floor_rect=Rect2(0,0,180,90)
 var apron=Rect2(47,81,86,33)
 draw_rect(Rect2(-4,1,190,97),Color(.19,.16,.12,.19))
 draw_rect(apron,Color("71563b"))
 draw_rect(apron.grow(-2),Color("ad8559"))
 if plank:
  draw_texture_rect_region(plank,apron.grow(-2),Rect2(0,0,82,29),Color(.90,.79,.64),false,false)
 draw_rect(floor_rect,Color("a57a52"))
 if plank:
  draw_texture_rect_region(plank,floor_rect,Rect2(0,0,180,90),Color(.91,.83,.70),false,false)
 draw_rect(floor_rect.grow(-9),Color(.23,.18,.12,.48),false,1)
 # Bound the distinct imagery to the current solid desk; rugs/map are visual
 # only, rather than new furniture blocking the path to the same terminal.
 draw_rect(Rect2(10,9,39,11),Color("73513b"))
 draw_rect(Rect2(131,9,39,11),Color("73513b"))
 draw_rect(Rect2(10,11,39,2),Color("cb9562"))
 draw_rect(Rect2(131,11,39,2),Color("cb9562"))
 draw_rect(Rect2(11,23,36,21),Color("976d46"))
 draw_rect(Rect2(14,26,30,15),Color("436356"))
 draw_polyline(PackedVector2Array([Vector2(15,35),Vector2(24,30),Vector2(30,37),Vector2(39,29),Vector2(44,34)]),Color("c7bd87"),1.4,true)
 var runner=Rect2(68,47,44,30)
 draw_rect(runner,Color("924c37"))
 draw_rect(runner.grow(-2),Color("ac6746"),false,1)
 draw_line(Vector2(90,52),Vector2(90,72),Color("dfac72"),1.4)
 draw_line(Vector2(85,57),Vector2(95,57),Color("dfac72"),1.2)
 draw_line(Vector2(82,63),Vector2(98,63),Color("dfac72"),1.2)
 for rect:Rect2 in wall_rects:
  if rect.size.x<40 and rect.size.y<20:continue
  draw_rect(rect,INK)
  draw_rect(rect.grow(-1),Color("b08054"))
  if rect.size.x>rect.size.y:
   draw_line(rect.position+Vector2(1,2),Vector2(rect.end.x-1,rect.position.y+2),Color("e2ad76"),1)
  else:
   draw_line(rect.position+Vector2(2,2),Vector2(rect.position.x+2,rect.end.y-2),Color("e2ad76"),1)
 var desk=Rect2(73,20,34,14)
 draw_rect(desk,INK);draw_rect(desk.grow(-1),Color("a36c41"))
 draw_rect(Rect2(81,18,18,12),Color("303a36"))
 draw_rect(Rect2(83,20,14,7),Color("496e55"))
 draw_line(Vector2(86,24),Vector2(94,24),Color("a1c185"),1)
 draw_rect(Rect2(76,29,6,3),IVORY)
 draw_rect(Rect2(99,29,5,3),RUST)
 # Eave plaques/outside thresholds are coherent with the roof's entry porch.
 draw_line(Vector2(50,103),Vector2(130,103),Color("e3b57d"),1.8)
 draw_line(Vector2(53,109),Vector2(127,109),Color("d4a36a"),1.5)

func draw_roof():
 if roof_art:cutaway.draw_texture_rect(roof_art,Rect2(-14,-12,208,120),false)
 # Visible identity on a separate cutaway canvas. No world redraw to fade it.
 cutaway.draw_rect(Rect2(48,57,84,18),INK)
 cutaway.draw_rect(Rect2(50,58,80,16),Color("b47a4f"))
 cutaway.draw_rect(Rect2(52,59,76,14),Color("5b3928"))
 cutaway.draw_string(ThemeDB.fallback_font,Vector2(54,69),"RANGER HQ",HORIZONTAL_ALIGNMENT_CENTER,72,11,IVORY)
