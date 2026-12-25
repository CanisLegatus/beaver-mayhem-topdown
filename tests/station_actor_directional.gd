extends SceneTree
const D=preload("res://scripts/interiors/station_actor_view.gd")
var count:=0

func _initialize()->void:
 call_deferred("_test")

func _test()->void:
 var failures:=0
 for kind:String in D.KINDS:
  var s:=Sprite3D.new()
  root.add_child(s)
  var previous:Texture2D
  for i in range(8):
   var eye:=Vector3(0.,0.,1.)
   var heading:=Vector3(sin(float(i)*TAU/8.),0.,cos(float(i)*TAU/8.))
   D.draw(s,kind,heading,eye)
   count+=1
   if int(s.get_meta(&"direction_sector",-1))!=i or not s.texture is AtlasTexture or s.flip_h!=(i>4) or s.texture==previous:
    failures+=1
   previous=s.texture
  s.queue_free()
 for i in range(8):
  var t:=float(i)*TAU/8.
  var to_camera:=Vector3(-sin(t),0.,cos(t))
  count+=1
  if D.sector(Vector3(0.,0.,1.),to_camera)!=i:failures+=1
 count+=1
 if D.tiles.size()!=D.KINDS.size()*5:failures+=1
 print("STATION ACTOR: ",count-failures,"/",count," distinct views, mirrored handedness, camera-relative orientation and shared tiles.")
 quit(1 if failures>0 else 0)
