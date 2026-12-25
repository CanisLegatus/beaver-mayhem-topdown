extends Control
## Painted only while the kettle is physically pouring. Independent of scaling.
const Coffee:=preload("res://scripts/jobs/guard_coffee.gd")
var brew:Node3D
var last:=Vector3(-1,-1,-1)

func _ready()->void:
 mouse_filter=MOUSE_FILTER_IGNORE

func frame()->void:
 visible=is_instance_valid(brew) and brew.showing_qte()
 if not visible:return
 var values:=Vector3(brew.needle(),brew.locked,brew.finished_pours)
 if values!=last:last=values;queue_redraw()

func _draw()->void:
 var x:=size.x
 draw_rect(Rect2(0,0,x,size.y),Color("#352a26"))
 draw_rect(Rect2(x*(.5-Coffee.GREY),0,x*2.*Coffee.GREY,size.y),Color("#8d9496"))
 draw_rect(Rect2(x*(.5-Coffee.SWEET),0,x*2.*Coffee.SWEET,size.y),Color("#efc27f"))
 draw_rect(Rect2(0,0,x,size.y),Color("#b19779"),false,1.3,true)
 var n:=clampf(last.x,0.,1.)*x
 draw_line(Vector2(n,0),Vector2(n,size.y),Color("#23201c"),5.,true)
 draw_line(Vector2(n,-3),Vector2(n,size.y+3),Color("#f9f2d8"),2.5,true)
 draw_colored_polygon(PackedVector2Array([Vector2(n,1),Vector2(n-5,-6),Vector2(n+5,-6)]),Color("#f9f2d8"))
