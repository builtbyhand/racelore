class_name MainMenu
extends Control

const PromptIcons := preload("res://ui/prompt_icons.gd")
static var _platform_shots_active: bool = false

const DRIVER_PROFILE_PATHS: Array[String] = [
	"res://drivers/nib/nib_profile.tres",
	"res://drivers/brom/brom_profile.tres",
	"res://drivers/pip/pip_profile.tres",
	"res://drivers/zuzu/zuzu_profile.tres",
	"res://drivers/rook/rook_profile.tres",
	"res://drivers/tansy/tansy_profile.tres",
]

const CAR_TUNING_PATHS: Array[String] = [
	"res://cars/buggy/buggy_tuning.tres",
	"res://cars/teapot/teapot_tuning.tres",
	"res://cars/sardine/sardine_tuning.tres",
	"res://cars/loaf/loaf_tuning.tres",
	"res://cars/comet/comet_tuning.tres",
	"res://cars/beetle/beetle_tuning.tres",
]

const DRIVER_LORE: Dictionary = {
	"nib": ["Fox Courier", "Boosts ahead; stronger when drafting behind a rival."],
	"brom": ["Yak Mechanic", "Plows forward with a heavy shockwave that knocks rivals aside."],
	"pip": ["Frog Chemist", "Drops a sticky goo puddle behind that slows anyone who hits it."],
	"zuzu": ["Moth Astronomer", "Reduces gravity for higher jumps and floats smoothly over rough ground."],
	"rook": ["Crow Thief", "Steals the held item from the nearest rival ahead within range."],
	"tansy": ["Hedgehog Medic", "Raises a spiked shield that blocks one hit and bumps attackers."],
}

const CAR_QUIRKS: Dictionary = {
	"buggy": ["Landing Boost", "Gains a burst of speed after landing a jump."],
	"teapot": ["Steam Jet", "Builds steam on straights and fires an automatic speed burst."],
	"sardine": ["Slippery Hull", "Loses much less speed when bumping into other racers."],
	"loaf": ["Crusty Grip", "Ignores off-road slowdown on grass and sand."],
	"comet": ["Rocket Spark", "Charges drift mini-turbos faster than any other car."],
	"beetle": ["Spring Hop", "Automatically hops over traps and goo hazards on contact."],
}

const TRACKS: Array[Dictionary] = [
	{
		"id": "meadow",
		"name": "Meadow Loop",
		"scene": "res://tracks/meadow_loop/meadow_loop.tscn",
		"preview": "res://ui/portraits/track_meadow.png",
		"desc": "Sunlit country circuit with a river jump, dirt shortcut, hairpin and village straight.",
		"stats": "3 Laps   |   8 Racers   |   Sunny Meadow",
		"accent": Color(0.24, 0.72, 0.40),
	},
	{
		"id": "frostbite",
		"name": "Frostbite Pass",
		"scene": "res://tracks/frostbite_pass/frostbite_pass.tscn",
		"preview": "res://ui/portraits/track_frostbite.png",
		"desc": "Snowy mountain pass with slippery ice patches, timber tunnel, frozen lake and ravine jump.",
		"stats": "3 Laps   |   8 Racers   |   Snow & Ice",
		"accent": Color(0.24, 0.68, 0.96),
	},
	{
		"id": "ember",
		"name": "Ember Docks",
		"scene": "res://tracks/ember_docks/ember_docks.tscn",
		"preview": "res://ui/portraits/track_ember.png",
		"desc": "Night industrial dockyard with glowing lava vents, moving cargo crates, neon signs and pier jump.",
		"stats": "3 Laps   |   8 Racers   |   Night Harbor",
		"accent": Color(0.96, 0.44, 0.14),
	},
]

enum Screen { TITLE, DRIVER, CAR, TRACK, SETTINGS }

var _current_screen: int = Screen.TITLE
var _selected_driver: int = 0
var _selected_car: int = 0
var _selected_track: int = 0
var _debug_safe_area_override: Rect2i = Rect2i()

var _safe_margin: MarginContainer
var _title_panel: Control
var _driver_panel: Control
var _car_panel: Control
var _track_panel: Control
var _settings_menu: SettingsMenu

var _race_btn: Button
var _settings_btn: Button

var _driver_preview: PreviewStage
var _driver_name_lbl: Label
var _driver_role_lbl: Label
var _driver_ability_lbl: Label
var _driver_desc_lbl: Label
var _driver_btns: Array[Button] = []
var _driver_next_btn: Button

