extends Control
## Canvas drawn solely into a SubViewport attached to real paper, not onscreen UI.
const Face=preload("res://scripts/cards/shared/card_face.gd")
const W=720
const H=1024
const M=44
const END=930
const INK=Color("#41372c")
const ACC=Color("#8d513a")
static func _wrap(text:String,font:Font,px:int,width:int)->Array:
	var lines=[]
	for para in text.split("\n",true):
		var line=""
		for word in para.split(" ",false):
			var candidate=line+" "+word if not line.is_empty() else word
			if font.get_string_size(candidate,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width:line=candidate
			else:
				if not line.is_empty():lines.append(line)
				line=word
				# Long source URLs must wrap even without spaces.
				while font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
					var cut=1
					while cut<line.length() and font.get_string_size(line.left(cut+1),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=width:cut+=1
					lines.append(line.left(cut));line=line.substr(cut)
		lines.append(line)
	return lines
static func paginate(book:Dictionary,index:Array,px:int)->Array:
	var font=ThemeDB.fallback_font
	var out=[]
	var toc={"title":"Оглавление","chapter":"__toc","local":0,"sub":0,"rows":[]}
	for ch in book.chapters:
		for line in _wrap(str(ch.title),font,px,W-M*2):
			if (toc.rows.size()+1)*(px+10)+96+px+11>END:
				out.append(toc);toc={"title":"Оглавление","chapter":"__toc","local":0,"sub":out.size(),"rows":[]}
			toc.rows.append({"kind":"link","text":line,"target":ch.id,"px":px,"height":px+10})
	out.append(toc)
	var step=px+10
	for record in index:
		var rows=[]
		for line in _wrap(str(record.content.text),font,px,W-M*2):rows.append({"kind":"text","text":line,"px":px,"height":step})
		for ex in record.content.get("examples",[]):
			for line in _wrap(str(ex.title),font,px,W-M*2):rows.append({"kind":"heading","text":line,"px":px,"height":step})
			for zone in ex.zones:
				for line in _wrap(str(zone.label),font,px-2,W-M*2):rows.append({"kind":"heading","text":line,"px":px-2,"height":step})
				var c:Array=zone.cards
				for at in range(0,c.size(),8):
					var cards=[];var backs=[]
					for i in range(at,mini(at+8,c.size())):
						cards.append(int(c[i]))
						backs.append(int(c[i])<0 or zone.get("face_down",[]).any(func(n):return int(n)==i))
					rows.append({"kind":"cards","cards":cards,"backs":backs,"height":108})
			for line in _wrap(str(ex.caption),font,px-2,W-M*2):rows.append({"kind":"text","text":line,"px":px-2,"height":step})
		var exercise:Variant=record.content.get("exercise")
		if exercise is Dictionary and not str(exercise.get("game","")).is_empty():
			for line in _wrap("› "+str(exercise.get("title","Практическое задание")),font,px,W-M*2):
				rows.append({"kind":"exercise","text":line,"exercise":exercise,"px":px,"height":step})
		var picture=str(record.content.get("illustration",""))
		if not picture.is_empty() and ResourceLoader.exists(picture):
			rows.append({"kind":"image","path":picture,"height":436})
		var title_lines=_wrap(str(record.title),font,px+5,W-M*2)
		var room=END-120-title_lines.size()*(px+11)
		var used=0;var sub=0
		var page={"title":record.title,"chapter":record.chapter,"local":record.page,"sub":sub,"rows":[]}
		for row in rows:
			if used+int(row.height)>room and not page.rows.is_empty():
				out.append(page);sub+=1;used=0;page={"title":record.title,"chapter":record.chapter,"local":record.page,"sub":sub,"rows":[]}
			page.rows.append(row);used+=int(row.height)
		out.append(page)
	# Sources remain physical printable pages, not an external menu.
	if not book.get("sources",[]).is_empty():
		var rows=[]
		for source in book.sources:
			for line in _wrap(str(source.title)+"\n"+str(source.url),font,px-2,W-M*2):
				rows.append({"kind":"text","text":line,"px":px-2,"height":step})
		var sub=0;var page={"title":"Литература и источники","chapter":"__sources","local":0,"sub":sub,"rows":[]};var used=0
		for row in rows:
			if used+row.height>END-120-_wrap("Литература и источники",font,px+5,W-M*2).size()*(px+11) and not page.rows.is_empty():out.append(page);sub+=1;used=0;page={"title":"Литература и источники","chapter":"__sources","local":0,"sub":sub,"rows":[]}
			page.rows.append(row);used+=row.height
		out.append(page)
	return out
var data={}
var number=0
var count=0
var title=""
var font_px=28
var marked=false
var links=[]
func paint(p:Dictionary,n:int,total:int,book_title:String,px:int,has_mark:bool)->void:
	for child in get_children():remove_child(child);child.queue_free()
	data=p;number=n;count=total;title=book_title;font_px=px;marked=has_mark;links=[]
	var y=_body_start()
	for row in data.get("rows",[]):
		if row.kind=="cards":
			for i in row.cards.size():
				var face=Face.make(row.cards[i],row.backs[i]);add_child(face);face.position=Vector2(M+i*77,y+2);face.size=Vector2(70,98);face.mouse_filter=Control.MOUSE_FILTER_IGNORE
		elif row.kind=="image":
			# Only the pages which are actually being painted access the texture.
			var tex=load(str(row.path)) as Texture2D
			if tex!=null:
				var picture=TextureRect.new();picture.texture=tex;picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
				picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				picture.position=Vector2(M,y+10);picture.size=Vector2(W-M*2,416);picture.modulate=Color("#f0e2bf");picture.mouse_filter=MOUSE_FILTER_IGNORE
				add_child(picture)
		elif row.kind=="link":links.append({"rect":Rect2(M,y,W-M*2,row.height),"target":row.target})
		elif row.kind=="exercise":links.append({"rect":Rect2(M,y,W-M*2,row.height),"exercise":row.exercise})
		y+=row.height
	queue_redraw()
func _body_start()->int:return 96+_wrap(str(data.get("title","")),ThemeDB.fallback_font,font_px+5,W-M*2).size()*(font_px+11)
func _draw():
	draw_rect(Rect2(0,0,W,H),Color("#f0e2bf"))
	for i in 12:
		draw_line(Vector2(0,i),Vector2(W,i),Color(0.35,0.24,0.14,.015))
	draw_rect(Rect2(25,24,W-50,H-48),Color("#cdbb94"),false,1.3)
	var f=ThemeDB.fallback_font
	draw_string(f,Vector2(M,62),"‹ Оглавление",HORIZONTAL_ALIGNMENT_LEFT,-1,22,ACC)
	draw_string(f,Vector2(W-230,62),"К закладке ›",HORIZONTAL_ALIGNMENT_LEFT,-1,22,ACC)
	if data.is_empty():return
	var y=96
	for line in _wrap(str(data.title),f,font_px+5,W-M*2):
		draw_string(f,Vector2(M,y+font_px),line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px+5,INK);y+=font_px+11
	for row in data.rows:
		if row.kind not in ["cards","image"]:
			var c=ACC if row.kind in ["link","heading","exercise"] else INK
			draw_string(f,Vector2(M,y+int(row.px)),row.text,HORIZONTAL_ALIGNMENT_LEFT,-1,row.px,c)
		y+=row.height
	draw_line(Vector2(M,958),Vector2(W-M,958),Color("#b09e7c"))
	draw_string(f,Vector2(M,984),"%d / %d"%[number+1,count],HORIZONTAL_ALIGNMENT_LEFT,-1,18,INK)
	draw_string(f,Vector2(W-290,984),"А−",HORIZONTAL_ALIGNMENT_LEFT,-1,28,ACC)
	draw_string(f,Vector2(W-174,984),"А+",HORIZONTAL_ALIGNMENT_LEFT,-1,28,ACC)
	draw_string(f,Vector2(W-72,984),"★" if marked else "☆",HORIZONTAL_ALIGNMENT_LEFT,-1,28,ACC)

