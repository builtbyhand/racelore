extends SceneTree

const TOTAL_SIZE: int = 512
const SPACING: float = 2.8
const ORIGIN_XZ: float = -float(TOTAL_SIZE) * 0.5 * SPACING

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var tracks: Array[Dictionary] = [
		{"id": "meadow", "scene": "res://tracks/meadow_loop/meadow_loop.tscn", "scaled_y": false},
		{"id": "frostbite", "scene": "res://tracks/frostbite_pass/frostbite_pass.tscn", "scaled_y": true},
		{"id": "ember", "scene": "res://tracks/ember_docks/ember_docks.tscn", "scaled_y": true},
	]
	for info: Dictionary in tracks:
		var tid: String = str(info["id"])
		var packed: PackedScene = load(str(info["scene"])) as PackedScene
		var track: Node3D = packed.instantiate() as Node3D
		track.set_meta("no_race", true)
		root.add_child(track)
		await process_frame

		var col := track.get_node_or_null("BakedTerrain/TerrainCollision/CollisionShape3D") as CollisionShape3D
		var hm := col.shape as HeightMapShape3D if col != null else null
		if hm == null or hm.map_data.size() != TOTAL_SIZE * TOTAL_SIZE:
			push_error("Missing HeightMapShape3D on %s" % tid)
			quit(1)
			return

		var y_mul: float = SPACING if bool(info["scaled_y"]) else 1.0
		var raw_h := PackedFloat32Array()
		raw_h.resize(TOTAL_SIZE * TOTAL_SIZE)
		for i: int in TOTAL_SIZE * TOTAL_SIZE:
			raw_h[i] = hm.map_data[i] * y_mul

		var road_pts: Array[Vector3] = []
		var road_samples: Array = track.get("road_samples") as Array
		var road_is_gap: Array = track.get("road_is_gap") as Array
		if road_samples != null:
			for i: int in range(0, road_samples.size(), 2):
				if road_is_gap != null and i < road_is_gap.size() and bool(road_is_gap[i]):
					continue
				road_pts.append((road_samples[i] as Transform3D).origin)
		var sc_samples: Array = track.get("shortcut_samples") as Array
		if sc_samples != null:
			for xf: Transform3D in sc_samples:
				road_pts.append(xf.origin)

		var road_dist := PackedFloat32Array()
		road_dist.resize(TOTAL_SIZE * TOTAL_SIZE)
		for gz: int in TOTAL_SIZE:
			var wz: float = ORIGIN_XZ + float(gz) * SPACING
			for gx: int in TOTAL_SIZE:
				var wx: float = ORIGIN_XZ + float(gx) * SPACING
				var best_d2: float = 1e9
				for rp: Vector3 in road_pts:
					var dx: float = wx - rp.x
					var dz: float = wz - rp.z
					var d2: float = dx * dx + dz * dz
					if d2 < best_d2:
						best_d2 = d2
				road_dist[gz * TOTAL_SIZE + gx] = sqrt(best_d2)

		var f := FileAccess.open("/tmp/terrain_base_%s.bin" % tid, FileAccess.WRITE)
		f.store_buffer(raw_h.to_byte_array())
		f.store_buffer(road_dist.to_byte_array())
		f.close()
		print("Exported /tmp/terrain_base_%s.bin (%d cells)" % [tid, TOTAL_SIZE * TOTAL_SIZE])
		track.free()
		await process_frame

	quit(0)
