extends RefCounted
## The 0–1 rail interpolates between the seated view and a genuine top view.
## Same camera, board geometry and ray picking at every height.
const SEATED_EYE:=Vector3(0.0,2.78,2.89)
const SEATED_TARGET:=Vector3(0.0,1.42,-.22)
const TOP_EYE:=Vector3(0.0,4.52,0.0)
const TOP_TARGET:=Vector3(0.0,1.155,0.0)

static func apply(camera:Camera3D,value:float)->void:
 var f:=smoothstep(0.0,1.0,clampf(value,0.0,1.0))
 camera.position=SEATED_EYE.lerp(TOP_EYE,f)
 camera.fov=lerpf(49.0,44.0,f)
 var parent:=camera.get_parent_node_3d()
 var target:=SEATED_TARGET.lerp(TOP_TARGET,f)
 # -Z lies horizontally when overhead, so there is no vertical singularity.
 camera.look_at(parent.to_global(target),parent.global_basis*Vector3.FORWARD)
