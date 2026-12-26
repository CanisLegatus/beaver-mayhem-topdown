extends "res://scripts/social_dialogue/core.gd"
## Local oral history shares the registry, book knowledge and save API with the ordinary dialogue.
const Topology=preload("res://scripts/world/province_topology.gd")
static func attributed(row:Dictionary,listener:String)->String:
 if listener==row.speaker_id:return row.text
 var leads:=["Слышал такую историю. Её пересказывают со слов %s:","У нас об этом рассказывают по-разному. Запомнил версию %s:","Вспомнил! Вот история, которую здесь рассказывают со слов %s:","Как-то довелось услышать этот рассказ. Его приписывают %s:"]
 return leads[posmod((listener+str(row.id)).hash(),leads.size())]%row.speaker_name+"\n«"+row.text+"»"
const TOPIC="t.district_memory"
const LAYOUT="world30-s60-g12-metropolis-v2"
var topology:=Topology.new(12)
var district_rows:Dictionary={}
var read:Dictionary={}
func install_stories(stories:Variant)->bool:
 if not stories is Array or stories.size()!=490 or topics.has(TOPIC):return false
 var next:Dictionary={}
 var ids:Dictionary={}
 var tellers:Dictionary={}
 for row in stories:
  if not row is Dictionary:return false
  for key in ["id","district","title","text","speaker_id","speaker_name"]:
   if not row.get(key) is String or row[key].strip_edges().is_empty():return false
  var zone:String=row.district
  if ids.has(row.id) or tellers.has(row.speaker_id) or not row.speaker_id.begins_with("citizen-"):return false
  if not next.has(zone):next[zone]={}
  next[zone][row.id]=row;ids[row.id]=true;tellers[row.speaker_id]=true
 for y in 7:
  for x in 7:
   if next.get("zone-%d-%d"%[x,y],{}).size()!=10:return false
 district_rows=next
 return true

# Caller supplies the ORIGINAL case registry row, not player coordinates posing as a home address.
# Actor is resolved again by the stock panel immediately before speaking / accepting.
func bind_local(p:Dictionary,person:Dictionary,meeting:Vector2i,layout:String)->Dictionary:
 if p.is_empty():return {}
 var out:=p.duplicate();out.erase("memory_zone");out.erase("memory_limit")
 var id:=str(p.get("id",""))
 if layout not in [LAYOUT,"world30-s60-g12-neighborhoods-v3","world30-s60-g12-inner-districts-v4","world30-s60-g12-inner-districts-v5","world30-s60-g12-inner-districts-v6","world30-s60-g12-district-identity-v7"] or id.is_empty() or id.begins_with("citizen-extra-") or id!=person.get("id") or not person.get("alive",true):return out
 if not topology.world.has_point(meeting):return out
 var home:=topology.province(person.home_cell) if person.get("home_cell") is Vector2i else ""
 var here:=topology.province(meeting)
 if district_rows.has(here):
  out.memory_zone=here
  if home!=here:out.memory_limit=1
  elif not id.begins_with("citizen-"):out.memory_limit=2
 return out

# Disposable speakers do not enter the world registry or save. Knowledge is local,
# and each extra knows a small deterministic selection, never an author's own voice.
func bind_ambient(p:Dictionary,meeting:Vector2i,layout:String)->Dictionary:
 if p.is_empty():return {}
 var out:=p.duplicate()
 if layout in [LAYOUT,"world30-s60-g12-neighborhoods-v3","world30-s60-g12-inner-districts-v4","world30-s60-g12-inner-districts-v5","world30-s60-g12-inner-districts-v6","world30-s60-g12-district-identity-v7"] and topology.world.has_point(meeting):
  var zone:=topology.province(meeting)
  if district_rows.has(zone):out.memory_zone=zone;out.memory_limit=2
 return out

func _available(p:Dictionary)->Dictionary:
 if opaque!=null:return {}
 var rows:Dictionary=district_rows.get(p.get("memory_zone",""),{})
 var limit:int=int(p.get("memory_limit",0))
 if limit<=0 or rows.size()<=limit:return rows
 var keys:=rows.keys();keys.sort()
 var start:=posmod(str(p.id).hash(),keys.size())
 var available:Dictionary={}
 for i in limit:
  var key=keys[(start+i)%keys.size()];available[key]=rows[key]
 return available
func questions(p:Dictionary)->Array:
 var out:Array=super.questions(p)
 if not _available(p).is_empty():out.push_front({"id":TOPIC,"label_ru":"Что здесь помнят?"})
 return out
func prompts(p:Dictionary,topic:String)->Array:
 if topic!=TOPIC:return super.prompts(p,topic)
 var out:Array=[]
 for row in _available(p).values():
  out.append({"id":row.id,"label_ru":("✓ " if read.has(row.id) else "")+row.title})
 return out
func preview(p:Dictionary,topic:String,prompt:String="")->Dictionary:
 if topic!=TOPIC:return super.preview(p,topic,prompt)
 var row:Dictionary=_available(p).get(prompt,{})
 if row.is_empty():return {}
 return {"speaker_id":p.id,"topic_id":topic,"prompt_id":prompt,"reply_id":row.id,"text_ru":attributed(row,p.id),"narrator_id":row.speaker_id,"zone":row.district}
func accept(p:Dictionary,shown:Dictionary)->bool:
 if shown.get("topic_id")!=TOPIC:return super.accept(p,shown)
 if shown.is_empty() or shown!=preview(p,TOPIC,shown.get("prompt_id","")):return false
 read[shown.reply_id]=true;return true

func snapshot()->Variant:
 var original=super.snapshot()
 if opaque!=null or read.is_empty():return original
 original["district_memory_v1"]={"layout":LAYOUT,"read":read.keys()}
 return original
func restore(block:Variant)->void:
 super.restore(block);read.clear()
 if opaque!=null or not block is Dictionary:return
 var ext=block.get("district_memory_v1",{})
 if not ext is Dictionary or ext.get("layout")!=LAYOUT or not ext.get("read") is Array:return
 var allow:Dictionary={}
 for z in district_rows.values():allow.merge(z)
 for id in ext.read:
  if id is String and allow.has(id):read[id]=true
