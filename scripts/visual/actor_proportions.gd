extends RefCounted
## Only presentation changes: movement bodies, damage volumes, and offsets remain in world units.
const BASE:=84.375 # Original classic hero: 225 opaque pixels × 96/256.
const CIVILIAN:=BASE
const BOSSES:={"elder":171.0,"raskolnikov":173.0,"musk":96.0}
const SILHOUETTES=preload("res://scripts/visual/actor_silhouettes.gd")

static func target_extent(kind:String)->float:
 return BOSSES.get(kind,BASE)

static func opaque_bounds(tex:Texture2D)->Rect2:
 if tex==null:return Rect2(0,0,1,1)
 var stem:=tex.resource_path.trim_prefix("res://assets/").get_basename()
 var measured:Rect2i=SILHOUETTES.RECTS.get(stem,Rect2i(Vector2i.ZERO,Vector2i(tex.get_size())))
 return Rect2(measured)

static func fit(tex:Texture2D, extent:float)->float:
 var bounds:=opaque_bounds(tex)
 return extent/maxf(1.0,maxf(bounds.size.x,bounds.size.y))

static func center(tex:Texture2D)->Vector2:
 if tex==null:return Vector2.ZERO
 return tex.get_size()*.5-opaque_bounds(tex).get_center()

static func painted_rect(tex:Texture2D,extent:float)->Rect2:
 var factor:=fit(tex,extent)
 return Rect2((center(tex)-tex.get_size()*.5)*factor,tex.get_size()*factor)
