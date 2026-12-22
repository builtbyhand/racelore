extends SceneTree

const TRACKS: Array[Array] = [
	["Meadow Loop", "res://tracks/meadow_loop/meadow_loop.tscn"],
	["Frostbite Pass", "res://tracks/frostbite_pass/frostbite_pass.tscn"],
	["Ember Docks", "res://tracks/ember_docks/ember_docks.tscn"],
]


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	call_deferred("_run")


func _run() -> void:
	for entry: Array in TRACKS:
		var tname: String = str(entry[0])
		var scene: PackedScene = load(str(entry[1])) as PackedScene
		var inst: Node = scene.instantiate()
		root.add_child(inst)
		for _i: int in 12:
			await process_frame
		print("=== PROFILE: %s ===" % tname)
		for p_name: String in ["Low", "Medium", "High", "Ultra"]:
			QualityManager.apply_preset(inst, p_name)
			for _f: int in 25:
				await process_frame
			var t0: int = Time.get_ticks_usec()
			for _f: int in 30:
				await process_frame
			var elapsed: float = float(Time.get_ticks_usec() - t0) / 1_000_000.0
			var fps: float = 30.0 / maxf(elapsed, 0.001)
			var dc: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			var tris: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			var vram_mb: float = float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / (1024.0 * 1024.0)
			print("  %-6s | FPS=%3.0f | draws=%4d | tris=%7d | tex=%.1f MB" % [p_name, fps, dc, tris, vram_mb])
		inst.queue_free()
		for _f: int in 4:
			await process_frame
	quit()
