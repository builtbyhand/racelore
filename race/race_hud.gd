class_name RaceHud
extends CanvasLayer

const RADIAL_VIGNETTE_SHADER: Shader = preload("res://shaders/radial_vignette.gdshader")
const BOOST_EDGE_BLUR_SHADER: Shader = preload("res://shaders/boost_edge_blur.gdshader")
const PromptIcons := preload("res://ui/prompt_icons.gd")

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
var _pos_big_lbl: Label
var _pos_tot_lbl: Label
var _pos_row: HBoxContainer
var _lap_label: Label
var _time_label: Label
var _speed_label: Label
var _ability_label: Label
var _ability_icon: TextureRect
var _ability_bar: ProgressBar
var _item_label: Label
var _item_icon: TextureRect
var _center_label: Label
var _wrong_way_label: Label

# Top race progress bar with driver portraits
var _prog_panel: PanelContainer
var _prog_track: Control
var _prog_markers: Array[TextureRect] = []
var _prog_racers: Array[RacerState] = []
var _prog_total_dist: float = 1000.0

# Floating rival rank tags
var _rival_layer: Control
var _rival_labels: Array[Label] = []

# Event banner & achievement toast
var _banner_panel: PanelContainer
var _banner_lbl: Label
var _banner_timer: float = 0.0
var _toast_panel: PanelContainer
var _toast_title: Label
var _toast_desc: Label
var _toast_timer: float = 0.0

# Results screen
var _results_backdrop: ColorRect
var _results_panel: PanelContainer
var _results_thumb: TextureRect
var _results_rating_lbl: Label
var _results_rows_box: VBoxContainer
var _results_records_lbl: Label
var _restart_btn: Button
var _menu_btn: Button

var _tutorial_panel: PanelContainer
var _touch_mode_saved: bool = false
var _hit_flash: ColorRect
var _vignette_rect: ColorRect
var _vignette_mat: ShaderMaterial
var _edge_blur_rect: ColorRect
var _edge_blur_mat: ShaderMaterial
var _speed_lines: Control
var _hit_flash_alpha: float = 0.0
var _speed_line_intensity: float = 0.0
var _last_pos_shown: int = -1
var _last_cd_text: String = ""
var _track_id: String = "meadow"


func _ready() -> void:
	_build_ui()
	apply_safe_area()
	if get_viewport() != null:
		get_viewport().size_changed.connect(apply_safe_area)
	var pi := PlatformInfo.get_or_create(self)
	if pi != null and not pi.input_scheme_changed.is_connected(_on_input_scheme_changed):
		pi.input_scheme_changed.connect(_on_input_scheme_changed)


func set_track_id(tid: String) -> void:
	_track_id = tid


