extends Node2D
const CivicRoof=preload("res://scripts/world/service_roof_art.gd")
var runtime
var territory_id=""
var cell=Vector2i.ZERO
var walls=[]
var dispatch_art
var district_theme=""
var cached_hp:float=-1
var cached_owner=""
var had_prompt=false
var district_world=false
var base_variant=0
var occupied_skin=false
var civic_hq:=false
var civic_atlas:Texture2D
var apron_highlight:=false
var apron_canvas:Node2D
const APRON_Z:=10 # Road overlays < apron < street light spill (13) < traffic (14).
func setup(r,id):
 runtime=r;territory_id=id;var t=r.state.territories[id];cell=t.cell;position=t.base.rect.position;z_index=25
 civic_hq=bool(r.state.civic_sites.get(id,{}).get("civil_admin",{}).get("consolidated_hq",false))
 if civic_hq:civic_atlas=r.game.assets.get_texture(CivicRoof.ATLAS)
 # Real three-sided interior, a wide south doorway and a solid computer desk.
 var geometry=[Rect2(0,0,180,8),Rect2(0,0,8,90),Rect2(172,0,8,90),Rect2(0,82,55,8),Rect2(125,82,55,8),Rect2(73,20,34,14)]
 if civic_hq:geometry=[Rect2(0,0,180,71),Rect2(0,71,63,19),Rect2(117,71,63,19)]
 for rect in geometry:
  var body=StaticBody2D.new();body.position=rect.get_center();body.collision_layer=1;body.collision_mask=0;body.set_meta("field_object",self)
  var shape=CollisionShape2D.new();var box=RectangleShape2D.new();box.size=rect.size;shape.shape=box;body.add_child(shape);add_child(body);walls.append(rect)
 district_world=r.game.level.model.generation>=7
 if district_world:
  base_variant=posmod(r.game.level.model.cell_seed(cell,976),5)
  district_theme=r.game.level.model.owner_at(cell)
 if not civic_hq and (t.base.get("district_preview",false) or (district_world and district_theme in ["redneck","spacex"])):
  district_theme=t.base.get("district_theme",district_theme)
  if district_theme=="spacex":
   dispatch_art=preload("res://scripts/strategy/spacex_dispatch_art.gd").new()
   dispatch_art.name="SpaceXDispatchArt"
  else:
   dispatch_art=preload("res://scripts/strategy/lumber_dispatch_art.gd").new()
   dispatch_art.name="LumberDispatchArt"
  dispatch_art.setup(t.base,position,walls,runtime.game.assets)
  add_child(dispatch_art)
 # Theme dispatch art already has its own correctly grounded yard. The HQ
 # fallback and consolidated civic HQ used to paint asphalt at structure Z.
 apron_canvas=Node2D.new();apron_canvas.name="ParkingPavement"
 apron_canvas.z_as_relative=false;apron_canvas.z_index=APRON_Z
 apron_canvas.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
 add_child(apron_canvas);apron_canvas.draw.connect(_draw_parking)
func _process(dt):
 if civic_hq:
  var state:Dictionary=runtime.state.territories[territory_id]
  var show_apron:bool=runtime.held==territory_id
  if cached_hp!=state.base_hp or cached_owner!=state.owner or apron_highlight!=show_apron:
   cached_hp=state.base_hp;cached_owner=state.owner;apron_highlight=show_apron;queue_redraw();apron_canvas.queue_redraw()
  return
 if district_world:
  var occupied=runtime.state.has_outcast_occupation(territory_id)
  if occupied_skin!=occupied:
   occupied_skin=occupied
   queue_redraw();apron_canvas.queue_redraw()
  if is_instance_valid(dispatch_art):dispatch_art.visible=not occupied
 if not is_instance_valid(dispatch_art):
  queue_redraw()
  if cached_owner!=runtime.state.territories[territory_id].owner:
   cached_owner=runtime.state.territories[territory_id].owner;apron_canvas.queue_redraw()
  return
 var player=runtime.game.player
 if not is_instance_valid(player):return
 var t=runtime.state.territories[territory_id]
 dispatch_art.tick(dt,to_local(player.global_position))
 var nearby=player.global_position.distance_squared_to(terminal_position())<110.0*110.0
 if cached_hp!=t.base_hp or cached_owner!=t.owner or had_prompt!=nearby:
  if cached_owner!=t.owner:apron_canvas.queue_redraw()
  cached_hp=t.base_hp
  cached_owner=t.owner
  had_prompt=nearby
  queue_redraw()
