extends RefCounted
# The playable 16x16 world stays intact. 25 complete 3x3 provinces, outer fringe wilderness.
static func province(cell:Vector2i,offset=0,count=5)->String:
 cell-=Vector2i.ONE*offset
 if cell.x<0 or cell.y<0 or cell.x>=count*3 or cell.y>=count*3:return "frontier"
 return "zone-%d-%d"%[cell.x/3,cell.y/3]
static func reserve_bases(model):
 model.bases.clear()
 for y in range(model.province_count):
  for x in range(model.province_count):
   var cell=Vector2i(x*3+1,y*3+1)+Vector2i.ONE*model.province_offset;var data=model.chunks[cell];var base=Vector2(cell)*800
   # Generation reserves the lower half of every HQ chunk before investigation homes.
   var chosen=Rect2(base+Vector2(105,530),Vector2(180,90))
   var parking=Rect2(base+Vector2(490,515),Vector2(290,270))
   var driveway=Rect2(base+Vector2(590,440),Vector2(160,345))
   var fort_site=base+Vector2(180,730)
   var slots=[]
   for column in range(3):slots.append(base+Vector2(535+column*88,690))
   data.props=data.props.filter(func(p):return not chosen.grow(35).has_point(p.position) and not parking.grow(30).has_point(p.position) and not driveway.has_point(p.position) and not Rect2(fort_site-Vector2(110,65),Vector2(220,130)).has_point(p.position))
   var id=model.province(cell)
   model.bases[id]={"id":id,"cell":cell,"rect":chosen,"terminal":chosen.get_center()+Vector2(0,-15),"entrance":chosen.get_center()+Vector2(0,70),"fort_site":fort_site,"parking":parking,"slots":slots,"driveway":driveway,"road_entry":base+Vector2(650,440)}
static func territories(model)->Dictionary:
 var result={}
 for y in range(model.province_count):
  for x in range(model.province_count):
   var id="zone-%d-%d"%[x,y];var b=model.bases[id];var owner=model.owners[id]
   var cells=[]
   for cy in range(y*3,y*3+3):
    for cx in range(x*3,x*3+3):cells.append(Vector2i(cx,cy)+Vector2i.ONE*model.province_offset)
   result[id]={"id":id,"cell":b.cell,"cells":cells,"district":model.investigation.district(b.cell),"zone":Vector2i(x,y),"bounds":Rect2(Vector2(x,y)*2400+Vector2.ONE*model.province_offset*800,Vector2(2400,2400)),"base":b.duplicate(true),"base_hp":400.0,"owner":owner,"status":"Secure","garrison":9,"militia":[],"buildings":{},"queue":[],"history":[],"resources":3+posmod(model.cell_seed(b.cell),4),"supplied":true,"capture":0.0,"claimant":"","control":b.entrance,"site":b.fort_site,"buildable":b.fort_site.is_finite(),"stock":40.0,"sabotaged_until":0.0}
 result.frontier={"id":"frontier","cell":Vector2i.ONE*(model.chunk_count-1),"cells":[],"district":"Border wilderness","zone":Vector2i(-1,-1),"bounds":Rect2(),"base":{},"base_hp":0.0,"owner":"neutral","status":"Frontier","garrison":0,"militia":[],"buildings":{},"queue":[],"history":[],"resources":0,"supplied":false,"capture":0.0,"claimant":"","control":Vector2.ONE*(model.world_size()-400),"site":Vector2.ONE*(model.world_size()-400),"buildable":false,"stock":0.0,"sabotaged_until":0.0}
 return result
