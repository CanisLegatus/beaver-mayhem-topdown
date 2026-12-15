extends RefCounted
## Compact post made of the exact native interior floor, prop and leaf data.
## The player and camera still belong to the common Room, with its normal scale.
const KIND:="waste_post"
const TITLE:="Сесть за стол"
const SIZE:=Vector2i(9,9)
const DAMP:=Color("54635b")
const STEEL:=Color("86918a")
const INK:=Color("1e2b2c")
const GOLD:=Color("ddb879")
const HONEY:=Color("ffdda0")

static func make(seed:int,id:String)->Dictionary:
 var salt:=("%d|guard-room|%s"%[seed,id]).sha256_buffer().decode_u32(0)
 var right:=posmod(salt,2)==1
 var floor_name:="workshop" if posmod(salt,3)!=0 else "concrete"
 var main:=Rect2i(1,1,7,5)
 var vestibule:=Rect2i(3,7,3,1)
 var floors:Array[String]=[]
 floors.resize(SIZE.x*SIZE.y);floors.fill("")
 for y in range(main.position.y,main.end.y):
  for x in range(main.position.x,main.end.x):floors[y*SIZE.x+x]=floor_name
 for y in range(vestibule.position.y,vestibule.end.y):
  for x in range(vestibule.position.x,vestibule.end.x):floors[y*SIZE.x+x]="brick"
 var gap:=Vector2i(4,6)
 var entry:=Vector2i(4,8)
 floors[gap.y*SIZE.x+gap.x]="concrete"
 floors[entry.y*SIZE.x+entry.x]="concrete"
 # Mirror the working end without moving the straight entry passage.
 var dx:=1 if not right else -1
 var clip:=Vector2i(2 if not right else 6,2)
 var seat:=clip+Vector2i(0,1)
 var fixtures:Array[Dictionary]=[
  _fixture("guard_desk",clip,[clip,clip+Vector2i(dx,0)]),
  _fixture("guard_chair",seat,[seat],false),
  _fixture("guard_lockers",Vector2i(7 if not right else 1,1),[Vector2i(7 if not right else 1,1)]),
  _fixture("guard_kettle",Vector2i(6 if not right else 2,1),[Vector2i(6 if not right else 2,1)]),
  _fixture("guard_sorting_bin",Vector2i(7 if not right else 1,4),[Vector2i(7 if not right else 1,4)]),
  _fixture("guard_extinguisher",Vector2i(5,7),[Vector2i(5,7)],false),
 ]
 return {"width":SIZE.x,"height":SIZE.y,"floors":floors,"entry":entry,"props":fixtures,
  "anchors":[Vector2i(6 if not right else 2,4)],
  "rooms":[{"rect":main,"kind":"guard_office","material":floor_name},{"rect":vestibule,"kind":"guard_vestibule","material":"brick"}],
  "doors":[entry,gap],"internal_doors":[{"cell":gap,"normal":Vector2i.DOWN,"hinge":-1 if right else 1}],
  "archetype":KIND,"service_room":"","guard_seat":seat,"guard_desk":clip,"guard_mirror":right}

static func _fixture(title:String,origin:Vector2i,cells:Array,solid:=true)->Dictionary:
 return {"kind":title,"cell":origin,"cells":cells,"solid":solid}

static func center(cell:Vector2i,tile:float)->Vector2:
 return (Vector2(cell)+Vector2.ONE*.5)*tile

static func floor_marks(canvas:Node2D,plan:Dictionary,tile:float,light:Texture2D)->void:
 var entry:=center(plan.entry,tile)
 var gap:=center(plan.internal_doors[0].cell,tile)
 var desk:=center(plan.guard_desk,tile)
 var seat:=center(plan.guard_seat,tile)
 # A scuffed bristle mat and a hazard plate separate the vestibule from the
 # office. Do not mark the chair as a collider: it is tucked in at the desk.
 var mat:=Rect2(entry-Vector2(45.,58.),Vector2(90.,32.))
 canvas.draw_rect(mat,Color("263431"))
 canvas.draw_rect(mat.grow(-2.2),Color("414a41"))
 for i in range(10):canvas.draw_line(mat.position+Vector2(5.+8.*i,4.),mat.position+Vector2(12.+8.*i,27.),Color("727361"),1.)
 for i in range(6):
  var at:=gap+Vector2(-20.+float(i)*7.,9.)
  canvas.draw_line(at-Vector2(0.,2.),at+Vector2(4.,2.),GOLD.darkened(.17),1.8,true)
 canvas.draw_arc(seat+Vector2(0,5.),20.,.22,PI-.22,16,Color("c0a472"),2.,true)
 if light!=null:
  # Gradients are permanently switched on inside; they don't consume a
  # PointLight node or affect the exterior's day/night/visibility.
  var main_lamp:=Rect2(desk-Vector2(63.,52.),Vector2(166.,151.))
  canvas.draw_texture_rect(light,main_lamp,false,Color(1.0,.92,.75,1.0))
  canvas.draw_texture_rect(light,Rect2(gap-Vector2(38.,48.),Vector2(76.,92.)),false,Color(1.0,.81,.62,1.0))
 # High windows/screens are actually drawn inside the perimeter walls so
 # they don't turn the solid camera boundaries into apparent walkways.
 var sill:=Rect2(Vector2(171.,50.),Vector2(68.,13.))
 canvas.draw_rect(sill.grow(2.),INK)
 canvas.draw_rect(sill,Color("718a87"))
 canvas.draw_rect(sill.grow(-2.),Color("96af9d"))
 canvas.draw_line(sill.get_center()-Vector2(0,5.),sill.get_center()+Vector2(0,5.),INK,2.)
 canvas.draw_rect(Rect2(Vector2(181.,69.),Vector2(48.,10.)),DAMP)
 canvas.draw_string(ThemeDB.fallback_font,Vector2(184.,77.),"ПОЛИГОН",HORIZONTAL_ALIGNMENT_CENTER,42.,7,Color("cdd2a5"))