func _relocated_administration()->bool:
 return civic_hq or runtime.state.civic_sites.get(territory_id,{}).get("civil_admin",{}).has("previous_site")

func terminal_position()->Vector2:return global_position+Vector2(90,54)
func navigation_rects()->Array:
 var result=[]
 for wall in walls:result.append(Rect2(position+wall.position,wall.size))
 return result
func record_attacker(f):
 if f=="player" and not runtime.game.record_civic_offense(self,territory_id,"damage"):
  runtime.state.aggression(runtime.state.territories[territory_id].owner)
func damage(amount):
 var t=runtime.state.territories[territory_id];t.base_hp=maxf(0,t.base_hp-amount)
 if t.base_hp<=0:t.sabotaged_until=maxf(t.sabotaged_until,runtime.state.time+300)
func _draw():
 var t=runtime.state.territories[territory_id];var color=runtime.State.COLORS[t.owner]
 if civic_hq:
  draw_civic_hq(t,color)
  return
 var has_admin:=_relocated_administration()
 if has_admin:
  var font=ThemeDB.fallback_font
  draw_rect(Rect2(1,-29,152,23),Color("202b2a"))
  draw_rect(Rect2(1,-29,152,23),color.lightened(.18),false,1.5)
  draw_string(font,Vector2(7,-13),"АДМИНИСТРАЦИЯ",HORIZONTAL_ALIGNMENT_CENTER,140,12,Color("f7e6be"))
 if district_world and (occupied_skin or district_theme=="beaver"):
  draw_campaign_hq(t,color)
  return
 if is_instance_valid(dispatch_art):
  if district_world:
   for i in base_variant+1:
    var r=Rect2(Vector2(15+i*19,67+float(i%2)*7),Vector2(12,5))
    draw_rect(r,Color(color,.68))
  if district_theme=="spacex":draw_spacex_status(t,color)
  else:draw_dispatch_status(t,color)
  return
 var appearance=runtime.state.styles.at(position+Vector2(90,45));var ground=runtime.game.assets.get_texture("ground_"+appearance)
 if ground:draw_texture_rect(ground,Rect2(0,0,180,90),true)
 draw_rect(Rect2(8,8,164,74),Color("716247").darkened(.3 if t.base_hp>0 else .65))
 var logs=runtime.game.assets.get_texture("ground_spacex" if appearance=="spacex" else "logs")
 for wall in walls:
  if wall.size.x<40 and wall.size.y<20:continue
  if logs:draw_texture_rect(logs,wall.grow(4),false,Color(.8,.8,.8))
  else:draw_rect(wall,Color("9a7f54"))
 draw_rect(Rect2(73,20,34,14),Color("273c40"));draw_rect(Rect2(78,10,24,17),Color("0c1820"));draw_rect(Rect2(81,13,18,10),Color("65dfc0") if t.base_hp>0 else Color("994334"))
 draw_line(Vector2(155,0),Vector2(155,-43),Color("edd9a1"),3)
 draw_colored_polygon(PackedVector2Array([Vector2(155,-43),Vector2(185,-35),Vector2(155,-23)]),color)
 if not has_admin:draw_string(ThemeDB.fallback_font,Vector2(4,-9),"HQ  "+t.district,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("f5d8a4"))
 draw_rect(Rect2(0,97,180,4),Color("482e28"));draw_rect(Rect2(0,97,180*t.base_hp/400.0,4),color)
 if not _relocated_administration() and runtime.game.player.position.distance_to(terminal_position())<110:draw_string(ThemeDB.fallback_font,Vector2(25,127),"E / COMPUTER",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("8df1d9"))

