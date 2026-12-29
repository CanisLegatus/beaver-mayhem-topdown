extends SceneTree
# Cold/visible/threshold-crossing steam are the real authored shader nodes.
const Tea=preload("res://scripts/jobs/guard_tea.gd")
var checks:=0
var bad:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL steam ",msg)
func stats(samples:Array)->Dictionary:
 samples.sort()
 var sum:=0
 for v:int in samples:sum+=v
 return {"mean_us":roundi(float(sum)/samples.size()),"p50_us":samples[samples.size()/2],"p95_us":samples[floori(samples.size()*.95)]}
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var tea:=Tea.new();root.add_child(tea);tea.setup()
 var cold:Array=[]
 for i in 1000:
  var begin:=Time.get_ticks_usec()
  tea.advance(1./60.)
  cold.append(Time.get_ticks_usec()-begin)
 ck(tea.steam_nodes.all(func(p):return not p.visible),"1000 cold steps stay hidden")
 print("TEA_PROFILE cold=",JSON.stringify(stats(cold)))
 tea.heat=.80;tea.heating=true
 var visible_count:=0;var hidden_count:=0;var accurate:=true;var hot:Array=[]
 for i in 850:
  var begin:=Time.get_ticks_usec()
  tea.advance(1./60.)
  hot.append(Time.get_ticks_usec()-begin)
  for j in tea.steam_nodes.size():
   var progress:=fposmod(tea.timer*.73+float(j)*.23,1.)
   var alpha:=sin(progress*PI)*smoothstep(.81,.98,tea.heat)*.27
   var node:MeshInstance3D=tea.steam_nodes[j]
   accurate=accurate and node.visible==(alpha>.015)
   if not node.visible:hidden_count+=1;continue
   visible_count+=1
   var expected:=tea.kettle.position+tea.kettle.basis*Vector3(.111,.139,0)+Vector3(sin(progress*3.2+float(j))*.027,progress*.145,.013*cos(progress*4.+float(j)))
   accurate=accurate and node.position.is_equal_approx(expected) and node.scale.is_equal_approx(Vector3.ONE.lerp(Vector3(1.82,2.03,1.82),progress))
   var mat:ShaderMaterial=tea.steam_materials[j]
   accurate=accurate and is_equal_approx(mat.get_shader_parameter("opacity"),alpha*.65) and is_equal_approx(mat.get_shader_parameter("drift_time"),tea.timer)
 ck(visible_count>2000 and hidden_count>20 and accurate,"every visible steam pose/material exactly follows original formula through heating")
 print("TEA_PROFILE heat=",JSON.stringify(stats(hot))," visible_samples=",visible_count," hidden_samples=",hidden_count)
 tea.heating=false;tea.heat=0.;tea.advance(.016)
 ck(tea.steam_nodes.all(func(p):return not p.visible),"cold reset hides all nodes")
 print("R23 TEA STEAM ",checks-bad,"/",checks)
 tea.queue_free();await process_frame
 quit(int(bad>0))
