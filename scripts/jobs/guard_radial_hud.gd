extends RefCounted
## Compact first-person touch cluster. Match the rest of the guard palette,
## with original painted artwork and without full-screen plates.
const PAPER:=Color("#fff6d8")
const INK:=Color("#172422")
const GOLD:=Color("#e4c283")
const TEAL:=Color("#98ded1")
# 960x540 safe logical frame, independently scaled by the job panel.
# Shared dominant attack/action location and a surrounding right-thumb arc.
const ACTION:=Rect2(850,426,86,86)
const BATTLE_ACTION:=Rect2(873,351,55,55)
const EXTRA:=Rect2(730,351,53,53)
const DOG:=Rect2(750,430,58,58)
const RIFLE:=Rect2(799,351,58,58)
# The flashlight follows the same right-thumb arc, not a stand-alone mid-screen plate.
const FLASHLIGHT:=Rect2(690,430,54,54)
# Move one compact chip clear of the diagnostic start button when it is present.
const FLASHLIGHT_DIAGNOSTIC:=Rect2(662,430,54,54)
const FIRE:=ACTION
const BACK:=Rect2(837,57,104,48)
const CAPTION:=Rect2(644,512,297,23)
const BATTLE_CAPTION:=Rect2(648,322,290,24)
# Original ImageGen-authored raster sprites, extracted from one consistent
# RGBA atlas. No fallback vector glyph or generated runtime texture.
const ART:Dictionary={
 "use":preload("res://assets/jobs/guard/hud_r10/use.png"),
 "dog":preload("res://assets/jobs/guard/hud_r10/dog.png"),
 "rifle":preload("res://assets/jobs/guard/hud_r10/rifle.png"),
 "fire":preload("res://assets/jobs/guard/hud_r10/fire.png"),
 "alt":preload("res://assets/jobs/guard/hud_r10/alt.png"),
 "holster":preload("res://assets/jobs/guard/hud_r10/holster.png"),
 "flashlight":preload("res://assets/jobs/guard/hud_r10/flashlight.png")
}

static func _tex(key:String,_color:Color)->Texture2D:
 return ART[key]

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
 var fraction:=.78 if area.size.x>70. else .88
 ico.size=area.size*fraction;ico.position=(area.size-ico.size)*.5
 ico.mouse_filter=Control.MOUSE_FILTER_IGNORE
 b.add_child(ico)
 return ico

static func update_weapon_icon(node:TextureRect,battle:bool)->void:
 var target:="holster" if battle else "rifle"
 if node.get_meta("icon_key","")==target:return
 node.set_meta("icon_key",target)
 node.texture=_tex(target,PAPER)

static func position_circle(b:Button,area:Rect2)->void:
 if b.get_rect().is_equal_approx(area):return
 b.position=area.position;b.size=area.size
 for key:String in ["normal","hover","pressed","disabled"]:
  var style:=b.get_theme_stylebox(key) as StyleBoxFlat
  if style:style.set_corner_radius_all(ceili(area.size.x/2.))
 var ico:=b.get_node_or_null("GuardActionGlyph") as TextureRect
 if ico:
  var fraction:=.78 if area.size.x>70. else .88
  ico.size=area.size*fraction;ico.position=(area.size-ico.size)*.5

# Painted icon + compact charge, both non-intercepting children of the
# regular mobile touch button. No transparent rectangle elsewhere in the HUD.
static func flashlight_circle(b:Button)->Label:
 var ico:=circle(b,FLASHLIGHT,"flashlight",INK,GOLD)
 ico.size=Vector2(39,39);ico.position=Vector2(7.5,0.)
 var charge:=Label.new()
 charge.name="GuardFlashlightCharge";charge.position=Vector2(0,35)
 charge.size=Vector2(54,17);charge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 charge.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;charge.mouse_filter=Control.MOUSE_FILTER_IGNORE
 charge.add_theme_font_size_override("font_size",12)
 charge.add_theme_color_override("font_color",PAPER)
 charge.add_theme_color_override("font_shadow_color",Color(0,0,0,.92))
 charge.add_theme_constant_override("shadow_offset_y",1)
 b.add_child(charge)
 return charge

static func flashlight_state(b:Button,enabled:bool)->void:
 if b.get_meta("light_enabled",false)==enabled:return
 b.set_meta("light_enabled",enabled)
 for key:String in ["normal","hover","pressed"]:
  var style:=b.get_theme_stylebox(key) as StyleBoxFlat
  if style:style.border_color=TEAL if enabled else GOLD
