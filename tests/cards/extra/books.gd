extends SceneTree
# Books must teach a real winning hand, with actual in-deck illustration IDs.
const R=preload("res://scripts/cards/extra/provider.gd")
func _initialize():
	var topics=0;var pages=0;var examples=0;var total=0
	for d in R.games():
		var book=JSON.parse_string(FileAccess.get_file_as_string("res://assets/books/cards/%s.json"%d.id))
		if not book is Dictionary or book.id!=d.id:quit(1);return
		var phases=[];var ledger=[]
		for chapter in book.chapters:
			topics+=1;phases.append(chapter.id)
			for p in chapter.pages:
				pages+=1
				if p.text.is_empty():quit(1);return
				if chapter.id=="walkthrough":
					for line in p.text.split("\n"):
						if line.get_slice(".",0).is_valid_int():ledger.append(line)
				for ex in p.examples:
					examples+=1
					if ex.zones.is_empty() or ex.caption.is_empty():quit(1);return
					for z in ex.zones:
						for value in z.cards:
							if int(value)<-1 or int(value)>=(104 if d.id=="forty_thieves" else 52):quit(1);return
		if not ["basics","rules","scoring","walkthrough","strategy","reference"].all(func(k):return k in phases):quit(1);return
		var s=R.new_game(d.id,"classic",20270101,{"mode":"solvable"})
		if ledger.size()!=s.proof.size():quit(1);return
		for i in ledger.size():
			var a={}
			for act in R.legal_actions(s):
				if act.id==s.proof[i]:a=act;break
			if a.is_empty() or not ledger[i].begins_with("%d. "%(i+1)):quit(1);return
			if a.type in ["move","take","pair"]:
				var names=["A","2","3","4","5","6","7","8","9","10","В","Д","К"]
				var face=names[int(a.card)%13]+["♠","♥","♣","♦"][(int(a.card)%52)/13]
				if not ledger[i].contains(face):printerr("incorrect printed card ",d.id,"/",i);quit(1);return
			s=R.apply_action(s,a).state;total+=1
		if s.status!="won":quit(1);return
	print("books: 6 guides; ",topics," chapters, ",pages," pages, ",examples," illustrations, ",total," printed moves verified")
	quit()

