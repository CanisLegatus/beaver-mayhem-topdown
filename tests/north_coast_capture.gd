extends SceneTree
# Diagnostic, actual coast geometry only. No fixed-world archive or reference art.
const Coast=preload("res://scripts/world/north_coast.gd")
class Chart extends Node2D:

 func title(p:Vector2,s:String,size:=16,c:=Color("#e6ebe7"))->void:
  draw_string(ThemeDB.fallback_font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)
 func _draw()->void:
  draw_rect(Rect2(0,0,1280,720),Color("#142228"))
  title(Vector2(50,60),"СЕВЕРНОЕ ПОБЕРЕЖЬЕ",28)
  title(Vector2(52,86),"Диагностическая карта Godot · геометрия, граница суши и места причалов",15,Color("#9dafae"))
  var scale:=.00568
  draw_set_transform(Vector2(54,199))
  Coast.draw_atlas(self,205600.,scale)
  for site:Dictionary in Coast.ports():
   var at:Vector2=site.land*scale
   draw_line(at,Vector2(at.x,12),Color("#dec7a7"),1.)
   draw_circle(at,4. if site.kind=="main" else 3.,Color("#f5d2a3"))
   title(Vector2(at.x-46,31),site.name,14)
  draw_set_transform(Vector2.ZERO)
  title(Vector2(53,278),"Северная гавань — береговая сетка и доступ к пирсу",19)
  var center:=Vector2(103200.,-1100.)
  var tl:=Vector2(55,315)
  var sz:=Vector2(1170,330)
  var zoom:=.25
  var b:=Rect2(center-sz/(2.*zoom),sz/zoom)
  draw_rect(Rect2(tl,sz),Coast.SEA)
  for layer:Array in [[-55.,Coast.SURF],[-13.,Coast.SAND],[28.,Coast.LAND]]:
   for polygon:PackedVector2Array in Coast.strip(b,layer[0],true):
    var pp:=PackedVector2Array()
    for p:Vector2 in polygon:pp.append(tl+(p-b.position)*zoom)
    draw_colored_polygon(pp,layer[1])
  var harbor:=Coast.port("north-harbor-authority")
  var deck:Rect2=harbor.deck
  var berth:Vector2=tl+(Vector2(harbor.berth)-b.position)*zoom
  var yard:Vector2=tl+(Vector2(harbor.land)-b.position)*zoom
  draw_rect(Rect2(tl+(deck.position-b.position)*zoom,deck.size*zoom),Color("#857b69"))
  draw_circle(berth,4.,Color("#f5d2a3"));title(berth+Vector2(24,-7),"Причал",15)
  draw_circle(yard,4.,Color("#f5d2a3"));title(yard+Vector2(24,16),"Площадка терминала",15)
  draw_line(Vector2(78,620),Vector2(203,620),Color.WHITE,2.)
  title(Vector2(78,611),"500 м",13)
  title(Vector2(53,688),"Берег и причалы отрисованы кодом карты. Архив V7 и финальные модели здесь не загружены.",14,Color("#9dafae"))

func _initialize()->void:_run.call_deferred()
func _run()->void:
 root.size=Vector2i(1280,720)
 root.add_child(Chart.new())
 for i in 12:await process_frame
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 var out:=OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "/tmp/north-coast-godot.png"
 print("NORTH CAPTURE ",image.get_size()," ",image.save_png(out))
 quit()