func _build_ui() -> void:
	_rival_layer = Control.new()
	_rival_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rival_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rival_layer)
	for _i: int in 8:
		var rl := _make_label(20, Color.WHITE)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.visible = false
		_rival_layer.add_child(rl)
		_rival_labels.append(rl)

	_top_box = VBoxContainer.new()
	_top_box.position = Vector2(20.0, 14.0)
	_top_box.add_theme_constant_override("separation", 4)
	add_child(_top_box)

	var tl_panel := PanelContainer.new()
	tl_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.10, 0.18, 0.78), Color(0.35, 0.72, 1.0, 0.78)))
	_top_box.add_child(tl_panel)

	var tl_vbox := VBoxContainer.new()
	tl_vbox.add_theme_constant_override("separation", 2)
	tl_panel.add_child(tl_vbox)

	_pos_row = HBoxContainer.new()
	_pos_row.add_theme_constant_override("separation", 4)
	tl_vbox.add_child(_pos_row)

	_pos_big_lbl = _make_label(52, Color(1.0, 0.90, 0.22))
	_pos_big_lbl.text = "1"
	_pos_row.add_child(_pos_big_lbl)

	_pos_tot_lbl = _make_label(22, Color(0.88, 0.94, 1.0))
	_pos_tot_lbl.text = "/ 8"
	_pos_tot_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	_pos_row.add_child(_pos_tot_lbl)

	_lap_label = _make_label(22, Color.WHITE)
	_time_label = _make_label(20, Color(0.90, 0.96, 1.0))
	_speed_label = _make_label(18, Color(0.75, 0.95, 0.85))
	tl_vbox.add_child(_lap_label)
	tl_vbox.add_child(_time_label)
	tl_vbox.add_child(_speed_label)

	_minimap = TrackMinimap.new()
	_minimap.custom_minimum_size = Vector2(114.0, 114.0)
	_minimap.size = Vector2(114.0, 114.0)
	_top_box.add_child(_minimap)

	# Top center race progress bar with start/finish flags and driver portraits
	_prog_panel = PanelContainer.new()
	_prog_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_prog_panel.offset_left = -230.0
	_prog_panel.offset_right = 230.0
	_prog_panel.offset_top = 10.0
	_prog_panel.offset_bottom = 60.0
	_prog_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.10, 0.18, 0.82), Color(0.38, 0.72, 1.0, 0.80)))
	add_child(_prog_panel)

	var prog_hbox := HBoxContainer.new()
	prog_hbox.add_theme_constant_override("separation", 6)
	_prog_panel.add_child(prog_hbox)

	var s_flag := _make_label(14, Color(0.45, 1.0, 0.55))
	s_flag.text = "START"
	prog_hbox.add_child(s_flag)

	_prog_track = Control.new()
	_prog_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prog_track.custom_minimum_size = Vector2(280.0, 38.0)
	_prog_track.draw.connect(_draw_progress_rail)
	prog_hbox.add_child(_prog_track)

	var f_flag := _make_label(14, Color(1.0, 0.88, 0.25))
	f_flag.text = "FIN"
	prog_hbox.add_child(f_flag)

	_tr_panel = PanelContainer.new()
	_tr_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tr_panel.offset_left = -260.0
	_tr_panel.offset_right = -20.0
	_tr_panel.offset_top = 16.0
	_tr_panel.offset_bottom = 128.0
	_tr_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.10, 0.18, 0.80), Color(0.38, 0.72, 1.0, 0.80)))
	add_child(_tr_panel)

	var tr_box := VBoxContainer.new()
	tr_box.add_theme_constant_override("separation", 5)
	_tr_panel.add_child(tr_box)

	var ab_row := HBoxContainer.new()
	ab_row.add_theme_constant_override("separation", 6)
	tr_box.add_child(ab_row)

	_ability_icon = TextureRect.new()
	_ability_icon.custom_minimum_size = Vector2(22.0, 22.0)
	_ability_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ability_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ability_icon.texture = PromptIcons.get_icon("ability")
	ab_row.add_child(_ability_icon)

	_ability_label = _make_label(17, Color(0.85, 0.95, 1.0))
	_ability_label.text = "Ability: READY"
	ab_row.add_child(_ability_label)

	_ability_bar = ProgressBar.new()
	_ability_bar.min_value = 0.0
	_ability_bar.max_value = 1.0
	_ability_bar.value = 1.0
	_ability_bar.show_percentage = false
	_ability_bar.custom_minimum_size = Vector2(205.0, 12.0)
	tr_box.add_child(_ability_bar)

	var it_row := HBoxContainer.new()
	it_row.add_theme_constant_override("separation", 6)
	tr_box.add_child(it_row)

	_item_icon = TextureRect.new()
	_item_icon.custom_minimum_size = Vector2(22.0, 22.0)
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_icon.texture = PromptIcons.get_icon("item")
	it_row.add_child(_item_icon)

	_item_label = _make_label(17, Color(1.0, 0.90, 0.30))
	_item_label.text = "Item: None"
	it_row.add_child(_item_label)

	_pause_btn = Button.new()
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.text = "||"
	UiTheme.style_button(_pause_btn, Color(0.20, 0.34, 0.56), Vector2(54.0, 44.0), 18)
	_pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_btn.offset_left = -324.0
	_pause_btn.offset_right = -270.0
	_pause_btn.offset_top = 16.0
	_pause_btn.offset_bottom = 60.0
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

	_center_label = _make_label(84, Color(1.0, 0.92, 0.20))
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_label.set_anchors_preset(Control.PRESET_CENTER)
	_center_label.offset_left = -240.0
	_center_label.offset_right = 240.0
	_center_label.offset_top = -130.0
	_center_label.offset_bottom = 20.0
	_center_label.visible = false
	add_child(_center_label)

	_wrong_way_label = _make_label(40, Color(1.0, 0.25, 0.20))
	_wrong_way_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wrong_way_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wrong_way_label.offset_left = -200.0
	_wrong_way_label.offset_right = 200.0
	_wrong_way_label.offset_top = 64.0
	_wrong_way_label.offset_bottom = 120.0
	_wrong_way_label.text = "WRONG WAY!"
	_wrong_way_label.visible = false
	add_child(_wrong_way_label)

	# Event banner (Perfect Start, Big Air, Drift Master, etc.)
	_banner_panel = PanelContainer.new()
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_panel.offset_left = -180.0
	_banner_panel.offset_right = 180.0
	_banner_panel.offset_top = 64.0
	_banner_panel.offset_bottom = 112.0
	_banner_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.08, 0.12, 0.22, 0.90), Color(1.0, 0.85, 0.22, 0.95)))
	_banner_panel.visible = false
	add_child(_banner_panel)

	_banner_lbl = _make_label(24, Color(1.0, 0.92, 0.26))
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_panel.add_child(_banner_lbl)

	# Achievement toast (slides in at top-right below ability panel without blocking center)
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toast_panel.offset_left = -280.0
	_toast_panel.offset_right = -20.0
	_toast_panel.offset_top = 140.0
	_toast_panel.offset_bottom = 204.0
	_toast_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.08, 0.18, 0.14, 0.92), Color(0.30, 0.96, 0.58, 0.95)))
	_toast_panel.visible = false
	add_child(_toast_panel)

	var toast_box := VBoxContainer.new()
	toast_box.add_theme_constant_override("separation", 2)
	_toast_panel.add_child(toast_box)
	_toast_title = _make_label(16, Color(0.42, 1.0, 0.65))
	_toast_desc = _make_label(14, Color.WHITE)
	toast_box.add_child(_toast_title)
	toast_box.add_child(_toast_desc)

	_build_results_ui()

	_touch_controls = TouchControls.new()
	_touch_controls.visible = PlatformInfo.get_input_scheme() == PlatformInfo.SCHEME_TOUCH or ("--touch" in OS.get_cmdline_user_args())
	add_child(_touch_controls)
	move_child(_touch_controls, 0)

	_edge_blur_rect = ColorRect.new()
	_edge_blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edge_blur_mat = ShaderMaterial.new()
	_edge_blur_mat.shader = BOOST_EDGE_BLUR_SHADER
	_edge_blur_mat.set_shader_parameter("intensity", 0.0)
	_edge_blur_rect.material = _edge_blur_mat
	_edge_blur_rect.visible = false
	add_child(_edge_blur_rect)

	_vignette_rect = ColorRect.new()
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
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


