extends SceneTree


func _initialize() -> void:
	var tmp_root := Node3D.new()
	root.add_child(tmp_root)

	var road_path := Path3D.new()
	tmp_root.add_child(road_path)

	var road := MeadowLoopRoad.new()
	road.build(tmp_root, road_path)
	var river := MeadowLoopRiver.new()
	river.build_samples()

	var tb := MeadowLoopTerrain.new()
	var err: Error = tb.bake_to_scene(road, river, MeadowLoop.VILLAGE_SPOTS, MeadowLoopTerrain.BAKED_TERRAIN_PATH)
	print("BAKE_MEADOW_TERRAIN: err=%d path=%s" % [err, MeadowLoopTerrain.BAKED_TERRAIN_PATH])
	quit(0 if err == OK else 1)
