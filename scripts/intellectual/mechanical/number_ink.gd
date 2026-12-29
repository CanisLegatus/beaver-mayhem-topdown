extends Control
## Single raster atlas. Engraved numbers exposed through UV on tabletop meshes;
## no floating Label3D glyphs.
func _draw():
	var font=ThemeDB.fallback_font
	for i in 25:
		var s=str(i+1);var px=76
		var m=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
		var pos=Vector2((i%5)*128+(128-m.x)*.5,(i/5)*128+93)
		draw_string(font,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color.WHITE)

