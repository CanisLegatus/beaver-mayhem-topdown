extends RefCounted

const PATH="user://graphics.cfg"
const RESOLUTIONS=["native","720p","540p"]
const RESOLUTION_LABELS=["Native","720p","540p"]
const CAMERA_LABELS=["Current","Closer","Closest"]
const CAMERA_ZOOMS=[preload("res://scripts/balance.gd").CAMERA_ZOOM,.9,.95]

var settings_path=PATH
var resolution="native"
var camera_index=0
var street_headlights_low:=false

func load_settings():
 street_headlights_low=false
 var config=ConfigFile.new()
 if config.load(settings_path)!=OK:return
 var saved_resolution=config.get_value("graphics","resolution","native")
 if saved_resolution is String and saved_resolution in RESOLUTIONS:resolution=saved_resolution
 var saved_headlights=config.get_value("graphics","street_headlights_low",false)
 if saved_headlights is bool:street_headlights_low=saved_headlights
 var saved_camera=config.get_value("graphics","camera",0)
 if saved_camera is int and saved_camera>=0 and saved_camera<CAMERA_ZOOMS.size():camera_index=saved_camera

func save_settings()->Error:
 var config=ConfigFile.new()
 config.set_value("graphics","resolution",resolution)
 config.set_value("graphics","camera",camera_index)
 config.set_value("graphics","street_headlights_low",street_headlights_low)
 return config.save(settings_path)

func render_size(surface:Vector2i)->Vector2i:
 if resolution=="native":return surface
 var short_edge=mini(surface.x,surface.y)
 var limit=720 if resolution=="720p" else 540
 if short_edge<=limit:return surface
 return Vector2i((Vector2(surface)*float(limit)/short_edge).round())
