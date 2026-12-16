extends SceneTree

func _init() -> void:
    for asset in ["kiosk.glb", "opt.glb", "hinge.glb", "pine.glb", "room.glb", "room.tscn", "hull.tscn"]:
        var scene := load("res://" + asset) as PackedScene
        if scene == null:
            quit(1)
            return
        var root := scene.instantiate()
        var kind := "CollisionShape3D" if asset.ends_with(".tscn") else "MeshInstance3D"
        var ok := not root.find_children("*", kind, true, false).is_empty() or root.is_class(kind)
        if asset == "hinge.glb":
            var players := root.find_children("*", "AnimationPlayer", true, false)
            ok = ok and not players.is_empty() and players[0].has_animation("swing")
        root.free()
        if not ok:
            push_error("No expected nodes in " + asset)
            quit(1)
            return
    for asset in ["output.svg", "sprite.png"]:
        var tex := load("res://" + asset) as Texture2D
        if tex == null or tex.get_width() <= 0 or tex.get_height() <= 0:
            quit(1)
            return
    print("BEAVER_IMPORT_OK")
    quit(0)
