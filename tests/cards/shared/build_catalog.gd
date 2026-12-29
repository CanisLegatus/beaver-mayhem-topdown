extends SceneTree
const R=preload("res://scripts/cards/shared/registry.gd")
func _initialize()->void:
 var f:=FileAccess.open("res://assets/cards/catalog.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(R.scan_descriptors(),"  "));f.close();quit()
