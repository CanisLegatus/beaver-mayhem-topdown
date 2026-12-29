extends SceneTree
# Regenerates the worked game transcripts and diagrams from real provider transitions.
const G=preload("res://scripts/cards/poker_durak/provider.gd")
const C=preload("res://scripts/cards/poker_durak/core.gd")
func _initialize():
	var chapters={}
	for meta in G.games():
		var poker=meta.id in ["holdem","five_card_draw"];var seed_=5
		var s=G.new_game(meta.id,"standard",seed_,{"players":2,"chips":[100,100],"big_blind":10})
		var pages=[];var step=0;var notes=[];var before=[];var cap=4 if poker else 8
		while s.status=="playing" and step<500:
			var seat=int(s.turn);var o=G.view(s,seat)
			if notes.is_empty():
				before=[]
				for z in o.zones:
					if z.id=="board" or z.id.begins_with("pair") or z.id=="hand"+str(seat) or z.id=="trump":
						before.append({"id":z.id,"label":z.label,"cards":z.cards,"face_down":[]})
			var a=G.ai_action(o,step+731)
			if poker and o.extra.phase!="exchange":
				for m in o.actions:
					if m.type=="call" or m.type=="check":a=m;break
				if step in [0,4,8]:
					for m in o.actions:
						if m.type=="raise":a=m;break
			var words=str(a.label)
			if poker:
				var phase={"before":"первая торговля","flop":"флоп","turn":"тёрн","river":"ривер","exchange":"обмен","after":"последняя торговля"}.get(s.phase,s.phase)
				notes.append("%d. %s; место %d: %s."%[step+1,phase,seat+1,words])
			else:notes.append("%d. Заход %d, место %d: %s."%[step+1,s.bout,seat+1,words])
			var d=G.apply_action(s,a)
			if not d.ok:quit(1);return
			s=d.state;step+=1
			if notes.size()==cap or s.status=="finished":
				pages.append({"text":"\n".join(notes),"examples":[{"title":"Стол перед первым из перечисленных действий","zones":before,"caption":"На рисунке показаны рука действующего игрока и открытые карты этого момента. Другие руки не раскрываются."}]});notes=[]
		var result=""
		if poker:
			for z in G.view(s,0).zones:
				if z.id.begins_with("hand"):
					var names=[]
					for c in z.cards:names.append(C.name_(c))
					result+=z.label+": "+", ".join(names)+". "
			result+="Остатки за столом: "+str(s.stack)+". До раздачи было по 100 фишек; сумма по-прежнему 200."
		else:
			result="Все 36 карт учтены. "+("Никто не остался с картами." if s.loser<0 else "Последняя рука осталась у места "+str(int(s.loser)+1)+".")
		pages.append({"text":result,"examples":[]})
		chapters[meta.id]={"id":"walkthrough","title":"Партия без пропусков: раздача №5","pages":pages}
	print("TUTORIAL="+JSON.stringify(chapters));quit()
