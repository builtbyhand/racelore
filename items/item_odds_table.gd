class_name ItemOddsTable
extends RefCounted

const ITEM_NONE: String = ""
const ITEM_ROCKET: String = "rocket"
const ITEM_SHIELD: String = "shield"
const ITEM_BOOST_CAN: String = "boost_can"
const ITEM_TRAP: String = "trap"


static func roll_item(position_1_based: int, total_racers: int = 8, rng: RandomNumberGenerator = null) -> String:
	var norm: float = 0.0
	if total_racers > 1:
		norm = clampf(float(position_1_based - 1) / float(total_racers - 1), 0.0, 1.0)
	var weights: Dictionary = get_weights_for_rank(norm)
	var total_w: float = 0.0
	for k: String in weights:
		total_w += float(weights[k])
	var r: float = (rng.randf() if rng != null else randf()) * total_w
	var acc: float = 0.0
	for k: String in [ITEM_ROCKET, ITEM_BOOST_CAN, ITEM_SHIELD, ITEM_TRAP]:
		acc += float(weights.get(k, 0.0))
		if r <= acc:
			return k
	return ITEM_BOOST_CAN


static func get_weights_for_rank(norm_rank: float) -> Dictionary:
	# norm_rank: 0.0 = 1st place, 1.0 = last place
	if norm_rank <= 0.25:
		return {
			ITEM_ROCKET: 5.0,
			ITEM_BOOST_CAN: 15.0,
			ITEM_SHIELD: 35.0,
			ITEM_TRAP: 45.0,
		}
	if norm_rank <= 0.65:
		return {
			ITEM_ROCKET: 30.0,
			ITEM_BOOST_CAN: 30.0,
			ITEM_SHIELD: 20.0,
			ITEM_TRAP: 20.0,
		}
	return {
		ITEM_ROCKET: 45.0,
		ITEM_BOOST_CAN: 40.0,
		ITEM_SHIELD: 10.0,
		ITEM_TRAP: 5.0,
	}


static func get_display_name(item_id: String) -> String:
	match item_id:
		ITEM_ROCKET:
			return "Rocket"
		ITEM_SHIELD:
			return "Shield"
		ITEM_BOOST_CAN:
			return "Boost Can"
		ITEM_TRAP:
			return "Trap"
		_:
			return "None"


static func get_item_color(item_id: String) -> Color:
	match item_id:
		ITEM_ROCKET:
			return Color(1.0, 0.35, 0.25)
		ITEM_SHIELD:
			return Color(0.25, 0.85, 1.0)
		ITEM_BOOST_CAN:
			return Color(1.0, 0.78, 0.15)
		ITEM_TRAP:
			return Color(0.95, 0.25, 0.65)
		_:
			return Color(0.7, 0.75, 0.8)
