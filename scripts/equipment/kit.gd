extends RefCounted
## Appearance is a stable family identity; this independent record stores only equipped items.
# The original launcher is a separate primary, not a fifth quick relic.
const CLASSIC_ID="classic_log"
const CLASSIC_NAME="Поленомёт"
const CLASSIC_TEXTURE=preload("res://assets/ui/launcher.png")
const CLASSIC_REGION=Rect2(0,49,247,163)
const CLASSIC_SCALE=.33
const CLASSIC_GRIP=Vector2(87,123)
const COATS=["Трактовый жилет","Рубаха лесоруба","Орбитальная куртка"]
const HATS=["Без шапки","Кепка обходчика","Шапка с лампой","Шлем пилота"]
const ITEMS=["Дуплобой","Перигей","Гудок второй смены","Плотинохлёст","Сменщик","Белая дуга","Поминальный хор","Чёрная вдова","Банка №13","Последняя кочегарка"]
const ATLAS=preload("res://assets/equipment/modular.png")
const PARTS=preload("res://scripts/equipment/regions.gd").PARTS
const SHELL=["coat0","coat1","coat2"]
const COVER=["","cap","hardhat","pilot"]
const HELD=["stump","perigee","horn","willow","shift","arc","choir","widow","can13","furnace"]
const EXTRA=preload("res://assets/equipment/relics.png")
const EXTRA_PARTS=preload("res://scripts/equipment/relic_regions.gd").PARTS
const STRIDE=["","_walkL","_walkR"]
static var HEAD:=PackedVector2Array([Vector2(0,0),Vector2(256,0),Vector2(256,117),Vector2(180,137),Vector2(161,143),Vector2(146,153),Vector2(127,157),Vector2(111,153),Vector2(96,146),Vector2(77,139),Vector2(54,128),Vector2(0,118)])
static var QUAD:=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
var combat:=false
var classic_selected:=true
var coat:=0
var hat:=0
var item:=0
var quick:Array[int]=[-1,0,1,2]
var active_slot:=0
var revision:=0

func uses_classic()->bool:return combat and classic_selected
func held_id()->String:return (CLASSIC_ID if classic_selected else str(HELD[item])) if combat else ""
func held_name()->String:return CLASSIC_NAME if classic_selected else ITEMS[item]
func select_classic()->void:
 classic_selected=true
 if quick.has(-1):active_slot=quick.find(-1)
 else:quick[active_slot]=-1
 revision+=1

func snapshot()->Dictionary:return {"coat":coat,"hat":hat,"item":item,"combat":combat,"classic_selected":classic_selected,"quick":quick.duplicate(),"active_slot":active_slot}
func restore(data:Variant)->void:
 var d:Dictionary=data if data is Dictionary else {}
 coat=_index(d.get("coat",0));hat=_index(d.get("hat",0),HATS.size());item=_index(d.get("item",0),ITEMS.size())
 quick.assign([-1,0,1,2])
 var saved:Variant=d.get("quick",[])
 if saved is Array and saved.size()==4:
  var valid:Array[int]=[]
  for v:Variant in saved:
   if v is not int or v<-1 or v>=ITEMS.size() or v in valid:break
   valid.append(v)
  if valid.size()==4:quick.assign(valid)
 combat=d.get("combat",false)==true
 classic_selected=d.get("classic_selected",true)!=false
 # Legacy loadouts did not store the standard launcher as a quick item.
 # Recover their configured relic without displacing the classic default.
 if not d.has("classic_selected") and not quick.has(item):
  var legacy_slot:=_index(d.get("active_slot",3),4)
  if quick[legacy_slot]==-1:legacy_slot=3
  quick[legacy_slot]=item
 active_slot=quick.find(-1 if classic_selected else item)
 if active_slot<0:
  active_slot=_index(d.get("active_slot",0),4);quick[active_slot]=-1 if classic_selected else item
 revision+=1
func _index(v:Variant,n:=3)->int:return clampi(v,0,n-1) if v is int else 0
func cycle(slot:String)->void:
 match slot:
  "coat":coat=(coat+1)%COATS.size()
  "hat":hat=(hat+1)%HATS.size()
  "item":
   var next_item:=(item+1)%ITEMS.size()
   var occupied:=quick.find(next_item)
   if occupied>=0:quick[occupied]=quick[active_slot]
   quick[active_slot]=next_item;item=next_item;classic_selected=false
 revision+=1

