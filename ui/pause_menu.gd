class_name PauseMenu
extends CanvasLayer

signal resume_requested
signal restart_requested
signal main_menu_requested

var _panel_root: Control
var _resume_btn: Button
var _settings: SettingsMenu


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


func _build_ui() -> void:
	_panel_root = Control.new()
	_panel_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.05, 0.10, 0.72)
	_panel_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380.0, 340.0)
	panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style())
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := UiTheme.make_label("PAUSED", 34, Color(1.0, 0.90, 0.22))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_resume_btn = _add_btn(vbox, "Resume", Color(0.24, 0.72, 0.34), func() -> void:
		close_pause()
		resume_requested.emit()
	)
	_add_btn(vbox, "Restart Race", Color(0.22, 0.56, 0.92), func() -> void:
		close_pause()
		restart_requested.emit()
	)
	_add_btn(vbox, "Settings", Color(0.86, 0.54, 0.16), func() -> void:
		_panel_root.visible = false
		_settings.open_menu()
	)
	_add_btn(vbox, "Main Menu", Color(0.82, 0.26, 0.24), func() -> void:
		close_pause()
		main_menu_requested.emit()
	)

	_settings = SettingsMenu.new()
	_settings.visible = false
	_settings.closed.connect(func() -> void:
		_panel_root.visible = true
		_resume_btn.grab_focus()
	)
	add_child(_settings)


func _add_btn(parent: Control, text_str: String, accent: Color, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = text_str
	UiTheme.style_button(btn, accent, Vector2(280.0, 56.0), 22)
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
	parent.add_child(btn)
	return btn


func open_pause() -> void:
	visible = true
	_panel_root.visible = true
	_settings.visible = false
	get_tree().paused = true
	var am := AudioManager.get_or_create(self)
	if am != null:
		am.stop_race_loops()
	_resume_btn.grab_focus()


func close_pause() -> void:
	get_tree().paused = false
	visible = false
	_settings.visible = false
	_panel_root.visible = true
