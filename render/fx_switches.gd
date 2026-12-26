extends Node

const FX_COUNT: int = 12

var _enabled: Array[bool] = []


func _init() -> void:
	_reset(true)
	_apply_from_args_or_env()


func on(n: int) -> bool:
	if n < 1 or n > FX_COUNT:
		return false
	return _enabled[n - 1]


func set_enabled(n: int, value: bool) -> void:
	if n < 1 or n > FX_COUNT:
		return
	_enabled[n - 1] = value


func set_all(value: bool) -> void:
	_reset(value)


func get_all() -> Array[bool]:
	return _enabled.duplicate()


func _reset(value: bool) -> void:
	_enabled.resize(FX_COUNT)
	for i: int in range(FX_COUNT):
		_enabled[i] = value


func _apply_from_args_or_env() -> void:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	for arg: String in user_args:
		if arg.begins_with("--fx="):
			_parse_spec(arg.trim_prefix("--fx="))
			return
	if OS.has_environment("RACELORE_FX"):
		_parse_spec(OS.get_environment("RACELORE_FX"))


func _parse_spec(spec: String) -> void:
	_reset(false)
	var trimmed: String = spec.strip_edges()
	if trimmed.is_empty():
		return
	for tok: String in trimmed.split(",", false):
		var s: String = tok.strip_edges()
		if s.is_valid_int():
			var n: int = s.to_int()
			if n >= 1 and n <= FX_COUNT:
				_enabled[n - 1] = true
