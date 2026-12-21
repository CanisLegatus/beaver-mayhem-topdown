extends RefCounted
## Pure offline API. The caller must pass the same currently present/eligible speaker at preview and acceptance.
const FALLBACK_TOPIC="_social.no_knowledge"
const FALLBACK_REPLY="_social.no_knowledge.reply"
const HISTORY_CAP=64
const REPLY_CAP=6
const FIELDS=["faction","role","view","voice","place","district","origin_district","origin_key","personal_fact","relationship","person_id"]
var topics:Dictionary={}
var replies:Dictionary={}
var by_topic:Dictionary={}
var sources:Dictionary={}
var facts:Dictionary={}
var history:Dictionary={}
var order:Array=[]
var opaque:Variant=null
var known:Dictionary={}
var read_books:Dictionary={}
var last_eligibility_checks:int=0

func install(doc:Dictionary)->bool:
 topics.clear();replies.clear();by_topic.clear();sources.clear();facts.clear()
 if doc.get("schema_version",0)!=1 or not doc.get("topics") is Array or not doc.get("replies") is Array or not doc.get("sources",[]) is Array:return false
 if doc.topics.is_empty() or doc.replies.is_empty():return false
 var t:Dictionary={};var r:Dictionary={};var indexed:Dictionary={};var src:Dictionary={};var f:Dictionary={}
 for row in doc.get("topics",[]):
  if not row is Dictionary or not str(row.get("id","")).begins_with("t.") or t.has(row.id):return false
  if str(row.get("label_ru","")).is_empty() or not row.get("unlock_any",[]) is Array:return false
  for group in row.get("unlock_any",[]):
   if not group is Array or group.is_empty():return false
   for k in group:
    if not typeof(k)==TYPE_STRING or not k.begins_with("k."):return false
  t[row.id]=row;indexed[row.id]=[]
 for row in doc.get("replies",[]):
  if not row is Dictionary or not str(row.get("id","")).begins_with("r.") or r.has(row.id) or not t.has(row.get("topic_id","")):return false
  if str(row.get("text_ru","")).strip_edges().is_empty() or not row.get("can_say",{}) is Dictionary:return false
  for prop in ["requires","speaker_knows","grants"]:
   if not row.get(prop,[]) is Array or not row.get(prop,[]).all(func(x):return x is String and not x.is_empty()):return false
  for key in row.get("can_say",{}):
   if key not in FIELDS or not row.can_say[key] is Array:return false
  for k in row.get("grants",[]):
   if not typeof(k)==TYPE_STRING or not k.begins_with("k."):return false
   f[k]=true
  r[row.id]=row;indexed[row.topic_id].append(row)
 for row in doc.get("sources",[]):
  if not row is Dictionary:return false
  var id=str(row.get("source_id",""))
  if not (id.begins_with("book/b.") and id.ends_with("/finish") or id.begins_with("event/e.")) or src.has(id):return false
  if not row.get("grants",[]) is Array:return false
  for k in row.get("grants",[]):
   if not typeof(k)==TYPE_STRING or not k.begins_with("k."):return false
   f[k]=true
  src[id]=row
 for book in doc.get("books",[]):
  if not book is Dictionary or not str(book.get("id","")).begins_with("b."):return false
  var key="book/"+str(book.id)+"/finish"
  if not src.has(key):src[key]={"source_id":key,"grants":[]} # A book can host optional questions without a plot gate.
 for id in t:
  if indexed[id].is_empty():return false
  for group in t[id].get("unlock_any",[]):
   for k in group:
    if not f.has(k):return false
 for row in r.values():
  for k in row.get("requires",[]):
   if not f.has(k):return false
 topics=t;replies=r;by_topic=indexed;sources=src;facts=f;return true

func _open(row:Dictionary)->bool:
 var gates:Array=row.get("unlock_any",[])
 if gates.is_empty():return true
 for group in gates:
  if group.all(func(k):return known.has(k)):return true
 return false

func _eligible(p:Dictionary,row:Dictionary)->bool:
 last_eligibility_checks+=1
 if p.is_empty() or not row.get("requires",[]).all(func(k):return known.has(k)):return false
 if not row.get("speaker_knows",[]).all(func(k):return k in p.get("knows",[])):return false
 for field in row.get("can_say",{}):
  var allowed:Array=row.can_say[field]
  if not allowed.is_empty() and not p.get("id" if field=="person_id" else field,"") in allowed:return false
 return true

func questions(p:Dictionary)->Array:
 var out:Array=[];last_eligibility_checks=0
 if p.is_empty() or opaque!=null or topics.is_empty():return out
 for id in topics:
  if not _open(topics[id]):continue
  for row in by_topic[id]:
   if _eligible(p,row):
    out.append({"id":id,"label_ru":topics[id].label_ru});break
 if out.is_empty():out.append({"id":FALLBACK_TOPIC,"label_ru":"Как у вас дела?"})
 return out

func _histkey(p:Dictionary,topic:String)->String:return str(p.id)+"|"+topic

