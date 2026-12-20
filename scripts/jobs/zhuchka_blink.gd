extends RefCounted
# Seconds, chosen for animation; not claimed as population measurements.
const CLOSE:=.082
const TOUCH:=.016
const OPEN:=.156
static func envelope(t:float)->float:
 if t<=0.:return 0.
 if t<CLOSE:
  var p:=t/CLOSE
  return p*p*(3.-2.*p)
 if t<CLOSE+TOUCH:return 1.
 var p:=clampf((t-CLOSE-TOUCH)/OPEN,0.,1.)
 return 1.-p*p*(2.15-1.15*p)
static func apply(skin:MeshInstance3D, closure:float)->void:
 var s:=clampf(closure,0.,1.)
 var k:=clampf(s/.48,0.,1.)
 var j:=clampf((s-.48)/.52,0.,1.)
 skin.set_blend_shape_value(skin.find_blend_shape_by_name("QuietOrbit"),1.-k)
 skin.set_blend_shape_value(skin.find_blend_shape_by_name("LidMid"),k-j)
 skin.set_blend_shape_value(skin.find_blend_shape_by_name("LidClosed"),j)
