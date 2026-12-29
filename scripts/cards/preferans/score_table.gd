extends VBoxContainer
## Compact table, no dependency on guard scene; call set_table(view.extra.score_table).
var grid:GridContainer
func _ready()->void:
	if grid==null: _build()
func _build()->void:
	grid=GridContainer.new()
	grid.columns=4
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",3)
	add_child(grid)
func _label(text:String,head:bool=false)->void:
	var l=Label.new()
	l.text=text
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if grid.get_child_count()%4!=0 else HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color",Color("#dfba7c") if head else Color("#ede5d8"))
	grid.add_child(l)
func _fraction(n:int)->String:
	var sign_text="−" if n<0 else ("+" if n>0 else "")
	var whole=floori(absi(n)/3.0)
	var rem=absi(n)%3
	return sign_text+str(whole)+["","⅓","⅔"][rem] if whole>0 or rem==0 else sign_text+["","⅓","⅔"][rem]
func set_table(t:Dictionary)->void:
	if grid==null: _build()
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for title in ["Сочинка · до "+str(t.target),"А","Б","В"]: _label(title,true)
	for row in [["Пуля",t.pool],["Гора",t.hill]]:
		_label(row[0])
		for n in row[1]: _label(str(int(n)))
	for to in 3:
		_label("Висты на "+["А","Б","В"][to])
		for writer in 3: _label("·" if writer==to else str(int(t.whist[writer][to])))
	_label("Итого, висты",true)
	for net in t.net_thirds: _label(_fraction(int(net)),true)