var _car_preview: PreviewStage
var _car_name_lbl: Label
var _car_quirk_lbl: Label
var _car_desc_lbl: Label
var _car_stat_bars: Array[ProgressBar] = []
var _car_btns: Array[Button] = []
var _car_paint_btn: Button
var _car_next_btn: Button

var _track_start_btn: Button
var _track_preview_tex: TextureRect
var _track_name_lbl: Label
var _track_desc_lbl: Label
var _track_stats_lbl: Label
var _track_records_lbl: Label
var _track_diff_btn: Button
var _track_laps_btn: Button
var _track_mode_btn: Button
var _track_btns: Array[Button] = []

var _driver_profiles: Array[DriverProfile] = []
var _car_tunings: Array[CarTuning] = []


func _ready() -> void:
	var user_args := OS.get_cmdline_user_args()
	if not UiShotsRunner.active and not _platform_shots_active:
		for arg in user_args:
			if arg == "--check-release":
				call_deferred("_run_check_release")
				return
			if arg == "--audio-report":
				call_deferred("_run_audio_report")
				return
			if arg == "--ui-shots":
				call_deferred("_launch_ui_shots")
				return
			if arg == "--platform-shots" or arg == "--settings-shots":
				call_deferred("_launch_platform_shots")
				return
			if arg in ["--fx-sheets", "--profile-mobile", "--profile-fps", "--drive", "--no-race"] or arg.begins_with("--cam=") or arg.begins_with("--shot=") or arg.begins_with("--race-shot="):
				call_deferred("_redirect_to_track")
				return

	GameSettings.ensure_loaded()
	GameSettings.apply_to_scene(self)
	_selected_driver = clampi(GameSettings.last_driver_index, 0, DRIVER_PROFILE_PATHS.size() - 1)
	_selected_car = clampi(GameSettings.last_car_index, 0, CAR_TUNING_PATHS.size() - 1)
	_selected_track = clampi(GameSettings.last_track_index, 0, TRACKS.size() - 1)

	_load_resources()
	_build_ui()
	_show_screen(Screen.TITLE)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var am := AudioManager.get_or_create(self)
		if am != null:
			am.start_music()


func _run_check_release() -> void:
	get_tree().change_scene_to_file("res://tools/check_release.gd")


func _run_audio_report() -> void:
	var am := AudioManager.get_or_create(self)
	if am != null:
		am.print_audio_report()
	get_tree().quit()


func _launch_ui_shots() -> void:
	var runner_script: Script = load("res://ui/ui_shots_runner.gd") as Script
	var runner: Node = runner_script.new()
	get_tree().root.add_child(runner)
	queue_free()


func _launch_platform_shots() -> void:
	_platform_shots_active = true
	var runner_script: Script = load("res://tools/platform_shots.gd") as Script
	var runner: Node = runner_script.new()
	get_tree().root.add_child(runner)
	queue_free()


func _redirect_to_track() -> void:
	get_tree().change_scene_to_file("res://tracks/meadow_loop/meadow_loop.tscn")


func set_debug_safe_area(rect: Rect2i) -> void:
	_debug_safe_area_override = rect
	RaceHud.debug_safe_area_override = rect
	_apply_safe_margins()
	if _settings_menu != null and _settings_menu._margin != null:
		UiTheme.apply_safe_margins(_settings_menu._margin, 24)


func _apply_safe_margins() -> void:
	if _safe_margin == null:
		return
	var base := 28
	if _debug_safe_area_override.size != Vector2i.ZERO:
		var vp_size := get_viewport_rect().size
		var left := maxi(base, _debug_safe_area_override.position.x + 12)
		var top := maxi(base, _debug_safe_area_override.position.y + 12)
		var right := maxi(base, int(vp_size.x) - _debug_safe_area_override.end.x + 12)
		var bottom := maxi(base, int(vp_size.y) - _debug_safe_area_override.end.y + 12)
		_safe_margin.add_theme_constant_override("margin_left", left)
		_safe_margin.add_theme_constant_override("margin_top", top)
		_safe_margin.add_theme_constant_override("margin_right", right)
		_safe_margin.add_theme_constant_override("margin_bottom", bottom)
	else:
		UiTheme.apply_safe_margins(_safe_margin, base)


