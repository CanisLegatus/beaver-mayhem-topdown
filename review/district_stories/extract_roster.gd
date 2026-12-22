extends SceneTree
# Review/build only. Read the released data, never start the game or regenerate its districts.
const AtlasTopology=preload("res://scripts/world/province_topology.gd")
const RowDecoder=preload("res://scripts/world/fixed_world_rows.gd")
const WORLD_SHA="5229ce146560aa945b6fc23d32c2fc5ec6d7672b47981715de2cd4ff87409773"
const FRONTAGE_SHA="2d4010b1f8da431f9b3ac0624f943d70dd2c2bd4ce3229326605641d1e55ca70"
const WORLD="res://assets/world30/world.bmw"
const CITY="res://assets/world30/metropolis-frontage.bmc"
func block(f:FileAccess)->Dictionary:
 var size:=f.get_32();var checksum:=f.get_32()
 if size<=0 or size>268435456:return {}
 var raw:=f.get_buffer(f.get_length()-f.get_position()).decompress(size,FileAccess.COMPRESSION_ZSTD)
 if raw.size()!=size or hash(raw)&0xffffffff!=checksum:return {}
 return bytes_to_var(raw)
func _initialize():
 if FileAccess.get_sha256(WORLD)!=WORLD_SHA or FileAccess.get_sha256(CITY)!=FRONTAGE_SHA:push_error("Wrong released atlas");quit(2);return
 var topo:=AtlasTopology.new(12);var file:=FileAccess.open(WORLD,FileAccess.READ)
 file.seek(20);file.seek(file.get_64());var idx:=block(file)
 var companion:=FileAccess.open(CITY,FileAccess.READ);companion.seek(4);var overlay:=block(companion)
 if idx.is_empty() or overlay.is_empty():push_error("Bad atlas block");quit(3);return
 var case_base:Dictionary=idx.case_base
 var decoded:Dictionary=bytes_to_var(case_base.bytes.decompress(case_base.size,FileAccess.COMPRESSION_ZSTD))
 var people:Dictionary=RowDecoder.expand_case(decoded).people
 for pid in overlay.people:people[pid]=overlay.people[pid]
 var samples:Dictionary={};var counts:Dictionary={};var IDs=people.keys();IDs.sort()
 for pid:String in IDs:
  var p:Dictionary=people[pid]
  if not p.has("home_cell") or not p.get("alive",true) or not pid.begins_with("citizen-") or pid.begins_with("citizen-extra-"):continue
  var c:Vector2i=p.home_cell;var zone=topo.province(c)
  if zone=="frontier":continue
  counts[zone]=1+counts.get(zone,0)
  if not samples.has(zone):samples[zone]=[]
  if samples[zone].size()<10:
   samples[zone].append({"id":pid,"name":p.name,"faction":p.get("faction","neutral"),"occupation":p.get("occupation",p.get("role","resident")),"home_cell":[c.x,c.y],"home_district":idx.districts.get(Vector2i(floori(c.x/2.),floori(c.y/2.)),"Beyond the woodland")})
 var output:Array=[];var names:Dictionary={}
 for y in 7:
  for x in 7:
   var cell=topo.center(Vector2i(x,y));var id=topo.province(cell)
   var hq_name:String=idx.districts[Vector2i(floori(cell.x/2.),floori(cell.y/2.))]
   var p:Dictionary=idx.model.district_blueprints[id]
   var plan:Dictionary=idx.model.district_plans.get(id,{})
   names[hq_name]=true
   output.append({"district":id,"x":x,"y":y,"hq_cell":[cell.x,cell.y],"label":hq_name,"initial_faction":idx.model.owners[id],"profile":p.template_id,"role":p.role,"resident_count":counts.get(id,0),"residents":samples.get(id,[]),"placed_local_plan":not plan.is_empty()})
 var out=FileAccess.open("res://review/district_stories/roster.json",FileAccess.WRITE)
 out.store_string(JSON.stringify({"source_layout":overlay.id,"world_sha256":WORLD_SHA,"frontage_sha256":FRONTAGE_SHA,"districts":output},"  ",false)+"\n")
 print("DISTRICT_ROSTER: ",output.size()," districts; ",names.size()," distinct labels; ",counts.values().min()," or more residents each. Example ",output[24])
 quit()
