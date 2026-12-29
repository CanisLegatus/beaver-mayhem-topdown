extends SceneTree
## Deterministic isolated CPU profile of the same physical riders used by MetroGallery.
## "frame" is a batch of 12 real commuter poses, not a rendered frame or Android timing.
const Crowd=preload("res://scripts/transit/metro_commuters.gd")
const Track=preload("res://scripts/transit/metro_double_track.gd")
class SampleHall extends Node3D:
 var camera:=Camera3D.new()
 var moving:=false
 var pose:=Vector2(2.,21.)
 var services_plan:={"owners":{"fixture":"beaver"}}
 var current_stop:={"id":"fixture"}
 func _floor(p:Vector2)->float:return Track.floor_at(p)
 func _beaver(p:Vector3,_index:int,par:Node3D)->Sprite3D:
  var n:=Sprite3D.new();par.add_child(n);n.position=p
  return n
func _initialize()->void:_run.call_deferred()
func _run()->void:
 var s:=SampleHall.new();root.add_child(s);s.add_child(s.camera)
 var crowd:=Crowd.new();var car:=Node3D.new();s.add_child(car)
 crowd.shade=QuadMesh.new()
 for i in 12:crowd._spawn(s,i%3,"ride" if i>=6 else "wait",Vector2(float(i%4)-1.5,30.8 if i>=6 else 21.+float(i%2)*.75),car if i>=6 else s,i%2)
 var seen:={}
 var paths:={}
 var pose_hash:=17
 for phase in ["dwell","walk","moving train"]:
  var samples:=PackedInt64Array()
  for f in 1000:
   s.moving=phase=="moving train"
   s.pose=Vector2(2.,21.) if phase=="dwell" else Vector2(sin(f*.009)*3.,21.+f*.0007)
   s.camera.position=Vector3(s.pose.x,1.58,s.pose.y)
   car.transform=Transform3D(Basis(Vector3.UP,sin(f*.008)*.1),Vector3(f*.022,0.,0.)) if s.moving else Transform3D.IDENTITY
   for i in 6:
    var r:Dictionary=crowd.people[i]
    r.state="enter" if phase=="walk" else "wait"
    r.p=Vector2(float(i%4)-1.5+(.7*sin(float(i)+f*.031) if phase=="walk" else 0.),21.+float(i%2)*.75)
    if f==403 and i==1:r.panic_hit=.28
   var t:=Time.get_ticks_usec()
   for r in crowd.people:crowd._pose(s,r,1./60.)
   samples.append(Time.get_ticks_usec()-t)
   if f%7==0 or f in [403,404,420]:
    for r in crowd.people:
     var sp:Sprite3D=r.sprite;var tex:=sp.texture as AtlasTexture
     if tex==null:printerr("Missing actor atlas");quit(1);return
     seen[tex.region]=true
     paths[tex.atlas.resource_path]=true
     pose_hash=hash([pose_hash,r.id,r.state,r.node.transform,sp.position,sp.flip_h,sp.modulate,tex.atlas.resource_path,tex.region,r.stride,r.get("heading",Vector3.ZERO)])
  samples.sort()
  print("R27_COMMUTERS phase=",phase," n=",samples.size()," us p50/p95/p99/p99.9/max=",samples[499],"/",samples[949],"/",samples[989],"/",samples[998],"/",samples[-1])
 print("R27_POSE_SIGNATURE ",pose_hash," distinct_tiles=",seen.size()," skins=",paths.size()," riders=",crowd.people.size())
 s.queue_free();await process_frame
 quit(0 if seen.size()>12 and paths.size()>=2 else 1)