func _prompt(row:Dictionary)->String:
 return str(row.get("prompt_id",row.get("prompt_ru","")))

func prompts(p:Dictionary,topic:String)->Array:
 var out:Array=[];var seen:Dictionary={}
 if opaque!=null or p.is_empty() or not topics.has(topic) or not _open(topics[topic]):return out
 for row in by_topic[topic]:
  var key:=_prompt(row)
  if key.is_empty() or seen.has(key) or not _eligible(p,row):continue
  seen[key]=true;out.append({"id":key,"label_ru":str(row.get("prompt_ru",topics[topic].label_ru))})
 return out

func preview(p:Dictionary,topic:String,prompt:String="")->Dictionary:
 if opaque!=null or p.is_empty():return {}
 if topic==FALLBACK_TOPIC:
  var allowed:=questions(p)
  if prompt.is_empty() and allowed.size()==1 and allowed[0].id==FALLBACK_TOPIC:return {"speaker_id":p.id,"topic_id":topic,"reply_id":FALLBACK_REPLY,"text_ru":"Потихоньку. Извини, сегодня особо нечего рассказать."}
  return {}
 if not topics.has(topic) or not _open(topics[topic]):return {}
 var eligible:Array=by_topic[topic].filter(func(row):return _prompt(row)==prompt and _eligible(p,row))
 if eligible.is_empty():return {}
 var recent:Array=history.get(_histkey(p,topic+"|"+prompt),[])
 var chosen:Dictionary={}
 var offset:=0
 # Only pick a first voice when ALL candidates are independently portable. No rotation across authored testimonies.
 if recent.is_empty() and eligible.size()>1 and eligible.all(func(row):return row.get("distribution","")=="portable"):
  var stable:=5381
  for byte in (str(p.id)+"|"+topic+"|"+prompt).to_utf8_buffer():stable=(stable*33+int(byte))&0x7fffffff
  offset=stable%eligible.size()
 if not recent.is_empty():
  for i in eligible.size():
   if eligible[i].id==recent.back():offset=i+1;break
 for i in eligible.size():
  var row:Dictionary=eligible[(offset+i)%eligible.size()]
  if row.id not in recent:
   chosen=row;break
 if chosen.is_empty():
  for rid in recent:
   if eligible.any(func(row):return row.id==rid):
    chosen=replies[rid];break
 if chosen.is_empty():return {}
 return {"speaker_id":p.id,"topic_id":topic,"prompt_id":prompt,"reply_id":chosen.id,"text_ru":chosen.text_ru}

func accept(p:Dictionary,shown:Dictionary)->bool:
 ## Re-evaluate the exact answer; no learning from opens, cancellations, stale selection or clicking another speaker.
 if shown.is_empty() or p.is_empty() or shown.get("speaker_id")!=p.id:return false
 var valid:=preview(p,str(shown.get("topic_id","")),str(shown.get("prompt_id","")))
 if valid.is_empty() or valid!=shown:return false
 if valid.reply_id==FALLBACK_REPLY:return true
 var key:=_histkey(p,valid.topic_id+"|"+str(valid.get("prompt_id","")));var recent:Array=history.get(key,[])
 recent.erase(valid.reply_id);recent.append(valid.reply_id)
 while recent.size()>REPLY_CAP:recent.pop_front()
 history[key]=recent;order.erase(key);order.append(key)
 while order.size()>HISTORY_CAP:history.erase(order.pop_front())
 for k in replies[valid.reply_id].get("grants",[]):known[k]=true
 return true

func on_source(id:String)->bool:
 if opaque!=null or not sources.has(id):return false
 if id.begins_with("book/b.") and id.ends_with("/finish"):read_books[id.trim_prefix("book/").trim_suffix("/finish")]=true
 for k in sources[id].get("grants",[]):known[k]=true
 return true

func snapshot()->Variant:
 if opaque!=null:return opaque.duplicate(true) if opaque is Dictionary or opaque is Array else opaque
 return {"v":1,"facts":known.keys(),"read_books":read_books.keys(),"order":order.duplicate(),"history":history.duplicate(true)}

func restore(block:Variant)->void:
 history={};order=[];known={};read_books={};opaque=null
 if block==null or (block is Dictionary and block.is_empty()):return
 if not block is Dictionary or block.get("v",0)!=1 or not block.get("facts") is Array or not block.get("order") is Array or not block.get("history") is Dictionary:
  opaque=block;return
 for k in block.facts:
  if k is String and k.begins_with("k."):known[k]=true
 if block.get("read_books",[]) is Array:
  for id in block.get("read_books",[]):
   if id is String and id.begins_with("b."):read_books[id]=true
 var start:=maxi(0,block.order.size()-HISTORY_CAP)
 for i in range(start,block.order.size()):
  var key:Variant=block.order[i]
  if not key is String or not block.history.get(key) is Array or history.has(key):continue
  var values:Array=block.history[key];var tail:Array=[]
  for j in range(maxi(0,values.size()-REPLY_CAP),values.size()):
   if values[j] is String and values[j].begins_with("r."):tail.append(values[j])
  history[key]=tail;order.append(key)
