class_name MenuUI
extends Control

## Main menu and settings screen, layered over the live scene so the car and the
## road stay visible behind it. Settings are written to the same save file the
## rest of the game uses, so they survive a restart.

const ACCENT: Color = Color(0.18, 0.86, 1.0)
const WARM: Color = Color(1.0, 0.74, 0.32)
const TEXT: Color = Color(0.95, 0.97, 1.0)
const TEXT_DIM: Color = Color(0.58, 0.68, 0.76)

var hud: HudMobile = null
var camera: CarCamera = null

var _main_page: Control
var _settings_page: Control
var _title: Label
var _subtitle: Label
var _credit: Label
var _buttons: Array[Button] = []
var _sensitivity_value: Label
var _quality_buttons: Array[Button] = []
var _layout_buttons: Array[Button] = []
var _sound_button: Button
var _fps_button: Button
var _map_buttons: Array[Button] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hud = get_parent().get_node_or_null("HudMobile") as HudMobile
	camera = get_parent().get_node_or_null("CarCamera") as CarCamera
	_build()
	resized.connect(_layout)
	_layout()
	_apply_quality()
	_show_main()
	get_tree().paused = true
	if hud != null:
		hud.visible = false

# ------------------------------------------------------------------ build

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.05, 0.78)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	_main_page = Control.new()
	_main_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_main_page)

	_title = Label.new()
	_title.text = "DARK STREET"
	_title.add_theme_font_size_override("font_size", 64)
	_title.add_theme_color_override("font_color", TEXT)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_page.add_child(_title)

	_subtitle = Label.new()
	_subtitle.text = "WORLD CAR COLLECTION"
	_subtitle.add_theme_font_size_override("font_size", 15)
	_subtitle.add_theme_color_override("font_color", ACCENT)
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_page.add_child(_subtitle)

	var play := _menu_button("PLAY", 260)
	play.pressed.connect(_on_play)
	_main_page.add_child(play)
	_buttons.append(play)

	var garage := _menu_button("GARAGE", 260)
	garage.pressed.connect(_on_garage)
	_main_page.add_child(garage)
	_buttons.append(garage)

	var settings := _menu_button("SETTINGS", 260)
	settings.pressed.connect(_show_settings)
	_main_page.add_child(settings)
	_buttons.append(settings)

	_credit = Label.new()
	_credit.text = "Developer: Nyxxoo"
	_credit.add_theme_font_size_override("font_size", 12)
	_credit.add_theme_color_override("font_color", TEXT_DIM)
	_credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_page.add_child(_credit)

	_settings_page = Control.new()
	_settings_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_page.visible = false
	add_child(_settings_page)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_page.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.06, 0.09, 0.97), ACCENT, 18, 2))
	center.add_child(panel)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	panel.add_child(stack)

	var head := Label.new()
	head.text = "SETTINGS"
	head.add_theme_font_size_override("font_size", 24)
	head.add_theme_color_override("font_color", TEXT)
	stack.add_child(head)

	# Steering sensitivity
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 12)
	stack.add_child(row1)
	var l1 := _label("STEERING SENSITIVITY", 12)
	l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(l1)
	_sensitivity_value = _label("1.0x", 12)
	_sensitivity_value.add_theme_color_override("font_color", ACCENT)
	row1.add_child(_sensitivity_value)
	var slider := HSlider.new()
	slider.min_value = 0.5
	slider.max_value = 2.0
	slider.step = 0.1
	slider.value = 1.0
	if typeof(GameState) != TYPE_NIL:
		slider.value = GameState.touch_sensitivity
	slider.custom_minimum_size = Vector2(0, 34)
	slider.value_changed.connect(_on_sensitivity)
	stack.add_child(slider)

	# Graphics quality
	stack.add_child(_label("GRAPHICS QUALITY", 12))
	var quality_row := HBoxContainer.new()
	quality_row.add_theme_constant_override("separation", 8)
	stack.add_child(quality_row)
	var q_index: int = 2
	if typeof(GameState) != TYPE_NIL:
		q_index = GameState.quality_level
	for i in range(3):
		var names: Array[String] = ["LOW", "MEDIUM", "HIGH"]
		var b := _toggle_button(names[i])
		b.button_pressed = i == q_index
		b.pressed.connect(_on_quality.bind(i))
		quality_row.add_child(b)
		_quality_buttons.append(b)

	# Control layout
	stack.add_child(_label("CONTROL LAYOUT", 12))
	var layout_row := HBoxContainer.new()
	layout_row.add_theme_constant_override("separation", 8)
	stack.add_child(layout_row)
	var steer_right: bool = false
	if typeof(GameState) != TYPE_NIL:
		steer_right = GameState.steer_on_right
	var b_left := _toggle_button("STEER LEFT")
	b_left.button_pressed = not steer_right
	b_left.pressed.connect(_on_layout.bind(false))
	layout_row.add_child(b_left)
	_layout_buttons.append(b_left)
	var b_right := _toggle_button("STEER RIGHT")
	b_right.button_pressed = steer_right
	b_right.pressed.connect(_on_layout.bind(true))
	layout_row.add_child(b_right)
	_layout_buttons.append(b_right)

	# Map
	stack.add_child(_label("MAP", 12))
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	stack.add_child(map_row)
	var current_map: String = "desert"
	if typeof(GameState) != TYPE_NIL:
		current_map = GameState.selected_map
	_map_buttons.clear()
	var mb_city := _toggle_button("CITY NIGHT")
	mb_city.button_pressed = current_map == "city"
	mb_city.pressed.connect(_on_map.bind("city"))
	map_row.add_child(mb_city)
	_map_buttons.append(mb_city)
	var mb_desert := _toggle_button("DESERT HIGHWAY")
	mb_desert.button_pressed = current_map == "desert"
	mb_desert.pressed.connect(_on_map.bind("desert"))
	map_row.add_child(mb_desert)
	_map_buttons.append(mb_desert)

	# Sound
	var row4 := HBoxContainer.new()
	row4.add_theme_constant_override("separation", 12)
	stack.add_child(row4)
	var l4 := _label("SOUND", 12)
	l4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row4.add_child(l4)
	_sound_button = _toggle_button("ON")
	var muted: bool = false
	if typeof(GameState) != TYPE_NIL:
		muted = GameState.audio_muted
	_sound_button.button_pressed = not muted
	_sound_button.pressed.connect(_on_sound)
	row4.add_child(_sound_button)

	# Frame counter
	var row5 := HBoxContainer.new()
	row5.add_theme_constant_override("separation", 12)
	stack.add_child(row5)
	var l5 := _label("FPS COUNTER", 12)
	l5.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row5.add_child(l5)
	_fps_button = _toggle_button("ON")
	var fps_on: bool = true
	if typeof(GameState) != TYPE_NIL:
		fps_on = GameState.show_fps
	_fps_button.button_pressed = fps_on
	_fps_button.text = "ON" if fps_on else "OFF"
	_fps_button.pressed.connect(_on_fps)
	row5.add_child(_fps_button)

	var back := _menu_button("BACK", 200)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_show_main)
	stack.add_child(back)