func _load_resources() -> void:
	_driver_profiles.clear()
	for path in DRIVER_PROFILE_PATHS:
		var prof := load(path) as DriverProfile
		if prof != null:
			_driver_profiles.append(prof)
	_car_tunings.clear()
	for path in CAR_TUNING_PATHS:
		var tuning := load(path) as CarTuning
		if tuning != null:
			_car_tunings.append(tuning)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var grad := Gradient.new()
	grad.set_color(0, Color(0.09, 0.22, 0.42, 1.0))
	grad.set_color(1, Color(0.04, 0.08, 0.16, 1.0))
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0.5, 0.0)
	grad_tex.fill_to = Vector2(0.5, 1.0)
	grad_tex.width = 64
	grad_tex.height = 256
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.texture = grad_tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(bg)

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_safe_margin)
	_apply_safe_margins()

	var root_box := Control.new()
	root_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_safe_margin.add_child(root_box)

	_title_panel = _build_title_screen()
	root_box.add_child(_title_panel)

	_driver_panel = _build_driver_screen()
	root_box.add_child(_driver_panel)

	_car_panel = _build_car_screen()
	root_box.add_child(_car_panel)

	_track_panel = _build_track_screen()
	root_box.add_child(_track_panel)

	_settings_menu = SettingsMenu.new()
	_settings_menu.closed.connect(_on_settings_closed)
	add_child(_settings_menu)


func _build_title_screen() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var showcase := PreviewStage.new()
	showcase.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	showcase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	showcase.modulate = Color(1.0, 1.0, 1.0, 0.48)
	root.add_child(showcase)
	if not _car_tunings.is_empty():
		var c_idx := clampi(_selected_car, 0, _car_tunings.size() - 1)
		showcase.call_deferred("show_model", _car_tunings[c_idx].model_scene, true)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var logo_script: Script = load("res://ui/racelore_logo.gd") as Script
	if logo_script != null:
		var logo: Control = logo_script.new() as Control
		vbox.add_child(logo)

	var title := UiTheme.make_label("RACELORE", 80, Color(1.0, 0.88, 0.26))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sub := UiTheme.make_label("Cartoon Kart Racing", 26, Color(0.80, 0.90, 1.0))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 18.0)
	vbox.add_child(spacer)

	_race_btn = Button.new()
	_race_btn.text = "RACE"
	UiTheme.style_button(_race_btn, Color(0.18, 0.72, 0.36), Vector2(320.0, 68.0), 28)
	_wire_button_audio(_race_btn)
	_race_btn.pressed.connect(func() -> void: _show_screen(Screen.DRIVER))
	vbox.add_child(_race_btn)

	_settings_btn = Button.new()
	_settings_btn.text = "SETTINGS"
	UiTheme.style_button(_settings_btn, Color(0.24, 0.56, 0.90), Vector2(320.0, 62.0), 24)
	_wire_button_audio(_settings_btn)
	_settings_btn.pressed.connect(func() -> void: _show_screen(Screen.SETTINGS))
	vbox.add_child(_settings_btn)

	var quit_btn := Button.new()
	quit_btn.text = "QUIT"
	UiTheme.style_button(quit_btn, Color(0.76, 0.30, 0.26), Vector2(320.0, 58.0), 22)
	_wire_button_audio(quit_btn)
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	vbox.add_child(quit_btn)

	var hint_row := HBoxContainer.new()
	hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_row.add_theme_constant_override("separation", 8)
	vbox.add_child(hint_row)

	var acc_ic := TextureRect.new()
	acc_ic.custom_minimum_size = Vector2(22.0, 22.0)
	acc_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	acc_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	acc_ic.texture = PromptIcons.get_icon("accept")
	hint_row.add_child(acc_ic)

	var hint := UiTheme.make_label("Select   ", 17, Color(0.76, 0.86, 0.96))
	hint_row.add_child(hint)

	var back_ic := TextureRect.new()
	back_ic.custom_minimum_size = Vector2(22.0, 22.0)
	back_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	back_ic.texture = PromptIcons.get_icon("back")
	hint_row.add_child(back_ic)

	var hint2 := UiTheme.make_label("Back", 17, Color(0.76, 0.86, 0.96))
	hint_row.add_child(hint2)

	var ver_str: String = str(ProjectSettings.get_setting("application/config/version", "0.0.1"))
	var ver_lbl := UiTheme.make_label("v%s" % ver_str, 13, Color(0.68, 0.78, 0.90, 0.75))
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(ver_lbl)

	var pi := PlatformInfo.get_or_create(self)
	if pi != null:
		_title_acc_ic = acc_ic
		_title_back_ic = back_ic
		pi.input_scheme_changed.connect(_on_title_input_scheme_changed)

	return root


