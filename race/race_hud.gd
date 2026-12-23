class_name RaceHud
extends CanvasLayer

const RADIAL_VIGNETTE_SHADER: Shader = preload("res://shaders/radial_vignette.gdshader")

signal restart_requested
signal pause_requested
signal main_menu_requested

static var debug_safe_area_override: Rect2i = Rect2i()

var _top_box: VBoxContainer
var _tr_panel: PanelContainer
var _quality_btn: Button
var _pause_btn: Button
var _minimap: TrackMinimap
var _touch_controls: TouchControls
var _pos_label: Label
var _lap_label: Label
var _time_label: Label
var _speed_label: Label
var _ability_label: Label
var _ability_bar: ProgressBar
var _item_label: Label
var _center_label: Label
var _wrong_way_label: Label
var _results_backdrop: ColorRect
var _results_panel: PanelContainer
var _results_list: Label
var _results_records: Label
var _tutorial_panel: PanelContainer
var _restart_btn: Button
var _touch_mode_saved: bool = false
var _hit_flash: ColorRect
var _vignette_rect: ColorRect
var _vignette_mat: ShaderMaterial
var _speed_lines: Control
var _hit_flash_alpha: float = 0.0
var _speed_line_intensity: float = 0.0


func _ready() -> void:
	_build_ui()
	apply_safe_area()
	if get_viewport() != null:
		get_viewport().size_changed.connect(apply_safe_area)


