class_name HudMobile
extends Control

## Touch HUD and garage screen.
##
## Everything is built in code so the layout can adapt to the real screen instead
## of relying on a fixed 1280x720 canvas: the speed cluster and pedals stay out of
## the way, the garage opens as a sheet over the bottom part of the screen and the
## car cards reflow between a row (landscape) and a list (portrait).

@export var car_path: NodePath
@export var camera_path: NodePath

const ACCENT: Color = Color(0.18, 0.86, 1.0)
const ACCENT_DIM: Color = Color(0.14, 0.52, 0.64)
const WARM: Color = Color(1.0, 0.74, 0.32)
const PANEL_BG: Color = Color(0.035, 0.055, 0.075, 0.90)
const PANEL_BG_SOFT: Color = Color(0.06, 0.09, 0.12, 0.72)
const TEXT: Color = Color(0.94, 0.97, 1.0)
const TEXT_DIM: Color = Color(0.55, 0.66, 0.74)

var car: CarPhysics = null
var camera: CarCamera = null

var _top_bar: Control
var _car_name: Label
var _cluster: PanelContainer
var _speed_value: Label
var _gear_value: Label
var _rpm_bar: ProgressBar
var _status_label: Label
var _cam_btn: Button
var _garage_btn: Button
var _steer_left: Button
var _steer_right: Button
var _gas: Button
var _brake: Button
var _handbrake: Button
var _pedal_box: Control
var _steer_box: Control

var _garage_root: Control
var _garage_sheet: PanelContainer
var _cards_scroll: ScrollContainer
var _cards_box: BoxContainer
var _credits_label: Label
var _paint_btn: Button
var _hint_label: Label

var steer_sensitivity: float = 1.0
var _touch_actions: Dictionary = {}
var _fps_label: Label
var steer_on_right: bool = false
var _landscape: bool = true
var _garage_open: bool = false
var _flash_timer: float = 0.0

func _ready() -> void:
	car = get_node_or_null(car_path) as CarPhysics
	camera = get_node_or_null(camera_path) as CarCamera
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top_bar()
	_build_cluster()
	_build_controls()
	_build_fps()
	_build_garage()
	if typeof(GameState) != TYPE_NIL:
		steer_sensitivity = GameState.touch_sensitivity
		steer_on_right = GameState.steer_on_right
	resized.connect(_layout)
	_layout()
	_refresh()
	_apply_audio_setting()

# ---------------------------------------------------------------- construction

func _build_top_bar() -> void:
	var bar := HBoxContainer.new()
	bar.name = "TopBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 10)
	add_child(bar)
	_top_bar = bar

	var brand_box := VBoxContainer.new()
	brand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_box.add_theme_constant_override("separation", -2)
	bar.add_child(brand_box)

	var brand := Label.new()
	brand.text = "DARK STREET"
	brand.add_theme_font_size_override("font_size", 19)
	brand.add_theme_color_override("font_color", ACCENT)
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_box.add_child(brand)

	_car_name = Label.new()
	_car_name.text = "TOYOTA LAND CRUISER 70"
	_car_name.add_theme_font_size_override("font_size", 12)
	_car_name.add_theme_color_override("font_color", TEXT_DIM)
	_car_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand_box.add_child(_car_name)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(spacer)

	_cam_btn = _round_button("CAM", 54)
	_cam_btn.pressed.connect(toggle_camera)
	bar.add_child(_cam_btn)

	_garage_btn = _round_button("GARAGE", 54)
	_garage_btn.pressed.connect(toggle_garage)
	bar.add_child(_garage_btn)

