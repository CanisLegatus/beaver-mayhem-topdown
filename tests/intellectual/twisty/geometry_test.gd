extends SceneTree
const P=preload("res://scripts/intellectual/twisty/provider.gd")
const G=preload("res://scripts/intellectual/twisty/geometry.gd")
var checks:=0;var bad:=0
func ck(ok:bool,what:String):
	checks+=1
	if not ok:
		bad+=1
		if bad<10:printerr(what)
func _initialize():
	# Each oblique Ghost solid lies entirely inside the signed angular slab.
	# Orthogonal quarter turns permute these slabs, so they cannot intersect
	# a stationary cubie in a neighboring slab after any legal rotation.
	var init=P.new_game("ghost_cube","classic",8,{"mode":"solved"})
	for p in init.pieces:
		var mesh=G.cubie(p.home,3,true);ck(mesh.get_surface_count()==1,"missing mesh")
		for xyz in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var pos:Vector3=xyz+Vector3(p.home[0],p.home[1],p.home[2])*.5
			for i in 3:
				ck((absf(pos[i])<=.5001 if p.home[i]==0 else (pos[i]>=.4999 if p.home[i]>0 else pos[i]<=-.4999)),"cubie outside legal slab")
	var s=P.new_game("hypercube4","3x3x3x3",17,{"mode":"solved"})
	var a=P.legal_actions(s)[0];var r=P.apply_action(s,a);var moved=0;var stickers=0
	for i in s.pieces.size():
		if s.pieces[i]!=r.state.pieces[i]:moved+=1
		for c in r.state.pieces[i].home:
			if absi(c)==2:stickers+=1
	ck(moved<=27 and moved>0 and stickers==216,"4D cell and sticker count")
	s=P.new_game("square1","classic",2,{"mode":"solved"})
	var blocked:=false
	for a0 in P.legal_actions(s):
		if a0.type!="rotate":continue
		var candidate=P.apply_action(s,a0).state
		if not P._slice_ok(candidate):
			blocked=true;ck(not P.apply_action(candidate,{"id":"slice"}).ok,"cut through solid")
	ck(blocked,"found blocked seam")
	for i in 8:
		s=P.new_game("square1","classic",i,{"scramble_length":30})
		ck(s.scramble.count("slice")>=4,"real nontrivial square scramble")
	for row in [["R U2 R' U' R U' R'","R U R' U R U2 R'"],["F' U' F U R U R' U'","U R U' R' U' F' U F"]]:
		s=P.new_game("rubik","3x3",0,{"setup_sequence":row[0]})
		for act in P.parse_notation(s,row[1]):
			r=P.apply_action(s,act);ck(r.ok,"algorithm move")
			if not r.ok:break
			s=r.state
		ck(s.status=="won","book sequence solution")
	print("physical geom and exercises ",checks-bad,"/",checks)
	quit(1 if bad else 0)
