extends RefCounted
## Ledger writes are idempotent by monotonically advancing session revision.
## One store per campaign, not per UI; never count viewer openings as games.
static func fresh()->Dictionary:return {"version":1,"records":{},"next_id":1}
static func normalize(value:Variant)->Dictionary:
 if not value is Dictionary or value.get("version")!=1 or not value.get("records") is Dictionary or not value.get("next_id") is int or value.next_id<1:return fresh()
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
 if winner:
  row.wins+=1
  if row.best_seconds<0. or session.elapsed<row.best_seconds:row.best_seconds=session.elapsed
  if row.best_moves<0 or session.moves<row.best_moves:row.best_moves=session.moves
 elif status=="lost" or status=="finished":row.losses+=1
 row.seconds+=session.elapsed;row.moves+=session.moves;store.records[key]=row
 session.recorded=true
 return true
