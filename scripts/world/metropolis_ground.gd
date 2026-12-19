extends RefCounted
const Road=preload("res://scripts/world/district_roads.gd")
const Palette={"core":Color("9b9891"),"boulevard":Color("898980"),"north":Color("84948b"),"workshops":Color("938377"),"gardens":Color("7e9a80"),"market":Color("a58b73")}
static func paving(canvas,model,cell:Vector2i,data:Dictionary)->void:
 var role:String=data.metropolis_role
 var ink:Color=Palette.get(role,Color("99978b"))
 var base:=Vector2(cell)*800.
 var clip:=Rect2(base,Vector2.ONE*800.)
 var sidewalk:=Road.batch()
 var rim:=Road.batch()
 var pavers:=Road.batch()
 for row:Dictionary in data.get("metropolis_plazas",[]):
  var r:Rect2=row.rect
  canvas.draw_rect(r.grow(3.),ink.darkened(.22))
  canvas.draw_rect(r,ink)
  for dy in range(10,int(r.size.y),28):
   canvas.draw_line(r.position+Vector2(0,dy),Vector2(r.end.x,r.position.y+dy),ink.lightened(.20),1.)
 for edge:Dictionary in model.country.nearby_segments(cell):
  var a:Vector2=edge.a;var b:Vector2=edge.b
  if not Rect2(a,Vector2.ZERO).expand(b).grow(float(edge.width)*.5+35.).intersects(clip):continue
  var w:float=edge.width+(68. if role=="core" else 48.)
  Road.add_quad(rim,a,b,w+4.,clip)
  Road.add_quad(sidewalk,a,b,w,clip)
  var axis:=a.direction_to(b);var side:=axis.orthogonal()
  for sign_value:float in [-1.,1.]:
   var lateral:=side*(w*.5-7.)*sign_value
   Road.add_quad(pavers,a+lateral,b+lateral,3.,clip)
 Road.submit(canvas,rim,null,ink.darkened(.34))
 Road.submit(canvas,sidewalk,Road.texture(),ink)
 Road.submit(canvas,pavers,null,ink.lightened(.24))

static func furnishing(canvas,model,cell:Vector2i,data:Dictionary)->void:
 var role:String=data.metropolis_role
 var clip:=Rect2(Vector2(cell)*800.,Vector2.ONE*800.)
 var drawn:Dictionary={}
 for e:Dictionary in model.country.nearby_segments(cell):
  if not e.get("preview_edge",false) or float(e.width)<110.:continue
  var a:Vector2=e.a;var b:Vector2=e.b
  var axis:=a.direction_to(b)
  if not (absf(axis.x)>.98 or absf(axis.y)>.98):continue
  var side:=axis.orthogonal()
  if a.distance_to(b)>360. and role!="gardens":
   var stripe_at:=a.lerp(b,.12)
   if clip.grow(-42.).has_point(stripe_at):
    for i in range(-3,4):
     var p:=stripe_at+side*(float(i)*15.)
     canvas.draw_line(p-axis*16.,p+axis*16.,Color("ddd5bd"),6.)
  for fallback:float in [.19,.61,.88]:
   if a.distance_to(b)<180.:continue
   var p:=a.lerp(b,fallback)+side*(float(e.width)*.5+20.)
   if not clip.grow(-20.).has_point(p) or drawn.has(Vector2i(p/60.)):continue
   drawn[Vector2i(p/60.)]=true
   if role in ["north","gardens"] and fallback>.5:
    canvas.draw_rect(Rect2(p-Vector2(11,7),Vector2(22,14)),Color("504538"))
    canvas.draw_circle(p,11.,Color("486647"));canvas.draw_circle(p-Vector2(2,2),8.,Color("85936c"))
   else:
    canvas.draw_line(p+Vector2(-13,10),p+Vector2(2,5),Color(0,0,0,.24),5.)
    canvas.draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),Color("433f3c"))
    canvas.draw_line(p,p+Vector2(0,-29),Color("55595a"),3.)
    canvas.draw_line(p+Vector2(0,-29),p+Vector2(7,-29),Color("55595a"),3.)
    canvas.draw_circle(p+Vector2(8,-29),3.7,Color("e7d29a"))
