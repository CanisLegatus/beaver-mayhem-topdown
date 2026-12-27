extends "res://scripts/atmosphere/renderer.gd"
## Guard watch adapter: weather types and shift timing stay scene-local.
const Watch=preload("res://scripts/jobs/guard_night.gd")
# Keep the atlas dimensions, shader steps and full sweep cadence. Divide
# each runtime update in two so looking around does not contend with one
# quarter-atlas of raymarching arriving on a single render frame.
func setup(low_quality:=false)->void:
 cache_columns=8
 cache_refresh=.085
 super.setup(low_quality)

func update_sky(seconds:float)->Vector3:
 return update_reference(seconds/Watch.DURATION,seconds)
func apply_cloud_cover(value:float,flash:float=0.,mode:float=1.,seed_value:float=0.)->void:
 apply_atmosphere(value,flash,mode,seed_value)
