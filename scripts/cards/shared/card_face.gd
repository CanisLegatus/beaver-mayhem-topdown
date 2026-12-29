extends Control
## One reusable card face for book illustrations, UI and 3D texture projection.
## Physical ID controls selection; display ID allows Spider repeated suits.
const Deck=preload("res://scripts/cards/shared/deck.gd")
const PAPER:=Color("#f4ebd0")
const INK:=Color("#242921")
const RED:=Color("#a72f35")
const BACK:=Color("#24483e")
var card_id:=-1
var display_id:=-1
var down:=true
var selected:=false
var _font:Font
var _flip_tween:Tween
func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 custom_minimum_size=Vector2(42,59)
 _font=ThemeDB.fallback_font
 queue_redraw()
func bind(id:int,face_down:bool=false,display_card_id:int=-2)->void:
 card_id=id;display_id=id if display_card_id==-2 else display_card_id
 down=face_down or id<0 or display_id<0
 queue_redraw()
func highlight(value:bool)->void:
 if selected!=value:selected=value;queue_redraw()
func _notification(what:int)->void:
 if what==NOTIFICATION_RESIZED:queue_redraw()
func _draw()->void:
 if size.x<=0. or size.y<=0.:return
 var box:=Rect2(Vector2.ZERO,size)
 var outer:=StyleBoxFlat.new();outer.bg_color=PAPER;outer.set_corner_radius_all(roundi(size.x*.085));outer.set_border_width_all(1);outer.border_color=Color("#88856f");outer.shadow_color=Color(0,0,0,.33);outer.shadow_size=2
 if selected:outer.set_border_width_all(3);outer.border_color=Color("#e8c773")
 draw_style_box(outer,box)
 if down:
  var inner:=StyleBoxFlat.new();inner.bg_color=BACK;inner.border_color=Color("#b9aa73");inner.set_corner_radius_all(roundi(size.x*.06));inner.set_border_width_all(2)
  draw_style_box(inner,box.grow(-size.x*.095))
  var center:=size*.5
  var half:=Vector2(size.x*.23,size.y*.24)
  for i in [1.,.72,.44]:
   var p:=PackedVector2Array([center+Vector2(0,-half.y*i),center+Vector2(half.x*i,0),center+Vector2(0,half.y*i),center-Vector2(half.x*i,0),center+Vector2(0,-half.y*i)])
   draw_polyline(p,Color("#b9aa73"),maxf(1.,size.x*.025),true)
  return
 if not is_instance_valid(_font):return
 var color:=RED if Deck.red(display_id) else INK
 var face:String=Deck.RANKS[Deck.rank(display_id)-1]
 var suit:String=Deck.SUITS[Deck.suit(display_id)]
 var corner:=maxi(10,int(size.x*.25))
 draw_string(_font,Vector2(size.x*.08,size.y*.22),face+suit,HORIZONTAL_ALIGNMENT_LEFT,-1,corner,color)
 var big:=maxi(15,int(size.x*.58))
 var width:=_font.get_string_size(suit,HORIZONTAL_ALIGNMENT_LEFT,-1,big).x
 draw_string(_font,Vector2((size.x-width)*.5,size.y*.64),suit,HORIZONTAL_ALIGNMENT_LEFT,-1,big,color)
 var tail:=_font.get_string_size(face+suit,HORIZONTAL_ALIGNMENT_LEFT,-1,corner).x
 draw_string(_font,Vector2(size.x*.92-tail,size.y*.91),face+suit,HORIZONTAL_ALIGNMENT_LEFT,-1,corner,color)
func flip_to(id:int,face_down:bool,display_card_id:int=-2)->void:
 if not is_inside_tree():bind(id,face_down,display_card_id);return
 if is_instance_valid(_flip_tween):_flip_tween.kill()
 pivot_offset=size*.5
 _flip_tween=create_tween();_flip_tween.tween_property(self,"scale:x",.04,.10).set_trans(Tween.TRANS_SINE)
 _flip_tween.tween_callback(bind.bind(id,face_down,display_card_id));_flip_tween.tween_property(self,"scale:x",1.,.12).set_trans(Tween.TRANS_SINE)
static func make(id:int,face_down:bool=false,display_card_id:int=-2)->Control:
 var node:=new();node.bind(id,face_down,display_card_id);return node