func _build_results_ui() -> void:
	_results_backdrop = ColorRect.new()
	_results_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_results_backdrop.color = Color(0.02, 0.04, 0.08, 0.80)
	_results_backdrop.visible = false
	add_child(_results_backdrop)

	_results_panel = PanelContainer.new()
	_results_panel.set_anchors_preset(Control.PRESET_CENTER)
	_results_panel.offset_left = -380.0
	_results_panel.offset_right = 380.0
	_results_panel.offset_top = -275.0
	_results_panel.offset_bottom = 275.0
	_results_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.09, 0.16, 0.97), Color(1.0, 0.85, 0.24, 0.95)))
	_results_panel.visible = false
	add_child(_results_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_results_panel.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	vbox.add_child(top_row)

	_results_thumb = TextureRect.new()
	_results_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_results_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_results_thumb.custom_minimum_size = Vector2(140.0, 82.0)
	top_row.add_child(_results_thumb)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title_box)

	var title := _make_label(28, Color.WHITE)
	title.text = "RACE RESULTS"
	title_box.add_child(title)

	_results_rating_lbl = _make_label(34, Color(1.0, 0.90, 0.24))
	_results_rating_lbl.text = "CHAMPION!"
	title_box.add_child(_results_rating_lbl)

	_results_rows_box = VBoxContainer.new()
	_results_rows_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_results_rows_box)

	_results_records_lbl = _make_label(18, Color(0.45, 0.95, 0.65))
	_results_records_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_results_records_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 16)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	_restart_btn = Button.new()
	_restart_btn.text = "Restart Race"
	UiTheme.style_button(_restart_btn, Color(0.24, 0.56, 0.90), Vector2(190.0, 52.0), 20)
	_restart_btn.pressed.connect(func() -> void:
		restart_requested.emit()
	)
	btn_row.add_child(_restart_btn)

	_menu_btn = Button.new()
	_menu_btn.text = "Continue"
	UiTheme.style_button(_menu_btn, Color(0.18, 0.72, 0.36), Vector2(190.0, 52.0), 20)
	_menu_btn.pressed.connect(func() -> void:
		main_menu_requested.emit()
	)
	btn_row.add_child(_menu_btn)


