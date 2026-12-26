extends RefCounted
## Canonical locations in the fixed seed-60 Metropolis map. No link to a crowd serial.
const DUNYA:="metro.plotina.courier.dunya"
const VERSION:="world30-s60-g12-metropolis-v2"
const SITES:=[
 {"id":DUNYA,"voice":"v.dunya","place":"metro","site":"metro:zone-3-3","at":Vector2(2.85,-2.4)},
 {"id":"dialogue.courier.savva","voice":"v.savva","place":"street","site":"building-129-129-1","at":Vector2(103306,103445)},
 {"id":"dialogue.loader.raya","voice":"v.raya","place":"street","site":"building-46-129-2","at":Vector2(37484,104019)},
 {"id":"dialogue.baker.egor","voice":"v.egor","place":"street","site":"building-47-129-1","at":Vector2(38176,103559)},
 {"id":"dialogue.clerk.nina","voice":"v.nina","place":"interior","site":"building-75-100-0"},
 {"id":"dialogue.loader.lev","voice":"v.lev","place":"street","site":"building-74-102-0","at":Vector2(59586.40625,82100.21875)},
 {"id":"dialogue.guard.osya","voice":"v.osya","place":"street","site":"building-32-162-2","at":Vector2(25919.90039,130078.55469)},
 {"id":"dialogue.clerk.fenya","voice":"v.fenya","place":"street","site":"building-32-162-3","at":Vector2(25724.890625,129949.7734375)},
 {"id":"dialogue.baker.toma","voice":"v.toma","place":"street","site":"building-130-19-1","at":Vector2(104694,15519)},
 {"id":"dialogue.courier.yasha","voice":"v.yasha","place":"street","site":"building-131-20-0","at":Vector2(105029,16359)},
]
static func supported(g)->bool:
 if not is_instance_valid(g.level) or g.level.model==null:return false
 var pack=g.level.model.world_pack
 return g.world_seed==60 and pack!=null and pack.layout_id in [VERSION,"world30-s60-g12-neighborhoods-v3","world30-s60-g12-inner-districts-v4","world30-s60-g12-inner-districts-v5","world30-s60-g12-inner-districts-v6","world30-s60-g12-district-identity-v7"]
static func row(g,placement:Dictionary)->Dictionary:
 if not supported(g):return {}
 var a:Dictionary=g.social_personas.get(placement.voice,{})
 if a.is_empty():return {}
 return {"id":placement.id,"name":str(a.display_name_ru),"faction":str(a.faction),"occupation":str(a.role),"alive":true}
static func profile(g,placement:Dictionary)->Dictionary:
 var basic:=row(g,placement)
 if basic.is_empty():return {}
 var a:Dictionary=g.social_personas[placement.voice]
 var cell:=Vector2i((Vector2(placement.get("at",Vector2.ZERO))/800.).floor())
 if placement.place=="interior":cell=g.active_portal.cell
 var here:String=g.level.model.investigation.district(cell) if placement.place!="metro" else str(placement.site)
 basic.merge({"voice":str(a.id),"view":str(a.view_ru),"role":str(a.role),"knows":a.get("knows",[]),
  "personal_fact":str(a.personal_fact_ru),"place":str(placement.place),"district":here},true)
 return basic
static func at_site(place:String,site:String)->Dictionary:
 for p:Dictionary in SITES:
  if p.place==place and p.site==site:return p
 return {}
static func by_id(id:String)->Dictionary:
 for p:Dictionary in SITES:
  if p.id==id:return p
 return {}
