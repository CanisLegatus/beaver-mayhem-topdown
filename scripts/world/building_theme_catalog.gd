extends RefCounted
## A drawing/placement contract, not a source of doors. The generator uses
## canonical coordinates (+Y = facing the street); native geometry stays final.
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Layouts=preload("res://scripts/world/layouts.gd")
const ART="quarter_civic/"
const HOSPITAL_SKINS={"beaver":"hospital_beaver","redneck":"hospital_lumber"}
const RULES={
 "hospital":{"size":Vector2(200,160),"apron":Vector2(78,54),"served":"hospital"},
 "kiosk":{"size":Vector2(86,74),"apron":Vector2.ZERO,"served":""},
 "market_square":{"size":Vector2(192,140),"apron":Vector2.ZERO,"served":""},
 "suburb":{"size":Vector2(152,104),"apron":Vector2.ZERO,"served":""},
 "park":{"size":Vector2(146,94),"apron":Vector2.ZERO,"served":""},
 "garden":{"size":Vector2(92,64),"apron":Vector2.ZERO,"served":""},
 "flowerbed":{"size":Vector2(57,37),"apron":Vector2.ZERO,"served":""},
 "pavement":{"size":Vector2(82,26),"apron":Vector2.ZERO,"served":""},
 "trash":{"size":Vector2(37,37),"apron":Vector2.ZERO,"served":""}
}

static func footprint(theme:String,variant:String,served:String="")->Dictionary:
 if not RULES.has(variant):return {}
 var rule:Dictionary=RULES[variant]
 var service:String=served if served!="" else rule.served
 if service!=rule.served:return {}
 var size:Vector2=rule.size
 var entry:Vector2=Vector2.ZERO
 var apron:=Rect2()
 if service!="":
  entry=Layouts.door({"rect":Rect2(Vector2.ZERO,size),"cells":Layouts.make(size,"rectangle")})
  apron=Rect2(entry-Vector2(rule.apron.x*.5,0),rule.apron)
 return {"size":size,"entrance_offset":entry,"served_type":service,"clear_apron":apron,
  "render_variant":str(HOSPITAL_SKINS.get(theme,"hospital_generic")) if variant=="hospital" else variant,
  "has_entry":service!=""}

static func native_geometry(info:Dictionary)->Dictionary:
 var size:Vector2=info.get("district_source_size",info.rect.size)
 var turn:int=info.get("district_turn",0)
 var tx:=Orientation.transform_of(size,turn)
 var east:Vector2=Orientation.local_door(info)
 return {"size":size,"local_door":east,"canonical_door":tx.affine_inverse()*east,"turn":turn}

static func hospital_asset(info:Dictionary)->String:
 if info.get("civic_kind","")!="hospital":return ""
 var skin:String=HOSPITAL_SKINS.get(info.get("regional_style",""),"")
 return ART+skin if skin!="" else ""

static func roof_regions(dim:Vector2,entrance_x:float,pixels:Vector2)->Array:
 # The atlas uses x=.5 for the only door. Nine-slicing isn't appropriate
 # here; stretch the two halves about the native entrance to keep it exact.
 var x:=clampf(entrance_x,1.,dim.x-1.)
 var center:=pixels.x*.5
 return [[Rect2(0,0,x,dim.y),Rect2(0,0,center,pixels.y)],
  [Rect2(x,0,dim.x-x,dim.y),Rect2(center,0,pixels.x-center,pixels.y)]]

static func draw_hospital(canvas:Node2D,info:Dictionary,art:Texture2D)->void:
 var g:=native_geometry(info)
 var px:=art.get_size()
 var dim:Vector2=g.size
 var lumber:bool=info.get("regional_style")=="redneck"
 # Illustrated corners must not imply walkable space where native walls
 # are solid, so the building sits on a matching retaining plinth.
 var base:=Rect2(Vector2.ZERO,dim)
 canvas.draw_rect(base,Color("636763") if lumber else Color("52442f"))
 canvas.draw_rect(base.grow(-3),Color("adb3a4") if lumber else Color("95805a"))
 for pair in roof_regions(dim,g.canonical_door.x,px):
  canvas.draw_texture_rect_region(art,pair[0],pair[1])
 var door:Vector2=g.canonical_door
 var rim:=Rect2(door+Vector2(-19,-5),Vector2(38,5))
 canvas.draw_rect(rim,Color("d2dfb9") if lumber else Color("f7d58d"))
