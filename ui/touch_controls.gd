class_name TouchControls
extends Control

var target_car: Car = null

var _stick_touch_idx: int = -1
var _stick_center: Vector2 = Vector2.ZERO
var _stick_knob: Vector2 = Vector2.ZERO
var _stick_radius: float = 68.0
var _stick_steer: float = 0.0

var _drift_held: bool = false
var _drift_just: bool = false
var _brake_held: bool = false
var _gas_held: bool = false

var _left_area: Control
var _right_area: Control
var _stick_pad: Control
var _tilt_label: Label
var _btn_drift: Button
var _btn_ability: Button
var _btn_item: Button
var _btn_brake: Button
var _btn_gas: Button
var _ability_ring: Control
var _ability_ratio: float = 1.0
var _last_item_id: String = "__init__"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_controls()
	apply_layout(Vector4.ZERO)


func _build_controls() -> void:
	_left_area = Control.new()
	_left_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_left_area)

	_stick_pad = Control.new()
	_stick_pad.custom_minimum_size = Vector2(180.0, 180.0)
	_stick_pad.size = Vector2(180.0, 180.0)
	_stick_pad.mouse_filter = Control.MOUSE_FILTER_STOP
	_stick_pad.draw.connect(_draw_stick)
	_stick_pad.gui_input.connect(_on_stick_gui_input)
	_left_area.add_child(_stick_pad)

	_tilt_label = Label.new()
	_tilt_label.text = "TILT STEER"
	_tilt_label.add_theme_font_size_override("font_size", 18)
	_tilt_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	_tilt_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_tilt_label.add_theme_constant_override("outline_size", 3)
	_tilt_label.visible = false
	_left_area.add_child(_tilt_label)

	_right_area = Control.new()
	_right_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_right_area)

	_btn_drift = _make_action_btn("DRIFT", Color(0.95, 0.52, 0.14))
	_btn_drift.button_down.connect(func() -> void:
		_drift_held = true
		_drift_just = true
	)
	_btn_drift.button_up.connect(func() -> void:
		_drift_held = false
	)
	_right_area.add_child(_btn_drift)

	_btn_ability = _make_action_btn("ABILITY", Color(0.18, 0.72, 0.95))
	_btn_ability.pressed.connect(func() -> void:
		if target_car != null:
			var ab: AbilityController = target_car.get_node_or_null("AbilityController") as AbilityController
			if ab != null:
				ab.try_activate()
	)
	_right_area.add_child(_btn_ability)

	_ability_ring = Control.new()
	_ability_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ability_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_ring.draw.connect(_draw_ability_ring)
	_btn_ability.add_child(_ability_ring)

	_btn_item = _make_action_btn("ITEM", Color(0.95, 0.78, 0.18))
	_btn_item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn_item.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	_btn_item.expand_icon = true
	_btn_item.pressed.connect(func() -> void:
		if target_car != null:
			var it: ItemController = target_car.get_node_or_null("ItemController") as ItemController
			if it != null:
				it.try_use_item()
	)
	_right_area.add_child(_btn_item)

	_btn_brake = _make_action_btn("BRAKE", Color(0.86, 0.22, 0.20))
	_btn_brake.button_down.connect(func() -> void: _brake_held = true)
	_btn_brake.button_up.connect(func() -> void: _brake_held = false)
	_right_area.add_child(_btn_brake)

	_btn_gas = _make_action_btn("GAS", Color(0.22, 0.78, 0.30))
	_btn_gas.button_down.connect(func() -> void: _gas_held = true)
	_btn_gas.button_up.connect(func() -> void: _gas_held = false)
	_right_area.add_child(_btn_gas)


