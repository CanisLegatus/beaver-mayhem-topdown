extends "res://tests/guard_night_ui.gd"

func _lifecycle(what:int)->void:
 # Real scene-wide notifications, but deliberately no fabricated cancellation
 # or Java events. This verifies Godot state under a given event sequence.
 root.propagate_notification(what)
 await _frames()

func _nav_back()->void:
 # Android's OS Back notification is delivered to the Game window handler.
 g.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
 await _frames()

func _drag_touch(index:int,from:Vector2,to:Vector2)->void:
 var ev:=InputEventScreenDrag.new()
 ev.index=index;ev.position=to;ev.relative=to-from
 root.push_input(ev,true)
 await process_frame

func _same_night(a:Dictionary,before:Dictionary,tolerance:=.2)->bool:
 return a.index==before.index and a.stage==before.stage and a.lost==before.lost and a.outside==before.outside \
  and absf(float(a.seconds)-float(before.seconds))<=tolerance

func _run()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=false;g.set_immortal(true)
 b=g.work_board
 var post:Dictionary=b.nearest("guard",g.player.position)
 if not _check(not post.is_empty(),"seed 42 has the physical booth"):quit(1);return
 await _approach(post.approach)
 await _nav_back()
 _check(g.mode=="paused" and b.contract.is_empty(),"Back at approach opens pause, never hires/pays")
 g.resume();await _frames()
 if not await _enter_jobs():quit(1);return
 if not await _tap(_button(b.screen,"Охранник помойки"),"Guard job listing"):quit(1);return
 var cash:int=g.money
 if not await _tap(_button(b.screen,"Пройти на пост"),"Start at actual booth"):quit(1);return
 if not _check(b.screen.page=="shift" and not _night().is_empty(),"real shift opened"):quit(1);return

 if not preload("res://tests/guard_context_fixture.gd").checked_in(b.screen.content):printerr("FAIL check-in fixture");quit(1);return
 # The first warning is active and then the first lost bag is charged once.
 if not await _walk_out():quit(1);return
 _check(_until(func():return _night().stage=="approach",100.),"real warning begins")
 var table:Control=b.screen.content
 var heard:Variant=table.sound
 _check(is_instance_valid(heard) and heard.current=="warning" and heard.one_shot.playing,"warning clip was armed pre-background")
 var warning:=_night().duplicate()
 await _lifecycle(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 await _lifecycle(Node.NOTIFICATION_APPLICATION_PAUSED)
 _check(not is_instance_valid(heard) or (not heard.one_shot.playing and not heard.beds.any(func(bed):return bed.playing)),"warning and outdoor ambience stop on background")
 _advance(20.)
 _check(_same_night(_night(),warning) and g.money==cash,"background leaves warning clock, bag and cash intact")
 await _lifecycle(Node.NOTIFICATION_APPLICATION_RESUMED)
 await _lifecycle(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 if b.screen.page=="summary":
  if not await _tap(_button(b.screen,"Продолжить"),"Resume interrupted watch"):quit(1);return
 _check(b.screen.page=="shift" and _same_night(_night(),warning),"resumes exactly the same thief and outside viewpoint")
 _check(_until(func():return _night().stage=="escaped" and _night().lost==1,28.),"loss occurs once on the resumed active clock")
 var just_lost:=_night().duplicate()
 await _lifecycle(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 await _lifecycle(Node.NOTIFICATION_APPLICATION_PAUSED)
 _advance(4.)
 await _lifecycle(Node.NOTIFICATION_APPLICATION_RESUMED)
 await _lifecycle(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 if b.screen.page=="summary":
  if not await _tap(_button(b.screen,"Продолжить"),"Resume after lost bag"):quit(1);return
 _check(_same_night(_night(),just_lost) and _night().lost==1,"resume near transition doesn't charge lost bag twice")
 _check(_until(func():return _night().stage=="quiet",5.) and _night().lost==1 and g.money==cash,"quiet resolves at one lost bag, wallet only changes at 09:00")

 if not await _walk_in():quit(1);return
 await _frames(40)
 table=b.screen.content
 var cert:Dictionary=Rules.certified_deal(b.contract.variant)
 if not _check(await _move(table,cert.solution[0]),"real first card move"):quit(1);return
 if not await _tap(_button(b.screen,"Правила"),"Physical guard manual"):quit(1);return
 var manual:Control=b.screen.manual
 if not _check(is_instance_valid(manual),"actual reader opened"):quit(1);return
 await _tap_here(manual.get_global_transform_with_canvas()*(manual.size*.5))
 for i in 80:manual._process(1./60.)
 if not _check(manual._reading,"book is physically open"):quit(1);return
 var page:int=manual.page_index
 var hold:=manual.get_global_transform_with_canvas()*(manual.size*.5)
 _touch(hold,true,17);await _frames()
 if not _check(manual._pointer==17,"book held a native screen index before background"):quit(1);return
 var original_at:=_night().duplicate()
 await _lifecycle(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 await _lifecycle(Node.NOTIFICATION_APPLICATION_PAUSED)
 _advance(15.)
 await _lifecycle(Node.NOTIFICATION_APPLICATION_RESUMED)
 await _lifecycle(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
 _check(b.screen.manual==manual and b.screen.content==table and not table.can_process(),"returns to the same book, table remains paused")
 _check(_same_night(_night(),original_at,.03) and manual.page_index==page,"no time passed and bookmark unchanged behind the book")
 _check(manual._pointer==-2,"background cancels a held book finger even if OS doesn't replay its release")
 # Test subsequent turn using the native cover's own page projection.
 if not await _tap(manual._close,"Close guard guide"):quit(1);return
 _check(b.screen.content==table and not is_instance_valid(b.screen.manual),"closing book restores the same live table")
 if not _check(await _move(table,cert.solution[1]),"first card move after returning from background and closing book"):quit(1);return

 # Drag a legal source but Back without release: no speculative move.
 var step:Array=cert.solution[2]
 var from:=_card_target(table,int(step[0]),int(step[1]))
 var to:=_card_target(table,int(step[2]),-1)
 var move_count:int=_state().moves
 var proof_cards:=_state().duplicate(true)
 proof_cards.erase("night") # Active time advances during a held gesture.
 _touch(from,true,23);await _frames()
 await _drag_touch(23,from,(from+to)*.5)
 _check(table.down.has(23),"real board retained the pointer during a drag")
 await _nav_back()
 _touch(to,false,23);await _frames()
 var after_drag:=_state().duplicate(true)
 after_drag.erase("night")
 _check(b.screen.page=="summary" and _state().moves==move_count and after_drag==proof_cards,"Back destroyed the drag before committing a legal move")
 if not await _tap(_button(b.screen,"Продолжить"),"Resume without the aborted drag"):quit(1);return
 table=b.screen.content
 _check(table.down.is_empty() and _state().moves==move_count,"resumed table never inherits orphaned card pointer")
 # Re-using the previous index is intentional.
 _touch(from,true,23);await _frames()
 await _drag_touch(23,from,to)
 _touch(to,false,23);await _frames()
 _check(_state().moves==move_count+1,"next real continuous touch is accepted exactly once")

 # Save while the SECOND thief is physically carrying a different sack.
 if not await _walk_out():quit(1);return
 _check(_until(func():return _night().stage=="carry" and _night().index==1 and _night().progress>.45,90.),"second real theft is mid-carry")
 await _nav_back()
 if not _check(b.screen.page=="summary","Back preserves current active night"):quit(1);return
 var snapshot:=_night().duplicate()
 var hand:=_state().duplicate(true)
 var serial:int=b.contract.number
 await _nav_back()
 if not _check(g.mode=="playing","Back from summary returns to street at physical booth"):quit(1);return
 var store:=Save.new()
 if not _check(store.save_game(g,FIXTURE)==OK and store.load_game(g,FIXTURE)==OK,"real v4 disk save and load outside booth"):quit(1);return
 b=g.work_board
 await _frames()
 _check(b.contract.number==serial and _state()==hand and g.money==cash,"exact cards, undo, watch and wallet restored")
 if not await _enter_jobs():quit(1);return
 _check(b.screen.page=="shift" and _same_night(_night(),snapshot),"same booth resumes same thief, clock, angle and already-held bag")
 _check(_until(func():return _night().stage=="escaped",15.) and _night().lost==2,"same second bag lost once after reloading")
 _check(_until(func():return _night().stage=="quiet",5.) and _night().lost==2 and g.money==cash,"no duplicate bag charge after carry→escaped→quiet")

 g.queue_free();await _frames()
 print("Guard lifecycle (Godot headless Linux): ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