var _title_acc_ic: TextureRect
var _title_back_ic: TextureRect


func _on_title_input_scheme_changed(_s: String) -> void:
	if is_instance_valid(_title_acc_ic):
		_title_acc_ic.texture = PromptIcons.get_icon("accept")
	if is_instance_valid(_title_back_ic):
		_title_back_ic.texture = PromptIcons.get_icon("back")


func _build_driver_screen() -> Control:
	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("separation", 16)

	var header := UiTheme.make_label("CHOOSE YOUR DRIVER", 38, Color(1.0, 0.88, 0.26))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(header)

	var hbox := HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 20)
	outer.add_child(hbox)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style())
	hbox.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_vbox)

	_driver_preview = PreviewStage.new()
	_driver_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_driver_preview.custom_minimum_size = Vector2(280.0, 240.0)
	left_vbox.add_child(_driver_preview)

	_driver_name_lbl = UiTheme.make_label("Nib", 32, Color.WHITE)
	left_vbox.add_child(_driver_name_lbl)

	_driver_role_lbl = UiTheme.make_label("Fox Courier", 20, Color(0.75, 0.88, 1.0))
	left_vbox.add_child(_driver_role_lbl)

	_driver_ability_lbl = UiTheme.make_label("Ability: Slipstream Dash", 22, Color(0.35, 0.90, 1.0))
	left_vbox.add_child(_driver_ability_lbl)

	_driver_desc_lbl = UiTheme.make_label("", 18, Color(0.88, 0.93, 1.0))
	_driver_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_vbox.add_child(_driver_desc_lbl)

	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style())
	hbox.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 16)
	right_panel.add_child(right_vbox)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	right_vbox.add_child(grid)

	_driver_btns.clear()
	for i in range(_driver_profiles.size()):
		var prof := _driver_profiles[i]
		var btn := Button.new()
		btn.text = prof.display_name
		btn.icon = UiTheme.make_driver_portrait(prof.driver_id)
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.expand_icon = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		UiTheme.style_button(btn, Color(0.24, 0.56, 0.90), Vector2(160.0, 64.0), 24)
		_wire_button_audio(btn)
		var idx := i
		btn.pressed.connect(func() -> void: _select_driver(idx))
		grid.add_child(btn)
		_driver_btns.append(btn)

	var opts_row := HBoxContainer.new()
	opts_row.add_theme_constant_override("separation", 10)
	right_vbox.add_child(opts_row)

	_track_diff_btn = Button.new()
	_track_diff_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_track_diff_btn, Color(0.28, 0.50, 0.82), Vector2(120.0, 50.0), 17)
	_wire_button_audio(_track_diff_btn)
	_track_diff_btn.pressed.connect(func() -> void:
		GameSettings.ai_difficulty = (GameSettings.ai_difficulty + 1) % 3
		_refresh_race_options()
	)
	opts_row.add_child(_track_diff_btn)

	_track_laps_btn = Button.new()
	_track_laps_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_track_laps_btn, Color(0.28, 0.50, 0.82), Vector2(100.0, 50.0), 17)
	_wire_button_audio(_track_laps_btn)
	_track_laps_btn.pressed.connect(func() -> void:
		var lap_choices: Array[int] = [1, 3, 5]
		var cur_i: int = lap_choices.find(GameSettings.race_laps)
		GameSettings.race_laps = lap_choices[(cur_i + 1) % lap_choices.size()]
		_refresh_race_options()
	)
	opts_row.add_child(_track_laps_btn)

	_track_mode_btn = Button.new()
	_track_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_track_mode_btn, Color(0.28, 0.50, 0.82), Vector2(130.0, 50.0), 17)
	_wire_button_audio(_track_mode_btn)
	_track_mode_btn.pressed.connect(func() -> void:
		GameSettings.time_trial_mode = not GameSettings.time_trial_mode
		_refresh_race_options()
	)
	opts_row.add_child(_track_mode_btn)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 16)
	right_vbox.add_child(nav)

	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(back_btn, Color(0.45, 0.48, 0.56), Vector2(140.0, 60.0), 22)
	_wire_button_audio(back_btn)
	back_btn.pressed.connect(func() -> void: _show_screen(Screen.TITLE))
	nav.add_child(back_btn)

	_driver_next_btn = Button.new()
	_driver_next_btn.text = "NEXT: CAR"
	_driver_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_driver_next_btn, Color(0.18, 0.72, 0.36), Vector2(180.0, 60.0), 22)
	_wire_button_audio(_driver_next_btn)
	_driver_next_btn.pressed.connect(func() -> void: _show_screen(Screen.CAR))
	nav.add_child(_driver_next_btn)

	return outer


