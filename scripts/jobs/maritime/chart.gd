extends Control
const Bed=preload("res://scripts/jobs/maritime/bathymetry.gd")
const GREEN:=Color("#80dfb1")
const GOLD:=Color("#ffc96d")
const TEXT:=Color("#d2ebdf")
var voyage
var mode:="chart"
var font:Font
var bathy_texture:ImageTexture
var lines:=PackedVector2Array()
var refresh:=0.
const MAP_BOX:=Rect2(27.,49.,410.,222.)
var field_bounds:=Rect2(-20000.,-900.,40000.,20900.)
var cached_mode:=""
var builds:=0

func _ready()->void:
 font=ThemeDB.fallback_font
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 _rebuild("chart",Vector2.ZERO)

func _bounds(kind:String,p:Vector2)->Rect2:
 if kind!="local":return Rect2(-20000.,-900.,40000.,20900.)
 # Snap by 600m, cache per local sheet. No automatic course/waypoint.
 var center:=Vector2(roundf(p.x/600.)*600.,roundf(p.y/600.)*600.)
 return Rect2(clampf(center.x-2150.,-20000.,15700.),clampf(center.y-1075.,-900.,17850.),4300.,2150.)

func _rebuild(kind:String,p:Vector2)->void:
 var bounds:=_bounds(kind,p)
 if cached_mode==kind and field_bounds==bounds:return
 field_bounds=bounds;cached_mode=kind;builds+=1;lines.clear()
 var w:=101 if kind=="chart" else 85
 var h:=53 if kind=="chart" else 43
 var image:=Image.create_empty(w,h,false,Image.FORMAT_RGBA8)
 var depths:=PackedFloat32Array();depths.resize(w*h)
 var step:=bounds.size/Vector2(w-1,h-1)
 var scale:=2350. if kind=="chart" else 470.
 for row in h:
  for col in w:
   var en:=bounds.position+Vector2(col,row)*step
   var depth:=Bed.depth_at(en)
   depths[row*w+col]=depth
   var color:=Color("#6c6d54") if depth<0. else Color("#52828b").lerp(Color("#071e38"),smoothstep(0.,scale,depth))
   image.set_pixel(col,h-1-row,color)
 bathy_texture=ImageTexture.create_from_image(image)
 # Marching squares on a bounded cached numeric grid, each point sourced
 # from the real analytic bathymetry. No full-size world raster.
 var contours:=[12.,25.,50.,100.,200.,300.,450.,600.,850.,1200.,1600.,2000.] if kind=="chart" else [2.,5.,12.,25.,50.,100.,200.,300.,450.,600.,850.,1200.,1600.,2000.]
 for row in range(h-1):
  for col in range(w-1):
   var en:=bounds.position+Vector2(col,row)*step
   var points:=[en,en+Vector2(step.x,0),en+step,en+Vector2(0,step.y)]
   var d:=[depths[row*w+col],depths[row*w+col+1],depths[(row+1)*w+col+1],depths[(row+1)*w+col]]
   for contour:float in contours:
    var hits:=PackedVector2Array()
    for i in 4:
     var j:=(i+1)%4
     if (d[i]<contour)!=(d[j]<contour):
      hits.append(chartpoint(points[i].lerp(points[j],inverse_lerp(d[i],d[j],contour))))
    if hits.size()>=2:lines.append(hits[0]);lines.append(hits[1])
    if hits.size()>=4:lines.append(hits[2]);lines.append(hits[3])

func _process(dt:float)->void:
 refresh+=dt
 if visible and refresh>.083:
  refresh=0.;queue_redraw()

func txt(p:Vector2,s:String,c:=TEXT,f:=14)->void:
 draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1.,f,c)

func chartpoint(en:Vector2)->Vector2:
 var q:=(en-field_bounds.position)/field_bounds.size
 return MAP_BOX.position+Vector2(q.x,1.-q.y)*MAP_BOX.size

