extends RefCounted
## Matched optical accents for the existing car art. Two lens pairs, no
## per-car CanvasItem or PointLight2D. +X in world; -Y in upright artwork.
const FRONT_OFFSET:=.43
const REAR_OFFSET:=.43
const LENS_SIDE:=.30
const OPTICS:=Rect2(0,0,32,32)
const DAY:=Rect2(0,34,32,32)
static var _lenses:Texture2D

static func night_strength(game)->float:
 if not is_instance_valid(game):return 0.
 var atmosphere=game.get("atmosphere")
 return atmosphere.road_lamp_strength if is_instance_valid(atmosphere) else 0.

static func level(strength:float)->int:
 return roundi(clampf(strength,0.,1.)*16.)

static func draw_lenses(node:Node2D,width:float,length:float,night:float,braking:bool)->void:
 # Four atlas quads replace the old four rectangles (and two braking circles).
 # Adjacent texture draws stay batchable; no per-car material or shader.
 if _lenses==null:_lenses=_make_lenses()
 var front:=Color(.76,.80,.68).lerp(Color(1.67,1.55,1.20),night)
 var rear:=Color(.46,.13,.11).lerp(Color(1.40,.23,.13),night)
 if braking:rear=Color(.92,.25,.12).lerp(Color(1.80,.36,.19),night)
 var corner:=width*LENS_SIDE
 var nose:=length*FRONT_OFFSET
 var tail:=length*REAR_OFFSET
 var lit:=night>.055
 var atlas:=OPTICS if lit else DAY
 var fs:=Vector2(clampf(width*.34,14.,19.),14.)
 var ts:=Vector2(fs.x*1.03,14.)
 if braking:ts*=1.24
 for x:float in [-corner,corner]:
  node.draw_texture_rect_region(_lenses,Rect2(Vector2(x,-nose)-fs*.5,fs),atlas,front)
  node.draw_texture_rect_region(_lenses,Rect2(Vector2(x,tail)-ts*.5,ts),atlas,rear)

static func _make_lenses()->Texture2D:
 var img:=Image.create(32,66,false,Image.FORMAT_RGBA8)
 for y in 32:
  for x in 32:
   var p:=Vector2(float(x)-15.5,float(y)-15.5)
   var dx:=maxf(absf(p.x)-2.5,0.)
   var core:=1.-smoothstep(2.2,3.8,Vector2(dx,p.y).length())
   var halo:=(1.-smoothstep(1.,15.4,Vector2(p.x,p.y*1.06).length()))*.27
   img.set_pixel(x,y,Color(1.,1.,1.,maxf(core,halo)))
   img.set_pixel(x,y+34,Color(1.,1.,1.,core))
 return ImageTexture.create_from_image(img)