func _menu_button(caption: String, width: int) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(width, 54)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_stylebox_override("normal", _panel_style(Color(0.05, 0.08, 0.11, 0.92), Color(0.18, 0.30, 0.38, 1.0), 12, 2))
	b.add_theme_stylebox_override("hover", _panel_style(Color(0.08, 0.16, 0.20, 0.96), ACCENT, 12, 2))
	b.add_theme_stylebox_override("pressed", _panel_style(Color(0.10, 0.34, 0.42, 1.0), ACCENT, 12, 2))
	return b

func _toggle_button(caption: String) -> Button:
	var b := Button.new()
	b.text = caption
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_stylebox_override("normal", _panel_style(Color(0.05, 0.08, 0.11, 0.9), Color(0.18, 0.30, 0.38, 1.0), 10, 1))
	b.add_theme_stylebox_override("pressed", _panel_style(Color(0.10, 0.32, 0.40, 1.0), ACCENT, 10, 2))
	b.add_theme_stylebox_override("hover", _panel_style(Color(0.08, 0.16, 0.20, 0.96), ACCENT, 10, 1))
	return b

func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", TEXT_DIM)
	return l

func _panel_style(bg: Color, border: Color, radius: int, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

# ------------------------------------------------------------------ layout

func _layout() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 1.0 or h <= 1.0:
		return
	var portrait: bool = h > w * 1.05
	var title_size: int = 64 if not portrait else 52
	_title.add_theme_font_size_override("font_size", title_size)
	var left: float = maxf(24.0, w * 0.08) if not portrait else 32.0
	var top: float = h * 0.20 if not portrait else h * 0.21
	_title.position = Vector2(left, top)
	_title.size = Vector2(w - left * 2.0, title_size + 12)
	_subtitle.position = Vector2(left + 4, top + title_size + 10)
	_subtitle.size = Vector2(w - left * 2.0, 24)
	var btn_h: float = 54.0 if not portrait else 64.0
	var gap: float = 66.0 if not portrait else 80.0
	var bw: float = minf(260.0, w - left * 2.0) if not portrait else (w - left * 2.0)
	var by: float = top + title_size + 58
	for b in _buttons:
		b.position = Vector2(left, by)
		b.size = Vector2(bw, btn_h)
		b.custom_minimum_size = Vector2(bw, btn_h)
		by += gap
	_credit.position = Vector2(left + 4, h - 40)
	_credit.size = Vector2(w - left * 2.0, 20)

	var panel: PanelContainer = _settings_page.get_node_or_null("Center/Panel") as PanelContainer
	if panel != null:
		var pw: float = minf(w * 0.90, 560.0) if not portrait else (w - 40.0)
		panel.custom_minimum_size = Vector2(pw, 0)

# ------------------------------------------------------------------ actions

func _show_main() -> void:
	_main_page.visible = true
	_settings_page.visible = false

func _show_settings() -> void:
	_main_page.visible = false
	_settings_page.visible = true

func _close_menu() -> void:
	visible = false
	if hud != null:
		hud.visible = true
	get_tree().paused = false

func _on_play() -> void:
	_close_menu()

func _on_garage() -> void:
	_close_menu()
	if hud != null:
		hud.toggle_garage()

func _on_sensitivity(value: float) -> void:
	_sensitivity_value.text = "%.1fx" % value
	if typeof(GameState) != TYPE_NIL:
		GameState.touch_sensitivity = value
		GameState.save_game()
	if hud != null:
		hud.steer_sensitivity = value

func _on_quality(level: int) -> void:
	if typeof(GameState) != TYPE_NIL:
		GameState.quality_level = level
		GameState.save_game()
	for i in range(_quality_buttons.size()):
		_quality_buttons[i].button_pressed = i == level
	_apply_quality()

func _on_layout(on_right: bool) -> void:
	if typeof(GameState) != TYPE_NIL:
		GameState.steer_on_right = on_right
		GameState.save_game()
	_layout_buttons[0].button_pressed = not on_right
	_layout_buttons[1].button_pressed = on_right
	if hud != null:
		hud.steer_on_right = on_right
		hud.layout_now()

func _on_map(map_id: String) -> void:
	if typeof(GameState) == TYPE_NIL:
		return
	GameState.selected_map = map_id
	GameState.save_game()
	for i in range(_map_buttons.size()):
		_map_buttons[i].button_pressed = (i == 0) == (map_id == "city")
	_reload_world()

func _reload_world() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_fps() -> void:
	var on: bool = _fps_button.button_pressed
	_fps_button.text = "ON" if on else "OFF"
	if typeof(GameState) != TYPE_NIL:
		GameState.show_fps = on
		GameState.save_game()

func _on_sound() -> void:
	var muted: bool = not _sound_button.button_pressed
	_sound_button.text = "OFF" if muted else "ON"
	if typeof(GameState) != TYPE_NIL:
		GameState.audio_muted = muted
		GameState.save_game()
	AudioServer.set_bus_mute(0, muted)

func _apply_quality() -> void:
	var level: int = 2
	if typeof(GameState) != TYPE_NIL:
		level = GameState.quality_level
	var scale_3d: float = 1.0
	var far: float = 300.0
	var shadows: bool = true
	match level:
		0:
			scale_3d = 0.62
			far = 150.0
			shadows = false
		1:
			scale_3d = 0.82
			far = 220.0
			shadows = true
		_:
			scale_3d = 1.0
			far = 320.0
			shadows = true
	get_viewport().scaling_3d_scale = scale_3d
	if camera != null:
		camera.far = far
	var env: Node = get_parent().get_node_or_null("DuskEnvironment")
	if env != null and env.has_method("apply_quality"):
		env.apply_quality(shadows)
