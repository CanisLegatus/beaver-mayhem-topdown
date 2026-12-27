extends "res://scripts/atmosphere/renderer.gd"
## Guard watch adapter: weather types and shift timing stay scene-local.
const Watch=preload("res://scripts/jobs/guard_night.gd")
func update_sky(seconds:float)->Vector3:
 return update_reference(seconds/Watch.DURATION,seconds)
func apply_cloud_cover(value:float,flash:float=0.,mode:float=1.,seed_value:float=0.)->void:
 apply_atmosphere(value,flash,mode,seed_value)
