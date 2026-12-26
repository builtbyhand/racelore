class_name SettingsMenu
extends Control

const PromptIcons := preload("res://ui/prompt_icons.gd")
const FxSwitchesScript := preload("res://render/fx_switches.gd")

signal closed

var _margin: MarginContainer
var _panel: PanelContainer
var _scroll: ScrollContainer
var _quality_btn: Button
var _cam_preset_btn: Button
var _diff_btn: Button
var _win_mode_btn: Button
var _battery_btn: Button
var _auto_qual_btn: Button
var _shake_btn: Button
var _haptics_btn: Button
var _layout_btn: Button
var _auto_accel_btn: Button
var _swap_btn: Button
var _controls_btn: Button
var _controls_panel: PanelContainer
var _controls_scheme_lbl: Label
var _rebind_action: String = ""
var _rebind_btns: Dictionary = {}
var _sens_slider: HSlider
var _sens_val: Label
var _touch_slider: HSlider
var _touch_val: Label
var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _back_btn: Button
var _more_hint_lbl: Label
var _fade_rect: TextureRect
var _focus_items: Array[Control] = []
var _dev_btn: Button
var _dev_panel: PanelContainer
var _dev_btns: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameSettings.ensure_loaded()
	_build_ui()
	UiTheme.apply_safe_margins(_margin, 24)
	_fit_to_viewport()
	if get_viewport() != null:
		get_viewport().size_changed.connect(func() -> void:
			UiTheme.apply_safe_margins(_margin, 24)
			_fit_to_viewport()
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

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(740.0, 560.0)
	_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style())
	center.add_child(_panel)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 10)
	_panel.add_child(root_box)

	var title := UiTheme.make_label("SETTINGS", 34, Color(1.0, 0.90, 0.22))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(title)

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(690.0, 400.0)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_scroll.follow_focus = true

	var scroll_wrap := Control.new()
	scroll_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_wrap.custom_minimum_size = Vector2(690.0, 400.0)
	scroll_wrap.clip_contents = true
	root_box.add_child(scroll_wrap)

	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll_wrap.add_child(_scroll)

	var vbar := _scroll.get_v_scroll_bar()
	if vbar != null:
		vbar.custom_minimum_size = Vector2(12.0, 0.0)
		var track_sb := StyleBoxFlat.new()
		track_sb.bg_color = Color(0.10, 0.16, 0.26, 0.85)
		track_sb.set_corner_radius_all(6)
		var grab_sb := StyleBoxFlat.new()
		grab_sb.bg_color = Color(0.42, 0.76, 1.0, 0.92)
		grab_sb.set_corner_radius_all(6)
		vbar.add_theme_stylebox_override("scroll", track_sb)
		vbar.add_theme_stylebox_override("grabber", grab_sb)
		vbar.add_theme_stylebox_override("grabber_highlight", grab_sb)
		vbar.add_theme_stylebox_override("grabber_pressed", grab_sb)
		vbar.value_changed.connect(func(_v: float) -> void: _update_scroll_hints())

	var scroll_pad := MarginContainer.new()
	scroll_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_pad.add_theme_constant_override("margin_right", 18)
	scroll_pad.add_theme_constant_override("margin_bottom", 28)
	_scroll.add_child(scroll_pad)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_pad.add_child(grid)

	var grad := Gradient.new()
	grad.set_color(0, Color(0.05, 0.09, 0.17, 0.0))
	grad.set_color(1, Color(0.05, 0.09, 0.17, 0.94))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 8
	gtex.height = 48
	gtex.fill_from = Vector2(0.0, 0.0)
	gtex.fill_to = Vector2(0.0, 1.0)
	_fade_rect = TextureRect.new()
	_fade_rect.texture = gtex
	_fade_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fade_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_fade_rect.offset_top = -44.0
	_fade_rect.offset_right = -14.0
	scroll_wrap.add_child(_fade_rect)

	_more_hint_lbl = UiTheme.make_label("v  More settings below  v", 15, Color(1.0, 0.90, 0.35))
	_more_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_more_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_more_hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_more_hint_lbl.offset_top = -24.0
	_more_hint_lbl.offset_bottom = -2.0
	_more_hint_lbl.offset_right = -14.0
	scroll_wrap.add_child(_more_hint_lbl)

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
	_haptics_btn = _add_cycle_row(grid, "Vibration / Haptics", func() -> void:
		GameSettings.haptics_enabled = not GameSettings.haptics_enabled
		_refresh_labels()
	)
	if PlatformInfo.is_desktop():
		_win_mode_btn = _add_cycle_row(grid, "Window Mode", func() -> void:
			GameSettings.window_mode = (GameSettings.window_mode + 1) % 3
			GameSettings.apply_window_settings()
			_refresh_labels()
		)
	_controls_btn = _add_cycle_row(grid, "Controls & Keybinds", func() -> void:
		_open_controls_overlay()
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

	if _is_debug_enabled():
		_dev_btn = _add_cycle_row(grid, "Developer (FX)", func() -> void:
			_open_dev_overlay()
		)
		_dev_btn.text = "FX Toggles (12)"

	_back_btn = Button.new()
	_back_btn.text = "Save & Back"
	UiTheme.style_button(_back_btn, Color(0.24, 0.72, 0.34), Vector2(240.0, 56.0), 22)
	_back_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_back_btn.pressed.connect(_on_back)
	root_box.add_child(_back_btn)

	_refresh_labels()
	_wire_focus_chain()
	_build_controls_overlay()
	if _is_debug_enabled():
		_build_dev_overlay()
	call_deferred("_update_scroll_hints")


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
	_focus_items.append(btn)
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
	slider.custom_minimum_size = Vector2(180.0, 48.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_ALL
	slider.value_changed.connect(on_change)
	_focus_items.append(slider)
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
	if _haptics_btn != null:
		_haptics_btn.text = "ON" if GameSettings.haptics_enabled else "OFF"
	if _win_mode_btn != null:
		_win_mode_btn.text = GameSettings.WINDOW_MODE_NAMES[clampi(GameSettings.window_mode, 0, 2)]
	if _controls_btn != null:
		_controls_btn.text = "View / Rebind"
	_layout_btn.text = "Tilt Steering" if GameSettings.control_layout == "tilt" else ("Pedals" if GameSettings.control_layout == "pedals" else "Virtual Stick")
	_auto_accel_btn.text = "ON" if GameSettings.auto_accelerate else "OFF"
	_swap_btn.text = "Swapped" if GameSettings.swap_touch_sides else "Default"
	_sens_val.text = "%.1fx" % GameSettings.steering_sensitivity
	_touch_val.text = "%.2fx" % GameSettings.touch_scale


func _fit_to_viewport() -> void:
	if _panel == null or _scroll == null or get_viewport() == null:
		return
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var m: Vector4 = PlatformInfo.get_safe_area_margins(vp_size)
	var avail_w: float = maxf(460.0, vp_size.x - m.x - m.z - 64.0)
	var avail_h: float = maxf(360.0, vp_size.y - m.y - m.w - 64.0)
	var pw: float = minf(760.0, avail_w)
	var ph: float = minf(640.0, avail_h)
	_panel.custom_minimum_size = Vector2(pw, ph)
	var sw: float = maxf(400.0, pw - 50.0)
	var sh: float = maxf(220.0, ph - 140.0)
	var wrap := _scroll.get_parent() as Control
	if wrap != null:
		wrap.custom_minimum_size = Vector2(sw, sh)
	_scroll.custom_minimum_size = Vector2(sw, sh)
	call_deferred("_update_scroll_hints")


func _wire_focus_chain() -> void:
	var chain: Array[Control] = []
	for c: Control in _focus_items:
		if is_instance_valid(c):
			chain.append(c)
	if is_instance_valid(_back_btn):
		chain.append(_back_btn)
	for i: int in chain.size():
		var cur: Control = chain[i]
		var prev: Control = chain[(i - 1 + chain.size()) % chain.size()]
		var nxt: Control = chain[(i + 1) % chain.size()]
		cur.focus_neighbor_top = cur.get_path_to(prev)
		cur.focus_neighbor_bottom = cur.get_path_to(nxt)


func _update_scroll_hints() -> void:
	if _scroll == null or _fade_rect == null or _more_hint_lbl == null:
		return
	var vbar := _scroll.get_v_scroll_bar()
	var has_more: bool = false
	if vbar != null and vbar.max_value > vbar.page + 4.0:
		has_more = (_scroll.scroll_vertical + vbar.page) < (vbar.max_value - 6.0)
	_fade_rect.visible = has_more
	_more_hint_lbl.visible = has_more


func _build_controls_overlay() -> void:
	_controls_panel = PanelContainer.new()
	_controls_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_controls_panel.custom_minimum_size = Vector2(640.0, 480.0)
	_controls_panel.offset_left = -320.0
	_controls_panel.offset_right = 320.0
	_controls_panel.offset_top = -240.0
	_controls_panel.offset_bottom = 240.0
	_controls_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.10, 0.18, 0.96), Color(0.45, 0.80, 1.0, 0.95)))
	_controls_panel.visible = false
	add_child(_controls_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_controls_panel.add_child(vbox)

	var hdr := UiTheme.make_label("CONTROLS & KEYBINDS", 28, Color(1.0, 0.90, 0.22))
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hdr)

	_controls_scheme_lbl = UiTheme.make_label("Active Input: Keyboard", 18, Color(0.45, 0.96, 0.72))
	_controls_scheme_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_controls_scheme_lbl)

	var icon_strip := HBoxContainer.new()
	icon_strip.name = "PromptIconStrip"
	icon_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_strip.add_theme_constant_override("separation", 16)
	vbox.add_child(icon_strip)
	for pair: Array in [["accept", "Gas/OK"], ["drift", "Drift"], ["ability", "Ability"], ["item", "Item"], ["back", "Pause"]]:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 5)
		var tex := TextureRect.new()
		tex.name = "Icon_" + str(pair[0])
		tex.custom_minimum_size = Vector2(24.0, 24.0)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = PromptIcons.get_icon(str(pair[0]))
		cell.add_child(tex)
		var lbl := UiTheme.make_label(str(pair[1]), 14, Color(0.86, 0.94, 1.0))
		cell.add_child(lbl)
		icon_strip.add_child(cell)

	var info := UiTheme.make_label("Gamepad: Left Stick steer, A/RT gas, X/RB drift, Y ability, B/LB item\nTouch: Stick / Tilt / Pedals + DRIFT, ABILITY, ITEM\nTV Remote: D-Pad navigate/steer, OK accept/item, Back pause", 15, Color(0.86, 0.92, 1.0))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(info)

	var kb_grid := GridContainer.new()
	kb_grid.columns = 2
	kb_grid.add_theme_constant_override("h_separation", 16)
	kb_grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(kb_grid)

	for pair: Array in [
		["accelerate", "Accelerate"], ["brake", "Brake / Reverse"],
		["steer_left", "Steer Left"], ["steer_right", "Steer Right"],
		["drift", "Drift / Hop"], ["use_ability", "Use Ability"], ["use_item", "Use Item"],
	]:
		var act: String = str(pair[0])
		var lbl := UiTheme.make_label(str(pair[1]), 17)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kb_grid.add_child(lbl)
		var btn := Button.new()
		UiTheme.style_button(btn, Color(0.24, 0.48, 0.82), Vector2(180.0, 38.0), 16)
		btn.pressed.connect(func() -> void:
			_rebind_action = act
			_refresh_keybind_labels()
		)
		kb_grid.add_child(btn)
		_rebind_btns[act] = btn

	var close_btn := Button.new()
	close_btn.text = "Done"
	UiTheme.style_button(close_btn, Color(0.24, 0.72, 0.34), Vector2(180.0, 44.0), 19)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func() -> void:
		_rebind_action = ""
		_controls_panel.visible = false
		_controls_btn.grab_focus()
	)
	vbox.add_child(close_btn)


