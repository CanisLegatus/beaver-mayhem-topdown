extends RefCounted
# Build-time only, immutable value dictionaries by type avoid numeric type
# coalescing. Store field lists once per schema and one packed tape for all rows.
var schema_index:Dictionary={}
var schemas:Array=[]
var values:Array=[]
var buckets:Dictionary={}
var rows:=PackedInt32Array()
var count:=0
func add(row:Dictionary)->int:
 var fields:=row.keys()
 if not schema_index.has(fields):
  schema_index[fields]=schemas.size();schemas.append(fields)
 rows.append(schema_index[fields])
 for field in fields:
  var v:Variant=row[field];var t:=typeof(v)
  if not buckets.has(t):buckets[t]={}
  var index:Dictionary=buckets[t]
  var n:int=index.get(v,-1)
  if n<0:n=values.size();values.append(v);index[v]=n
  rows.append(n)
 count+=1
 return count-1
func seal()->Dictionary:
 schema_index.clear();buckets.clear()
 return {"schemas":schemas,"values":values,"rows":rows,"count":count}

static func encode(lots:Dictionary,case_state:Dictionary)->Dictionary:
 var resident_builder=load("res://tools/world30_table_builder.gd").new()
 for id in case_state.people:
  var row:Dictionary=case_state.people[id]
  if row.get("id")!=id:return {}
  resident_builder.add(row)
 var case_data:=case_state.duplicate();case_data.erase("people")
 case_data.people_rows=resident_builder.seal()
 var raw:=var_to_bytes(case_data)
 var building_builder=load("res://tools/world30_table_builder.gd").new()
 for cell:Vector2i in lots:
  var local:Dictionary=lots[cell]
  var indexes:=PackedInt32Array()
  for building:Dictionary in local.buildings:indexes.append(building_builder.add(building))
  local.buildings=indexes
 return {"buildings":building_builder.seal(),"case_base":{"bytes":raw.compress(FileAccess.COMPRESSION_ZSTD),"size":raw.size()}}