func _make_action_btn(label_text: String, tint: Color) -> Button:
	var b := Button.new()
	b.text = label_text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96.0, 96.0)
	b.add_theme_font_size_override("font_size", 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(tint.r * 0.45, tint.g * 0.45, tint.b * 0.45, 0.78)
	sb.border_color = tint
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(24)
	b.add_theme_stylebox_override("normal", sb)
	var sb_p := sb.duplicate() as StyleBoxFlat
	sb_p.bg_color = Color(tint.r * 0.85, tint.g * 0.85, tint.b * 0.85, 0.92)
	b.add_theme_stylebox_override("pressed", sb_p)
	b.add_theme_stylebox_override("hover", sb)
	return b


func apply_layout(margins: Vector4) -> void:
	GameSettings.ensure_loaded()
	var sc: float = GameSettings.touch_scale
	var y_off: float = GameSettings.touch_offset_y
	var swapped: bool = GameSettings.swap_touch_sides
	var is_tilt: bool = GameSettings.control_layout == "tilt"
	var is_pedals: bool = GameSettings.control_layout == "pedals"

	_stick_pad.visible = not is_tilt
	_tilt_label.visible = is_tilt
	_btn_gas.visible = is_pedals or not GameSettings.auto_accelerate

	var stick_sz: float = 180.0 * sc
	_stick_pad.size = Vector2(stick_sz, stick_sz)
	_stick_radius = 68.0 * sc
	_stick_center = Vector2(stick_sz * 0.5, stick_sz * 0.5)
	_stick_knob = _stick_center

	var btn_sz: float = 92.0 * sc
	var gap: float = 12.0 * sc
	for b: Button in [_btn_drift, _btn_ability, _btn_item, _btn_brake, _btn_gas]:
		b.custom_minimum_size = Vector2(btn_sz, btn_sz)
		b.size = Vector2(btn_sz, btn_sz)
		b.add_theme_font_size_override("font_size", maxi(13, int(round(17.0 * sc))))

	var left_pad: float = 24.0 + margins.x
	var right_pad: float = 24.0 + margins.z
	var bottom_pad: float = 22.0 + margins.w - y_off

	var steer_anchor_x: float = left_pad if not swapped else -right_pad - stick_sz
	var top_sz: float = btn_sz * 0.84
	var top_gap: float = gap * 0.55
	var act_w: float = (top_sz * 3.0 + top_gap * 2.0) if is_pedals else (btn_sz * 2.0 + gap)
	var act_h: float = (top_sz + gap + btn_sz * 1.48) if is_pedals else (btn_sz * 2.0 + gap + (btn_sz + gap if not GameSettings.auto_accelerate else 0.0))
	var act_anchor_x: float = (-right_pad - act_w) if not swapped else left_pad

	_left_area.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if swapped else Control.PRESET_BOTTOM_LEFT)
	_left_area.offset_left = steer_anchor_x
	_left_area.offset_right = steer_anchor_x + stick_sz
	_left_area.offset_top = -bottom_pad - stick_sz
	_left_area.offset_bottom = -bottom_pad

	_right_area.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if swapped else Control.PRESET_BOTTOM_RIGHT)
	_right_area.offset_left = act_anchor_x
	_right_area.offset_right = act_anchor_x + act_w
	_right_area.offset_top = -bottom_pad - act_h
	_right_area.offset_bottom = -bottom_pad

	if is_pedals:
		var pedal_w: float = (act_w - gap) * 0.5
		var pedal_h: float = btn_sz * 1.48
		for b: Button in [_btn_ability, _btn_item, _btn_drift]:
			b.custom_minimum_size = Vector2(top_sz, top_sz)
			b.size = Vector2(top_sz, top_sz)
		_btn_ability.position = Vector2(0.0, 0.0)
		_btn_item.position = Vector2(top_sz + top_gap, 0.0)
		_btn_drift.position = Vector2((top_sz + top_gap) * 2.0, 0.0)
		_btn_brake.custom_minimum_size = Vector2(pedal_w, pedal_h)
		_btn_gas.custom_minimum_size = Vector2(pedal_w, pedal_h)
		_btn_brake.size = Vector2(pedal_w, pedal_h)
		_btn_gas.size = Vector2(pedal_w, pedal_h)
		_btn_brake.position = Vector2(0.0, top_sz + gap)
		_btn_gas.position = Vector2(pedal_w + gap, top_sz + gap)
	else:
		# Grid on right_area: top row = Ability, Item; bottom row = Brake, Drift; optional Gas above Drift
		var base_y: float = (btn_sz + gap) if not GameSettings.auto_accelerate else 0.0
		if not GameSettings.auto_accelerate:
			_btn_gas.position = Vector2(btn_sz + gap, 0.0)
		_btn_ability.position = Vector2(0.0, base_y)
		_btn_item.position = Vector2(btn_sz + gap, base_y)
		_btn_brake.position = Vector2(0.0, base_y + btn_sz + gap)
		_btn_drift.position = Vector2(btn_sz + gap, base_y + btn_sz + gap)
	_stick_pad.queue_redraw()


