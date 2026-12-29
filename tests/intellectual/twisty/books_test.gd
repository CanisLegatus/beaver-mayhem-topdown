extends SceneTree
const P=preload("res://scripts/intellectual/twisty/provider.gd")
var pages:=0;var labs:=0;var bad:=0
func _initialize():
	for info in P.games():
		var book=JSON.parse_string(FileAccess.get_file_as_string("res://assets/books/intellectual/"+info.id+".json"))
		if book==null or book.chapters.size()<9:bad+=1;continue
		for c in book.chapters:
			for page in c.pages:
				pages+=1
				if page.text.length()<80:bad+=1
				if page.has("illustration") and not ResourceLoader.exists(page.illustration):bad+=1
				if not page.has("exercise"):continue
				labs+=1
				var x=page.exercise;var s=P.new_game(x.game,x.variant,x.seed,x.options)
				if s.is_empty() or not P.validate(s):bad+=1
				var n:=0
				while not P.solved(s) and n<121:
					var r=P.apply_action(s,P.suggest(s))
					if not r.ok:bad+=1;break
					s=r.state;n+=1
				if not P.solved(s):bad+=1
	print("books ",pages," pages, ",labs," launchable and solvable exercises, errors ",bad)
	quit(bad)
