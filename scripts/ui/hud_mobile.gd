class_name HudMobile
extends Control

@export var car_path: NodePath
@export var camera_path: NodePath
@export var garage_panel_path: NodePath

@onready var car: CarPhysics = get_node_or_null(car_path)
@onready var camera: CarCamera = get_node_or_null(camera_path)
@onready var garage_panel: Control = get_node_or_null(garage_panel_path)
@onready var speed_label: Label = $TopLeft/SpeedLabel
@onready var info_label: Label = $TopLeft/InfoLabel
@onready var credits_label: Label = get_node_or_null(^"GaragePanel/VBox/CreditsLabel")

var _rpm_bar: ProgressBar
var _gear_label: Label
var _status_label: Label

func _ready() -> void:
	_build_racing_hud()
	_style_existing_ui()
	_refresh_garage()

func _process(_delta: float) -> void:
	if car == null: return
	var speed := int(round(car.get_speed_kmh()))
	speed_label.text = "%03d" % speed
	if car.config != null:
		info_label.text = "%s  /  %s" % [car.config.brand.to_upper(), car.config.vehicle_name.to_upper()]
	if _rpm_bar != null and car.config != null:
		_rpm_bar.max_value = car.config.redline_rpm
		_rpm_bar.value = car.rpm
	if _gear_label != null:
		_gear_label.text = "R" if car.linear_velocity.dot(-car.global_transform.basis.z) < -1.0 else "%d" % car.gear
	if _status_label != null:
		_status_label.text = "DRIFT" if car.is_drifting else ("TCS" if car.tcs_active else "READY")

func _build_racing_hud() -> void:
	# Lower-left speed / gear instrument cluster.
	var cluster := PanelContainer.new()
	cluster.name = "RaceCluster"
	cluster.anchor_left = 0.0; cluster.anchor_top = 0.0
	cluster.anchor_right = 0.0; cluster.anchor_bottom = 0.0
	cluster.offset_left = 22; cluster.offset_top = 76
	cluster.offset_right = 250; cluster.offset_bottom = 228
	cluster.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.035, 0.045, 0.88), Color(0.0, 0.82, 1.0, 0.85)))
	add_child(cluster)
	var stack := VBoxContainer.new(); stack.add_theme_constant_override("separation", 2); cluster.add_child(stack)
	var top := HBoxContainer.new(); top.alignment = BoxContainer.ALIGNMENT_BEGIN; stack.add_child(top)
	var speed_box := VBoxContainer.new(); speed_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(speed_box)
	var unit := Label.new(); unit.text = "SPEED  /  KM/H"; unit.add_theme_font_size_override("font_size", 11); unit.add_theme_color_override("font_color", Color(0.35, 0.85, 0.95)); speed_box.add_child(unit)
	speed_label.add_theme_font_size_override("font_size", 48)
	speed_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	speed_label.text = "000"
	speed_label.reparent(speed_box)
	var gear_box := VBoxContainer.new(); gear_box.custom_minimum_size.x = 48; top.add_child(gear_box)
	var gear_title := Label.new(); gear_title.text = "GEAR"; gear_title.add_theme_font_size_override("font_size", 10); gear_title.add_theme_color_override("font_color", Color(0.5, 0.65, 0.72)); gear_box.add_child(gear_title)
	_gear_label = Label.new(); _gear_label.text = "1"; _gear_label.add_theme_font_size_override("font_size", 30); _gear_label.add_theme_color_override("font_color", Color(0.0, 0.88, 1.0)); gear_box.add_child(_gear_label)
	_rpm_bar = ProgressBar.new(); _rpm_bar.custom_minimum_size.y = 9; _rpm_bar.show_percentage = false
	_rpm_bar.add_theme_stylebox_override("background", _bar_style(Color(0.12, 0.17, 0.2)))
	_rpm_bar.add_theme_stylebox_override("fill", _bar_style(Color(0.0, 0.78, 1.0)))
	stack.add_child(_rpm_bar)
	_status_label = Label.new(); _status_label.text = "READY"; _status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _status_label.add_theme_font_size_override("font_size", 10); _status_label.add_theme_color_override("font_color", Color(0.0, 0.9, 0.75)); stack.add_child(_status_label)

	# Steering and pedal controls are large enough for phone touch input.
	var controls := HBoxContainer.new()
	controls.name = "RaceControls"
	controls.anchor_left = 0.0; controls.anchor_top = 1.0
	controls.anchor_right = 1.0; controls.anchor_bottom = 1.0
	controls.offset_left = 20; controls.offset_top = -112
	controls.offset_right = -20; controls.offset_bottom = -18
	controls.add_theme_constant_override("separation", 10)
	add_child(controls)
	var steering := HBoxContainer.new(); steering.add_theme_constant_override("separation", 8); controls.add_child(steering)
	var left := _make_control_button("◀", 72); steering.add_child(left)
	left.button_down.connect(func(): set_steer(-1.0)); left.button_up.connect(func(): set_steer(0.0))
	var right := _make_control_button("▶", 72); steering.add_child(right)
	right.button_down.connect(func(): set_steer(1.0)); right.button_up.connect(func(): set_steer(0.0))
	var spacer := Control.new(); spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL; controls.add_child(spacer)
	var pedals := HBoxContainer.new(); pedals.add_theme_constant_override("separation", 8); controls.add_child(pedals)
	var brake := _make_control_button("BRAKE", 86); pedals.add_child(brake)
	brake.button_down.connect(func(): set_brake(1.0)); brake.button_up.connect(func(): set_brake(0.0))
	var gas := _make_control_button("GAS", 100); gas.add_theme_color_override("font_color", Color(0.0, 0.95, 0.85)); pedals.add_child(gas)
	gas.button_down.connect(func(): set_throttle(1.0)); gas.button_up.connect(func(): set_throttle(0.0))
	var handbrake := _make_control_button("HANDBRAKE", 92); handbrake.add_theme_font_size_override("font_size", 11); pedals.add_child(handbrake)
	handbrake.button_down.connect(func(): set_handbrake(1.0)); handbrake.button_up.connect(func(): set_handbrake(0.0))

	var camera_btn := _make_control_button("CAM", 62)
	camera_btn.anchor_left = 1.0; camera_btn.anchor_right = 1.0
	camera_btn.anchor_top = 0.0; camera_btn.anchor_bottom = 0.0
	camera_btn.offset_left = -84; camera_btn.offset_top = 76
	camera_btn.offset_right = -20; camera_btn.offset_bottom = 122
	add_child(camera_btn); camera_btn.pressed.connect(toggle_camera)