func _open_controls_overlay() -> void:
	_rebind_action = ""
	if _controls_scheme_lbl != null:
		_controls_scheme_lbl.text = "Active Input: %s  |  Platform: %s (%s)" % [
			PlatformInfo.get_input_scheme().capitalize(),
			PlatformInfo.get_platform_id().capitalize(),
			PlatformInfo.get_form_factor().capitalize(),
		]
	if _controls_panel != null:
		var strip: Node = _controls_panel.find_child("PromptIconStrip", true, false)
		if strip != null:
			for act: String in ["accept", "drift", "ability", "item", "back"]:
				var tex: TextureRect = strip.find_child("Icon_" + act, true, false) as TextureRect
				if tex != null:
					tex.texture = PromptIcons.get_icon(act)
	_refresh_keybind_labels()
	if _controls_panel != null:
		_controls_panel.visible = true


func _refresh_keybind_labels() -> void:
	for act: String in _rebind_btns.keys():
		var btn: Button = _rebind_btns[act] as Button
		if _rebind_action == act:
			btn.text = "Press Key..."
		else:
			var key_txt: String = "Unbound"
			for ev: InputEvent in InputMap.action_get_events(act):
				if ev is InputEventKey:
					key_txt = OS.get_keycode_string((ev as InputEventKey).physical_keycode)
					break
			btn.text = key_txt