func update_ability_item_visuals(ability_name: String, cooldown_rem: float, cooldown_total: float, item_id: String) -> void:
	if _btn_ability != null:
		var parts: PackedStringArray = ability_name.split(" ")
		var short_ab: String = parts[parts.size() - 1].to_upper() if not parts.is_empty() else "ABILITY"
		if short_ab == "DROP":
			short_ab = "GOO"
		_btn_ability.add_theme_font_size_override("font_size", 14)
		if cooldown_rem <= 0.0:
			_btn_ability.text = short_ab
			_ability_ratio = 1.0
		else:
			_btn_ability.text = "%s\n%.1fs" % [short_ab, cooldown_rem]
			_ability_ratio = 1.0 if cooldown_total <= 0.0 else clampf(1.0 - cooldown_rem / cooldown_total, 0.0, 1.0)
		if _ability_ring != null:
			_ability_ring.queue_redraw()
	if _btn_item != null and item_id != _last_item_id:
		_last_item_id = item_id
		if item_id.is_empty():
			_btn_item.icon = null
			_btn_item.text = "ITEM"
		else:
			_btn_item.icon = UiTheme.make_item_icon(item_id)
			_btn_item.text = ItemOddsTable.get_display_name(item_id).to_upper()


func _draw_ability_ring() -> void:
	if _ability_ring == null:
		return
	var sz: Vector2 = _ability_ring.size
	var c := sz * 0.5
	var r: float = minf(sz.x, sz.y) * 0.42
	_ability_ring.draw_arc(c, r, 0.0, TAU, 32, Color(0.08, 0.14, 0.22, 0.55), 5.0)
	if _ability_ratio > 0.01:
		var col := Color(0.42, 1.0, 0.65, 0.95) if _ability_ratio >= 0.999 else Color(0.32, 0.85, 1.0, 0.95)
		_ability_ring.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * _ability_ratio, 32, col, 5.0)


func _process(_delta: float) -> void:
	if target_car == null or not target_car.use_player_input or not visible:
		return
	var gas_val: float = 1.0 if (GameSettings.auto_accelerate and not _brake_held) else (1.0 if _gas_held else 0.0)
	var brake_val: float = 1.0 if _brake_held else 0.0
	target_car.set_touch_input(gas_val, brake_val, _stick_steer, _drift_held, _drift_just)
	_drift_just = false


func _on_stick_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _stick_touch_idx == -1:
			_stick_touch_idx = st.index
			_update_stick(st.position)
		elif not st.pressed and st.index == _stick_touch_idx:
			_reset_stick()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _stick_touch_idx:
			_update_stick(sd.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_stick_touch_idx = 0
				_update_stick(mb.position)
			else:
				_reset_stick()
	elif event is InputEventMouseMotion and _stick_touch_idx == 0:
		_update_stick((event as InputEventMouseMotion).position)


func _update_stick(pos: Vector2) -> void:
	var delta_v: Vector2 = pos - _stick_center
	if delta_v.length() > _stick_radius:
		delta_v = delta_v.normalized() * _stick_radius
	_stick_knob = _stick_center + delta_v
	_stick_steer = clampf(-delta_v.x / maxf(_stick_radius, 1.0), -1.0, 1.0)
	_stick_pad.queue_redraw()


func _reset_stick() -> void:
	_stick_touch_idx = -1
	_stick_knob = _stick_center
	_stick_steer = 0.0
	_stick_pad.queue_redraw()


func _draw_stick() -> void:
	_stick_pad.draw_circle(_stick_center, _stick_radius, Color(0.08, 0.12, 0.18, 0.45))
	_stick_pad.draw_arc(_stick_center, _stick_radius, 0.0, TAU, 32, Color(0.85, 0.92, 1.0, 0.72), 3.0)
	_stick_pad.draw_circle(_stick_knob, _stick_radius * 0.40, Color(1.0, 0.90, 0.25, 0.85))