func _process(delta: float) -> void:
	if _hit_flash_alpha > 0.0 and _hit_flash != null:
		_hit_flash_alpha = maxf(0.0, _hit_flash_alpha - delta * 1.8)
		_hit_flash.color.a = _hit_flash_alpha
	if _speed_lines != null and _speed_lines.visible:
		_speed_lines.queue_redraw()
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and _banner_panel != null:
			_banner_panel.visible = false
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false
	_update_progress_bar_markers()
	_update_rival_rank_tags()


func trigger_hit_flash() -> void:
	_hit_flash_alpha = 0.36
	if _hit_flash != null:
		_hit_flash.color.a = _hit_flash_alpha


func show_event_banner(text: String, col: Color = Color(1.0, 0.92, 0.26), dur: float = 2.0) -> void:
	if _banner_panel == null or _banner_lbl == null:
		return
	_banner_lbl.text = text
	_banner_lbl.add_theme_color_override("font_color", col)
	_banner_panel.visible = true
	_banner_timer = dur
	_banner_panel.pivot_offset = _banner_panel.size * 0.5
	_banner_panel.scale = Vector2(0.72, 0.72)
	var tw := create_tween()
	tw.tween_property(_banner_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var am := AudioManager.get_or_create(self)
	if am != null and DisplayServer.get_name() != "headless":
		am.play_banner_swish()


func show_toast(title_str: String, desc_str: String, dur: float = 2.8) -> void:
	if _toast_panel == null:
		return
	_toast_title.text = title_str
	_toast_desc.text = desc_str
	_toast_panel.visible = true
	_toast_timer = dur


func update_speed_lines(active: bool, intensity: float) -> void:
	_speed_line_intensity = clampf(intensity, 0.0, 1.0)
	var show: bool = active and _speed_line_intensity > 0.05
	if _speed_lines != null:
		_speed_lines.visible = show
	if _vignette_rect != null:
		_vignette_rect.visible = show
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("intensity", _speed_line_intensity if show else 0.0)
	var use_blur: bool = show and QualityManager.get_effect_detail() >= 2
	if _edge_blur_rect != null:
		_edge_blur_rect.visible = use_blur
	if _edge_blur_mat != null:
		_edge_blur_mat.set_shader_parameter("intensity", _speed_line_intensity if use_blur else 0.0)


func _draw_speed_lines() -> void:
	if _speed_lines == null:
		return
	var sz: Vector2 = _speed_lines.get_viewport_rect().size
	var center: Vector2 = sz * 0.5
	var t_off: float = float(Time.get_ticks_msec()) * 0.015
	var count: int = 28
	for i: int in count:
		var ang: float = float(i) * (TAU / float(count)) + sin(t_off + float(i)) * 0.025
		var dir := Vector2(cos(ang), sin(ang))
		var inner_r: float = sz.length() * (0.43 + 0.03 * sin(t_off * 2.0 + float(i) * 1.7))
		var outer_r: float = sz.length() * 0.58
		var col := Color(1.0, 1.0, 1.0, 0.45 * _speed_line_intensity)
		_speed_lines.draw_line(center + dir * inner_r, center + dir * outer_r, col, 2.5)


func _draw_progress_rail() -> void:
	if _prog_track == null:
		return
	var w: float = _prog_track.size.x
	var cy: float = _prog_track.size.y * 0.5
	_prog_track.draw_line(Vector2(10.0, cy), Vector2(w - 10.0, cy), Color(0.32, 0.46, 0.68, 0.85), 4.0)
	for i: int in mini(_prog_racers.size(), _prog_markers.size()):
		if _prog_racers[i].is_player:
			var m: TextureRect = _prog_markers[i]
			var center: Vector2 = m.position + m.size * 0.5
			_prog_track.draw_circle(center, 18.0, Color(1.0, 0.86, 0.16, 0.28))
			_prog_track.draw_arc(center, 17.5, 0.0, TAU, 24, Color(1.0, 0.90, 0.20, 1.0), 3.0)


func _update_progress_bar_markers() -> void:
	if _prog_track == null or _prog_racers.is_empty():
		return
	var w: float = maxf(_prog_track.size.x - 36.0, 40.0)
	var cy: float = _prog_track.size.y * 0.5
	var placed_x: Array[float] = []
	for i: int in mini(_prog_racers.size(), _prog_markers.size()):
		var rs: RacerState = _prog_racers[i]
		var frac: float = 1.0 if rs.finished else clampf(rs.progress / maxf(_prog_total_dist, 1.0), 0.0, 1.0)
		var px: float = 16.0 + frac * w
		var y_stagger: float = 0.0
		var near_count: int = 0
		for prev_x: float in placed_x:
			if absf(px - prev_x) < 18.0:
				near_count += 1
		if near_count > 0:
			px += float(near_count) * 4.5
			y_stagger = -5.5 if (near_count % 2) == 1 else 5.5
		placed_x.append(px)
		var half_sz: float = _prog_markers[i].size.x * 0.5
		_prog_markers[i].position = Vector2(clampf(px, 14.0, _prog_track.size.x - 14.0) - half_sz, cy - half_sz + y_stagger)
	_prog_track.queue_redraw()


func _update_rival_rank_tags() -> void:
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null or _prog_racers.is_empty() or _results_panel.visible:
		for lbl: Label in _rival_labels:
			lbl.visible = false
		return
	var tag_i: int = 0
	for rs: RacerState in _prog_racers:
		if rs.is_player or rs.car == null or not is_instance_valid(rs.car):
			continue
		if tag_i >= _rival_labels.size():
			break
		var lbl: Label = _rival_labels[tag_i]
		tag_i += 1
		var world_p: Vector3 = rs.car.global_position + Vector3.UP * 2.15
		var dist: float = cam.global_position.distance_to(world_p)
		if dist > 55.0 or cam.is_position_behind(world_p):
			lbl.visible = false
			continue
		var screen_p: Vector2 = cam.unproject_position(world_p)
		lbl.text = "%d" % rs.position
		lbl.position = screen_p - Vector2(18.0, 16.0)
		lbl.visible = true
	for k: int in range(tag_i, _rival_labels.size()):
		_rival_labels[k].visible = false


func _make_label(font_size: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 0.96))
	lbl.add_theme_constant_override("outline_size", 4)
	return lbl