func _input(event: InputEvent) -> void:
	if _controls_panel != null and _controls_panel.visible and not _rebind_action.is_empty():
		if event is InputEventKey and (event as InputEventKey).pressed:
			var kc: int = int((event as InputEventKey).physical_keycode)
			if kc != KEY_ESCAPE:
				GameSettings.set_keybind(_rebind_action, kc)
				GameSettings.save_to()
			_rebind_action = ""
			_refresh_keybind_labels()
			get_viewport().set_input_as_handled()


func open_menu() -> void:
	GameSettings.ensure_loaded()
	_sens_slider.value = GameSettings.steering_sensitivity
	_touch_slider.value = GameSettings.touch_scale
	_master_slider.value = GameSettings.master_volume
	_music_slider.value = GameSettings.music_volume
	_sfx_slider.value = GameSettings.sfx_volume
	_refresh_labels()
	_wire_focus_chain()
	_build_controls_overlay()
	if _is_debug_enabled():
		_build_dev_overlay()
	call_deferred("_update_scroll_hints")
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
		if _dev_panel != null and _dev_panel.visible:
			_dev_panel.visible = false
			if _dev_btn != null:
				_dev_btn.grab_focus()
			get_viewport().set_input_as_handled()
			return
		_on_back()
		get_viewport().set_input_as_handled()


