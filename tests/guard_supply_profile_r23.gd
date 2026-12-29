extends SceneTree
# Exercise the exact production supply presentation, not an emulated mesh.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Warm=preload("res://scripts/jobs/guard_shift_warm.gd")
class GameSoundState extends RefCounted:
 var muted:=true
class GameContext extends RefCounted:
 var mode:="jobs"
 var sound:=GameSoundState.new()
class JobBoardContext extends RefCounted:
 var game:=GameContext.new()
class JobPageContext extends Control:
 var page:="shift"
 var board:=JobBoardContext.new()
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",msg)
func stats(samples:Array)->Dictionary:
 var sorted:=samples.duplicate();sorted.sort()
 var total:=0
 for sample in sorted:total+=sample
 return {"median_us":sorted[sorted.size()/2],"mean_us":roundi(float(total)/sorted.size()),"p95_us":sorted[mini(sorted.size()-1,floori(sorted.size()*.95))],"max_us":sorted[-1]}
# The previous R22 algorithm is the reference for complete vertex/normal
# parity, including unusually tilted poses and partial/full volumes.
func reference_surface(p,n:Vector3,amount:float)->Mesh:
 var samples:=PackedFloat32Array()
 for q:Vector3 in p.water_points:samples.append(q.dot(n))
 samples.sort()
 var index:=clampf(amount/5000.,0.,1.)*float(samples.size()-1)
 var level:=lerpf(samples[int(index)],samples[mini(int(index)+1,samples.size()-1)],index-floorf(index))
 if amount>=4999.9:level=samples[-1]+.016
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var cut:=PackedVector3Array()
 for poly:PackedVector3Array in p.water_sides:
  var clip:=PackedVector3Array()
  for i in poly.size():
   var a:=poly[i];var b:=poly[(i+1)%poly.size()]
   var da:=a.dot(n)-level;var db:=b.dot(n)-level
   if da<=0.:clip.append(a)
   if (da<=0.)!=(db<=0.):
    var x:=a.lerp(b,da/(da-db));clip.append(x);cut.append(x)
  for j in range(1,clip.size()-1):
   for v in [clip[0],clip[j],clip[j+1]]:st.add_vertex(v)
 if cut.size()>2:
  var center:=Vector3.ZERO
  for x in cut:center+=x
  center/=float(cut.size())
  var u:=n.cross(Vector3.RIGHT if absf(n.x)<.8 else Vector3.FORWARD).normalized();var v:=n.cross(u)
  var ordered:Array[Vector3]=[]
  for x in cut:ordered.append(x)
  ordered.sort_custom(func(a:Vector3,b:Vector3):return atan2((a-center).dot(v),(a-center).dot(u))<atan2((b-center).dot(v),(b-center).dot(u)))
  for i in ordered.size():
   for q in [center,ordered[(i+1)%ordered.size()],ordered[i]]:st.add_vertex(q)
 st.generate_normals();return st.commit()
func parity(p,normal:Vector3,amount:float)->void:
 var expected:=reference_surface(p,normal.normalized(),amount)
 p.water_normal=normal;p.water_amount=amount;p._render_water()
 var a:Array=p.water_mesh.mesh.surface_get_arrays(0)
 var b:Array=expected.surface_get_arrays(0)
 check(a[Mesh.ARRAY_VERTEX]==b[Mesh.ARRAY_VERTEX] and a[Mesh.ARRAY_NORMAL]==b[Mesh.ARRAY_NORMAL],"exact vertex and normal parity amount="+str(amount)+" direction="+str(normal))
func measure(p,normal:Vector3,label:String)->void:
 var samples:Array=[]
 var signatures:Array=[]
 var projections:int=p.water_projection_builds
 p.water_normal=normal.normalized()
 for i in range(61):
  var before:=Time.get_ticks_usec()
  p._set_water(4250.-12.5*i)
  samples.append(Time.get_ticks_usec()-before)
  var mesh:Mesh=p.water_mesh.mesh
  var arr:Array=mesh.surface_get_arrays(0)
  signatures.append(hash([arr[Mesh.ARRAY_VERTEX],arr[Mesh.ARRAY_NORMAL]]))
 print("SUPPLY_PROFILE ",label," ",JSON.stringify(stats(samples))," signatures=",hash(signatures)," first=",samples[0]," water_points=",p.water_points.size()," surfaces=",p.water_mesh.mesh.get_surface_count()," projections=",p.water_projection_builds-projections)
 check(p.water_projection_builds-projections<=1,"one exact projection for 61 fill changes")
 check(hash(signatures)==(873776960 if label=="upright" else 1396932771),"R22 baseline geometry signature for "+label)
