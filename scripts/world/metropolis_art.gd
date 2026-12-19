extends RefCounted
# Exact subregions on two true-alpha atlases. Every contact is the lower
# central edge; no graphics or metadata modify physical lot dimensions.
const KEY:="city30/metropolis-facades"
const TERRACE_KEY:="city30/metropolis-terraces"
const FRAMES={
 "spacex":Rect2(197,0,285,621),
 "lumber":Rect2(762,0,307,621),
 "beaver":Rect2(182,625,312,629),
 "outcast":Rect2(766,623,296,629),
}
const TERRACES={
 "spacex":Rect2(34,11,543,590),
 "lumber":Rect2(638,10,536,590),
 "beaver":Rect2(9,640,583,592),
 "outcast":Rect2(620,647,572,592),
}
const TINTS=[Color(1.0,1.0,.99),Color(.92,.97,.99),Color(1.,.96,.89),Color(.96,.97,.92)]

# Adaptive reuse in the core is presentation-only: the same canonical lot
# object, physical rooms, link and resident registry remain untouched.
static func profile(model,info:Dictionary)->Dictionary:
 if info.has("metro_tower"):return info
 if model.world_pack==null or model.world_pack.metropolis==null or info.has("civic_kind"):return {}
 if info.type not in ["house","cabin","mansion"] or info.form!="rectangle" or int(info.get("district_turn",0))!=0:return {}
 var cell:=Vector2i((Vector2(info.rect.position)/800.).floor())
 var role:String=model.chunks[cell].get("metropolis_role","")
 var central:bool=role=="core"
 var seam:bool=role=="north" and cell.y in [114,115] and cell.x==129
 if not central and not seam:return {}
 if cell in [model.tavern.cell,model.trump.cell,model.baked_home.cell] or (model.bases.has(model.province(cell)) and model.bases[model.province(cell)].cell==cell):return {}
 for i in 7:
  var witness:Dictionary=model.investigation.people.get("witness-%d"%i,{})
  if witness.get("home_cell",witness.get("cell",Vector2i(-1,-1)))==cell:return {}
 var pick:=posmod(int(info.seed)/127,11)
 if pick==0 or (seam and pick>7):return {}
 var depth:=.67+float(pick%5)*.045
 var theme:String={"beaver":"beaver","redneck":"lumber","spacex":"spacex","outcast":"outcast"}.get(model.owner_at(cell),"lumber")
 var display:=info.duplicate()
 display.metro_tower={"style":theme,"variant":pick%2,"height":depth,"role":"midrise"}
 return display

static func wants_terrace(info:Dictionary)->bool:
 # Alternate individual lots within a block. Adjacent blocks invert the
 # pattern across the street instead of repeating one mass down the boulevard.
 # A stable cadastral ID, not simulation order/entry direction, chooses shape.
 var c:=Vector2i((Vector2(info.rect.position)/800.).floor())
 var cadastral:=String(info.get("id","")).get_slice("-",3)
 var lot:int=int(cadastral) if cadastral.is_valid_int() else int(info.get("seed",0))/127
 var phase:=posmod(lot+c.x+c.y,4)
 if info.type in ["shop","workshop"]:return phase!=3
 if info.rect.size.x>=220.0:return phase!=1
 return phase%2==0

static func frame(info:Dictionary,occupied:bool,wide:bool=false)->Rect2:
 var catalog:Dictionary=TERRACES if wide else FRAMES
 return catalog.get("outcast" if occupied else info.metro_tower.get("style","lumber"),catalog.lumber)

static func dimensions(info:Dictionary,door:Vector2,wide:bool=false,taller:bool=false)->Rect2:
 var tower:Dictionary=info.metro_tower
 var lot:Vector2=info.rect.size
 var role:String=tower.get("role","core")
 var w:=lot.x+(7. if wide else 4.)
 var h:=w*clampf(float(tower.get("height",1.)),.62,1.12)
 # Keep retail/factory silhouettes visibly lower than residential towers;
 # parks get the lowest perimeter buildings. Variants don't move the door.
 h*=(1.34 if info.type=="house" else 1.20) if wide else (2.02 if info.type=="house" else 1.54 if info.type=="shop" else 1.38)
 if role=="gardens":h*=.84
 if posmod(int(tower.get("variant",0)),2)==1:h*=.90
 if taller:h*=1.24 if wide else (1.32 if role!="midrise" else 1.22)
 h=maxf(lot.y+(11. if wide else 20.),h)
 return Rect2(Vector2(door.x-w*.5,lot.y-h),Vector2(w,h))

static func paint(target:CanvasItem,bank,info:Dictionary,door:Vector2,occupied:bool,wide:bool=false,taller:bool=false)->bool:
 var atlas:Texture2D=bank.get_texture(TERRACE_KEY if wide else KEY)
 var dst:=dimensions(info,door,wide,taller)
 if atlas==null:
  _placeholder(target,dst,"outcast" if occupied else info.metro_tower.get("style","lumber"),wide)
  return true
 var source:=frame(info,occupied,wide)
 var ink:Color=TINTS[posmod(int(info.get("seed",0)) / 4096,TINTS.size())]
 target.draw_texture_rect_region(atlas,dst,source,ink,false,true)
 return true

# Clearly temporary, deterministic render treatment until both original
# transparent authored art sheets are available. No footprint change.
static func _placeholder(target:CanvasItem,dst:Rect2,style:String,wide:bool)->void:
 var colors:Dictionary={"lumber":[Color("795143"),Color("aa7657"),Color("bd9e72")],"beaver":[Color("304639"),Color("4a644a"),Color("9eaf72")],"spacex":[Color("364b58"),Color("557282"),Color("78e7e8")],"outcast":[Color("474346"),Color("666465"),Color("ce8357")]}
 var tint:Array=colors.get(style,colors.lumber)
 var rise:=dst.size.y*(.18 if wide else .13)
 var caps:=dst.size.x*.09
 var p:=dst.position
 var e:=dst.end
 var silhouette:=PackedVector2Array([p+Vector2(caps,0.),Vector2(e.x-caps,p.y),Vector2(e.x,p.y+rise*.54),e,Vector2(p.x,e.y),p+Vector2(0.,rise*.54)])
 target.draw_colored_polygon(silhouette,tint[0])
 target.draw_colored_polygon(PackedVector2Array([p+Vector2(caps,0.),Vector2(e.x-caps,p.y),Vector2(e.x,p.y+rise*.54),Vector2(e.x,p.y+rise),p+Vector2(0.,rise),p+Vector2(0.,rise*.54)]),tint[1])
 target.draw_rect(Rect2(p+Vector2(caps,5.),Vector2(dst.size.x-caps*2.,rise*.53)),tint[0].darkened(.14))
 var rows:=clampi(floori((dst.size.y-rise-12.)/36.),2,11)
 for y in rows:
  var h:=p.y+rise+8.+float(y)*29.
  target.draw_line(Vector2(p.x+5.,h+3.),Vector2(e.x-5.,h+3.),tint[1],5.)
  for x in range(1,5):
   var at:=Vector2(p.x+dst.size.x*float(x)/5.,h+9.)
   target.draw_rect(Rect2(at-Vector2(7.,0.),Vector2(14.,10.)),tint[0].darkened(.35))
   target.draw_rect(Rect2(at-Vector2(5.,-2.),Vector2(10.,6.)),tint[2].lerp(tint[0],.33))
 target.draw_rect(Rect2(Vector2(dst.get_center().x-12.,e.y-23.),Vector2(24.,23.)),tint[2].darkened(.42))