func _is_debug_enabled() -> bool:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	return ("--debug-hud" in user_args) or ("--show-fps" in user_args)


func _build_dev_overlay() -> void:
	if _dev_panel != null:
		return
	_dev_panel = PanelContainer.new()
	_dev_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_dev_panel.custom_minimum_size = Vector2(560.0, 440.0)
	_dev_panel.offset_left = -280.0
	_dev_panel.offset_right = 280.0
	_dev_panel.offset_top = -220.0
	_dev_panel.offset_bottom = 220.0
	_dev_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.10, 0.18, 0.96), Color(0.45, 0.80, 1.0, 0.95)))
	_dev_panel.visible = false
	add_child(_dev_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_dev_panel.add_child(vbox)

	var hdr := UiTheme.make_label("DEVELOPER FX SWITCHES", 24, Color(1.0, 0.90, 0.22))
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hdr)

	var fx_grid := GridContainer.new()
	fx_grid.columns = 2
	fx_grid.add_theme_constant_override("h_separation", 12)
	fx_grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(fx_grid)

	_dev_btns.clear()
	for i: int in range(1, FxSwitchesScript.FX_COUNT + 1):
		var btn := Button.new()
		var idx: int = i
		UiTheme.style_button(btn, Color(0.22, 0.56, 0.90), Vector2(230.0, 40.0), 17)
		btn.pressed.connect(func() -> void:
			var fx := _get_fx_switches()
			if fx != null:
				fx.set_enabled(idx, not fx.on(idx))
			_refresh_dev_labels()
		)
		fx_grid.add_child(btn)
		_dev_btns.append(btn)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 12)
	vbox.add_child(act_row)

	var all_on := Button.new()
	all_on.text = "All On"
	UiTheme.style_button(all_on, Color(0.24, 0.72, 0.34), Vector2(140.0, 42.0), 17)
	all_on.pressed.connect(func() -> void:
		var fx := _get_fx_switches()
		if fx != null:
			fx.set_all(true)
		_refresh_dev_labels()
	)
	act_row.add_child(all_on)

	var all_off := Button.new()
	all_off.text = "All Off"
	UiTheme.style_button(all_off, Color(0.76, 0.30, 0.26), Vector2(140.0, 42.0), 17)
	all_off.pressed.connect(func() -> void:
		var fx := _get_fx_switches()
		if fx != null:
			fx.set_all(false)
		_refresh_dev_labels()
	)
	act_row.add_child(all_off)

	var close_btn := Button.new()
	close_btn.text = "Close"
	UiTheme.style_button(close_btn, Color(0.22, 0.56, 0.90), Vector2(140.0, 42.0), 17)
	close_btn.pressed.connect(func() -> void:
		_dev_panel.visible = false
		if _dev_btn != null:
			_dev_btn.grab_focus()
	)
	act_row.add_child(close_btn)
	_refresh_dev_labels()


func _open_dev_overlay() -> void:
	_build_dev_overlay()
	_refresh_dev_labels()
	_dev_panel.visible = true
	if not _dev_btns.is_empty():
		_dev_btns[0].grab_focus()


func _get_fx_switches() -> Node:
	return get_node_or_null("/root/FxSwitches")


func _refresh_dev_labels() -> void:
	var fx := _get_fx_switches()
	for i: int in _dev_btns.size():
		var n: int = i + 1
		var is_on: bool = fx.on(n) if fx != null else true
		_dev_btns[i].text = "FX %d: %s" % [n, "ON" if is_on else "OFF"]