func select_quick(i:int)->void:
 if i<0 or i>=quick.size():return
 active_slot=i;classic_selected=quick[i]==-1
 if not classic_selected:item=quick[i]
 revision+=1

func _item_region(index:int)->Array:
 var id:String=HELD[index]
 return PARTS[id] if PARTS.has(id) else EXTRA_PARTS[id]
func _item_texture(index:int)->Texture2D:return ATLAS if PARTS.has(HELD[index]) else EXTRA

# Shared renderer for the physical actor and indoor immediate-mode canvases.
# Coordinates use a 256px source frame. No composed-sprite textures are created.
func paint(canvas:CanvasItem,rect:Rect2,identity:Texture2D,relative_aim:float,phase:float,tint:=Color.WHITE,step:=0,classic:=false)->void:
 if not identity:return
 var s:=rect.size/256.0
 var dy:=sin(phase)*1.25
 var head_rect:=Rect2(rect.position+Vector2(0,dy)*s,rect.size)
 var suffix:String=STRIDE[clampi(step,0,2)]
 _part(canvas,SHELL[coat]+("_combat" if combat else "")+suffix,rect,tint)
 var rear:=absf(wrapf(relative_aim,-PI,PI))>PI*.53
 if combat and rear:_held(canvas,rect,relative_aim,dy,tint)
 if classic:
  _part(canvas,"classic_head",head_rect,tint)
 else:
  var points:=PackedVector2Array()
  var uvs:=PackedVector2Array()
  for pt in HEAD:
   points.append(head_rect.position+pt*s)
   uvs.append(pt/256.)
  canvas.draw_polygon(points,PackedColorArray([tint]),uvs,identity)
 _part(canvas,"collar%d"%coat,rect,tint)
 if hat:_part(canvas,COVER[hat],head_rect,tint)
 if combat and not rear:_held(canvas,rect,relative_aim,dy,tint)
 _part(canvas,("grip" if combat else "paws")+suffix,rect,tint)
func _part(canvas:CanvasItem,key:String,rect:Rect2,tint:Color)->void:
 var part:Array=PARTS[key]
 var region:=Rect2(part[0]);var scale:=rect.size/256.
 canvas.draw_texture_rect_region(ATLAS,Rect2(rect.position+Vector2(part[1])*scale,region.size*scale),region,tint)
func icon(canvas:CanvasItem,rect:Rect2,index:int)->void:
 var region:=CLASSIC_REGION if index<0 else Rect2(_item_region(index)[0])
 var k:=minf(rect.size.x/region.size.x,rect.size.y/region.size.y)
 var size:=region.size*k
 canvas.draw_texture_rect_region(CLASSIC_TEXTURE if index<0 else _item_texture(index),Rect2(rect.get_center()-size*.5,size),region)
func _held(canvas:CanvasItem,rect:Rect2,angle:float,dy:float,tint:Color)->void:
 var corners:=PackedVector2Array()
 var uvs:=PackedVector2Array()
 var grip:=Vector2(128,164)+Vector2(0,dy*.4)
 var item_texture:Texture2D=CLASSIC_TEXTURE if classic_selected else _item_texture(item)
 var region:Rect2=CLASSIC_REGION if classic_selected else Rect2(_item_region(item)[0])
 var local_scale:=CLASSIC_SCALE if classic_selected else 1.0
 var from_grip:Vector2=-CLASSIC_GRIP*local_scale if classic_selected else Vector2(_item_region(item)[1])-Vector2(128,164)
 # The costume relic plates face down; the old launcher illustration faces right.
 var art_angle:=angle+(PI*.5 if classic_selected else 0.0)
 for uv in QUAD:
  corners.append(rect.position+(grip+(from_grip+uv*region.size*local_scale).rotated(art_angle))*(rect.size/256.))
  uvs.append((region.position+uv*region.size)/item_texture.get_size())
 canvas.draw_polygon(corners,PackedColorArray([tint]),uvs,item_texture)

func assign_quick(slot:int,index:int)->bool:
 if slot<0 or slot>=quick.size() or index< -1 or index>=ITEMS.size():return false
 var occupied:=quick.find(index)
 if occupied>=0:quick[occupied]=quick[slot]
 quick[slot]=index
 select_quick(active_slot)
 return true
