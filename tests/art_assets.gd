extends SceneTree
func _initialize():call_deferred("run")
func run():
 var jobs=JSON.parse_string(FileAccess.get_file_as_string("res://assets/source/art-refresh/jobs.json"))
 var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://assets/source/art-refresh/manifest.json"))
 var expected={"tree_v3_0":true}
 for job in jobs.sprite_jobs+jobs.material_jobs:expected[job[0]]=true
 var found={};var failed=[]
 var assets=preload("res://scripts/systems/asset_bank.gd").new()
 for entry in manifest.records:
  found[entry.name]=true
  var texture=assets.get_texture(entry.name)
  if texture==null or texture.get_width()<=0:failed.append(entry.name)
  elif not entry.get("opaque",false):
   var im=texture.get_image()
   if im==null or im.is_empty() or not im.detect_alpha():failed.append(entry.name+":alpha")
 for name in expected:
  if not found.has(name):failed.append(name+":missing generation")
 var models=preload("res://scripts/strategy/war_balance.gd").MODELS
 for spec in models.values():
  var texture=assets.get_texture(spec.asset)
  if texture==null or not texture.get_image().detect_alpha():failed.append(spec.asset+":missing/opaque")
 print("WHEELS OF WAR generated vehicle models=",models.size())
 var data=preload("res://scripts/world/world_data.gd").new();data.generate(42)
 var kinds={}
 for chunk in data.chunks.values():
  for prop in chunk.props:kinds[prop.type]=true
 for name in kinds:
  if assets.get_texture(name)==null:failed.append(name+":world prop missing")
 for identity in ["player","lumberjack","engineer","musk"]:
  for i in range(6):
   if assets.get_texture(identity+"_"+str(i))==null:failed.append(identity+":action frame")
 print("ART ASSETS generated=",found.size()," expected=",expected.size()," world_kinds=",kinds.size()," missing=",failed)
 if failed.is_empty():print("PASS complete generated artwork, preserved actor frames and visible world references")
 else:push_error("FAIL artwork coverage")
 quit(0 if failed.is_empty() else 1)
