extends RefCounted
## Shared typographic and control details for transactional screens.
const INK:=Color("162023")
const PANEL:=Color("1e2d2e")
const PAPER:=Color("efe5ce")
const MUTED:=Color("a8b7b1")
const AMBER:=Color("e8bc78")
const TEAL:=Color("78c5b0")
const EDGE:=Color("455c58")
const TITLE=preload("res://assets/ui/front_menu/menu-bold.ttf")
const TEXT=preload("res://assets/ui/front_menu/menu-text.ttf")

static func box(fill:Color,edge:Color=Color.TRANSPARENT,highlight:=false)->StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=fill;s.border_color=edge
 s.set_corner_radius_all(5);s.set_border_width_all(1)
 if highlight:s.border_width_left=3
 s.content_margin_left=12.;s.content_margin_right=12.
 return s

static func action(b:Button,primary:=false)->void:
 b.add_theme_font_override("font",TITLE)
 b.add_theme_font_size_override("font_size",16)
 b.add_theme_color_override("font_color",PAPER)
 b.add_theme_color_override("font_disabled_color",MUTED.darkened(.17))
 b.add_theme_stylebox_override("normal",box(Color("503c29"),AMBER) if primary else box(PANEL,EDGE))
 b.add_theme_stylebox_override("hover",box(Color("32443e"),TEAL))
 b.add_theme_stylebox_override("pressed",box(Color("3c5148"),TEAL,true))
 b.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,AMBER,true))
 b.add_theme_stylebox_override("disabled",box(INK,EDGE.darkened(.2)))

static func line(parent:Control,at:Rect2,tint:Color=EDGE)->void:
 var r:=ColorRect.new();r.position=at.position;r.size=at.size;r.color=tint
 r.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(r)

static func label(parent:Control,caption:String,at:Rect2,px:int,tone:Color=PAPER,bold:=false)->Label:
 var l:=Label.new();l.text=caption;l.position=at.position;l.size=at.size
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;l.tooltip_text=caption
 l.add_theme_font_override("font",TITLE if bold else TEXT)
 l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_color",tone)
 parent.add_child(l);return l
