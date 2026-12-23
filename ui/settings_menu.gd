class_name SettingsMenu
extends Control

signal closed

var _margin: MarginContainer
var _quality_btn: Button
var _cam_preset_btn: Button
var _diff_btn: Button
var _battery_btn: Button
var _auto_qual_btn: Button
var _shake_btn: Button
var _layout_btn: Button
var _auto_accel_btn: Button
var _swap_btn: Button
var _sens_slider: HSlider
var _sens_val: Label
var _touch_slider: HSlider
var _touch_val: Label
var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _back_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameSettings.ensure_loaded()
	_build_ui()
	UiTheme.apply_safe_margins(_margin, 24)
	if get_viewport() != null:
		get_viewport().size_changed.connect(func() -> void:
			UiTheme.apply_safe_margins(_margin, 24)
		)


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.07, 0.12, 0.86)
	add_child(dim)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_margin)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760.0, 640.0)
	panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style())
	center.add_child(panel)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 10)
	panel.add_child(root_box)

	var title := UiTheme.make_label("SETTINGS", 34, Color(1.0, 0.90, 0.22))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(710.0, 500.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)

	_quality_btn = _add_cycle_row(grid, "Quality Preset", func() -> void:
		var names: Array[String] = QualityManager.get_preset_names()
		if not names.is_empty():
			var idx: int = names.find(GameSettings.quality_preset)
			GameSettings.quality_preset = names[(idx + 1) % names.size()]
			_refresh_labels()
	)
	_cam_preset_btn = _add_cycle_row(grid, "Camera Distance", func() -> void:
		GameSettings.camera_preset = (GameSettings.camera_preset + 1) % 3
		_refresh_labels()
	)
	_diff_btn = _add_cycle_row(grid, "AI Difficulty", func() -> void:
		GameSettings.ai_difficulty = (GameSettings.ai_difficulty + 1) % 3
		_refresh_labels()
	)
	_battery_btn = _add_cycle_row(grid, "30 FPS Battery Saver", func() -> void:
		GameSettings.battery_saver_30fps = not GameSettings.battery_saver_30fps
		_refresh_labels()
	)
	_auto_qual_btn = _add_cycle_row(grid, "Auto Quality", func() -> void:
		GameSettings.auto_quality = not GameSettings.auto_quality
		_refresh_labels()
	)
	_shake_btn = _add_cycle_row(grid, "Camera Shake", func() -> void:
		GameSettings.camera_shake = not GameSettings.camera_shake
		_refresh_labels()
	)
	_layout_btn = _add_cycle_row(grid, "Control Layout", func() -> void:
		var layouts: Array[String] = ["stick", "tilt", "pedals"]
		var li: int = layouts.find(GameSettings.control_layout)
		GameSettings.control_layout = layouts[(li + 1) % layouts.size()]
		_refresh_labels()
	)
	_auto_accel_btn = _add_cycle_row(grid, "Auto-Accelerate", func() -> void:
		GameSettings.auto_accelerate = not GameSettings.auto_accelerate
		_refresh_labels()
	)
	_swap_btn = _add_cycle_row(grid, "Touch Layout", func() -> void:
		GameSettings.swap_touch_sides = not GameSettings.swap_touch_sides
		_refresh_labels()
	)

	var sens_pair: Array = _add_slider_row(grid, "Steer Sensitivity", 0.5, 1.8, 0.1, GameSettings.steering_sensitivity, func(v: float) -> void:
		GameSettings.steering_sensitivity = v
		_refresh_labels()
	)
	_sens_slider = sens_pair[0] as HSlider
	_sens_val = sens_pair[1] as Label

	var touch_pair: Array = _add_slider_row(grid, "Touch Button Scale", 0.75, 1.40, 0.05, GameSettings.touch_scale, func(v: float) -> void:
		GameSettings.touch_scale = v
		_refresh_labels()
	)
	_touch_slider = touch_pair[0] as HSlider
	_touch_val = touch_pair[1] as Label

	_master_slider = (_add_slider_row(grid, "Master Volume", 0.0, 1.0, 0.05, GameSettings.master_volume, func(v: float) -> void:
		GameSettings.master_volume = v
		GameSettings.apply_audio()
	))[0] as HSlider

	_music_slider = (_add_slider_row(grid, "Music Volume", 0.0, 1.0, 0.05, GameSettings.music_volume, func(v: float) -> void:
		GameSettings.music_volume = v
		GameSettings.apply_audio()
	))[0] as HSlider

	_sfx_slider = (_add_slider_row(grid, "SFX Volume", 0.0, 1.0, 0.05, GameSettings.sfx_volume, func(v: float) -> void:
		GameSettings.sfx_volume = v
		GameSettings.apply_audio()
	))[0] as HSlider

	_back_btn = Button.new()
	_back_btn.text = "Save & Back"
	UiTheme.style_button(_back_btn, Color(0.24, 0.72, 0.34), Vector2(240.0, 56.0), 22)
	_back_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back_btn.pressed.connect(_on_back)
	root_box.add_child(_back_btn)

	_refresh_labels()


