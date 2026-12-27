extends Node3D
const Approach=preload("res://scripts/jobs/port_hub/approach.gd")
const Hub=preload("res://scripts/jobs/port_hub/lab.gd")
var outdoor:Node3D
func _ready()->void:
 outdoor=Approach.new();add_child(outdoor);outdoor.entry_requested.connect(_enter)
func _enter()->void:
 outdoor.queue_free()
 var interior=Hub.new();add_child(interior)
 interior.begin(null,interior);interior.closed.connect(func():get_tree().quit())