func _build_cluster() -> void:
	_cluster = PanelContainer.new()
	_cluster.name = "SpeedCluster"
	_cluster.add_theme_stylebox_override("panel", _panel_style(PANEL_BG, ACCENT_DIM, 16, 2))
	_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cluster)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cluster.add_child(stack)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(row)

	_speed_value = Label.new()
	_speed_value.text = "000"
	_speed_value.add_theme_font_size_override("font_size", 44)
	_speed_value.add_theme_color_override("font_color", TEXT)
	_speed_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_speed_value)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", -4)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right)

	var unit := Label.new()
	unit.text = "KM/H"
	unit.add_theme_font_size_override("font_size", 11)
	unit.add_theme_color_override("font_color", TEXT_DIM)
	unit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(unit)

	_gear_value = Label.new()
	_gear_value.text = "1"
	_gear_value.add_theme_font_size_override("font_size", 24)
	_gear_value.add_theme_color_override("font_color", ACCENT)
	_gear_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(_gear_value)

	_rpm_bar = ProgressBar.new()
	_rpm_bar.custom_minimum_size = Vector2(150, 6)
	_rpm_bar.show_percentage = false
	_rpm_bar.max_value = 7000.0
	_rpm_bar.add_theme_stylebox_override("background", _flat_style(Color(0.10, 0.15, 0.19, 0.9), 3))
	_rpm_bar.add_theme_stylebox_override("fill", _flat_style(ACCENT, 3))
	_rpm_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_rpm_bar)

	_status_label = Label.new()
	_status_label.text = "READY"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.add_theme_font_size_override("font_size", 10)
	_status_label.add_theme_color_override("font_color", Color(0.2, 0.92, 0.72))
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_status_label)

## Touch handling that works with several fingers at once. Godot's buttons only ever
## follow one touch (the rest are ignored while it emulates a mouse), which made it
## impossible to hold the gas and steer at the same time on a phone.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event as InputEventScreenTouch
		if t.pressed:
			var action: String = _action_at(t.position)
			if action != "":
				_touch_actions[t.index] = action
				_apply_touch_actions()
				get_viewport().set_input_as_handled()
		elif _touch_actions.erase(t.index):
			_apply_touch_actions()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		if _touch_actions.has(d.index):
			var next: String = _action_at(d.position)
			if next != "" and next != _touch_actions[d.index]:
				_touch_actions[d.index] = next
				_apply_touch_actions()

## Which control a finger is on. The rects are grown so the hit area is generous
## around every button.
func _action_at(pos: Vector2) -> String:
	var pairs: Array = [["gas", _gas], ["brake", _brake], ["left", _steer_left], ["right", _steer_right], ["hand", _handbrake]]
	for pair in pairs:
		var b: Control = pair[1]
		if b != null and b.is_visible_in_tree() and b.get_global_rect().grow(30.0).has_point(pos):
			return str(pair[0])
	return ""

func _apply_touch_actions() -> void:
	var gas: bool = false
	var brake: bool = false
	var left: bool = false
	var right: bool = false
	var hand: bool = false
	for action in _touch_actions.values():
		match str(action):
			"gas": gas = true
			"brake": brake = true
			"left": left = true
			"right": right = true
			"hand": hand = true
	set_throttle(1.0 if gas else 0.0)
	set_brake(1.0 if brake else 0.0)
	set_handbrake(1.0 if hand else 0.0)
	var steer: float = 0.0
	if left: steer -= 1.0
	if right: steer += 1.0
	set_steer(steer)

## Frame counter, so a phone that feels slow can be measured instead of guessed at.
func _build_fps() -> void:
	_fps_label = Label.new()
	_fps_label.add_theme_font_size_override("font_size", 16)
	_fps_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.75))
	_fps_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_fps_label.add_theme_constant_override("shadow_offset_x", 1)
	_fps_label.add_theme_constant_override("shadow_offset_y", 1)
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_label.position = Vector2(14, 8)
	add_child(_fps_label)