func _add_cycle_row(grid: GridContainer, title_str: String, on_press: Callable) -> Button:
	var lbl := UiTheme.make_label(title_str, 20)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(lbl)
	var btn := Button.new()
	UiTheme.style_button(btn, Color(0.22, 0.56, 0.90), Vector2(240.0, 48.0), 19)
	btn.pressed.connect(func() -> void:
		var am := AudioManager.get_or_create(self)
		if am != null:
			am.play_ui_click()
		on_press.call()
	)
	btn.focus_entered.connect(func() -> void:
		var am := AudioManager.get_or_create(self)
		if am != null:
			am.play_ui_focus()
	)
	grid.add_child(btn)
	return btn


func _add_slider_row(grid: GridContainer, title_str: String, min_v: float, max_v: float, step_v: float, cur_v: float, on_change: Callable) -> Array:
	var lbl := UiTheme.make_label(title_str, 20)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(lbl)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	grid.add_child(hbox)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = cur_v
	slider.custom_minimum_size = Vector2(180.0, 36.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(on_change)
	hbox.add_child(slider)

	var val_lbl := UiTheme.make_label("%.2f" % cur_v, 18, Color(0.85, 0.95, 1.0))
	val_lbl.custom_minimum_size = Vector2(54.0, 0.0)
	hbox.add_child(val_lbl)
	return [slider, val_lbl]


func _refresh_labels() -> void:
	_quality_btn.text = GameSettings.quality_preset
	_cam_preset_btn.text = GameSettings.CAMERA_PRESET_NAMES[clampi(GameSettings.camera_preset, 0, 2)]
	_diff_btn.text = GameSettings.DIFFICULTY_NAMES[clampi(GameSettings.ai_difficulty, 0, 2)]
	_battery_btn.text = "ON (30 FPS)" if GameSettings.battery_saver_30fps else "OFF (60 FPS)"
	_auto_qual_btn.text = "ON" if GameSettings.auto_quality else "OFF"
	_shake_btn.text = "ON" if GameSettings.camera_shake else "OFF"
	_layout_btn.text = "Tilt Steering" if GameSettings.control_layout == "tilt" else ("Pedals" if GameSettings.control_layout == "pedals" else "Virtual Stick")
	_auto_accel_btn.text = "ON" if GameSettings.auto_accelerate else "OFF"
	_swap_btn.text = "Swapped" if GameSettings.swap_touch_sides else "Default"
	_sens_val.text = "%.1fx" % GameSettings.steering_sensitivity
	_touch_val.text = "%.2fx" % GameSettings.touch_scale


func open_menu() -> void:
	GameSettings.ensure_loaded()
	_sens_slider.value = GameSettings.steering_sensitivity
	_touch_slider.value = GameSettings.touch_scale
	_master_slider.value = GameSettings.master_volume
	_music_slider.value = GameSettings.music_volume
	_sfx_slider.value = GameSettings.sfx_volume
	_refresh_labels()
	UiTheme.apply_safe_margins(_margin, 24)
	visible = true
	_quality_btn.grab_focus()


func _on_back() -> void:
	GameSettings.save_to()
	GameSettings.apply_to_scene(get_tree().current_scene)
	var am := AudioManager.get_or_create(self)
	if am != null:
		am.play_ui_back()
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		_on_back()
		get_viewport().set_input_as_handled()