func _draw()->void:
 if voyage==null or font==null:return
 draw_rect(Rect2(Vector2.ZERO,size),Color("#101e26f5"))
 draw_rect(Rect2(Vector2.ZERO,size),Color("#456869"),false,1.0)
 var p:Vector2=voyage.p-voyage.berth
 if mode=="sonar":
  var trace:=Bed.sonar_transect(p,voyage.bow())
  var hi:=maxf(24.,ceilf(float(Array(trace).max())/10.)*10.)
  txt(Vector2(15,24),"ЭХОЛОТ  •  продольный разрез    128 м",GREEN,16)
  for j in 6:
   var y:=52.+j*44.
   draw_line(Vector2(44,y),Vector2(size.x-18,y),Color("#274750"))
   txt(Vector2(6,y+4),str(roundi(hi*float(j)/5.))+"м",TEXT,11)
  var polygon:=PackedVector2Array([Vector2(45,274)])
  var back:=Vector2.ZERO
  for i in trace.size():
   var now:=Vector2(45.+(size.x-64.)*i/32.,52.+clampf(trace[i]/hi,0.,1.)*220.)
   polygon.append(now)
   if i>0:draw_line(back,now,GOLD,2.,true)
   back=now
  polygon.append(Vector2(size.x-19.,274.))
  draw_colored_polygon(polygon,Color("#a679344f"))
  draw_line(Vector2(size.x*.5,52.),Vector2(size.x*.5,274.),GREEN,1.)
  var b:Dictionary=voyage.bathymetry(voyage.p)
  txt(Vector2(21,306),"Под килем %.1f м  •  %.1f °C  •  дно: %s"%[voyage.clearance_at(voyage.p),b.temperature,b.floor],GREEN)
  return
 if mode=="radar":
  txt(Vector2(15,24),"РАДАР  •  радиус 600 м",GREEN,16)
  var c:=Vector2(size.x*.5,165.)
  for i in 4:draw_arc(c,31.+i*31.,0.,TAU,64,Color("#3c7b63"),1.)
  draw_line(c-Vector2(0,125),c+Vector2(0,125),Color("#39635a"))
  draw_line(c-Vector2(125,0),c+Vector2(125,0),Color("#39635a"))
  var a:=float(voyage.elapsed)*1.24
  draw_line(c,c+Vector2(sin(a),-cos(a))*124,GREEN,2.)
  var sites:=[Vector2.ZERO,Vector2(48,-45),Vector2(-47,-58),Vector2(31,94),Vector2(-34,88)]
  for site:Vector2 in sites:
   var d:=site-p
   if d.length()<=600.:draw_circle(c+Vector2(d.x,-d.y)*.203,4.,GOLD)
  for pot in voyage.pots:
   var delta:Vector2=pot.position-voyage.p
   if delta.length()<=600.:draw_circle(c+Vector2(delta.x,-delta.y)*.203,2.,GREEN)
  txt(Vector2(20,309),"Береговые цели и помеченные буи • восток справа",TEXT)
  return
 if mode=="gps":
  txt(Vector2(18,31),"GPS / КОМПАС",GREEN,18)
  txt(Vector2(18,83),"ВОСТОК  %+.1f м   СЕВЕР  %+.1f м"%[p.x,p.y],TEXT,23)
  txt(Vector2(18,129),"Курс %03d°   Скорость %.1f уз"%[roundi(fposmod(rad_to_deg(voyage.heading),360.)),float(voyage.speed)*1.944],GREEN,20)
  txt(Vector2(18,173),"Причал: %03d°   %.0f м"%[roundi(voyage.bearing(voyage.berth)),p.length()],GOLD,20)
  for i in voyage.pots.size():
   var pot:Dictionary=voyage.pots[i];var target:Vector2=pot.position-voyage.berth
   txt(Vector2(18,211.+i*25.),"Буй %d: E%+.0f N%+.0f • %03d° • %.0f м"%[pot.id,target.x,target.y,roundi(voyage.bearing(pot.position)),p.distance_to(target)],TEXT)
  return
 _rebuild(mode,p)
 txt(Vector2(15,24),"КАРТА • 40×20 км" if mode=="chart" else "ЛОКАЛЬНАЯ • 4,3×2,15 км",GREEN,16)
 if bathy_texture!=null:draw_texture_rect(bathy_texture,MAP_BOX,false)
 if lines.size()>0:draw_multiline(lines,Color("#c1dbd25c"),1.,true)
 var interval:=5000. if mode=="chart" else 500.
 var x:=ceilf(field_bounds.position.x/interval)*interval
 while x<=field_bounds.end.x:
  var from:=chartpoint(Vector2(x,field_bounds.position.y))
  var to:=chartpoint(Vector2(x,field_bounds.end.y))
  draw_line(from,to,Color("#cfeddb55"))
  txt(from+Vector2(-13,15),str(roundi(x/1000.)) if mode=="chart" else "%.1f"%(x/1000.),TEXT,11)
  x+=interval
 var z:=ceilf(field_bounds.position.y/interval)*interval
 while z<=field_bounds.end.y:
  var from:=chartpoint(Vector2(field_bounds.position.x,z))
  var to:=chartpoint(Vector2(field_bounds.end.x,z))
  draw_line(from,to,Color("#cfeddb55"))
  txt(to+Vector2(-28,-4),str(roundi(z/1000.)) if mode=="chart" else "%.1f"%(z/1000.),TEXT,11)
  z+=interval
 if field_bounds.has_point(Vector2.ZERO):draw_circle(chartpoint(Vector2.ZERO),5.,GOLD)
 if field_bounds.grow(.5).has_point(p):
  var v:=chartpoint(p);draw_circle(v,4.,GREEN)
  var f:Vector2=voyage.bow();draw_line(v,v+Vector2(f.x,-f.y)*12.,GREEN,1.7,true)
 for pot in voyage.pots:
  var target:Vector2=pot.position-voyage.berth
  if field_bounds.has_point(target):
   var pt:=chartpoint(target)
   draw_circle(pt,4.,GOLD);txt(pt+Vector2(5,1),str(pot.id),GOLD,11)
 var depth:float=Bed.depth_at(p)
 txt(Vector2(16,310),"Север ↑ • Сетка, км • Здесь %.0f м глубины"%depth,TEXT,13)
