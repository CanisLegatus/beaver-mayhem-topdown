extends Control
## One 2D instrument atlas, only attached when the rider visits a cab.
## The UVs on the three original Sculta display surfaces address this strip.
var title:=""
var destination:=""
var aperture:=""
var palette:=Color.WHITE
var leading:=false
func show_status(unit:String,service:String,doors:String,color:Color,lead:bool)->void:
 if title==unit and service==destination and doors==aperture and lead==leading:return
 title=unit;destination=service;aperture=doors;palette=color;leading=lead
 queue_redraw()
 var panel:=get_parent() as SubViewport
 panel.render_target_update_mode=SubViewport.UPDATE_ONCE
func _line(x:float,width:float,y:float,content:String,sz:int,c:Color)->void:
 draw_string(ThemeDB.fallback_font,Vector2(x,y),content,HORIZONTAL_ALIGNMENT_CENTER,width,sz,c)
func _draw()->void:
 draw_rect(Rect2(0,0,770,200),Color("07141f"))
 for r in [Rect2(4,5,222,190),Rect2(234,5,302,190),Rect2(544,5,222,190)]:
  draw_rect(r,palette.darkened(.57),false,2.)
  draw_rect(Rect2(r.position+Vector2(8,8),Vector2(r.size.x-16,26)),palette.darkened(.76))
 _line(8,214,32,"КАБИНА",16,palette)
 _line(8,214,110,"А" if leading else "Б",73,Color.WHITE)
 _line(8,214,163,"ВЕДУЩАЯ" if leading else "РЕЗЕРВ",20,palette)
 _line(240,290,32,"ПУТЕВОЙ ЛИСТ",16,palette)
 _line(240,290,97,title,33,Color.WHITE)
 _line(240,290,145,destination.left(35),13,palette)
 _line(549,212,32,"ДВЕРИ",16,palette)
 for i in 9:
  draw_rect(Rect2(567+i*20,75,12,32),Color("70f3bf") if aperture=="ОТКРЫТЫ" else palette)
 _line(549,212,163,aperture,19,Color.WHITE)