func update_race_hud(pos: int, total_racers: int, lap: int, total_laps: int, race_time: float, speed_kmh: int, wrong_way: bool) -> void:
	_pos_big_lbl.text = "%d" % pos
	_pos_tot_lbl.text = "/ %d" % total_racers
	if _last_pos_shown != -1 and pos != _last_pos_shown:
		_pos_row.pivot_offset = _pos_row.size * 0.5
		_pos_row.scale = Vector2(1.28, 1.28)
		var tw := create_tween()
		tw.tween_property(_pos_row, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if pos < _last_pos_shown and DisplayServer.get_name() != "headless":
			var am := AudioManager.get_or_create(self)
			if am != null:
				am.play_pos_change()
	_last_pos_shown = pos
	_lap_label.text = "Lap %d / %d" % [mini(lap, total_laps), total_laps]
	_time_label.text = _format_time(race_time)
	_speed_label.text = "%d km/h" % speed_kmh
	_wrong_way_label.visible = wrong_way


func update_ability_and_item(ability_name: String, cooldown_rem: float, cooldown_total: float, item_id: String) -> void:
	var is_touch: bool = _touch_controls != null and _touch_controls.visible
	if _ability_icon != null:
		_ability_icon.visible = not is_touch
		if not is_touch:
			_ability_icon.texture = PromptIcons.get_icon("ability")
	if _item_icon != null:
		_item_icon.visible = not is_touch
		if not is_touch:
			_item_icon.texture = PromptIcons.get_icon("item")
	if _ability_label != null:
		if cooldown_rem <= 0.0:
			_ability_label.text = "%s: READY" % ability_name
			_ability_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
		else:
			_ability_label.text = "%s: %.1fs" % [ability_name, cooldown_rem]
			_ability_label.add_theme_color_override("font_color", Color(0.85, 0.90, 0.96))
	if _ability_bar != null:
		var ratio: float = 1.0 if cooldown_total <= 0.0 else clampf(1.0 - cooldown_rem / cooldown_total, 0.0, 1.0)
		_ability_bar.value = ratio
	if _item_label != null:
		var disp: String = ItemOddsTable.get_display_name(item_id)
		_item_label.text = "Item: %s" % disp
		_item_label.add_theme_color_override("font_color", ItemOddsTable.get_item_color(item_id))
	if _touch_controls != null and is_touch:
		_touch_controls.update_ability_item_visuals(ability_name, cooldown_rem, cooldown_total, item_id)


func set_countdown(text: String, show: bool) -> void:
	var changed: bool = (_last_cd_text != text) and show
	_last_cd_text = text if show else ""
	_center_label.text = text
	_center_label.visible = show
	if changed:
		_center_label.pivot_offset = _center_label.size * 0.5
		_center_label.scale = Vector2(1.45, 0.72)
		var tw := create_tween()
		tw.tween_property(_center_label, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _rating_word_for_pos(pos_idx: int) -> String:
	match pos_idx:
		0: return "CHAMPION!"
		1, 2: return "EXCELLENT!"
		3, 4: return "GREAT!"
		5, 6: return "GOOD!"
		_: return "KEEP GOING!"


func show_results(standings: Array[Dictionary], best_lap_str: String = "", best_race_str: String = "") -> void:
	if _results_thumb != null:
		var tpath := "res://ui/portraits/track_%s.png" % _track_id
		if ResourceLoader.exists(tpath):
			_results_thumb.texture = load(tpath) as Texture2D

	var player_rank: int = 0
	for c: Node in _results_rows_box.get_children():
		c.queue_free()
	for idx: int in standings.size():
		var entry: Dictionary = standings[idx]
		var is_pl: bool = bool(entry.get("is_player", idx == 0))
		if is_pl:
			player_rank = idx
		var row_panel := PanelContainer.new()
		var bg_c := Color(0.24, 0.20, 0.06, 0.90) if is_pl else Color(0.10, 0.14, 0.22, 0.75)
		var bd_c := Color(1.0, 0.88, 0.24, 0.95) if is_pl else Color(0.28, 0.42, 0.62, 0.55)
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg_c
		sb.border_color = bd_c
		sb.set_border_width_all(2 if is_pl else 1)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		row_panel.add_theme_stylebox_override("panel", sb)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row_panel.add_child(row)

		var rank_lbl := _make_label(18, Color(1.0, 0.90, 0.25) if is_pl else Color.WHITE)
		rank_lbl.custom_minimum_size = Vector2(46.0, 0.0)
		rank_lbl.text = _ordinal(idx + 1)
		row.add_child(rank_lbl)

		var d_id: String = str(entry.get("driver_id", "nib")).to_lower()
		var port := TextureRect.new()
		port.texture = UiTheme.make_driver_portrait(d_id)
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		port.custom_minimum_size = Vector2(28.0, 28.0)
		row.add_child(port)

		var name_lbl := _make_label(17, Color(1.0, 0.96, 0.60) if is_pl else Color.WHITE)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.text = "%s (%s)" % [str(entry["name"]), str(entry["vehicle"])]
		row.add_child(name_lbl)

		var time_str: String = _format_time(entry["finish_time"] as float) if bool(entry["finished"]) else "Racing"
		var time_lbl := _make_label(17, Color(0.55, 0.98, 0.72) if bool(entry["finished"]) else Color(0.75, 0.80, 0.88))
		time_lbl.text = time_str
		row.add_child(time_lbl)

		_results_rows_box.add_child(row_panel)

	if _results_rating_lbl != null:
		_results_rating_lbl.text = _rating_word_for_pos(player_rank)
	if _results_records_lbl != null:
		if not best_lap_str.is_empty() or not best_race_str.is_empty():
			_results_records_lbl.text = "Best Lap: %s   |   Best Race: %s" % [best_lap_str, best_race_str]
		else:
			_results_records_lbl.text = ""

	if not _results_panel.visible:
		_touch_mode_saved = _touch_controls != null and _touch_controls.visible
		for n: Control in [_top_box, _tr_panel, _prog_panel, _pause_btn, _touch_controls, _wrong_way_label, _center_label, _banner_panel, _toast_panel]:
			if n != null:
				n.visible = false
		if _menu_btn != null:
			_menu_btn.grab_focus()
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
	for n: Control in [_top_box, _tr_panel, _prog_panel, _pause_btn]:
		if n != null:
			n.visible = true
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


func setup_minimap(road_samples: Array[Transform3D], racers: Array[RacerState], track_len: float = 1000.0, laps: int = 3) -> void:
	if _minimap != null:
		_minimap.setup(road_samples, racers)
	_prog_racers = racers
	_prog_total_dist = maxf(track_len * float(maxi(laps, 1)), 100.0)
	for m: TextureRect in _prog_markers:
		m.queue_free()
	_prog_markers.clear()
	if _prog_track != null:
		for rs: RacerState in racers:
			var d_id: String = rs.car.driver_profile.driver_id if (rs.car != null and rs.car.driver_profile != null) else "nib"
			var icon := TextureRect.new()
			icon.texture = UiTheme.make_driver_portrait(d_id)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var sz: float = 32.0 if rs.is_player else 26.0
			icon.custom_minimum_size = Vector2(sz, sz)
			icon.size = Vector2(sz, sz)
			icon.modulate = Color.WHITE if rs.is_player else Color(0.95, 0.97, 1.0, 0.92)
			_prog_track.add_child(icon)
			if rs.is_player:
				icon.z_index = 2
			_prog_markers.append(icon)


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
		_tr_panel.offset_bottom = top_off + (142.0 if show_btn else 112.0)


func _build_tutorial_overlay() -> void:
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tutorial_panel.offset_left = -360.0
	_tutorial_panel.offset_right = 360.0
	_tutorial_panel.offset_top = -195.0
	_tutorial_panel.offset_bottom = -20.0
	_tutorial_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.10, 0.18, 0.92), Color(0.32, 0.72, 1.0, 0.85)))
	_tutorial_panel.visible = false
	add_child(_tutorial_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_tutorial_panel.add_child(vbox)

	var arrows := _make_label(22, Color(0.75, 0.92, 1.0, 0.72))
	arrows.text = "<<<   STEER LEFT / RIGHT   >>>"
	arrows.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(arrows)

	var body := _make_label(15, Color(0.90, 0.95, 1.0))
	body.text = "Touch: Stick/Tilt/Pedals, DRIFT, ABILITY, ITEM\nController: Left Stick steer, Gas / Drift / Ability / Item\nKeyboard: WASD/Arrows drive, Space drift, Q ability, E item"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(body)

	var icon_row := HBoxContainer.new()
	icon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_row.add_theme_constant_override("separation", 18)
	vbox.add_child(icon_row)
	for pair: Array in [["accept", "Gas / OK"], ["drift", "Drift"], ["ability", "Ability"], ["item", "Item"]]:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 5)
		var tex := TextureRect.new()
		tex.custom_minimum_size = Vector2(24.0, 24.0)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = PromptIcons.get_icon(str(pair[0]))
		cell.add_child(tex)
		var lbl := _make_label(14, Color(0.85, 0.94, 1.0))
		lbl.text = str(pair[1])
		cell.add_child(lbl)
		icon_row.add_child(cell)

	var skip_btn := Button.new()
	skip_btn.text = "GOT IT (SKIP)"
	UiTheme.style_button(skip_btn, Color(0.18, 0.72, 0.36), Vector2(180.0, 40.0), 17)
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
	var left_m: float = float(safe_rect.position.x) * sx
	var top_m: float = float(safe_rect.position.y) * sy
	var right_m: float = float(win_size.x - (safe_rect.position.x + safe_rect.size.x)) * sx
	var bottom_m: float = float(win_size.y - (safe_rect.position.y + safe_rect.size.y)) * sy
	return Vector4(maxf(0.0, left_m), maxf(0.0, top_m), maxf(0.0, right_m), maxf(0.0, bottom_m))