static func furniture(canvas:Node2D,object:Dictionary,tile:float)->bool:
 var kind:String=object.kind
 if not kind.begins_with("guard_"):return false
 var at:=center(object.cell,tile)
 if kind=="guard_desk":
  at=(at+center(object.cells[1],tile))*.5
  _desk(canvas,at)
 else:
  match kind:
   "guard_chair":
    canvas.draw_circle(at+Vector2(0,3.),15.0,Color(0,0,0,.24))
    canvas.draw_circle(at,10.6,INK,true)
    canvas.draw_circle(at,8.0,Color("69584d"),true)
    canvas.draw_line(at+Vector2(-9,6.),at+Vector2(9,6.),STEEL,2.7,true)
    canvas.draw_line(at+Vector2(-12,13.),at+Vector2(12,13.),INK,2.2,true)
   "guard_lockers":
    _block(canvas,at,Vector2(35.,34.),Color("536366"))
    for i in range(2):
     var p:=at+Vector2(-13.+15.*float(i),-13.)
     canvas.draw_rect(Rect2(p,Vector2(13.,27.)),Color("75827e"))
     for j in 3:canvas.draw_line(p+Vector2(3.,4.+3.*j),p+Vector2(8.,4.+3.*j),INK,1.)
     canvas.draw_rect(Rect2(p+Vector2(8.,15.),Vector2(2.,6.)),GOLD)
   "guard_kettle":
    _block(canvas,at,Vector2(34.,28.),Color("556264"))
    canvas.draw_circle(at+Vector2(-1,0),9.2,Color("263637"),true)
    canvas.draw_circle(at+Vector2(-1,0),6.6,Color("a6afa8"),true)
    canvas.draw_arc(at+Vector2(0,1.),9.8,-1.7,-.3,8,INK,2.,true)
    canvas.draw_line(at+Vector2(-6,2),at+Vector2(-10,6),Color("9fb1ab"),2.8,true)
    canvas.draw_rect(Rect2(at+Vector2(9,-6),Vector2(3,5)),Color("e08254"))
   "guard_sorting_bin":
    _block(canvas,at,Vector2(34.,31.),Color("5a715a"))
    canvas.draw_rect(Rect2(at+Vector2(-12,-11),Vector2(24,22)),Color("3a4940"))
    for i in 4:
     canvas.draw_line(at+Vector2(-9.,-7.+5.*i),at+Vector2(9.,-7.+5.*i),STEEL.darkened(.4),1.4)
    canvas.draw_rect(Rect2(at+Vector2(-4,8),Vector2(8,3)),GOLD)
   "guard_extinguisher":
    var p:=at+Vector2(11.,-2.)
    canvas.draw_rect(Rect2(p-Vector2(4.,10.),Vector2(8.,21.)),Color("b55446"))
    canvas.draw_rect(Rect2(p-Vector2(4.,1.),Vector2(8.,5.)),Color("eac0a2"))
    canvas.draw_line(p-Vector2(0.,10.),p+Vector2(4.,-13.),INK,2.0)
 return true

static func _block(canvas:Node2D,at:Vector2,extent:Vector2,color_:Color)->void:
 var r:=Rect2(at-extent*.5,extent)
 canvas.draw_rect(Rect2(r.position+Vector2(3,4),r.size),Color(0,0,0,.25))
 canvas.draw_rect(r,INK)
 canvas.draw_rect(r.grow(-2.),color_)
 canvas.draw_line(r.position+Vector2(3.,2.),Vector2(r.end.x-3.,r.position.y+2.),STEEL,1.2)

static func _desk(canvas:Node2D,at:Vector2)->void:
 _block(canvas,at,Vector2(83.,32.),Color("877454"))
 # Tin-cased radio, illuminated lamp, shift ledger and a small set of cards.
 var radio:=Rect2(at+Vector2(-35.,-10.),Vector2(20.,15.))
 canvas.draw_rect(radio,INK)
 canvas.draw_rect(radio.grow(-1.5),Color("546260"))
 canvas.draw_rect(Rect2(radio.position+Vector2(2.,3.),Vector2(11.,4.)),Color("91bf9f"))
 for i in 3:canvas.draw_circle(radio.position+Vector2(5.+5.*i,11.),1.0,Color("c0ba94"),true)
 canvas.draw_line(radio.position+Vector2(17.,3.),radio.position+Vector2(19.,-5.),INK,1.3,true)
 var book:=Rect2(at+Vector2(-7.,-4.),Vector2(14.,16.))
 canvas.draw_rect(book.grow(1.),Color("533e34"))
 canvas.draw_rect(book,Color("d6cb95"))
 for i in 4:canvas.draw_line(book.position+Vector2(3.,3.+3.*i),book.position+Vector2(10.,3.+3.*i),Color("777f6f"),1.)
 for i in 3:
  var card:=Rect2(at+Vector2(15.+4.*i,2.+i),Vector2(7.,10.))
  canvas.draw_rect(card.grow(.5),INK)
  canvas.draw_rect(card,Color("dacda1"))
  canvas.draw_rect(Rect2(card.position+Vector2(2.,2.),Vector2(2.,2.)),Color("a86e58") if i!=1 else INK)
 var lamp:=at+Vector2(28.,-8.)
 canvas.draw_circle(lamp,10.,Color(HONEY,.14),true)
 canvas.draw_circle(lamp,7.0,Color(HONEY,.19),true)
 canvas.draw_circle(lamp,5.4,Color("98684b"),true)
 canvas.draw_circle(lamp,3.8,HONEY,true)