func _build_ui() -> void:
	_top_box = VBoxContainer.new()
	_top_box.position = Vector2(20.0, 16.0)
	_top_box.add_theme_constant_override("separation", 6)
	add_child(_top_box)

	_pos_label = _make_label(34, Color(1.0, 0.90, 0.24))
	_lap_label = _make_label(24, Color.WHITE)
	_time_label = _make_label(22, Color(0.90, 0.96, 1.0))
	_speed_label = _make_label(20, Color(0.75, 0.95, 0.85))
	_top_box.add_child(_pos_label)
	_top_box.add_child(_lap_label)
	_top_box.add_child(_time_label)
	_top_box.add_child(_speed_label)

	_minimap = TrackMinimap.new()
	_minimap.custom_minimum_size = Vector2(118.0, 118.0)
	_minimap.size = Vector2(118.0, 118.0)
	_top_box.add_child(_minimap)

	_tr_panel = PanelContainer.new()
	_tr_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tr_panel.offset_left = -260.0
	_tr_panel.offset_right = -20.0
	_tr_panel.offset_top = 16.0
	_tr_panel.offset_bottom = 156.0
	add_child(_tr_panel)

	var tr_margin := MarginContainer.new()
	tr_margin.add_theme_constant_override("margin_left", 12)
	tr_margin.add_theme_constant_override("margin_right", 12)
	tr_margin.add_theme_constant_override("margin_top", 8)
	tr_margin.add_theme_constant_override("margin_bottom", 8)
	_tr_panel.add_child(tr_margin)

	var tr_box := VBoxContainer.new()
	tr_box.add_theme_constant_override("separation", 6)
	tr_margin.add_child(tr_box)

	_ability_label = _make_label(18, Color(0.85, 0.95, 1.0))
	_ability_label.text = "[Q] Ability: READY"
	tr_box.add_child(_ability_label)

	_ability_bar = ProgressBar.new()
	_ability_bar.min_value = 0.0
	_ability_bar.max_value = 1.0
	_ability_bar.value = 1.0
	_ability_bar.show_percentage = false
	_ability_bar.custom_minimum_size = Vector2(210.0, 12.0)
	tr_box.add_child(_ability_bar)

	_item_label = _make_label(18, Color(1.0, 0.90, 0.30))
	_item_label.text = "[E] Item: None"
	tr_box.add_child(_item_label)

	_pause_btn = Button.new()
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.text = "|| Pause"
	UiTheme.style_button(_pause_btn, Color(0.20, 0.34, 0.56), Vector2(124.0, 44.0), 17)
	_pause_btn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pause_btn.offset_left = -62.0
	_pause_btn.offset_right = 62.0
	_pause_btn.offset_top = 14.0
	_pause_btn.offset_bottom = 58.0
	_pause_btn.pressed.connect(func() -> void:
		pause_requested.emit()
	)
	add_child(_pause_btn)

	_quality_btn = Button.new()
	_quality_btn.focus_mode = Control.FOCUS_NONE
	_quality_btn.add_theme_font_size_override("font_size", 14)
	_quality_btn.visible = false
	var active_q := QualityManager.get_active_preset()
	_quality_btn.text = "[F2] Quality: %s" % (active_q.preset_name if active_q != null else "High")
	_quality_btn.pressed.connect(func() -> void:
		var next_q := QualityManager.cycle_preset(get_tree().current_scene)
		if next_q != null:
			update_quality_label(next_q.preset_name)
	)
	tr_box.add_child(_quality_btn)

	_center_label = _make_label(72, Color(1.0, 0.92, 0.20))
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_label.set_anchors_preset(Control.PRESET_CENTER)
	_center_label.offset_left = -220.0
	_center_label.offset_right = 220.0
	_center_label.offset_top = -120.0
	_center_label.offset_bottom = 20.0
	_center_label.visible = false
	add_child(_center_label)

	_wrong_way_label = _make_label(40, Color(1.0, 0.25, 0.20))
	_wrong_way_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wrong_way_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wrong_way_label.offset_left = -200.0
	_wrong_way_label.offset_right = 200.0
	_wrong_way_label.offset_top = 74.0
	_wrong_way_label.offset_bottom = 134.0
	_wrong_way_label.text = "WRONG WAY!"
	_wrong_way_label.visible = false
	add_child(_wrong_way_label)

	_results_backdrop = ColorRect.new()
	_results_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_results_backdrop.color = Color(0.02, 0.04, 0.08, 0.76)
	_results_backdrop.visible = false
	add_child(_results_backdrop)

	_results_panel = PanelContainer.new()
	_results_panel.set_anchors_preset(Control.PRESET_CENTER)
	_results_panel.offset_left = -310.0
	_results_panel.offset_right = 310.0
	_results_panel.offset_top = -230.0
	_results_panel.offset_bottom = 230.0
	_results_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.09, 0.16, 0.97), Color(1.0, 0.85, 0.24, 0.95)))
	_results_panel.visible = false
	add_child(_results_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_results_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title := _make_label(30, Color(1.0, 0.90, 0.24))
	title.text = "RACE RESULTS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_results_list = _make_label(20, Color.WHITE)
	vbox.add_child(_results_list)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	_restart_btn = Button.new()
	_restart_btn.text = "Restart Race"
	_restart_btn.custom_minimum_size = Vector2(180.0, 52.0)
	_restart_btn.add_theme_font_size_override("font_size", 22)
	_restart_btn.pressed.connect(func() -> void:
		restart_requested.emit()
	)
	btn_row.add_child(_restart_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Main Menu"
	menu_btn.custom_minimum_size = Vector2(180.0, 52.0)
	menu_btn.add_theme_font_size_override("font_size", 22)
	menu_btn.pressed.connect(func() -> void:
		main_menu_requested.emit()
	)
	btn_row.add_child(menu_btn)

	_touch_controls = TouchControls.new()
	_touch_controls.visible = OS.get_name() == "Android" or DisplayServer.is_touchscreen_available() or ("--touch" in OS.get_cmdline_user_args())
	add_child(_touch_controls)
	move_child(_touch_controls, 0)

	_vignette_rect = ColorRect.new()
	_vignette_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = RADIAL_VIGNETTE_SHADER
	_vignette_mat.set_shader_parameter("intensity", 0.0)
	_vignette_rect.material = _vignette_mat
	_vignette_rect.visible = false
	add_child(_vignette_rect)

	_speed_lines = Control.new()
	_speed_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_lines.visible = false
	_speed_lines.draw.connect(_draw_speed_lines)
	add_child(_speed_lines)

	_hit_flash = ColorRect.new()
	_hit_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hit_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_flash.color = Color(1.0, 0.22, 0.14, 0.0)
	add_child(_hit_flash)

	_build_tutorial_overlay()


func _process(delta: float) -> void:
	if _hit_flash_alpha > 0.0 and _hit_flash != null:
		_hit_flash_alpha = maxf(0.0, _hit_flash_alpha - delta * 1.8)
		_hit_flash.color.a = _hit_flash_alpha
	if _speed_lines != null and _speed_lines.visible:
		_speed_lines.queue_redraw()


func trigger_hit_flash() -> void:
	_hit_flash_alpha = 0.36
	if _hit_flash != null:
		_hit_flash.color.a = _hit_flash_alpha


func update_speed_lines(active: bool, intensity: float) -> void:
	_speed_line_intensity = clampf(intensity, 0.0, 1.0)
	var show: bool = active and _speed_line_intensity > 0.05
	if _speed_lines != null:
		_speed_lines.visible = show
	if _vignette_rect != null:
		_vignette_rect.visible = show
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("intensity", _speed_line_intensity if show else 0.0)


func _draw_speed_lines() -> void:
	if _speed_lines == null:
		return
	var sz: Vector2 = _speed_lines.get_viewport_rect().size
	var center: Vector2 = sz * 0.5
	var t_off: float = float(Time.get_ticks_msec()) * 0.015
	# Speed lines strictly in the outer screen edges (vignette is handled smoothly by shader)
	var count: int = 28
	for i: int in count:
		var ang: float = float(i) * (TAU / float(count)) + sin(t_off + float(i)) * 0.025
		var dir := Vector2(cos(ang), sin(ang))
		var inner_r: float = sz.length() * (0.43 + 0.03 * sin(t_off * 2.0 + float(i) * 1.7))
		var outer_r: float = sz.length() * 0.58
		var col := Color(1.0, 1.0, 1.0, 0.45 * _speed_line_intensity)
		_speed_lines.draw_line(center + dir * inner_r, center + dir * outer_r, col, 2.5)


func _make_label(font_size: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 0.96))
	lbl.add_theme_constant_override("outline_size", 4)
	return lbl


func update_race_hud(pos: int, total_racers: int, lap: int, total_laps: int, race_time: float, speed_kmh: int, wrong_way: bool) -> void:
	_pos_label.text = "%s / %d" % [_ordinal(pos), total_racers]
	_lap_label.text = "Lap %d / %d" % [mini(lap, total_laps), total_laps]
	_time_label.text = _format_time(race_time)
	_speed_label.text = "%d km/h" % speed_kmh
	_wrong_way_label.visible = wrong_way


func update_ability_and_item(ability_name: String, cooldown_rem: float, cooldown_total: float, item_id: String) -> void:
	var is_touch: bool = _touch_controls != null and _touch_controls.visible
	var ab_prefix: String = "" if is_touch else "[Q] "
	var it_prefix: String = "" if is_touch else "[E] "
	if _ability_label != null:
		if cooldown_rem <= 0.0:
			_ability_label.text = "%s%s: READY" % [ab_prefix, ability_name]
			_ability_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
		else:
			_ability_label.text = "%s%s: %.1fs" % [ab_prefix, ability_name, cooldown_rem]
			_ability_label.add_theme_color_override("font_color", Color(0.85, 0.90, 0.96))
	if _ability_bar != null:
		var ratio: float = 1.0 if cooldown_total <= 0.0 else clampf(1.0 - cooldown_rem / cooldown_total, 0.0, 1.0)
		_ability_bar.value = ratio
	if _item_label != null:
		var disp: String = ItemOddsTable.get_display_name(item_id)
		_item_label.text = "%sItem: %s" % [it_prefix, disp]
		_item_label.add_theme_color_override("font_color", ItemOddsTable.get_item_color(item_id))
	if _touch_controls != null and is_touch:
		_touch_controls.update_ability_item_visuals(ability_name, cooldown_rem, cooldown_total, item_id)


func set_countdown(text: String, show: bool) -> void:
	_center_label.text = text
	_center_label.visible = show


func show_results(standings: Array[Dictionary], best_lap_str: String = "", best_race_str: String = "") -> void:
	var lines: PackedStringArray = PackedStringArray()
	for idx: int in standings.size():
		var entry: Dictionary = standings[idx]
		var time_str: String = _format_time(entry["finish_time"] as float) if bool(entry["finished"]) else "Racing"
		lines.append("%s  %s (%s)  -  %s" % [
			_ordinal(idx + 1),
			str(entry["name"]),
			str(entry["vehicle"]),
			time_str,
		])
	if not best_lap_str.is_empty() or not best_race_str.is_empty():
		lines.append("")
		lines.append("Best Lap: %s   |   Best Race: %s" % [best_lap_str, best_race_str])
	_results_list.text = "\n".join(lines)
	if not _results_panel.visible:
		_touch_mode_saved = _touch_controls != null and _touch_controls.visible
		if _top_box != null:
			_top_box.visible = false
		if _tr_panel != null:
			_tr_panel.visible = false
		if _pause_btn != null:
			_pause_btn.visible = false
		if _touch_controls != null:
			_touch_controls.visible = false
		if _wrong_way_label != null:
			_wrong_way_label.visible = false
		if _center_label != null:
			_center_label.visible = false
		if _restart_btn != null:
			_restart_btn.grab_focus()
	if _results_backdrop != null:
		_results_backdrop.visible = true
	_results_panel.visible = true


func hide_results() -> void:
	var was_open: bool = _results_panel.visible
	if _results_backdrop != null:
		_results_backdrop.visible = false
	_results_panel.visible = false
	if not was_open:
		return
	if _top_box != null:
		_top_box.visible = true
	if _tr_panel != null:
		_tr_panel.visible = true
	if _pause_btn != null:
		_pause_btn.visible = true
	if _touch_controls != null:
		_touch_controls.visible = _touch_mode_saved


func _ordinal(n: int) -> String:
	match n:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
		_: return "%dth" % n


func _format_time(t: float) -> String:
	var mins: int = int(floor(t / 60.0))
	var secs: float = fmod(t, 60.0)
	return "%02d:%05.2f" % [mins, secs]


func update_quality_label(preset_name: String) -> void:
	if _quality_btn != null:
		_quality_btn.text = "[F2] Quality: %s" % preset_name


func setup_minimap(road_samples: Array[Transform3D], racers: Array[RacerState]) -> void:
	if _minimap != null:
		_minimap.setup(road_samples, racers)


func set_touch_car(car: Car) -> void:
	if _touch_controls != null:
		_touch_controls.target_car = car


func set_touch_visible(vis: bool) -> void:
	if _touch_controls != null:
		_touch_controls.visible = vis
		apply_safe_area()


func set_debug_quality_visible(show_btn: bool) -> void:
	if _quality_btn != null:
		_quality_btn.visible = show_btn
	if _tr_panel != null:
		var top_off: float = _tr_panel.offset_top
		_tr_panel.offset_bottom = top_off + (142.0 if show_btn else 104.0)


func _build_tutorial_overlay() -> void:
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tutorial_panel.offset_left = -360.0
	_tutorial_panel.offset_right = 360.0
	_tutorial_panel.offset_top = -185.0
	_tutorial_panel.offset_bottom = -20.0
	_tutorial_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.10, 0.18, 0.92), Color(0.32, 0.72, 1.0, 0.85)))
	_tutorial_panel.visible = false
	add_child(_tutorial_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_tutorial_panel.add_child(vbox)

	var title := UiTheme.make_label("QUICK CONTROLS", 20, Color(1.0, 0.90, 0.28))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var body := UiTheme.make_label(
		"Touch: Stick/Tilt steer, DRIFT, ABILITY, ITEM\nController: Left Stick steer, A/RT gas, X/RB drift, Y ability, B/LB item\nKeyboard: WASD/Arrows drive, Space drift, Q ability, E item",
		15, Color(0.90, 0.95, 1.0)
	)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(body)

	var skip_btn := Button.new()
	skip_btn.text = "GOT IT (SKIP)"
	UiTheme.style_button(skip_btn, Color(0.18, 0.72, 0.36), Vector2(180.0, 42.0), 17)
	skip_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip_btn.pressed.connect(dismiss_tutorial)
	vbox.add_child(skip_btn)


func show_tutorial_if_needed() -> void:
	if _tutorial_panel == null or GameSettings.tutorial_seen:
		return
	if DisplayServer.get_name() == "headless" or UiShotsRunner.active:
		return
	_tutorial_panel.visible = true


func dismiss_tutorial() -> void:
	if _tutorial_panel != null:
		_tutorial_panel.visible = false
	GameSettings.tutorial_seen = true
	GameSettings.save_to()


func compute_safe_margins(safe_rect: Rect2i, win_size: Vector2i, vp_size: Vector2) -> Vector4:
	if win_size.x <= 0 or win_size.y <= 0 or safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return Vector4.ZERO
	var sx: float = vp_size.x / float(win_size.x)
	var sy: float = vp_size.y / float(win_size.y)
	var left: float = maxf(0.0, float(safe_rect.position.x) * sx)
	var top: float = maxf(0.0, float(safe_rect.position.y) * sy)
	var right: float = maxf(0.0, float(win_size.x - (safe_rect.position.x + safe_rect.size.x)) * sx)
	var bottom: float = maxf(0.0, float(win_size.y - (safe_rect.position.y + safe_rect.size.y)) * sy)
	return Vector4(left, top, right, bottom)


func apply_safe_area() -> void:
	if _top_box == null or _tr_panel == null or get_viewport() == null:
		return
	var margins := Vector4.ZERO
	if DisplayServer.get_name() != "headless":
		var win_size: Vector2i = DisplayServer.window_get_size()
		var safe_rect: Rect2i = debug_safe_area_override if debug_safe_area_override.size.x > 0 else DisplayServer.get_display_safe_area()
		var vp_size: Vector2 = get_viewport().get_visible_rect().size
		margins = compute_safe_margins(safe_rect, win_size, vp_size)
	_top_box.position = Vector2(20.0 + margins.x, 16.0 + margins.y)
	_tr_panel.offset_left = -260.0 - margins.z
	_tr_panel.offset_right = -20.0 - margins.z
	_tr_panel.offset_top = 16.0 + margins.y
	var h: float = 142.0 if (_quality_btn != null and _quality_btn.visible) else 104.0
	_tr_panel.offset_bottom = _tr_panel.offset_top + h
	if _pause_btn != null:
		_pause_btn.offset_top = 14.0 + margins.y
		_pause_btn.offset_bottom = _pause_btn.offset_top + 44.0
	if _wrong_way_label != null:
		_wrong_way_label.offset_top = 74.0 + margins.y
		_wrong_way_label.offset_bottom = _wrong_way_label.offset_top + 60.0
	if _touch_controls != null:
		_touch_controls.apply_layout(margins)
