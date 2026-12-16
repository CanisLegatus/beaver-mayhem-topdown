extends RefCounted
## Gen9 only, pure illustration. Geometry, anchor and true threshold are native.
## The single filtered texture atlas is shared through AssetBank, not duplicated.
const Art=preload("res://scripts/world/building_theme_catalog.gd")
const ATLAS="quarter_civic/service_roof_kit"
const TILE:=128.
const FACTIONS=["beaver","redneck","spacex"]
const ORNAMENT_ROLES=["civil_admin","police","shop"]
const COLORS={
 "beaver":["302b27","9b7346","bd9260","6a533a","8c9a59","f3d9a2"],
 "redneck":["343531","a6a38f","d4c7af","606c66","a6594b","f6dfb4"],
 "spacex":["1c2932","546775","9faeb0","31444e","4fabc0","d5eff5"]}
const ROLE_INK={"hospital":"a8e0c4","police":"91c9fa","civil_admin":"f4d191","shop":"f9e4b1"}

static func role(info:Dictionary)->String:
 var kind:String=info.get("civic_kind","")
 if kind in ["hospital","police","civil_admin"]:return kind
 # Avoid covering visibly open wings or courtyards of legacy lots.
 return "shop" if info.get("type","")=="shop" and info.get("form","rectangle")=="rectangle" else ""

static func spec(info:Dictionary,faction:String)->Dictionary:
 var job:=role(info)
 if not FACTIONS.has(faction) or job=="":return {}
 var native:=Art.native_geometry(info)
 return {"role":job,"faction":faction,"size":native.size,"door":native.canonical_door,
  "ink":Color(ROLE_INK[job]),"ornament":region(job,faction)}

static func region(job:String,faction:String)->Rect2:
 var x:=FACTIONS.find(faction)
 var y:=ORNAMENT_ROLES.find(job)
 if x<0 or y<0:return Rect2()
 # 4px gutters on every cell, gutter extrusion separated at import.
 return Rect2(TILE*x+4.,TILE*y+4.,TILE-8.,TILE-8.)

static func _r(s:Vector2,x:float,y:float,w:float,h:float)->Rect2:
 return Rect2(s*Vector2(x,y),s*Vector2(w,h))

static func _roof(canvas:Node2D,s:Vector2,theme:String,c:Array)->void:
 # Every tile leaves the same solid plinth under the painted silhouette.
 canvas.draw_rect(Rect2(Vector2.ZERO,s),c[0])
 canvas.draw_rect(_r(s,.018,.025,.964,.95),c[1].darkened(.17))
 match theme:
  "beaver":
   canvas.draw_rect(_r(s,.03,.07,.94,.78),c[1])
   for i in range(1,7):
    var y:=.07+i*.108
    canvas.draw_line(s*Vector2(.034,y),s*Vector2(.966,y),c[3],1.4,true)
    for k in range(1,8):
     var x:=.031+(k-.45*float(i%2))*.117
     canvas.draw_line(s*Vector2(x,y-.105),s*Vector2(x,y),c[2].darkened(.16),.9,true)
   canvas.draw_colored_polygon(PackedVector2Array([s*Vector2(.025,.065),s*Vector2(.975,.065),s*Vector2(.802,.23),s*Vector2(.193,.23)]),c[2])
   canvas.draw_line(s*Vector2(.195,.232),s*Vector2(.805,.232),c[3],2.0,true)
  "redneck":
   canvas.draw_rect(_r(s,.035,.065,.93,.80),c[2])
   canvas.draw_rect(_r(s,.07,.12,.86,.66),c[3])
   canvas.draw_rect(_r(s,.09,.155,.82,.59),c[1])
   for i in range(1,7):
    var x:=.10+i*.113
    canvas.draw_line(s*Vector2(x,.16),s*Vector2(x,.742),c[3].lightened(.28),1.1,true)
   canvas.draw_line(s*Vector2(.09,.39),s*Vector2(.91,.39),c[2].lightened(.12),2.8,true)
  "spacex":
   var shell:=PackedVector2Array([s*Vector2(.14,.04),s*Vector2(.86,.04),s*Vector2(.978,.18),
    s*Vector2(.978,.77),s*Vector2(.86,.9),s*Vector2(.14,.9),s*Vector2(.022,.77),s*Vector2(.022,.18)])
   canvas.draw_colored_polygon(shell,c[2])
   var small:=PackedVector2Array()
   for p:Vector2 in shell:small.append(s*.5+(p-s*.5)*Vector2(.93,.89))
   canvas.draw_colored_polygon(small,c[3])
   canvas.draw_rect(_r(s,.11,.20,.78,.53),c[1])
   canvas.draw_rect(_r(s,.135,.228,.73,.474),c[0])
   for side:float in [.10,.90]:
    canvas.draw_line(s*Vector2(side,.26),s*Vector2(side,.67),c[4],2.2,true)
   for side:float in [.175,.814]:
    for i in 5:
     canvas.draw_rect(_r(s,side,.30+i*.059,.011,.036),c[2].darkened(.15))

