class_name RacerState
extends RefCounted

var index: int = 0
var racer_name: String = ""
var vehicle: String = ""
var car: Car = null
var ai: AiDriver = null
var is_player: bool = false
var grid_slot: int = 0

var lap: int = 1
var next_cp: int = 0
var finished: bool = false
var finish_time: float = 0.0
var progress: float = 0.0
var position: int = 1
var road_sample_idx: int = 0


func to_hud_dict() -> Dictionary:
	var d_id: String = car.driver_profile.driver_id if (car != null and car.driver_profile != null) else "nib"
	return {
		"name": racer_name,
		"vehicle": vehicle,
		"finished": finished,
		"finish_time": finish_time,
		"driver_id": d_id,
		"is_player": is_player,
	}