func _build_car_screen() -> Control:
	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("separation", 16)

	var header := UiTheme.make_label("CHOOSE YOUR CAR", 38, Color(1.0, 0.88, 0.26))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(header)

	var hbox := HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 20)
	outer.add_child(hbox)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style())
	hbox.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vbox)

	_car_preview = PreviewStage.new()
	_car_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_car_preview.custom_minimum_size = Vector2(280.0, 210.0)
	left_vbox.add_child(_car_preview)

	_car_name_lbl = UiTheme.make_label("Buggy", 30, Color.WHITE)
	left_vbox.add_child(_car_name_lbl)

	_car_quirk_lbl = UiTheme.make_label("Quirk: Landing Boost", 20, Color(1.0, 0.78, 0.30))
	left_vbox.add_child(_car_quirk_lbl)

	_car_desc_lbl = UiTheme.make_label("", 17, Color(0.88, 0.93, 1.0))
	_car_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_vbox.add_child(_car_desc_lbl)

	_car_stat_bars.clear()
	var stat_names := ["Top Speed", "Acceleration", "Handling", "Weight"]
	for sname in stat_names:
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 10)
		var slbl := UiTheme.make_label(sname, 16, Color(0.82, 0.90, 1.0))
		slbl.custom_minimum_size = Vector2(115.0, 22.0)
		srow.add_child(slbl)
		var bar := ProgressBar.new()
		bar.max_value = 100.0
		bar.value = 60.0
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(120.0, 18.0)
		srow.add_child(bar)
		left_vbox.add_child(srow)
		_car_stat_bars.append(bar)

	_car_paint_btn = Button.new()
	_car_paint_btn.text = "Paint: " + GameSettings.PAINT_VARIANT_NAMES[clampi(GameSettings.car_paint_variant, 0, 2)]
	UiTheme.style_button(_car_paint_btn, Color(0.32, 0.44, 0.72), Vector2(180.0, 44.0), 18)
	_wire_button_audio(_car_paint_btn)
	_car_paint_btn.pressed.connect(func() -> void:
		GameSettings.car_paint_variant = (GameSettings.car_paint_variant + 1) % 3
		GameSettings.save_to()
		_select_car(_selected_car)
	)
	left_vbox.add_child(_car_paint_btn)

	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style())
	hbox.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 16)
	right_panel.add_child(right_vbox)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	right_vbox.add_child(grid)

	_car_btns.clear()
	for i in range(_car_tunings.size()):
		var tuning := _car_tunings[i]
		var btn := Button.new()
		btn.text = tuning.display_name
		btn.icon = UiTheme.make_car_badge(tuning.car_id)
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.expand_icon = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		UiTheme.style_button(btn, Color(0.24, 0.56, 0.90), Vector2(160.0, 64.0), 24)
		_wire_button_audio(btn)
		var idx := i
		btn.pressed.connect(func() -> void: _select_car(idx))
		grid.add_child(btn)
		_car_btns.append(btn)

	var opts_row := HBoxContainer.new()
	opts_row.add_theme_constant_override("separation", 10)
	right_vbox.add_child(opts_row)

	_track_diff_btn = Button.new()
	_track_diff_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_track_diff_btn, Color(0.28, 0.50, 0.82), Vector2(120.0, 50.0), 17)
	_wire_button_audio(_track_diff_btn)
	_track_diff_btn.pressed.connect(func() -> void:
		GameSettings.ai_difficulty = (GameSettings.ai_difficulty + 1) % 3
		_refresh_race_options()
	)
	opts_row.add_child(_track_diff_btn)

	_track_laps_btn = Button.new()
	_track_laps_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_track_laps_btn, Color(0.28, 0.50, 0.82), Vector2(100.0, 50.0), 17)
	_wire_button_audio(_track_laps_btn)
	_track_laps_btn.pressed.connect(func() -> void:
		var lap_choices: Array[int] = [1, 3, 5]
		var cur_i: int = lap_choices.find(GameSettings.race_laps)
		GameSettings.race_laps = lap_choices[(cur_i + 1) % lap_choices.size()]
		_refresh_race_options()
	)
	opts_row.add_child(_track_laps_btn)

	_track_mode_btn = Button.new()
	_track_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_track_mode_btn, Color(0.28, 0.50, 0.82), Vector2(130.0, 50.0), 17)
	_wire_button_audio(_track_mode_btn)
	_track_mode_btn.pressed.connect(func() -> void:
		GameSettings.time_trial_mode = not GameSettings.time_trial_mode
		_refresh_race_options()
	)
	opts_row.add_child(_track_mode_btn)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 16)
	right_vbox.add_child(nav)

	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(back_btn, Color(0.45, 0.48, 0.56), Vector2(140.0, 60.0), 22)
	_wire_button_audio(back_btn)
	back_btn.pressed.connect(func() -> void: _show_screen(Screen.DRIVER))
	nav.add_child(back_btn)

	_car_next_btn = Button.new()
	_car_next_btn.text = "NEXT: TRACK"
	_car_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_car_next_btn, Color(0.18, 0.72, 0.36), Vector2(180.0, 60.0), 22)
	_wire_button_audio(_car_next_btn)
	_car_next_btn.pressed.connect(func() -> void: _show_screen(Screen.TRACK))
	nav.add_child(_car_next_btn)

	return outer


