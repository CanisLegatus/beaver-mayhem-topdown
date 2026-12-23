extends SceneTree
func _initialize():run.call_deferred()
func run():
 var c=load("res://scripts/basement/sump.gd").new();c.setup(true);root.add_child(c);c.set_physics_process(false);c.at=Vector2(0,-4);c.yaw=-PI*.5;c._camera()
 var b:Dictionary=c.bots[0]
 for i in 200:
  c._physics_process(1./60.)
  if b.lift>.7 and b.tilt>1.0:break
 print("wall ",b.wall_seen," position ",b.p," lift ",b.lift)
 for j in 2:
  var a:Vector3=b.node.to_global(Vector3(0,.35,0))-c.cam.position
  c.yaw=atan2(-a.x,-a.z);c.pitch=asin(a.normalized().y);c._camera()
  print("fire",j," ",c.fire())
  for i in 60:
   c._physics_process(1./60.)
   await physics_frame
 print("ragdoll nodes ",b.ragdoll.size()," hinges ",b.joints.size())
 for i in 480:
  c._physics_process(1./60.);await physics_frame
  if i%90==0:print("pose ",i," root ",b.ragdoll[0].position," joint separation ",b.ragdoll[1].position.distance_to(b.joints[0].position)," velocities ",b.ragdoll[0].linear_velocity," sleep ",b.ragdoll[0].sleeping)
 var low:=INF;var gap:=0.
 for j in 6:gap=maxf(gap,b.ragdoll[0].to_global(b.anchors[j]).distance_to(b.ragdoll[j+1].global_position))
 for mesh:MeshInstance3D in b.parts:
  for i in mesh.mesh.get_surface_count():
   for v:Vector3 in mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
    low=minf(low,mesh.to_global(v).y)
 print("final ",b.falling," frozen ",b.ragdoll[0].freeze," lowest actual vertex ",low," max hinge separation ",gap)
 if b.falling or not b.ragdoll[0].freeze or low<-.03 or gap>.07:quit(1);return
 quit()