func _on_input_scheme_changed(scheme: String) -> void:
	if _touch_controls != null:
		_touch_controls.visible = (scheme == PlatformInfo.SCHEME_TOUCH) or ("--touch" in OS.get_cmdline_user_args())
		apply_safe_area()


func apply_safe_area() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	var safe_rect := debug_safe_area_override if debug_safe_area_override.size.x > 0 else DisplayServer.get_display_safe_area()
	var win_size := DisplayServer.window_get_size()
	var m := compute_safe_margins(safe_rect, win_size, vp_size)
	var pm: Vector4 = PlatformInfo.get_safe_area_margins(vp_size)
	m = Vector4(maxf(m.x, pm.x), maxf(m.y, pm.y), maxf(m.z, pm.z), maxf(m.w, pm.w))
	if _top_box != null:
		_top_box.position = Vector2(20.0 + m.x, 14.0 + m.y)
	if _tr_panel != null:
		_tr_panel.offset_right = -20.0 - m.z
		_tr_panel.offset_left = -260.0 - m.z
		_tr_panel.offset_top = 16.0 + m.y
		_tr_panel.offset_bottom = 128.0 + m.y
	if _pause_btn != null:
		_pause_btn.offset_right = -270.0 - m.z
		_pause_btn.offset_left = -324.0 - m.z
		_pause_btn.offset_top = 16.0 + m.y
		_pause_btn.offset_bottom = 60.0 + m.y
	if _prog_panel != null:
		var half_prog: float = clampf((vp_size.x - m.x - m.z - 520.0) * 0.5, 110.0, 220.0)
		_prog_panel.offset_left = -half_prog
		_prog_panel.offset_right = half_prog
		_prog_panel.offset_top = 10.0 + m.y
		_prog_panel.offset_bottom = 60.0 + m.y
	if _touch_controls != null:
		_touch_controls.apply_layout(m)
