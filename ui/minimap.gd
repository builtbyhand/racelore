class_name TrackMinimap
extends Control

var _road_pts: PackedVector2Array = PackedVector2Array()
var _bounds_min: Vector2 = Vector2(-360.0, -360.0)
var _bounds_size: Vector2 = Vector2(720.0, 720.0)
var _racers: Array[RacerState] = []


func _ready() -> void:
	custom_minimum_size = Vector2(132.0, 132.0)
	size = Vector2(132.0, 132.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(road_samples: Array[Transform3D], racers: Array[RacerState]) -> void:
	_racers = racers
	_road_pts.clear()
	if road_samples.is_empty():
		return
	var min_p := Vector2(1e9, 1e9)
	var max_p := Vector2(-1e9, -1e9)
	var stride: int = maxi(1, road_samples.size() / 96)
	for i: int in range(0, road_samples.size(), stride):
		var o: Vector3 = road_samples[i].origin
		var p := Vector2(o.x, o.z)
		_road_pts.append(p)
		min_p.x = minf(min_p.x, p.x)
		min_p.y = minf(min_p.y, p.y)
		max_p.x = maxf(max_p.x, p.x)
		max_p.y = maxf(max_p.y, p.y)
	var pad := Vector2(36.0, 36.0)
	_bounds_min = min_p - pad
	_bounds_size = (max_p - min_p) + pad * 2.0
	_bounds_size.x = maxf(_bounds_size.x, 1.0)
	_bounds_size.y = maxf(_bounds_size.y, 1.0)
	queue_redraw()


func _process(_delta: float) -> void:
	if visible and not _racers.is_empty():
		queue_redraw()


func _to_map(world_xz: Vector2) -> Vector2:
	var pad: float = 10.0
	var inner: float = minf(size.x, size.y) - pad * 2.0
	var nx: float = (world_xz.x - _bounds_min.x) / _bounds_size.x
	var ny: float = (world_xz.y - _bounds_min.y) / _bounds_size.y
	return Vector2(pad + nx * inner, pad + ny * inner)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.09, 0.14, 0.62), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.85, 0.95, 0.45), false, 2.0)
	if _road_pts.size() < 2:
		return
	var mapped := PackedVector2Array()
	mapped.resize(_road_pts.size() + 1)
	for i: int in _road_pts.size():
		mapped[i] = _to_map(_road_pts[i])
	mapped[_road_pts.size()] = mapped[0]
	draw_polyline(mapped, Color(0.75, 0.80, 0.88, 0.85), 4.0, true)

	for r: RacerState in _racers:
		if r.car == null or not is_instance_valid(r.car):
			continue
		var p: Vector2 = _to_map(Vector2(r.car.global_position.x, r.car.global_position.z))
		if r.is_player:
			draw_circle(p, 5.5, Color(1.0, 0.90, 0.20))
			draw_arc(p, 5.5, 0.0, TAU, 16, Color.BLACK, 1.5)
		else:
			draw_circle(p, 3.5, Color(0.35, 0.82, 1.0))