func _build_track_screen() -> Control:
	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("separation", 16)

	var header := UiTheme.make_label("SELECT TRACK", 38, Color(1.0, 0.88, 0.26))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(header)

	var hbox := HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 20)
	outer.add_child(hbox)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style())
	hbox.add_child(left_panel)

	var card_vbox := VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 10)
	left_panel.add_child(card_vbox)

	_track_preview_tex = TextureRect.new()
	_track_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_track_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_track_preview_tex.custom_minimum_size = Vector2(360.0, 220.0)
	_track_preview_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_vbox.add_child(_track_preview_tex)

	_track_name_lbl = UiTheme.make_label("Meadow Loop", 30, Color.WHITE)
	card_vbox.add_child(_track_name_lbl)

	_track_desc_lbl = UiTheme.make_label("", 18, Color(0.86, 0.93, 1.0))
	_track_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_vbox.add_child(_track_desc_lbl)

	_track_stats_lbl = UiTheme.make_label("", 18, Color(0.45, 0.92, 0.65))
	card_vbox.add_child(_track_stats_lbl)

	_track_records_lbl = UiTheme.make_label("Best Lap: --:--.--   |   Best Race: --:--.--", 17, Color(1.0, 0.90, 0.36))
	card_vbox.add_child(_track_records_lbl)

	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style())
	hbox.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 14)
	right_panel.add_child(right_vbox)

	_track_btns.clear()
	for i: int in TRACKS.size():
		var td: Dictionary = TRACKS[i]
		var btn := Button.new()
		btn.text = str(td["name"])
		btn.icon = _load_tex_fallback(str(td["preview"]))
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.expand_icon = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		UiTheme.style_button(btn, td["accent"] as Color, Vector2(220.0, 86.0), 24)
		_wire_button_audio(btn)
		var idx: int = i
		btn.pressed.connect(func() -> void: _select_track(idx))
		right_vbox.add_child(btn)
		_track_btns.append(btn)

	var opts_row := HBoxContainer.new()
	opts_row.add_theme_constant_override("separation", 10)
	right_vbox.add_child(opts_row)

	_track_diff_btn = Button.new()
	_track_diff_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_track_diff_btn, Color(0.28, 0.50, 0.82), Vector2(120.0, 50.0), 17)
	_wire_button_audio(_track_diff_btn)
	_track_diff_btn.pressed.connect(func() -> void:
		GameSettings.ai_difficulty = (GameSettings.ai_difficulty + 1) % 3
		_refresh_race_options()
	)
	opts_row.add_child(_track_diff_btn)

	_track_laps_btn = Button.new()
	_track_laps_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_track_laps_btn, Color(0.28, 0.50, 0.82), Vector2(100.0, 50.0), 17)
	_wire_button_audio(_track_laps_btn)
	_track_laps_btn.pressed.connect(func() -> void:
		var lap_choices: Array[int] = [1, 3, 5]
		var cur_i: int = lap_choices.find(GameSettings.race_laps)
		GameSettings.race_laps = lap_choices[(cur_i + 1) % lap_choices.size()]
		_refresh_race_options()
	)
	opts_row.add_child(_track_laps_btn)

	_track_mode_btn = Button.new()
	_track_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_track_mode_btn, Color(0.28, 0.50, 0.82), Vector2(130.0, 50.0), 17)
	_wire_button_audio(_track_mode_btn)
	_track_mode_btn.pressed.connect(func() -> void:
		GameSettings.time_trial_mode = not GameSettings.time_trial_mode
		_refresh_race_options()
	)
	opts_row.add_child(_track_mode_btn)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 16)
	right_vbox.add_child(nav)

	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(back_btn, Color(0.45, 0.48, 0.56), Vector2(140.0, 62.0), 22)
	_wire_button_audio(back_btn)
	back_btn.pressed.connect(func() -> void: _show_screen(Screen.CAR))
	nav.add_child(back_btn)

	_track_start_btn = Button.new()
	_track_start_btn.text = "START RACE"
	_track_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_track_start_btn, Color(0.18, 0.72, 0.36), Vector2(200.0, 62.0), 24)
	_wire_button_audio(_track_start_btn)
	_track_start_btn.pressed.connect(_start_race)
	nav.add_child(_track_start_btn)

	return outer


