extends RefCounted
## Ledger writes are idempotent by monotonically advancing session revision.
## One store per campaign, not per UI; never count viewer openings as games.
static func fresh()->Dictionary:return {"version":1,"records":{},"next_id":1}
static func normalize(value:Variant)->Dictionary:
 if not value is Dictionary or value.get("version")!=1 or not value.get("records") is Dictionary or not value.get("next_id") is int or value.next_id<1 or value.next_id>2147483647:return fresh()
 if value.records.size()>512:return fresh()
 for key in value.records:
  if not key is String or key.length()>120:return fresh()
  var row:Variant=value.records[key]
  if not row is Dictionary:return fresh()
  for field in ["played","wins","losses","moves","best_moves"]:
   if not row.get(field) is int or row[field]<(-1 if field=="best_moves" else 0):return fresh()
  for field in ["seconds","best_seconds"]:
   if not (row.get(field) is int or row.get(field) is float) or not is_finite(float(row[field])) or row[field]<(-1. if field=="best_seconds" else 0.):return fresh()
  if row.wins+row.losses>row.played:return fresh()
 return value
static func allocate(store:Dictionary)->int:
 var id:=int(store.get("next_id",1));store.next_id=id+1;return id
static func note_finished(store:Dictionary,session:Dictionary)->bool:
 if session.get("recorded",false) or session.get("state",{}).get("status") not in ["won","lost","finished"]:return false
 var key:="%s/%s/%s"%[session.game,session.variant,session.mode]
 var row:Dictionary=store.records.get(key,{"played":0,"wins":0,"losses":0,"best_seconds":-1.,"best_moves":-1,"seconds":0.,"moves":0})
 row.played+=1
 var status:String=session.state.status
 var seat:int=session.get("human_seat",0)
 var winner:bool=status=="won" or (status=="finished" and (session.state.get("winner",-1)==seat or seat in session.state.get("winning_seats",[]) or session.state.get("winner_team",session.state.get("score",{}).get("winner_team",-1) if session.state.get("score",{}) is Dictionary else -1)==seat%2))
 if status=="finished" and session.state.get("stack") is Array and session.options.get("chips") is Array and seat<session.state.stack.size() and seat<session.options.chips.size():winner=int(session.state.stack[seat])>int(session.options.chips[seat])
 if winner:
  row.wins+=1
  if row.best_seconds<0. or session.elapsed<row.best_seconds:row.best_seconds=session.elapsed
  if row.best_moves<0 or session.moves<row.best_moves:row.best_moves=session.moves
 elif status=="lost" or status=="finished":row.losses+=1
 row.seconds+=session.elapsed;row.moves+=session.moves;store.records[key]=row
 session.recorded=true
 return true