func _build_controls() -> void:
	_steer_box = Control.new()
	_steer_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_steer_box)
	_steer_left = _round_button("◀", 92)
	_steer_left.button_down.connect(func() -> void: set_steer(-1.0))
	_steer_left.button_up.connect(func() -> void: set_steer(0.0))
	_steer_box.add_child(_steer_left)
	_steer_right = _round_button("▶", 92)
	_steer_right.button_down.connect(func() -> void: set_steer(1.0))
	_steer_right.button_up.connect(func() -> void: set_steer(0.0))
	_steer_box.add_child(_steer_right)

	_pedal_box = Control.new()
	_pedal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pedal_box)
	_brake = _round_button("BRAKE", 84)
	_brake.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	_brake.button_down.connect(func() -> void: set_brake(1.0))
	_brake.button_up.connect(func() -> void: set_brake(0.0))
	_pedal_box.add_child(_brake)
	_gas = _round_button("GAS", 96)
	_gas.add_theme_color_override("font_color", Color(0.25, 1.0, 0.75))
	_gas.button_down.connect(func() -> void: set_throttle(1.0))
	_gas.button_up.connect(func() -> void: set_throttle(0.0))
	_pedal_box.add_child(_gas)
	_handbrake = _round_button("HAND", 56)
	_handbrake.add_theme_color_override("font_color", WARM)
	_handbrake.button_down.connect(func() -> void: set_handbrake(1.0))
	_handbrake.button_up.connect(func() -> void: set_handbrake(0.0))
	_pedal_box.add_child(_handbrake)

func _build_garage() -> void:
	_garage_root = Control.new()
	_garage_root.name = "Garage"
	_garage_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_garage_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_garage_root.visible = false
	add_child(_garage_root)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.03, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			toggle_garage()
	)
	_garage_root.add_child(dim)

	_garage_sheet = PanelContainer.new()
	_garage_sheet.name = "GarageSheet"
	_garage_sheet.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.05, 0.07, 0.97), ACCENT_DIM, 18, 2))
	_garage_root.add_child(_garage_sheet)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	_garage_sheet.add_child(stack)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	stack.add_child(head)

	var title := Label.new()
	title.text = "GARAGE"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", TEXT)
	head.add_child(title)

	_credits_label = Label.new()
	_credits_label.text = "CR 35,000"
	_credits_label.add_theme_font_size_override("font_size", 15)
	_credits_label.add_theme_color_override("font_color", WARM)
	_credits_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_credits_label)

	var head_spacer := Control.new()
	head_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(head_spacer)

	_paint_btn = _pill_button("PAINT", 100)
	_paint_btn.pressed.connect(cycle_paint)
	head.add_child(_paint_btn)

	var close_btn := _round_button("✕", 44)
	close_btn.pressed.connect(toggle_garage)
	head.add_child(close_btn)

	_cards_scroll = ScrollContainer.new()
	_cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_cards_scroll.follow_focus = true
	stack.add_child(_cards_scroll)

	_cards_box = BoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 10)
	_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_scroll.add_child(_cards_box)

	_hint_label = Label.new()
	_hint_label.text = "Tap a car to drive it. Locked cars are bought with credits."
	_hint_label.add_theme_font_size_override("font_size", 11)
	_hint_label.add_theme_color_override("font_color", TEXT_DIM)
	stack.add_child(_hint_label)

func _rebuild_cards() -> void:
	if _cards_box == null:
		return
	for c in _cards_box.get_children():
		_cards_box.remove_child(c)
		c.queue_free()
	var entries: Array[VehicleConfig] = []
	if typeof(VehicleDatabase) != TYPE_NIL:
		entries = VehicleDatabase.entries
	var selected: String = ""
	if typeof(GameState) != TYPE_NIL:
		selected = GameState.selected_vehicle_id
	for cfg in entries:
		_cards_box.add_child(_make_card(cfg, selected))

