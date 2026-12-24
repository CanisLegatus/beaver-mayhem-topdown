extends RefCounted
## Opt-in pilot drawing on top of existing road batches. Four finite meshes,
## no separate nodes, every contribution clipped to its chunk.
const Road=preload("res://scripts/world/district_roads.gd")
static func draw(canvas,cell:Vector2i,layout:Dictionary)->void:
 if layout.has("joined_surfaces"):
  # Authored, already clipped and triangulated per chunk; never join perpendicular cap strips at runtime.
  Road.submit(canvas,layout.joined_surfaces[0],null,Color("524940"))
  Road.submit(canvas,layout.joined_surfaces[1],Road.texture(),Color("b1a08a"))
 var clip:=Rect2(Vector2(cell)*800.,Vector2.ONE*800.)
 var edge:=Road.batch()
 var surf:=Road.batch()
 var stripe:=Road.batch()
 var parking:=Road.batch()
 for row:Dictionary in layout.walks:
  Road.add_quad(edge,row.a,row.b,row.width+4.,clip)
  Road.add_quad(surf,row.a,row.b,row.width,clip)
  for end:Vector2 in [row.a,row.b]:Road.add_disc(surf,end,row.width*.50,clip)
 var bay:Rect2=layout.bay
 var bay_clip:=bay.intersection(clip)
 if bay_clip.has_area():
  var mid:=Vector2(bay.get_center().x,bay.position.y)
  Road.add_quad(edge,mid,mid+Vector2(0,bay.size.y),bay.size.x+3.,clip)
  Road.add_quad(parking,mid,mid+Vector2(0,bay.size.y),bay.size.x,clip)
  for offset:float in layout.get("parking_lines",[7.0,72.0,137.0]):
   var start:=bay.position+Vector2(17.,offset)
   Road.add_quad(stripe,start,start+Vector2(bay.size.x-33.,0),1.9,clip)
 var crossing:PackedVector2Array=layout.crossing
 for step:int in (5 if crossing.size()==2 else 0):
  var c:=crossing[0].lerp(crossing[1],(float(step)+.5)/5.)
  Road.add_quad(stripe,c+Vector2(-13.,0.),c+Vector2(13.,0.),4.5,clip)
 Road.submit(canvas,edge,null,Color("524940"))
 Road.submit(canvas,surf,Road.texture(),Color("b1a08a"))
 Road.submit(canvas,parking,Road.texture(),Color("867c6d"))
 Road.submit(canvas,stripe,null,Color("ded1ab"))
