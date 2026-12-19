extends RefCounted
## Compact authored row table. Dictionary keys and repeated immutable values
## share storage when installed; every logical record is still independently
## mutable. No identities, precision, fields, populations, or routes removed.
static func unpack(table:Dictionary, shared_footprints:=false)->Array:
 var result:=[]
 var schemas:Array=table.schemas
 var values:Array=table.values
 var tape:PackedInt32Array=table.rows
 var cursor:=0
 result.resize(table.count)
 for n in result.size():
  if cursor>=tape.size():return []
  var schema_index:=tape[cursor];cursor+=1
  if schema_index<0 or schema_index>=schemas.size():return []
  var keys:Array=schemas[schema_index];var row:={}
  if cursor+keys.size()>tape.size():return []
  for key in keys:
   var idx:=tape[cursor];cursor+=1
   if idx<0 or idx>=values.size():return []
   var v:Variant=values[idx]
   if v is Array or v is Dictionary:
    # Footprints are immutable in gameplay; mutable state, e.g. histories
    # or routes, is never shared between two records.
    if shared_footprints and key=="cells" and v is Array:
     if not v.is_read_only():v.make_read_only()
    else:v=v.duplicate(true)
   elif typeof(v)>=TYPE_PACKED_BYTE_ARRAY and typeof(v)<TYPE_MAX:v=v.duplicate()
   row[key]=v
  result[n]=row
 return result if cursor==tape.size() else []

static func expand_case(encoded:Dictionary)->Dictionary:
 if not encoded.has("people_rows"):return {}
 var rows:=unpack(encoded.people_rows)
 var people:={}
 if rows.size()!=int(encoded.people_rows.count):return {}
 for row:Dictionary in rows:people[row.id]=row
 encoded.erase("people_rows");encoded.people=people
 return encoded