func _make_card(cfg: VehicleConfig, selected_id: String) -> Button:
	var owned: bool = false
	var credits: int = 0
	if typeof(GameState) != TYPE_NIL:
		owned = GameState.unlocked_vehicles.has(cfg.vehicle_id)
		credits = GameState.credits
	var is_selected: bool = cfg.vehicle_id == selected_id
	var affordable: bool = owned or credits >= cfg.price_credits

	var card := Button.new()
	card.custom_minimum_size = Vector2(206, 168) if _landscape else Vector2(0, 108)
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if _landscape else Control.SIZE_EXPAND_FILL
	var border: Color = ACCENT if is_selected else Color(0.16, 0.22, 0.28, 0.9)
	var bg: Color = Color(0.07, 0.12, 0.16, 0.98) if is_selected else Color(0.05, 0.07, 0.09, 0.96)
	card.add_theme_stylebox_override("normal", _panel_style(bg, border, 14, 2 if is_selected else 1))
	card.add_theme_stylebox_override("hover", _panel_style(Color(0.09, 0.15, 0.19, 0.98), ACCENT_DIM, 14, 1))
	card.add_theme_stylebox_override("pressed", _panel_style(Color(0.12, 0.20, 0.25, 1.0), ACCENT, 14, 2))
	if not affordable:
		card.modulate = Color(1, 1, 1, 0.55)
	if not cfg.model_ready:
		# No model yet: the car would drive as an untextured box with the wrong
		# suspension, so it cannot be picked.
		card.disabled = true
		card.modulate = Color(1, 1, 1, 0.40)
	card.pressed.connect(func() -> void: select_vehicle(cfg.vehicle_id))

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	card.add_child(pad)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(box)

	var swatch := PanelContainer.new()
	swatch.custom_minimum_size = Vector2(0, 8)
	swatch.add_theme_stylebox_override("panel", _flat_style(cfg.paint_color, 4))
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(swatch)

	var name_label := Label.new()
	name_label.text = cfg.brand.to_upper() + "\n" + cfg.vehicle_name.replace(cfg.brand + " ", "")
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", TEXT)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)

	var cat := Label.new()
	cat.text = cfg.category.replace("_", " ")
	cat.add_theme_font_size_override("font_size", 10)
	cat.add_theme_color_override("font_color", TEXT_DIM)
	cat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(cat)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)

	var state := Label.new()
	if not cfg.model_ready:
		state.text = "MODEL COMING SOON"
		state.add_theme_color_override("font_color", TEXT_DIM)
	elif is_selected:
		state.text = "DRIVING"
		state.add_theme_color_override("font_color", ACCENT)
	elif owned:
		state.text = "OWNED - TAP TO DRIVE"
		state.add_theme_color_override("font_color", Color(0.3, 0.92, 0.72))
	elif affordable:
		state.text = "BUY  %s CR" % _format_credits(cfg.price_credits)
		state.add_theme_color_override("font_color", WARM)
	else:
		state.text = "NEED  %s CR" % _format_credits(cfg.price_credits)
		state.add_theme_color_override("font_color", Color(0.85, 0.45, 0.4))
	state.add_theme_font_size_override("font_size", 12)
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(state)
	return card

# ---------------------------------------------------------------- styling

func _panel_style(bg: Color, border: Color, radius: int, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _flat_style(bg: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	return s

func _round_button(caption: String, diameter: int) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.add_theme_font_size_override("font_size", 13 if caption.length() > 3 else 20)
	b.add_theme_color_override("font_color", TEXT)
	var r: int = int(diameter * 0.5)
	b.add_theme_stylebox_override("normal", _circle_style(PANEL_BG_SOFT, Color(0.20, 0.32, 0.40, 0.95), r))
	b.add_theme_stylebox_override("hover", _circle_style(Color(0.10, 0.17, 0.21, 0.95), ACCENT_DIM, r))
	b.add_theme_stylebox_override("pressed", _circle_style(Color(0.10, 0.32, 0.40, 1.0), ACCENT, r))
	b.add_theme_stylebox_override("focus", _circle_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), r))
	return b

func _circle_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s

func _pill_button(caption: String, width: int) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(width, 40)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_stylebox_override("normal", _panel_style(Color(0.06, 0.10, 0.13, 0.95), Color(0.20, 0.32, 0.40, 0.95), 12, 1))
	b.add_theme_stylebox_override("hover", _panel_style(Color(0.10, 0.17, 0.21, 0.95), ACCENT_DIM, 12, 1))
	b.add_theme_stylebox_override("pressed", _panel_style(Color(0.10, 0.32, 0.40, 1.0), ACCENT, 12, 1))
	return b