func _test()->void:
 root.size=Vector2i(640,360)
 var hand:=Watch.create_shift(0,13)
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true])
 var began:=Time.get_ticks_usec();t.setup(hand,func(_action):pass,false);await process_frame
 var p=t.supply.props
 print("SUPPLY_PROFILE setup_us=",Time.get_ticks_usec()-began," static_mb=",Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.," nodes=",Performance.get_monitor(Performance.OBJECT_NODE_COUNT)," resources=",Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)," radio=",is_instance_valid(p.radio_voice))
 check(is_instance_valid(p.radio_voice) and not p.radio_voice.playing and p.radio_voice.stream==null,"radio voice mounted and silent before first transmission")
 measure(p,Vector3.UP,"upright")
 measure(p,Vector3(-.25,.25,0.),"tilted")
 for normal:Vector3 in [Vector3.UP,Vector3(.34,.9,.16).normalized(),Vector3(-1.,.04,.04).normalized(),Vector3(0.,-.1,1.).normalized()]:
  for amount:float in [1.,1000.,2500.,4999.9,5000.]:parity(p,normal,amount)
 var before_dynamic:Array=[]
 var after_dynamic:Array=[]
 for i in range(61):
  var n:=Vector3(-.2-float(i)*.005,.9,.20*sin(float(i)*.5)).normalized()
  var amount:=4250.-12.5*i
  var stamp:=Time.get_ticks_usec()
  var old:=reference_surface(p,n.normalized(),amount)
  p.water_mesh.mesh=old;p.water_mesh.material_override=p.water_material
  before_dynamic.append(Time.get_ticks_usec()-stamp)
  p.water_amount=amount;p.water_normal=n
  stamp=Time.get_ticks_usec()
  p._render_water()
  after_dynamic.append(Time.get_ticks_usec()-stamp)
  check(old.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==p.water_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],"changing orientation exact geometry")
 print("SUPPLY_PROFILE dynamic_orientation_before ",JSON.stringify(stats(before_dynamic)))
 print("SUPPLY_PROFILE dynamic_orientation_after ",JSON.stringify(stats(after_dynamic)))
 # Both slosh and fill may change during one frame; assert only the final
 # actual surface is built, with the old exact math and no quantization.
 var previous_count:int=p.water_geometry_builds
 p.water_amount=4250.
 p.jug.rotation.z=-1.60
 p.running_refill=true;p.pour.show();p.water_timer=.065
 p._water_tick(.07)
 check(p.water_pending,"coalesced slosh pending before same-frame amount update")
 p._set_water(4200.)
 check(not p.water_pending and p.water_geometry_builds==previous_count+1,"one mesh built for both same-frame updates")
 p._flush_water()
 check(p.water_geometry_builds==previous_count+1,"deferred fallback does not rebuild the final surface")
 p.running_refill=false
 p.jug.rotation=Vector3(0,-.22,0);p.water_normal=Vector3.UP
 p.pour.show()
 var stream_samples:Array=[]
 var stream_signatures:Array=[]
 for i in range(61):
  p.clock=10.+float(i)/60.
  var stamp:=Time.get_ticks_usec()
  p._stream()
  stream_samples.append(Time.get_ticks_usec()-stamp)
  var arr:Array=p.pour.mesh.surface_get_arrays(0)
  stream_signatures.append(hash(arr[Mesh.ARRAY_VERTEX]))
 p.pour.hide();p.pour.mesh.clear_surfaces()
 print("SUPPLY_PROFILE stream ",JSON.stringify(stats(stream_samples))," signatures=",hash(stream_signatures)," first=",stream_samples[0])
 check(hash(stream_signatures)==535838977,"same 61 animated stream vertex signatures as R22")
 var radio_id:int=p.radio_voice.get_instance_id()
 var before:=Time.get_ticks_usec()
 p.play_radio_warning(13,200.)
 print("SUPPLY_PROFILE first_radio_us=",Time.get_ticks_usec()-before," radio_id=",p.radio_voice.get_instance_id())
 before=Time.get_ticks_usec()
 p.play_radio_warning(13,200.)
 print("SUPPLY_PROFILE repeat_radio_us=",Time.get_ticks_usec()-before," radio_id=",p.radio_voice.get_instance_id())
 check(p.radio_voice.get_instance_id()==radio_id,"same pre-mounted voice used for both dispatch calls")
 host.queue_free();await process_frame;await process_frame
 print("GUARD SUPPLY PROFILE: ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
