extends SceneTree

const CAR_TUNINGS: Array[String] = [
	"res://cars/buggy/buggy_tuning.tres",
	"res://cars/teapot/teapot_tuning.tres",
	"res://cars/sardine/sardine_tuning.tres",
	"res://cars/loaf/loaf_tuning.tres",
	"res://cars/comet/comet_tuning.tres",
	"res://cars/beetle/beetle_tuning.tres",
]

const TRACKS: Array[Array] = [
	["Meadow Loop", "res://tracks/meadow_loop/meadow_loop.tscn"],
	["Frostbite Pass", "res://tracks/frostbite_pass/frostbite_pass.tscn"],
	["Ember Docks", "res://tracks/ember_docks/ember_docks.tscn"],
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for t_entry: Array in TRACKS:
		var tname: String = str(t_entry[0])
		var scene: PackedScene = load(str(t_entry[1])) as PackedScene
		var tr: Node3D = scene.instantiate() as Node3D
		root.add_child(tr)
		for _i: int in 4:
			await physics_frame
		var rm: RaceManager = tr.get_node_or_null("RaceManager") as RaceManager
		rm.total_laps = 1
		rm.skip_countdown = true
		rm.restart_race()
		var racers: Array[RacerState] = rm.get_racers()
		# Assign the 6 distinct car tunings to racers 0..5
		for ci: int in CAR_TUNINGS.size():
			var tuning: CarTuning = load(CAR_TUNINGS[ci]) as CarTuning
			racers[ci].car.set_car_tuning(tuning)
			racers[ci].car.use_player_input = false
			if racers[ci].ai != null:
				racers[ci].ai.set_difficulty(1)
				racers[ci].ai.active = true
		for _f: int in 6600:
			await physics_frame
			var done6: int = 0
			for ci: int in 6:
				if racers[ci].finished:
					done6 += 1
			if done6 == 6:
				break
		print("=== BALANCE: %s ===" % tname)
		for ci: int in 6:
			var r: RacerState = racers[ci]
			print("  %-8s | finished=%s | time=%.2fs | prog=%.1fm" % [r.car.tuning.display_name, str(r.finished), r.finish_time, r.progress])
		tr.queue_free()
		for _i: int in 4:
			await physics_frame
	quit(0)
