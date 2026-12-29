extends SceneTree
const Reader = preload("res://scripts/cards/library/reader.gd")
const Catalog = preload("res://scripts/cards/library/catalog.gd")
const Face = preload("res://scripts/cards/shared/card_face.gd")
var failures := []
var count := 0
var state := {}
var launches := []
var books := []
var ticks := 0
func check(ok:bool, reason:String) -> void:
	count += 1
	if not ok:
		failures.append(reason)
func _initialize() -> void:
	call_deferred("_test")
func _test() -> void:
	var catalog := Catalog.new()
	root.add_child(catalog)
	var info := {"id":"freecell","title":"Свободная ячейка","variants":[{"id":"classic","title":"Классическая"}],"players":1,"deck_sizes":[52],"description":"Освободите стол при помощи четырёх ячеек.","difficulty":"Высокая","minutes":[10,25],"luck":"Низкая"}
	catalog.setup([info])
	catalog.chosen.connect(func(g,v,m):launches.append([g,v,m]))
	catalog.book_requested.connect(func(g):books.append(g))
	await process_frame
	check(catalog.grid.get_child_count()==2,"shelf includes encyclopedia")
	catalog.grid.get_child(0).pressed.emit()
	check(books==["encyclopedia"],"encyclopedia click")
	catalog.grid.get_child(1).pressed.emit()
	check(catalog.variant_select.item_count==1 and catalog.mode_select.item_count==4,"actions derived from descriptor")
	catalog.mode_select.select(3)
	catalog._mode_changed()
	check(catalog.launch.disabled,"empty seed blocked")
	catalog.number.text = "2147483648"
	catalog._mode_changed()
	check(catalog.launch.disabled,"seed overflow blocked")
	catalog.number.text = "42"
	catalog._mode_changed()
	catalog.launch.pressed.emit()
	check(launches==[["freecell","classic","replay"]] and catalog.deal_number==42,"replay start")
	catalog.origin_select.select(1)
	catalog.launch.pressed.emit()
	check(catalog.use_deal_number and catalog.replay_origin=="solvable","replay certified source type")
	catalog.mode_select.select(1)
	catalog.number.text=""
	catalog._mode_changed()
	catalog.launch.pressed.emit()
	check(not catalog.launch.disabled and not catalog.use_deal_number,"random verified bank entry")
	catalog.number.text="17"
	catalog._mode_changed()
	catalog.launch.pressed.emit()
	check(catalog.use_deal_number and catalog.deal_number==17 and launches.back()[2]=="solvable","exact verified teaching deal")
	var alias=info.duplicate(true)
	alias.id="guard_freecell"
	alias.book_id="freecell"
	catalog.setup([alias],{},true)
	catalog.grid.get_child(1).pressed.emit()
	check(books==["encyclopedia","freecell"] and launches.size()==4,"library only and legacy book alias")
	catalog.queue_free()
	await process_frame
	var r := Reader.new()
	root.add_child(r)
	r.setup({},Face.make)
	r.progress_changed.connect(func(d):state=d)
	check(r.open("encyclopedia","tricks"),"open contextual chapter")
	check(r.index[r.cursor].chapter=="tricks","jump by stable chapter ID")
	check(r.body.find_children("*","HFlowContainer",true,false).size()==1,"illustration built")
	var box=r.body.find_children("*","HFlowContainer",true,false)[0]
	check(box.get_child_count()==4,"four cards from factory")
	check(box.get_child(0).card_id==21 and not box.get_child(0).down,"real card ID preserved")
	r.goto_page(r.cursor+1)
	r._change_font(2)
	r._bookmark_choice(0)
	var saved := state.duplicate(true)
	var cursor := r.cursor
	check(r.marks.get_popup().item_count==3,"bookmark added")
	check(not r.open("../illegal"),"invalid path declined")
	check(r.cursor==cursor,"invalid book leaves current view")
	r.queue_free()
	await process_frame
	r=Reader.new()
	root.add_child(r)
	r.setup(JSON.parse_string(JSON.stringify(saved)),Face.make)
	check(r.open("encyclopedia"),"reopen after serialization")
	check(r.cursor==cursor and r.font_px==22,"resume exact page and size")
	check(r.marks.get_popup().item_count==3,"durable bookmarks")
	r._bookmark_choice(0)
	check(r.marks.get_popup().item_count==1,"remove bookmark")
	var timer := Timer.new()
	timer.wait_time=.001
	timer.timeout.connect(func():ticks+=1)
	root.add_child(timer)
	timer.start()
	await create_timer(.05).timeout
	check(ticks>0 and not paused,"book does not pause world")
	r.goto_page(r.index.size()-1)
	check(r.next.disabled and not r.prev.disabled,"navigation stops at back cover")
	for i in range(10):
		r._change_font(2)
	check(r.font_px==32,"font clamped")
	print("library ",count-failures.size(),"/",count," ",failures)
	quit(0 if failures.is_empty() else 1)

