extends RefCounted
## Strategy map data from the same real entrances interacted with on foot.
## collect() is a snapshot for the map's own indexes; do not call it per frame.
## Do not draw, hit-test or offer navigation for rows with visible=false.

const HOME_ID:="player-home"
const KINDS:=["hospital","police","civil_admin","shop","home"]
const PORTAL_KINDS:=["hospital","police","civil_admin","shop"]
const CELL_SIZE:=800.0

static func collect(game,visible_only:=false)->Array:
 var result:Array=[]
 if game==null or not is_instance_valid(game.level):return result
 var level=game.level
 var state=game.strategy.state if is_instance_valid(game.strategy) else null
 var known:Dictionary=level.explored
 if game.building_portals!=null:
  for entry:Dictionary in game.building_portals.query(PORTAL_KINDS,[],Vector2.INF,INF,known if visible_only else null):
   var kind:String=entry.get("kind","")
   if kind not in PORTAL_KINDS:continue
   var building:Dictionary=entry.get("building",{})
   if building.is_empty() or building.get("destroyed",false):continue
   var at:Vector2=entry.get("door",Vector2.INF)
   if not at.is_finite():continue
   var cell:Vector2i=entry.get("cell",Vector2i((at/CELL_SIZE).floor()))
   var id:String=entry.get("id","")
   if id.is_empty():continue
   var district:String=entry.get("province","frontier")
   var original:String=entry.get("faction","neutral")
   var role:String=entry.get("role","")
   var label:String=entry.get("label","")
   result.append(_record(id,kind,at,known.get(cell,false),district,_owner(state,district,original),label,role))
 var home:Dictionary=level.home_site
 var door:Vector2=home.get("door",Vector2.INF)
 if not home.is_empty() and not home.get("destroyed",false) and door.is_finite():
  var cell:Vector2i=home.get("cell",Vector2i((door/CELL_SIZE).floor()))
  if not visible_only or known.get(cell,false):
   var district:String=level.model.province(cell)
   result.append(_record(HOME_ID,"home",door,known.get(cell,false),district,
    _owner(state,district,level.model.owner_at(cell)),"Мой дом","player_home"))
 result.sort_custom(func(a,b):return a.id<b.id)
 return result

static func _owner(state,district:String,original:String)->String:
 if state==null:return original
 return str(state.territories.get(district,{}).get("owner",original))

static func _record(id:String,kind:String,at:Vector2,visible:bool,district:String,
 faction:String,label:String,role:String)->Dictionary:
 return {"id":id,"kind":kind,"pos":at,"visible":visible,"district":district,
  "faction":faction,"label":label,"role":role if not role.is_empty() else kind}

# Normalized, immutable glyph descriptions are also available to the headless
# legibility test. Role and outline work even with one shared ink color.
const GLYPHS:={
 "hospital":{"rects":[Rect2(-.68,-.25,1.36,.50),Rect2(-.25,-.68,.50,1.36)]},
 "police":{"paths":[[Vector2(-.61,-.52),Vector2(.61,-.52),Vector2(.56,.24),
  Vector2(0.,.67),Vector2(-.56,.24),Vector2(-.61,-.52)]],
  "dots":[Vector3(0.,-.07,.16)]},
 "civil_admin":{"paths":[[Vector2(-.74,-.22),Vector2(0.,-.68),Vector2(.74,-.22),Vector2(-.74,-.22)],
  [Vector2(-.42,-.06),Vector2(-.42,.49)],[Vector2(0.,-.06),Vector2(0.,.49)],
  [Vector2(.42,-.06),Vector2(.42,.49)],[Vector2(-.75,.62),Vector2(.75,.62)]]},
 "shop":{"paths":[[Vector2(-.54,-.62),Vector2(.54,-.62),Vector2(.78,-.14),
  Vector2(-.78,-.14),Vector2(-.54,-.62)],[Vector2(-.53,.04),Vector2(-.53,.56),
  Vector2(.53,.56),Vector2(.53,.04)],[Vector2(0.,.12),Vector2(0.,.41)]]},
 "home":{"paths":[[Vector2(-.75,-.04),Vector2(0.,-.70),Vector2(.75,-.04)],
  [Vector2(-.50,-.12),Vector2(-.50,.64),Vector2(.50,.64),Vector2(.50,-.12)]],
  "rects":[Rect2(-.13,.16,.26,.45)]}
}

static func draw_symbol(canvas:Control,kind:String,p:Vector2,radius:float,tint:Color)->void:
 # The caller owns contrasting backing / zoom / selection. Empty symbol
 # or an invisible entry should not become an interactive map dot.
 if radius<1. or not is_finite(radius) or not p.is_finite() or not GLYPHS.has(kind):return
 var width:=maxf(1.25,radius*.17)
 var glyph:Dictionary=GLYPHS[kind]
 for row:Rect2 in glyph.get("rects",[]):
  canvas.draw_rect(Rect2(p+row.position*radius,row.size*radius),tint)
 for dot:Vector3 in glyph.get("dots",[]):
  canvas.draw_circle(p+Vector2(dot.x,dot.y)*radius,dot.z*radius,tint,true,-1.,true)
 for points:Array in glyph.get("paths",[]):
  var path:=PackedVector2Array()
  for xy:Vector2 in points:path.append(p+xy*radius)
  canvas.draw_polyline(path,tint,width,true)