func draw_dispatch_status(t:Dictionary,color:Color):
 var player=runtime.game.player
 # The pennant still reflects current ownership after a capture.
 draw_line(Vector2(158,-9),Vector2(158,-42),Color("e2be86"),2)
 draw_colored_polygon(PackedVector2Array([Vector2(160,-42),Vector2(184,-39),Vector2(179,-35),Vector2(185,-30),Vector2(160,-28)]),color)
 draw_line(Vector2(160,-41),Vector2(182,-38),Color(.97,.88,.69,.74),1)
 draw_circle(Vector2(159,12),3,Color("debb66") if t.base_hp>0 else Color("8c3a2f"))
 # Keep the out-of-service state and access prompt dynamic without rebuilding
 # the building, the parking surface, or their draw commands.
 if t.base_hp<400:
  draw_rect(Rect2(41,-23,98,5),Color("482e28"))
  draw_rect(Rect2(41,-23,98*clampf(t.base_hp/400.0,0,1.0),5),color)
 if not _relocated_administration() and is_instance_valid(player) and player.global_position.distance_squared_to(terminal_position())<110.0*110.0:
  draw_rect(Rect2(30,119,120,23),Color("3c3024"))
  draw_rect(Rect2(31,120,118,21),Color("ae8354"),false,1)
  draw_string(ThemeDB.fallback_font,Vector2(33,135),"E / DISPATCH",HORIZONTAL_ALIGNMENT_CENTER,114,13,Color("f0dbaf"))


func draw_spacex_status(t:Dictionary,color:Color):
 # Ownership and availability remain live even when the structure is static.
 draw_line(Vector2(169,-4),Vector2(169,-27),Color("bfced1"),2)
 draw_colored_polygon(PackedVector2Array([Vector2(168,-27),Vector2(190,-23),Vector2(168,-17)]),color)
 draw_line(Vector2(169,-26),Vector2(187,-23),Color("dee9e9"),1)
 draw_circle(Vector2(154,-4),3,Color("79dabe") if t.base_hp>0 else Color("ea7666"))
 if t.base_hp<400:
  draw_rect(Rect2(41,-17,98,5),Color("482e39"))
  draw_rect(Rect2(41,-17,98*clampf(t.base_hp/400.0,0,1.0),5),color)
 var player=runtime.game.player
 if not _relocated_administration() and is_instance_valid(player) and player.global_position.distance_squared_to(terminal_position())<110.0*110.0:
  draw_rect(Rect2(28,119,124,23),Color("162632"))
  draw_rect(Rect2(29,120,122,21),Color("75bfc9"),false,1)
  draw_string(ThemeDB.fallback_font,Vector2(32,135),"E / CONTROL",HORIZONTAL_ALIGNMENT_CENTER,116,13,Color("dcebec"))

func draw_campaign_hq(t:Dictionary,color:Color):
 var bank=runtime.game.assets
 var center=Rect2(0,0,180,90)
 var nearby=is_instance_valid(runtime.game.player) and runtime.game.player.position.distance_squared_to(terminal_position())<110.0*110.0
 if nearby:
  draw_rect(center,Color("3a493d") if occupied_skin else Color("7a6146"))
  for wall in walls:draw_rect(wall,Color("738978") if occupied_skin else Color("af9164"))
  draw_rect(Rect2(73,20,34,14),color)
 else:
  var texture=bank.get_texture("district_outcast/chapel" if occupied_skin else "district_beaver/bunkhouse" if base_variant%2==0 else "district_beaver/lodge")
  if texture:draw_texture_rect(texture,center.grow(9 if occupied_skin else 4),false)
 for i in base_variant+1:
  var p=Vector2(20+i*24,99+float(i%2)*7)
  draw_line(p,p+Vector2(13,0),Color(color,.7),2)
 draw_dispatch_status(t,color)


