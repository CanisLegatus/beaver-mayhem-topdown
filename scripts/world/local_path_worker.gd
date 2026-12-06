extends RefCounted

const Grid=preload("res://scripts/world/local_grid.gd")
# The owner submits at most one job to this lane at a time.
var raster:AStarGrid2D
var revision=-1
var buckets={}

func run(version:int,next_buckets:Dictionary,source:Vector2i,destinations:Array,targets:Array)->Array:
 if revision!=version:
  raster=Grid.update_raster(raster,buckets,next_buckets).grid
  buckets=next_buckets
  revision=version
 var paths=[]
 for i in range(targets.size()):
  var destination:Vector2i=destinations[i]
  var path=PackedVector2Array() if destination.x==-999 else Grid.search(raster,source,destination,targets[i])
  paths.append(path)
 return paths
