extends SceneTree
# Construction, collision clearance and reveal contracts for the opt-in lab and hangar.
const Layouts=preload("res://scripts/world/layouts.gd")
const BuildingGeometry=preload("res://scripts/world/building_geometry.gd")
const ChunkGeometry=preload("res://scripts/world/chunk_geometry.gd")
const Building=preload("res://scripts/world/building.gd")
const CASES=[["sx_hangar",Vector2(280,200),6,0],["sx_lab",Vector2(240,200),5,3]]
var failures=0
var checks=0

class PreviewGame:
 extends RefCounted
 var player=Node2D.new()
 var assets=self
 func get_texture(_key):return null

func _initialize():run.call_deferred()

func check(ok:bool,label:String):
 checks+=1
 if not ok:
  failures+=1
  push_error("FAIL "+label)
 else:print("PASS ",label)

func info_for(role:String,size:Vector2,origin:Vector2)->Dictionary:
 return {"rect":Rect2(origin,size),"form":"rectangle","cells":Layouts.make(size,"rectangle"),"district_role":role,"type":"workshop","seed":38111,"roof":0}

func run():
 for spec in CASES:
  var anchor=Vector2(40,80) if spec[0]=="sx_hangar" else Vector2(480,120)
  var shifted=Vector2(20,80) if spec[0]=="sx_hangar" else Vector2(480,100)
  var sample_positions=[anchor,shifted,Vector2(160,160),Vector2(440,160),Vector2(80,280),Vector2(440,240)]
  for pos in sample_positions:
   var info=info_for(spec[0],spec[1],pos)
   var chunk=ChunkGeometry.prepare({"cell":Vector2i.ZERO,"buildings":[info],"props":[]},42)
   var geometry=chunk.buildings[0]
   var tag="%s @ %s"%[spec[0],str(pos)]
   check(geometry.furniture.size()==spec[2] and geometry.dividers.size()==spec[3],tag+" retains all props and dividers through automatic raster repair")
   check(geometry.resident_positions.size()>=4 and geometry.door_position==Layouts.door(info),tag+" has valid staff placements and preserves real doorway")
   check(not geometry.blocked(pos+geometry.door_position-Vector2(0,2)) and geometry.blocked(pos+Vector2(30,info.rect.size.y-4)),tag+" real door open, wall adjacent solid")
   var nav=chunk.nav
   var first=Vector2i((pos+geometry.door_position+Vector2(0,20))/40)
   for room in geometry.district_plan.rooms:
    var access=false
    for cell in info.cells:
     var local=Vector2(cell)*40+Vector2.ONE*20
     if not room.rect.has_point(local):continue
     var node=Vector2i((pos+local)/40)
     if not nav.is_point_solid(node) and not nav.get_id_path(first,node).is_empty():access=true;break
    check(access,tag+" reaches "+room.surface+" zone from the street")
   for prop in geometry.furniture:
    check(geometry.blocked(pos+prop.rect.get_center(),0),tag+" collides with authored prop "+prop.type)
  var origin=Vector2(160,160)
  var game=PreviewGame.new()
  var b=Building.new()
  b.setup(game,info_for(spec[0],spec[1],origin))
  root.add_child(b)
  game.player.position=origin+Vector2(spec[1].x*.5,-25)
  b._process(1.0)
  check(b.roof_alpha>=.99,spec[0]+" roof stays intact while player is outdoors")
  game.player.position=origin+b.door_position-Vector2(0,30)
  b._process(1.0)
  check(b.roof_alpha<=.01,spec[0]+" switches to interior only when entered")
  game.player.position=origin+b.door_position+Vector2(0,1)
  b._process(1.0)
  check(b.roof_alpha>=.99,spec[0]+" covers interior again after leaving")
  await process_frame
  await process_frame
  b.queue_free()
  await process_frame
  game.player.free()
  game.assets=null
 print("SPACEX_BUILDINGS_TEST checks=",checks," failures=",failures)
 quit(0 if failures==0 else 1)