static func _strip(canvas:Node2D,s:Vector2,job:String,c:Array,theme:String,ink:Color)->void:
 match job:
  "hospital":
   # A readably different broad medical deck, not a corporate logo.
   canvas.draw_rect(_r(s,.22,.15,.56,.62),c[2].darkened(.09))
   canvas.draw_rect(_r(s,.26,.20,.48,.52),c[3])
   canvas.draw_rect(_r(s,.28,.23,.44,.46),c[4].darkened(.60))
   canvas.draw_rect(_r(s,.43,.272,.14,.369),ink)
   canvas.draw_rect(_r(s,.338,.388,.324,.137),ink)
  "civil_admin":
   # Symmetric ceremonial colonnade remains readable without the cupola.
   canvas.draw_rect(_r(s,.12,.59,.76,.25),c[3])
   canvas.draw_colored_polygon(PackedVector2Array([s*Vector2(.08,.62),s*Vector2(.50,.42),s*Vector2(.92,.62)]),c[2])
   canvas.draw_line(s*Vector2(.11,.76),s*Vector2(.89,.76),ink.darkened(.30),2.2,true)
   for i in 6:
    canvas.draw_rect(_r(s,.183+i*.117,.63,.043,.15),c[2].lightened(.16))
  "police":
   # Reinforced stripes and a shield distinguish it from civic colonnades.
   canvas.draw_rect(_r(s,.07,.23,.86,.48),c[0].lerp(Color("242f47"),.55))
   for i in 5:
    canvas.draw_line(s*Vector2(.10,.27+i*.083),s*Vector2(.90,.27+i*.083),c[3],1.,true)
   for side:float in [.117,.805]:
    canvas.draw_rect(_r(s,side,.25,.078,.042),ink)
    canvas.draw_rect(_r(s,side,.62,.078,.028),ink.darkened(.25))
   canvas.draw_colored_polygon(PackedVector2Array([s*Vector2(.39,.52),s*Vector2(.61,.52),
    s*Vector2(.60,.64),s*Vector2(.5,.74),s*Vector2(.40,.64)]),ink)
   canvas.draw_circle(s*Vector2(.50,.606),minf(s.x,s.y)*.034,c[0],true,-1.,true)
  "shop":
   # Long striped apron with showroom fixtures ABOVE the real threshold.
   var hi:Color=c[5] if theme!="spacex" else Color("9dc1ce")
   var lo:Color=c[4] if theme!="spacex" else Color("4c849d")
   for i in 9:
    var x:=.067+i*.096
    canvas.draw_rect(_r(s,x,.43,.097,.28),hi if i%2==0 else lo)
    canvas.draw_rect(_r(s,x,.66,.097,.064),(hi if i%2==0 else lo).darkened(.16))
    canvas.draw_rect(_r(s,x+.01,.728,.077,.060),hi.darkened(.27) if i%2==0 else lo.darkened(.23))

static func draw(canvas:Node2D,style:Dictionary,atlas:Texture2D)->void:
 var s:Vector2=style.size
 var faction:String=style.faction
 var job:String=style.role
 var ink:Color=style.ink
 var c:Array=[]
 for hue:String in COLORS[faction]:c.append(Color(hue))
 _roof(canvas,s,faction,c)
 _strip(canvas,s,job,c,faction,ink)
 var src:Rect2=style.ornament
 if atlas!=null and src.has_area():
  var vertical:float=.42 if job=="civil_admin" else .35 if job=="police" else .44
  var size:=Vector2(minf(s.x*.39,s.y*.54),s.y*vertical)
  var at:=s*Vector2(.5,.35 if job=="civil_admin" else .32 if job=="police" else .355)
  canvas.draw_texture_rect_region(atlas,Rect2(at-size*.5,size),src,Color.WHITE,false,true)
 # Distinguish the one native threshold from all rooftop ornaments.
 var door:Vector2=style.door
 var half:=minf(20.,minf(door.x,s.x-door.x))
 if half>2.:
  canvas.draw_rect(Rect2(door+Vector2(-half,-13.),Vector2(half*2.,13.)),c[0])
  canvas.draw_rect(Rect2(door+Vector2(-half+3.,-5.),Vector2(half*2.-6.,3.)),ink)