func draw_civic_hq(t:Dictionary,color:Color):
 var theme:String=t.owner if CivicRoof.FACTIONS.has(t.owner) else "redneck"
 var front:=Color("d4c7af") if theme=="redneck" else Color("ad8054") if theme=="beaver" else Color("a4c4cb")
 draw_rect(Rect2(3,5,181,92),Color(0,0,0,.26))
 CivicRoof.draw(self,{"role":"civil_admin","faction":theme,"size":Vector2(180,90),
  "door":Vector2(90,90),"ink":color.lightened(.32),"ornament":CivicRoof.region("civil_admin",theme)},civic_atlas)
 draw_rect(Rect2(5,69,170,21),front.darkened(.44) if t.owner=="outcast" else front.darkened(.26))
 draw_line(Vector2(5,70),Vector2(175,70),front,2)
 for x:float in [14.,43.,121.,150.]:
  draw_rect(Rect2(x,74,16,12),Color("202d38"))
  draw_rect(Rect2(x+2,76,12,8),color.lightened(.34) if t.base_hp>0 else Color("30353d"))
  draw_line(Vector2(x+8,75),Vector2(x+8,86),front.darkened(.22),1)
 draw_rect(Rect2(77,72,26,18),Color("141c22"))
 draw_rect(Rect2(67,89,46,7),front.darkened(.25))
 draw_line(Vector2(65,97),Vector2(115,97),front,1.5)
 draw_rect(Rect2(10,-22,160,20),Color("192127"))
 draw_rect(Rect2(10,-22,160,20),color.lightened(.22),false,1.5)
 draw_string(ThemeDB.fallback_font,Vector2(10,-8),"АДМИНИСТРАЦИЯ",HORIZONTAL_ALIGNMENT_CENTER,160,12,Color("f7ead2"))
 if t.base_hp<400.:
  draw_rect(Rect2(12,-29,156,3),Color("462825"))
  draw_rect(Rect2(12,-29,156*clampf(t.base_hp/400.,0.,1.),3),color)


func _draw_parking()->void:
 var t:Dictionary=runtime.state.territories[territory_id]
 var color:Color=runtime.State.COLORS[t.owner]
 if civic_hq:
  var yard:=Rect2(Vector2(t.base.parking.position)-position,t.base.parking.size)
  if yard.has_area():
   apron_canvas.draw_rect(yard,Color("3a4242"))
   for slot:Vector2 in t.base.slots:
    apron_canvas.draw_rect(Rect2(slot-position-Vector2(38,93),Vector2(76,186)),Color("75817e"),false,1.5)
  if apron_highlight:
   var zone:=Rect2(22,95,136,115)
   apron_canvas.draw_rect(zone,Color(.97,.72,.26,.12))
   for corner:Vector2 in [zone.position,Vector2(zone.end.x,zone.position.y),Vector2(zone.position.x,zone.end.y),zone.end]:
    var dx:=1. if corner.x==zone.position.x else -1.
    var dy:=1. if corner.y==zone.position.y else -1.
    apron_canvas.draw_line(corner,corner+Vector2(dx*13.,0.),Color("f8c46b"),2.)
    apron_canvas.draw_line(corner,corner+Vector2(0.,dy*13.),Color("f8c46b"),2.)
  return
 if district_world and (occupied_skin or district_theme=="beaver"):
  var yard=Rect2(t.base.parking.position-position,t.base.parking.size)
  var drive=Rect2(t.base.driveway.position-position,t.base.driveway.size)
  var surface=Color("2e4137") if occupied_skin else Color("8a7453").darkened(base_variant*.037)
  apron_canvas.draw_rect(yard,surface)
  apron_canvas.draw_rect(drive,surface)
  for slot in t.base.slots:
   var mark=Rect2(slot-position-Vector2(38,93),Vector2(76,186))
   apron_canvas.draw_rect(mark,Color(color,.48),false,2)
  return
 if is_instance_valid(dispatch_art):return
 var appearance=runtime.state.styles.at(position+Vector2(90,45))
 var ground=runtime.game.assets.get_texture("ground_"+appearance)
 var parking=Rect2(t.base.parking.position-position,t.base.parking.size)
 if ground:apron_canvas.draw_texture_rect(ground,parking,true)
 else:apron_canvas.draw_rect(parking,Color("4a4c40"))
 apron_canvas.draw_rect(parking,Color("abac85"),false,3)
 var drive=Rect2(t.base.driveway.position-position,t.base.driveway.size)
 apron_canvas.draw_rect(drive,Color("68614a"))
 for slot in t.base.slots:
  var p=slot-position
  apron_canvas.draw_rect(Rect2(p-Vector2(39,95),Vector2(78,190)),Color("c5bc8a"),false,2)
 apron_canvas.draw_string(ThemeDB.fallback_font,parking.position+Vector2(8,18),"FLEET",HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