func _wire_button_audio(btn: Button) -> void:
	btn.focus_entered.connect(func() -> void:
		var am := AudioManager.get_or_create(self)
		if am != null:
			am.play_ui_focus()
	)
	btn.pressed.connect(func() -> void:
		var am := AudioManager.get_or_create(self)
		if am != null:
			am.play_ui_click()
	)


func _show_screen(screen: int) -> void:
	_current_screen = screen
	_title_panel.visible = (screen == Screen.TITLE)
	_driver_panel.visible = (screen == Screen.DRIVER)
	_car_panel.visible = (screen == Screen.CAR)
	_track_panel.visible = (screen == Screen.TRACK)
	if screen == Screen.SETTINGS:
		_settings_menu.open_menu()
	else:
		_settings_menu.visible = false

	match screen:
		Screen.TITLE:
			_race_btn.call_deferred("grab_focus")
		Screen.DRIVER:
			_select_driver(_selected_driver)
			_driver_next_btn.call_deferred("grab_focus")
		Screen.CAR:
			_select_car(_selected_car)
			_car_next_btn.call_deferred("grab_focus")
		Screen.TRACK:
			_select_track(_selected_track)
			_track_start_btn.call_deferred("grab_focus")


func show_screen_for_capture(screen: int) -> void:
	_show_screen(screen)


func _select_driver(idx: int) -> void:
	if _driver_profiles.is_empty():
		return
	_selected_driver = clampi(idx, 0, _driver_profiles.size() - 1)
	GameSettings.last_driver_index = _selected_driver
	GameSettings.save_to()
	var prof := _driver_profiles[_selected_driver]
	_driver_name_lbl.text = prof.display_name
	var lore: Array = DRIVER_LORE.get(prof.driver_id, ["Racer", ""])
	_driver_role_lbl.text = str(lore[0])
	if prof.ability_data != null:
		_driver_ability_lbl.text = "Ability: %s (%.0fs cooldown)" % [prof.ability_data.display_name, prof.ability_data.cooldown]
	else:
		_driver_ability_lbl.text = "Ability: None"
	_driver_desc_lbl.text = str(lore[1])
	_driver_preview.show_model(prof.model_scene, false)
	for i in range(_driver_btns.size()):
		var accent := Color(0.95, 0.65, 0.16) if i == _selected_driver else Color(0.24, 0.56, 0.90)
		UiTheme.style_button(_driver_btns[i], accent, Vector2(160.0, 64.0), 24)


func _select_car(idx: int) -> void:
	if _car_tunings.is_empty():
		return
	_selected_car = clampi(idx, 0, _car_tunings.size() - 1)
	GameSettings.last_car_index = _selected_car
	GameSettings.save_to()
	var tuning := _car_tunings[_selected_car]
	_car_name_lbl.text = tuning.display_name
	var quirk: Array = CAR_QUIRKS.get(tuning.car_id, ["Balanced", ""])
	_car_quirk_lbl.text = "Quirk: " + str(quirk[0])
	_car_desc_lbl.text = str(quirk[1])
	_car_preview.show_model(tuning.model_scene, true)
	ToonShaderHelper.apply_car_paint_variant(_car_preview.get_model_instance(), GameSettings.car_paint_variant, true)
	if _car_paint_btn != null:
		_car_paint_btn.text = "Paint: " + GameSettings.PAINT_VARIANT_NAMES[clampi(GameSettings.car_paint_variant, 0, 2)]

	if _car_stat_bars.size() == 4:
		_car_stat_bars[0].value = clampf((tuning.max_speed - 25.0) / 11.0 * 100.0, 20.0, 100.0)
		_car_stat_bars[1].value = clampf((tuning.acceleration - 20.0) / 14.0 * 100.0, 20.0, 100.0)
		_car_stat_bars[2].value = clampf((tuning.turn_speed - 1.8) / 1.2 * 100.0, 20.0, 100.0)
		_car_stat_bars[3].value = clampf((tuning.mass - 90.0) / 80.0 * 100.0, 20.0, 100.0)

	for i in range(_car_btns.size()):
		var accent := Color(0.95, 0.65, 0.16) if i == _selected_car else Color(0.24, 0.56, 0.90)
		UiTheme.style_button(_car_btns[i], accent, Vector2(160.0, 64.0), 24)


