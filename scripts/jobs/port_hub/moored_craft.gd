extends RefCounted
## Low-idle dock instancing of the same authored hull and fittings used at
## sea. This avoids separate fabricated vessel shells and duplicate textures.
static func mount(parent:Node3D)->void:
 var path:="res://scripts/jobs/maritime/trawler.gd"
 if not ResourceLoader.exists(path):return
 var ship:Variant=load(path)
 for direction in [-1,1]:
  var t:Node3D=ship.new();parent.add_child(t)
  var z:=-29.4 if direction<0 else -35.6
  var x:=-17.45 if direction<0 else 4.74
  t.position=Vector3(x,-.94,z)
  t.scale=Vector3.ONE*(.79 if direction<0 else .86);t.rotation.y=PI if direction>0 else 0.
  t.build()
  # Actual modeled curves between hull cleats and adjacent piled dock.
  var line:=ship.new() as Node3D;parent.add_child(line)
  for end in [-1,1]:
   var start:=Vector3(x+1.28,-.20,z+end*3.23)
   var stop:=Vector3(-15.46 if direction<0 else 7.50,.35,z+end*4.68)
   line.tube(start,start.lerp(stop,.39)+Vector3.DOWN*.17,.018,Color("#a1885f"),8)
   line.tube(start.lerp(stop,.39)+Vector3.DOWN*.17,stop,.018,Color("#a1885f"),8)
  line._finish(line)
