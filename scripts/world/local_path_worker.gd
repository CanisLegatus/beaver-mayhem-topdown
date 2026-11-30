extends RefCounted

const Grid=preload("res://scripts/world/local_grid.gd")
# The owner submits at most one job to this lane at a time.
var raster:AStarGrid2D
var revision=-1

func run(version:int,keys:Array,rects:Array,source:Vector2i,destinations:Array,targets:Array)->Array:
 if revision!=version:
  raster=Grid.build(keys,rects)
  revision=version
 var paths=[]
 for i in range(targets.size()):
  var destination:Vector2i=destinations[i]
  var path=PackedVector2Array() if destination.x==-999 else Grid.search(raster,source,destination,targets[i])
  paths.append(path)
 return paths
