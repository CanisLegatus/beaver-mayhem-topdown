extends RefCounted
## Isolated branch only. Composition, not a fork of the released dialogue core.
const EngineCore=preload("res://scripts/social_dialogue/core.gd")
const Topology=preload("res://scripts/world/province_topology.gd")
const SOURCE="Из районной тетради, со слов местного жителя:\n"
const TOPIC="t.district_memory"
const LAYOUT="world30-s60-g12-metropolis-v2"
var base:=EngineCore.new()
var topics:Dictionary:
 get:return base.topics
var topology:=Topology.new(12)
var district_rows:Dictionary={}
var read:Dictionary={}
func install(corpus:Dictionary,stories:Array)->bool:
 district_rows.clear()
 if not base.install(corpus) or base.topics.has(TOPIC):return false
 for row in stories:
  if not row is Dictionary or not row.get("district") is String or not row.get("id") is String:return false
  var zone:String=row.district
  if not district_rows.has(zone):district_rows[zone]={}
  if district_rows[zone].has(row.id):return false
  district_rows[zone][row.id]=row
 return true

# Caller supplies the ORIGINAL case registry row, not player coordinates posing as a home address.
# Actor is resolved again by the stock panel immediately before speaking / accepting.
func bind_local(p:Dictionary,person:Dictionary,meeting:Vector2i,layout:String)->Dictionary:
 if p.is_empty():return {}
 var out:=p.duplicate();out.erase("memory_zone")
 var id:=str(p.get("id",""))
 if layout!=LAYOUT or not id.begins_with("citizen-") or id.begins_with("citizen-extra-") or id!=person.get("id") or not person.get("alive",true):return out
 if not person.get("home_cell") is Vector2i or not topology.world.has_point(meeting):return out
 var home:=topology.province(person.home_cell)
 if district_rows.has(home) and topology.province(meeting)==home:out.memory_zone=home
 return out

func _available(p:Dictionary)->Dictionary:
 if base.opaque!=null:return {}
 return district_rows.get(p.get("memory_zone",""),{})
func questions(p:Dictionary)->Array:
 var out:Array=base.questions(p)
 if not _available(p).is_empty():out.push_front({"id":TOPIC,"label_ru":"Что здесь помнят?"})
 return out
func prompts(p:Dictionary,topic:String)->Array:
 if topic!=TOPIC:return base.prompts(p,topic)
 var out:Array=[]
 for row in _available(p).values():
  out.append({"id":row.id,"label_ru":("✓ " if read.has(row.id) else "")+row.title})
 return out
func preview(p:Dictionary,topic:String,prompt:String="")->Dictionary:
 if topic!=TOPIC:return base.preview(p,topic,prompt)
 var row:Dictionary=_available(p).get(prompt,{})
 if row.is_empty():return {}
 return {"speaker_id":p.id,"topic_id":topic,"prompt_id":prompt,"reply_id":row.id,"text_ru":SOURCE+"«"+row.text+"»","zone":row.district}
func accept(p:Dictionary,shown:Dictionary)->bool:
 if shown.get("topic_id")!=TOPIC:return base.accept(p,shown)
 if shown.is_empty() or shown!=preview(p,TOPIC,shown.get("prompt_id","")):return false
 read[shown.reply_id]=true;return true

func snapshot()->Variant:
 var original=base.snapshot()
 if base.opaque!=null:return original
 original["district_memory_v1"]={"layout":LAYOUT,"read":read.keys()}
 return original
func restore(block:Variant)->void:
 base.restore(block);read.clear()
 if base.opaque!=null or not block is Dictionary:return
 var ext=block.get("district_memory_v1",{})
 if not ext is Dictionary or ext.get("layout")!=LAYOUT or not ext.get("read") is Array:return
 var allow:Dictionary={}
 for z in district_rows.values():allow.merge(z)
 for id in ext.read:
  if id is String and allow.has(id):read[id]=true
