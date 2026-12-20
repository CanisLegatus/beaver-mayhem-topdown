extends RefCounted
## A U-shaped, covered paid concourse behind each pair of platforms. The
## opaque elbows hide the hall being streamed, not a teleport or a menu.
const STEP:=60.
const MID:=STEP*.5
const X:=20.
const Z:=10.
const Y:=-6.40
const R:=1.13
const MOUTH:=16.18
const SHELL_HALF:=1.47
var links:Array[Dictionary]=[]

static func accepts(p:Vector2)->bool:
 var x:=absf(p.x)
 return (absf(x-X)<=R and p.y>=Z-R and p.y<MOUTH) or (x>=X-R and x<=MID+.5 and absf(p.y-Z)<=R)

static func crossing(p:Vector2)->int:
 return signi(int(p.x)) if absf(p.x)>MID and absf(p.y-Z)<=R else 0

func install(g)->void:
 for side in [-1.,1.]:
  var kit:=Node3D.new()
  kit.name="TransferWest" if side<0. else "TransferEast"
  g.platform.add_child(kit)
  var shutter:=Node3D.new()
  g.platform.add_child(shutter)
  g._piece(shutter,Vector3(X*side,Y+1.83,16.0),Vector3(2.96,3.66,.23),"315054")
  # Both arms and the cross corridor meet without coplanar overlap.
  var elbow:=Z+SHELL_HALF
  var arm_length:=MOUTH-elbow
  var arm_centre:=(elbow+MOUTH)*.5
  for local_x:float in [X,STEP-X]:
   var sign_x:=1. if local_x==X else -1.
   var xc:float=local_x*side
   g._piece(kit,Vector3(xc,Y-.12,arm_centre),Vector3(SHELL_HALF*2.,.24,arm_length),"526769")
   g._piece(kit,Vector3(xc,Y+3.18,arm_centre),Vector3(SHELL_HALF*2.,.22,arm_length),"2e4349")
   var outer_reach:=MOUTH-(Z-SHELL_HALF)
   g._piece(kit,Vector3(xc-sign_x*side*1.39,Y+1.55,MOUTH-outer_reach*.5),Vector3(.16,3.10,outer_reach),"41616a")
   g._piece(kit,Vector3(xc+sign_x*side*1.39,Y+1.55,arm_centre),Vector3(.16,3.10,arm_length),"41616a")
   g._piece(kit,Vector3(xc,Y+3.,arm_centre),Vector3(.28,.10,arm_length-.60),"ffddb6",3)
   g._piece(kit,Vector3(xc,Y+.014,arm_centre),Vector3(.11,.02,arm_length),"efc16f",3)
  var cross_span:=(STEP-2.*X)+2.*SHELL_HALF
  var inside_span:=(STEP-2.*X)-2.*SHELL_HALF
  g._piece(kit,Vector3(MID*side,Y-.12,Z),Vector3(cross_span,.24,SHELL_HALF*2.),"526769")
  g._piece(kit,Vector3(MID*side,Y+3.18,Z),Vector3(cross_span,.22,SHELL_HALF*2.),"2e4349")
  g._piece(kit,Vector3(MID*side,Y+1.55,Z-1.39),Vector3(cross_span-.32,3.10,.16),"466675")
  g._piece(kit,Vector3(MID*side,Y+1.55,Z+1.39),Vector3(inside_span,3.10,.16),"466675")
  g._piece(kit,Vector3(MID*side,Y+.014,Z),Vector3(20.,.02,.11),"efc16f",3)
  for i in range(-10,11,2):
   var x:float=(MID+float(i))*side
   g._piece(kit,Vector3(x,Y+3.,Z),Vector3(.19,.10,2.53),"d5fffc",3)
   g._piece(kit,Vector3(x,Y+1.55,Z-1.24),Vector3(.09,3.10,.095),"243e49")
  g._piece(kit,Vector3(side*X,Y+2.81,16.64),Vector3(4.55,.68,.20),"162e3a")
  var portal:Label3D=g._label(kit,Vector3(side*X,Y+2.83,16.78),0.,.0037)
  var guide:Label3D=g._label(kit,Vector3(side*X,Y+1.88,Z-1.13),0.,.0033)
  var route:Label3D=g._label(kit,Vector3(side*X,Y+2.8,21.6),-side*PI*.5,.0032)
  g._batch(kit,g.shell_finish)
  g._batch(shutter,g.shell_finish)
  links.append({"node":kit,"shutter":shutter,"portal":portal,"guide":guide,"route":route})
 update(g.s.services_plan)

func update(plan)->void:
 for i in links.size():
  var link:=links[i]
  var title:String=plan.adjacent(-1 if i==0 else 1)
  link.node.visible=not title.is_empty()
  link.shutter.visible=title.is_empty()
  if title.is_empty():continue
  link.portal.text=("А" if i==1 else "Б")+" · ПЕРЕСАДКА · "+title
  link.route.text=link.portal.text
  link.guide.text="← "+title if i==0 else title+" →"
