extends RefCounted
# The playable 16x16 world stays intact. 25 complete 3x3 provinces, outer fringe wilderness.
static func province(cell:Vector2i)->String:
 if cell.x<0 or cell.y<0 or cell.x>=15 or cell.y>=15:return "frontier"
 return "zone-%d-%d"%[cell.x/3,cell.y/3]
static func reserve_bases(model):
 model.bases.clear()
 for y in range(5):
  for x in range(5):
   var cell=Vector2i(x*3+1,y*3+1);var data=model.chunks[cell];var base=Vector2(cell)*800
   var chosen=Rect2(base+Vector2(310,690),Vector2(180,90));var placed=false
   for py in [440,735,285,165,585,60]:
    for px in [400,200,600]:
     var r=Rect2(base+Vector2(px-90,py-45),Vector2(180,90));var clear=true
     for building in data.buildings:
      if building.rect.grow(12).intersects(r.grow(10)):clear=false
     for person in model.investigation.people.values():
      if r.grow(40).has_point(person.position):clear=false
     for paper in model.investigation.clues.values():
      if r.grow(35).has_point(paper.position):clear=false
     if clear:chosen=r;placed=true;break
    if placed:break
   # Reserve only scenery; persistent homes, papers and people are never overwritten.
   data.props=data.props.filter(func(p):return not chosen.grow(35).has_point(p.position))
   var fort_site=Vector2.INF
   for py in [450,735,285,165,585]:
    for px in [200,400,650]:
     var point=base+Vector2(px,py);var area=Rect2(point-Vector2(85,40),Vector2(170,80));var clear=not area.intersects(chosen.grow(20))
     for building in data.buildings:
      if area.intersects(building.rect.grow(18)):clear=false
     for paper in model.investigation.clues.values():
      if area.grow(30).has_point(paper.position):clear=false
     if clear:fort_site=point;break
    if fort_site.is_finite():break
   if fort_site.is_finite():data.props=data.props.filter(func(p):return not Rect2(fort_site-Vector2(110,65),Vector2(220,130)).has_point(p.position))
   var id=province(cell)
   model.bases[id]={"id":id,"cell":cell,"rect":chosen,"terminal":chosen.get_center()+Vector2(0,-15),"entrance":chosen.get_center()+Vector2(0,70),"fort_site":fort_site}
static func territories(model)->Dictionary:
 var result={}
 for y in range(5):
  for x in range(5):
   var id="zone-%d-%d"%[x,y];var b=model.bases[id];var owner="beaver" if y>=3 else "redneck" if x<2 else "spacex"
   var cells=[]
   for cy in range(y*3,y*3+3):
    for cx in range(x*3,x*3+3):cells.append(Vector2i(cx,cy))
   result[id]={"id":id,"cell":b.cell,"cells":cells,"district":model.investigation.district(b.cell),"zone":Vector2i(x,y),"bounds":Rect2(Vector2(x,y)*2400,Vector2(2400,2400)),"base":b.duplicate(true),"base_hp":400.0,"owner":owner,"status":"Secure","garrison":9,"militia":[],"buildings":{},"queue":[],"history":[],"resources":3+posmod(model.cell_seed(b.cell),4),"supplied":true,"capture":0.0,"claimant":"","control":b.entrance,"site":b.fort_site,"buildable":b.fort_site.is_finite(),"stock":40.0,"sabotaged_until":0.0}
 result.frontier={"id":"frontier","cell":Vector2i(15,15),"cells":[],"district":"Border wilderness","zone":Vector2i(-1,-1),"bounds":Rect2(),"base":{},"base_hp":0.0,"owner":"neutral","status":"Frontier","garrison":0,"militia":[],"buildings":{},"queue":[],"history":[],"resources":0,"supplied":false,"capture":0.0,"claimant":"","control":Vector2(12400,12400),"site":Vector2(12400,12400),"buildable":false,"stock":0.0,"sabotaged_until":0.0}
 return result