func _format_credits(value: int) -> String:
	var digits: String = str(value)
	var out: String = ""
	var count: int = 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out

# ---------------------------------------------------------------- layout

func _layout() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 1.0 or h <= 1.0:
		return
	_landscape = w >= h * 1.05
	var margin: float = clampf(minf(w, h) * 0.035, 12.0, 34.0)

	if _top_bar != null:
		_top_bar.position = Vector2(margin, margin)
		_top_bar.size = Vector2(w - margin * 2.0, 60)

	if _cluster != null:
		var cluster_h: float = 118.0 if _landscape else 104.0
		_cluster.position = Vector2(margin, margin + 68.0)
		_cluster.size = Vector2(196.0, cluster_h)

	var pad: float = margin
	var steer_d: float = clampf(minf(w, h) * 0.20, 74.0, 104.0)
	var steer_w: float = steer_d * 2.0 + 12.0
	if _steer_box != null:
		_steer_box.size = Vector2(steer_w, steer_d)
		var steer_x: float = w - pad - steer_w if steer_on_right else pad
		_steer_box.position = Vector2(steer_x, h - steer_d - pad)
		_steer_left.size = Vector2(steer_d, steer_d)
		_steer_left.position = Vector2(0, 0)
		_steer_right.size = Vector2(steer_d, steer_d)
		_steer_right.position = Vector2(steer_d + 12.0, 0)

	var gas_d: float = clampf(minf(w, h) * 0.21, 78.0, 110.0)
	var brake_d: float = gas_d * 0.88
	var pedal_w: float = gas_d + brake_d + 24.0
	if _pedal_box != null:
		_pedal_box.size = Vector2(pedal_w, gas_d + 62.0)
		var pedal_x: float = pad if steer_on_right else w - pad - pedal_w
		_pedal_box.position = Vector2(pedal_x, h - gas_d - pad)
		_brake.size = Vector2(brake_d, brake_d)
		_brake.position = Vector2(0, gas_d - brake_d)
		_gas.size = Vector2(gas_d, gas_d)
		_gas.position = Vector2(brake_d + 12.0, 0)
		_handbrake.size = Vector2(gas_d + brake_d + 12.0, 44)
		_handbrake.position = Vector2(0, -54)

	if _garage_sheet != null:
		if _landscape:
			var sheet_w: float = minf(w * 0.92, 1080.0)
			var sheet_h: float = minf(h * 0.68, 430.0)
			_garage_sheet.position = Vector2((w - sheet_w) * 0.5, h - sheet_h - margin * 0.6)
			_garage_sheet.size = Vector2(sheet_w, sheet_h)
		else:
			var sheet_w2: float = w - margin * 1.2
			var sheet_h2: float = h * 0.56
			_garage_sheet.position = Vector2(margin * 0.6, h - sheet_h2 - margin * 0.6)
			_garage_sheet.size = Vector2(sheet_w2, sheet_h2)

	if _cards_box != null:
		_cards_box.vertical = not _landscape
		_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not _landscape else Control.SIZE_SHRINK_BEGIN
		_cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if _landscape else ScrollContainer.SCROLL_MODE_DISABLED
		_cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if _landscape else ScrollContainer.SCROLL_MODE_AUTO
	_rebuild_cards()

# ---------------------------------------------------------------- state

