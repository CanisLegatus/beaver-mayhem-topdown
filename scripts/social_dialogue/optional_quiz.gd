extends RefCounted
## Pure optional reflection; submitting or skipping never grants knowledge, money, trust, or quest flags.
var by_book:Dictionary={}
func install(rows:Array)->bool:
 by_book.clear();var ids:Dictionary={}
 for b in rows:
  if not b is Dictionary or not str(b.get("id","")).begins_with("b.") or by_book.has(b.id):return false
  by_book[b.id]=[]
  for q in b.get("questions",[]):
   if not q is Dictionary or not bool(q.get("optional",false)) or q.get("book_id","")!=b.id or ids.has(q.get("id","")):by_book.clear();return false
   if not str(q.get("id","")).begins_with("q.") or not q.get("grants",[]).is_empty() or not q.get("choices_ru") is Array or q.choices_ru.size()<2:by_book.clear();return false
   var key=int(q.get("correct_index",-1))
   if key<0 or key>=q.choices_ru.size() or str(q.get("evidence_ru","")).is_empty():by_book.clear();return false
   ids[q.id]=true;by_book[b.id].append(q)
 return true
func offers(core,book:String)->Array:
 if not core.read_books.has(book):return []
 var out:Array=[]
 for q in by_book.get(book,[]):out.append({"id":q.id,"prompt_ru":q.prompt_ru,"choices_ru":q.choices_ru.duplicate()})
 return out
func answer(core,book:String,qid:String,choice:int)->Dictionary:
 if not core.read_books.has(book):return {}
 for q in by_book.get(book,[]):
  if q.id==qid and choice>=0 and choice<q.choices_ru.size():
   return {"correct":choice==int(q.correct_index),"evidence_ru":q.evidence_ru}
 return {}
