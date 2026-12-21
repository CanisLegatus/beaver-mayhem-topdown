extends RefCounted
## Bridge for real in-game sources. No grants from book ownership, cover, bookmarks, or menu opens.
var core:RefCounted
var active_book:String=""
var page_count:int=0
var current:int=-1
var entered_reader:=false
var trusted_events:Dictionary={}

func setup(service:RefCounted,game_event_to_source:Dictionary)->void:
 core=service;trusted_events=game_event_to_source.duplicate(true);leave_reader()

func reader_shown(book_id:String,pages:int,saved_spread:int)->void:
 leave_reader()
 if core==null or not book_id.begins_with("b.") or pages<=0:return
 active_book=book_id;page_count=pages;current=saved_spread;entered_reader=true

func _valid(index:int)->bool:
 return entered_reader and index>=0 and index<page_count and (index==0 or index%2==1)
func _last(index:int)->bool:return (0 if index==0 else index+1)>=page_count-1

func spread_committed(book_id:String,spread:int)->bool:
 if book_id!=active_book or not _valid(spread) or spread==current:return false
 current=spread
 return core.on_source("book/"+book_id+"/finish") if _last(spread) else false

func can_confirm_finished(book_id:String)->bool:
 return book_id==active_book and _valid(current) and _last(current)

func confirm_finished(book_id:String)->bool:
 ## Accessibility/single-page or reopened last spread: explicit «Прочитал(а)».
 return bool(core.on_source("book/"+book_id+"/finish")) if can_confirm_finished(book_id) else false

func leave_reader()->void:
 active_book="";page_count=0;current=-1;entered_reader=false

func confirmed_game_event(stable_event_id:String)->bool:
 # Production callbacks come from successful state transitions, not input/buttons or passing near a landmark.
 if not trusted_events.has(stable_event_id):return false
 var key=str(trusted_events[stable_event_id])
 return bool(core.on_source(key)) if key.begins_with("event/e.") else false