func _process(delta: float) -> void:
	_update_fps()
	if car == null:
		return
	var speed: int = int(round(car.get_speed_kmh()))
	_speed_value.text = "%03d" % speed
	if car.config != null:
		_car_name.text = car.config.vehicle_name.to_upper()
		_rpm_bar.max_value = car.config.redline_rpm
	_rpm_bar.value = car.rpm
	var forward_speed: float = car.linear_velocity.dot(-car.global_transform.basis.z)
	_gear_value.text = "R" if forward_speed < -1.0 else str(car.gear)
	if car.is_drifting:
		_status_label.text = "DRIFT"
		_status_label.add_theme_color_override("font_color", WARM)
	elif car.tcs_active:
		_status_label.text = "TCS"
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	elif abs(car.steer_input) > 0.1 or car.throttle_input > 0.1:
		_status_label.text = "DRIVING"
		_status_label.add_theme_color_override("font_color", ACCENT)
	else:
		_status_label.text = "READY"
		_status_label.add_theme_color_override("font_color", Color(0.2, 0.92, 0.72))
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_hint_label.remove_theme_color_override("font_color")
			_hint_label.add_theme_color_override("font_color", TEXT_DIM)
			_hint_label.text = "Tap a car to drive it. Locked cars are bought with credits."

func _refresh() -> void:
	_rebuild_cards()
	if _credits_label != null and typeof(GameState) != TYPE_NIL:
		_credits_label.text = "CR %s" % _format_credits(GameState.credits)

func _update_fps() -> void:
	if _fps_label == null:
		return
	var on: bool = true
	if typeof(GameState) != TYPE_NIL:
		on = GameState.show_fps
	_fps_label.visible = on
	if on:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()

func set_throttle(v: float) -> void:
	if car != null: car.throttle_input = clampf(v, 0.0, 1.0)
func set_brake(v: float) -> void:
	if car != null: car.brake_input = clampf(v, 0.0, 1.0)
func set_handbrake(v: float) -> void:
	if car != null: car.handbrake_input = clampf(v, 0.0, 1.0)
func set_steer(v: float) -> void:
	if car != null: car.steer_input = clampf(v * steer_sensitivity, -1.0, 1.0)

func layout_now() -> void:
	_layout()

func _apply_audio_setting() -> void:
	if typeof(GameState) != TYPE_NIL:
		AudioServer.set_bus_mute(0, GameState.audio_muted)

func toggle_camera() -> void:
	if camera != null:
		camera.toggle_mode()
		_cam_btn.text = camera.get_mode_label()

func toggle_garage() -> void:
	_garage_open = not _garage_open
	_garage_root.visible = _garage_open
	if _garage_open:
		_refresh()
		_garage_root.modulate = Color(1, 1, 1, 0)
		var t := create_tween()
		t.tween_property(_garage_root, "modulate:a", 1.0, 0.16)
		if car != null:
			car.throttle_input = 0.0
			car.brake_input = 1.0
			car.steer_input = 0.0
	else:
		if car != null:
			car.brake_input = 0.0

func select_vehicle(vehicle_id: String) -> void:
	if typeof(VehicleDatabase) == TYPE_NIL or car == null:
		return
	var cfg: VehicleConfig = VehicleDatabase.get_by_id(vehicle_id)
	if cfg == null:
		return
	var ok: bool = true
	if typeof(GameState) != TYPE_NIL:
		ok = GameState.buy_or_select_vehicle(cfg.vehicle_id, cfg.price_credits)
	if not ok:
		_hint_label.text = "Not enough credits for %s." % cfg.vehicle_name
		_hint_label.add_theme_color_override("font_color", Color(0.9, 0.5, 0.45))
		_flash_timer = 2.5
		return
	car.apply_config(cfg)
	var rig: CarRig = car.get_node_or_null(^"CarRig") as CarRig
	if rig != null:
		rig.apply_customization()
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_position = Vector3(car.global_position.x, 0.62, car.global_position.z)
	car.global_rotation = Vector3(0.0, car.global_rotation.y, 0.0)
	_refresh()

func cycle_paint() -> void:
	if typeof(GameState) != TYPE_NIL:
		GameState.paint_index = (GameState.paint_index + 1) % GameState.PAINT_PALETTE.size()
		GameState.save_game()
	if car != null:
		var rig: CarRig = car.get_node_or_null(^"CarRig") as CarRig
		if rig != null:
			rig.apply_customization()
	_refresh()