func _load_tex_fallback(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t != null:
			return t
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null:
			return ImageTexture.create_from_image(img)
	return null


func _refresh_race_options() -> void:
	if _track_diff_btn != null:
		_track_diff_btn.text = "AI: " + GameSettings.DIFFICULTY_NAMES[clampi(GameSettings.ai_difficulty, 0, 2)]
		_track_diff_btn.disabled = GameSettings.time_trial_mode
	if _track_laps_btn != null:
		_track_laps_btn.text = "Laps: %d" % GameSettings.race_laps
	if _track_mode_btn != null:
		_track_mode_btn.text = "Time Trial" if GameSettings.time_trial_mode else "8-Car Race"


func _select_track(idx: int) -> void:
	_selected_track = clampi(idx, 0, TRACKS.size() - 1)
	GameSettings.last_track_index = _selected_track
	GameSettings.save_to()
	var td: Dictionary = TRACKS[_selected_track]
	_track_name_lbl.text = str(td["name"])
	_track_desc_lbl.text = str(td["desc"])
	_track_stats_lbl.text = str(td["stats"])
	if _track_records_lbl != null and _selected_car < _car_tunings.size():
		var tid: String = str(td["id"])
		var cid: String = _car_tunings[_selected_car].car_id
		var bl: String = GameSettings.format_time_short(GameSettings.get_best_lap(tid, cid))
		var br: String = GameSettings.format_time_short(GameSettings.get_best_race(tid, cid))
		_track_records_lbl.text = "Best Lap (%s): %s   |   Best Race: %s" % [_car_tunings[_selected_car].display_name, bl, br]
	_refresh_race_options()
	_track_preview_tex.texture = _load_tex_fallback(str(td["preview"]))
	for i: int in _track_btns.size():
		var accent: Color = Color(0.95, 0.65, 0.16) if i == _selected_track else (TRACKS[i]["accent"] as Color)
		UiTheme.style_button(_track_btns[i], accent, Vector2(220.0, 86.0), 24)


func _start_race() -> void:
	GameSettings.last_driver_index = _selected_driver
	GameSettings.last_car_index = _selected_car
	GameSettings.last_track_index = _selected_track
	GameSettings.save_to()
	if _driver_preview != null and is_instance_valid(_driver_preview):
		_driver_preview.queue_free()
	if _car_preview != null and is_instance_valid(_car_preview):
		_car_preview.queue_free()
	var scene_path: String = str(TRACKS[_selected_track]["scene"])
	get_tree().change_scene_to_file(scene_path)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		GameSettings.save_to()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		match _current_screen:
			Screen.SETTINGS:
				if _settings_menu != null:
					_settings_menu.visible = false
				_show_screen(Screen.TITLE)
			Screen.TRACK:
				_show_screen(Screen.CAR)
			Screen.CAR:
				_show_screen(Screen.DRIVER)
			Screen.DRIVER:
				_show_screen(Screen.TITLE)
			Screen.TITLE:
				get_tree().quit()


func _on_settings_closed() -> void:
	_show_screen(Screen.TITLE)
	_settings_btn.call_deferred("grab_focus")


func _unhandled_input(event: InputEvent) -> void:
	if _current_screen == Screen.SETTINGS:
		return
	var back_pressed := event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")
	if not back_pressed and event is InputEventKey:
		var ke := event as InputEventKey
		back_pressed = ke.pressed and not ke.echo and ke.keycode == KEY_BACK
	if back_pressed:
		var am := AudioManager.get_or_create(self)
		if am != null:
			am.play_ui_back()
		match _current_screen:
			Screen.DRIVER:
				_show_screen(Screen.TITLE)
			Screen.CAR:
				_show_screen(Screen.DRIVER)
			Screen.TRACK:
				_show_screen(Screen.CAR)
		get_viewport().set_input_as_handled()
