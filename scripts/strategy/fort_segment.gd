extends StaticBody2D
var fort
var index=0
func setup(owner_fort,number,rect):
 fort=owner_fort;index=number;position=rect.get_center();collision_layer=1;collision_mask=0;set_meta("field_object",self)
 var shape=CollisionShape2D.new();var box=RectangleShape2D.new();box.size=rect.size;shape.shape=box;add_child(shape)
func record_attacker(f):fort.record_attacker(f)
func damage(amount):fort.damage_segment(index,amount)
