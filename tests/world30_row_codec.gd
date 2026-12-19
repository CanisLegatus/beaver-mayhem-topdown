extends SceneTree
# Equal values, distinct dynamic histories, canonical read-only building cells.
func _init():
 var builder=preload("res://tools/world30_table_builder.gd").new()
 var a={"id":"a","rect":Rect2(0,0,45,92),"history":[],"route":PackedVector2Array([Vector2(3.125,-2)]),"value":3,"cells":[Vector2i(1,2)]}
 var b=a.duplicate(true);b.id="b";b.value=3.0
 builder.add(a);builder.add(b)
 var rows=preload("res://scripts/world/fixed_world_rows.gd").unpack(builder.seal(),true)
 if rows.size()!=2 or rows[0]!=a or rows[1]!=b or typeof(rows[1].value)!=TYPE_FLOAT:
  quit(1);return
 if not rows[0].cells.is_read_only() or not is_same(rows[0].cells,rows[1].cells):
  quit(2);return
 rows[0].history.append("changed");rows[1].route.append(Vector2.ONE)
 if not rows[1].history.is_empty() or rows[0].route.size()!=1:
  quit(3);return
 print("WORLD30_ROWS_OK exact scalar types; independent routes and histories; identical static geometry")
 quit(0)
