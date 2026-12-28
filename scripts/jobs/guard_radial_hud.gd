extends RefCounted
## Compact first-person touch cluster. Match the rest of the guard palette,
## with vector artwork instead of tiny text and without full-screen plates.
const PAPER:=Color("#fff6d8")
const INK:=Color("#172422")
const GOLD:=Color("#e4c283")
const TEAL:=Color("#98ded1")
const ACTION:=Rect2(82,425,81,81)
const EXTRA:=Rect2(176,454,49,49)
const DOG:=Rect2(137,364,55,55)
const RIFLE:=Rect2(201,391,56,56)
const FIRE:=Rect2(849,426,86,86)
const BACK:=Rect2(837,57,104,48)
const CAPTION:=Rect2(82,508,246,23)
const ART:Dictionary={
 "use":'<path d="M13 18v-6a1.8 1.8 0 0 1 3.6 0v9m0-4.5a1.8 1.8 0 0 1 3.6 0v2m0-1.6a1.8 1.8 0 0 1 3.6 0v2m0-1a1.8 1.8 0 0 1 3.6 0v4.7c0 3.4-2.5 6-6 6h-3.8c-2.8 0-5.3-1.4-6.7-3.8l-1.3-2.2a1.8 1.8 0 0 1 2.9-2.1l1 1.1"/>',
 "alt":'<path d="M12 19h12m-6-6v12"/><circle cx="18" cy="19" r="13"/>',
 "dog":'<path d="M11 12 6 8 4 16l3 5.2 4-2m14-7.2 5-4 2 8-3 5.2-4-2M11 12c3-2.7 11-2.7 14 0l1 10-3.5 5.1-4.5 1.4-4.5-1.4L10 22Zm3 6h.1m7.9 0h.1m-6.2 4.2h4.2l-2.1 2.3Zm2.1 2.3v3"/>',
 "rifle":'<path d="m6 22 17-11v-4h3v2l4-2.5 1.4 2.4-11.1 7.4-1.3 4-4.6-.4-7.7 6.9-2.3-1.3Zm9.3-2.9 1 3.1 4.3-.4v-3.6"/>',
 "holster":'<path d="M7 16h22v12H7zm0 0 5-5h12l5 5m-11-9v14m-4-4 4 4 4-4"/>',
 "fire":'<circle cx="18" cy="18" r="9.5"/><path d="M18 3v7m0 16v7M3 18h7m16 0h7"/><circle cx="18" cy="18" r="1.5"/>'
}

static func _tex(key:String,col:Color)->Texture2D:
 var img:=Image.new()
 var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72" viewBox="0 0 36 36"><g fill="none" stroke="#%s" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>'%[col.to_html(false),String(ART[key])]
 if img.load_svg_from_string(svg)!=OK:return null
 return ImageTexture.create_from_image(img)

static func _circle_style(ink:Color,rim:Color,radius:int)->StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=ink
 s.border_color=rim;s.set_border_width_all(2);s.set_corner_radius_all(radius)
 s.shadow_color=Color(0,0,0,.26);s.shadow_size=3
 return s

static func circle(b:Button,area:Rect2,key:String,ink:Color,accent:Color)->TextureRect:
 b.position=area.position
 b.clip_text=true
 b.focus_mode=Control.FOCUS_NONE
 b.size=area.size
 b.add_theme_stylebox_override("normal",_circle_style(ink,accent,ceili(area.size.x/2.)))
 b.add_theme_stylebox_override("hover",_circle_style(ink.lightened(.14),accent.lightened(.12),ceili(area.size.x/2.)))
 b.add_theme_stylebox_override("pressed",_circle_style(ink.lightened(.27),accent.lightened(.23),ceili(area.size.x/2.)))
 b.add_theme_stylebox_override("disabled",_circle_style(Color(ink,.52),Color(accent,.48),ceili(area.size.x/2.)))
 for k:String in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color","font_hover_pressed_color"]:
  b.add_theme_color_override(k,Color.TRANSPARENT)
 var ico:=TextureRect.new()
 ico.name="GuardActionGlyph"
 ico.texture=_tex(key,PAPER);ico.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 ico.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
 var fraction:=.50 if area.size.x>70. else .66
 ico.size=area.size*fraction;ico.position=(area.size-ico.size)*.5
 ico.mouse_filter=Control.MOUSE_FILTER_IGNORE
 b.add_child(ico)
 return ico

static func update_weapon_icon(node:TextureRect,battle:bool)->void:
 var target:="holster" if battle else "rifle"
 if node.get_meta("icon_key","")==target:return
 node.set_meta("icon_key",target)
 node.texture=_tex(target,PAPER)
