extends Control
## One tiny atlas meets the actual instrument panel; no HUD overlay required.
const Bed=preload("res://scripts/jobs/maritime/bathymetry.gd")
const GREEN:=Color("#70f5a1")
const CYAN:=Color("#81dfec")
const GOLD:=Color("#ffc561")
const MUTED:=Color("#31575a")
const WHITE:=Color("#d2ebde")
const PANEL_W:=190
const PANEL_H:=138
var voyage
var timer:=0.
var font:Font

func _ready()->void:
 font=ThemeDB.fallback_font
 _redraw_panel()

func _redraw_panel()->void:
 queue_redraw()
 var panel:=get_viewport() as SubViewport
 if panel!=null:panel.render_target_update_mode=SubViewport.UPDATE_ONCE

func _process(dt:float)->void:
 timer+=dt
 if timer>=.10:timer=0.;_redraw_panel()

func t(x:float,y:float,s:String,c:=WHITE,p:=14)->void:
 draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1.,p,c)

func _draw()->void:
 if voyage==null or font==null:return
 for index in 3:
  var left:float=PANEL_W*index
  draw_rect(Rect2(left,0,PANEL_W,PANEL_H),Color("#09201e").lerp(Color("#051521"),float(index)*.29))
  for j in 9:
   draw_line(Vector2(left+5.,24+j*12.),Vector2(left+185.,24+j*12.),Color("#25544445"))
  draw_rect(Rect2(left+2,2,PANEL_W-4,PANEL_H-4),Color("#657f72"),false,1.)
 var center:=Vector2(95,81)
 for i in [17.,34.,50.]:draw_arc(center,i,0.,TAU,48,MUTED,1.3,true)
 draw_line(center+Vector2(-51,0),center+Vector2(51,0),MUTED)
 draw_line(center+Vector2(0,-51),center+Vector2(0,51),MUTED)
 var a:=float(voyage.elapsed)*1.62
 draw_line(center,center+Vector2(sin(a),-cos(a))*50.,GREEN,1.6,true)
 for en:Vector2 in [Vector2(31,94),Vector2(-34,88),Vector2.ZERO,Vector2(37,-34)]:
  var d:Vector2=en-(voyage.p-voyage.berth)
  if d.length()<350.:draw_circle(center+Vector2(d.x,-d.y)/7.,3.,GREEN)
 t(10,18,"РАДАР",GREEN,16);t(126,18,"350 м",GREEN,12)
 var base:=float(PANEL_W)
 t(base+10,18,"ЭХОЛОТ",CYAN,16)
 var p:Vector2=voyage.p-voyage.berth
 var traced:=Bed.sonar_transect(p,voyage.bow())
 var depth:=Bed.depth_at(p)
 var high:=maxf(24.,ceilf(float(Array(traced).max())*.1)*10.)
 var last:=Vector2.ZERO
 for i in traced.size():
  var pt:=Vector2(base+9.+i*5.36,26.+clampf(traced[i]/high,.0,1.0)*89.)
  if i>0:draw_line(last,pt,GOLD,2.4,true)
  draw_line(pt, Vector2(pt.x,117),Color("#794b2450"),4.7)
  last=pt
 t(base+10,131,"%.1f м   %.1f°C"%[depth,Bed.habitat(p).temperature],GOLD,16)
 base=PANEL_W*2
 t(base+10,18,"GPS • ДИФФ. НАВИГАЦИЯ",CYAN,13)
 t(base+10,44,"E %+.1f м"%p.x,WHITE,19)
 t(base+10,68,"N %+.1f м"%p.y,WHITE,19)
 var bearing:=roundi(fposmod(rad_to_deg(voyage.heading),360.))
 t(base+10,94,"%03d°    %.1f уз"%[bearing,voyage.speed*1.944],GREEN,18)
 t(base+10,120,"Причал %03d° • %.0f м"%[roundi(voyage.bearing(voyage.berth)),p.length()],GOLD,13)