func _make_control_button(caption: String, width: float) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(width, 66)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color(0.9, 0.96, 1.0))
	b.add_theme_stylebox_override("normal", _panel_style(Color(0.025, 0.05, 0.07, 0.88), Color(0.15, 0.55, 0.68, 0.9)))
	b.add_theme_stylebox_override("pressed", _panel_style(Color(0.0, 0.35, 0.42, 0.96), Color(0.0, 0.9, 1.0, 1.0)))
	b.add_theme_stylebox_override("hover", _panel_style(Color(0.05, 0.12, 0.16, 0.95), Color(0.0, 0.8, 0.95, 1.0)))
	return b

func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg
	s.border_color = border; s.set_border_width_all(1)
	s.set_corner_radius_all(9); s.content_margin_left = 10; s.content_margin_right = 10
	s.content_margin_top = 7; s.content_margin_bottom = 7
	return s

func _bar_style(bg: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.set_corner_radius_all(4); return s

func _style_existing_ui() -> void:
	info_label.add_theme_font_size_override("font_size", 11)
	info_label.add_theme_color_override("font_color", Color(0.75, 0.86, 0.9))
	var garage_btn := get_node_or_null(^"GarageBtn") as Button
	if garage_btn != null:
		garage_btn.text = "GARAGE"
		garage_btn.add_theme_stylebox_override("normal", _panel_style(Color(0.02, 0.05, 0.07, 0.88), Color(0.0, 0.75, 0.9)))

func set_throttle(v: float) -> void:
	if car != null: car.throttle_input = clamp(v, 0.0, 1.0)
func set_brake(v: float) -> void:
	if car != null: car.brake_input = clamp(v, 0.0, 1.0)
func set_handbrake(v: float) -> void:
	if car != null: car.handbrake_input = clamp(v, 0.0, 1.0)
func set_steer(v: float) -> void:
	if car != null: car.steer_input = clamp(v, -1.0, 1.0)
func toggle_camera() -> void:
	if camera != null: camera.toggle_mode()
func toggle_garage() -> void:
	if garage_panel != null:
		garage_panel.visible = not garage_panel.visible
		_refresh_garage()

func select_vehicle(vehicle_id: String) -> void:
	if typeof(VehicleDatabase) == TYPE_NIL or car == null: return
	var cfg := VehicleDatabase.get_by_id(vehicle_id)
	if cfg == null: return
	if typeof(GameState) != TYPE_NIL and not GameState.buy_or_select_vehicle(cfg.vehicle_id, cfg.price_credits):
		_refresh_garage(); return
	car.apply_config(cfg)
	var rig := car.get_node_or_null(^"CarRig") as CarRig
	if rig != null: rig.apply_customization()
	_refresh_garage()

func cycle_paint() -> void:
	if typeof(GameState) != TYPE_NIL:
		GameState.paint_index = (GameState.paint_index + 1) % GameState.PAINT_PALETTE.size()
		GameState.save_game()
	var rig := car.get_node_or_null(^"CarRig") as CarRig if car != null else null
	if rig != null: rig.apply_customization()

func _refresh_garage() -> void:
	if credits_label != null and typeof(GameState) != TYPE_NIL:
		credits_label.text = "CR:%d | Active:%s" % [GameState.credits, GameState.selected_vehicle_id]
