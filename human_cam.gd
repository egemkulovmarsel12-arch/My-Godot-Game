extends SpringArm3D

@onready var camera: Camera3D = $Camera3D
@onready var player = get_parent()

var sensitivity: float = 0.2
var base_spring_length: float = 3.2

# Настройки FOV и камеры
const NORMAL_FOV: float = 75.0
const SPRINT_FOV: float = 90.0

# Смещение камеры над правым плечом
const SHOULDER_OFFSET_H: float = 0.42
const SHOULDER_OFFSET_V: float = 0.12

var bob_timer: float = 0.0
var punch_shake: float = 0.0
var panic_shake: float = 0.0
var catch_lock_active: bool = false
var catch_face_pos: Vector3 = Vector3.ZERO

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if get_parent() is CollisionObject3D:
		add_excluded_object(get_parent().get_rid())

func on_punch_impact(intensity: float) -> void:
	punch_shake = intensity

func set_panic_shake(intensity: float) -> void:
	panic_shake = intensity

func start_catch_face_lock(face_pos: Vector3) -> void:
	catch_lock_active = true
	catch_face_pos = face_pos

func stop_catch_face_lock() -> void:
	catch_lock_active = false
	if camera:
		camera.rotation = Vector3.ZERO

func _input(event: InputEvent) -> void:
	if catch_lock_active:
		return

	# Вращение камеры мышью
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		get_parent().rotate_y(deg_to_rad(-event.relative.x * sensitivity))
		rotate_x(deg_to_rad(-event.relative.y * sensitivity))
		rotation.x = clamp(rotation.x, deg_to_rad(-70.0), deg_to_rad(45.0))

	# Клавиша Control (или Command / Escape): освобождает курсор наружу
	if event is InputEventKey and event.pressed and not event.is_echo():
		if event.keycode == KEY_CTRL or event.physical_keycode == KEY_CTRL \
		or event.keycode == KEY_META or event.physical_keycode == KEY_META:
			if not QuestHUD.is_modal_open:
				_toggle_mouse_capture()

	if event.is_action_pressed("ui_cancel"):
		if not QuestHUD.is_modal_open:
			_toggle_mouse_capture()

	# Клик мышью в окно (только если не открыто модальное окно UI)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not QuestHUD.is_modal_open:
			if player and player.has_method("trigger_action"):
				player.trigger_action()
				get_viewport().set_input_as_handled()
			elif player and player.has_method("trigger_punch"):
				player.trigger_punch()
				get_viewport().set_input_as_handled()

	# Зум колесиком мыши (при зажатом Ctrl / Command / Alt)
	if event is InputEventMouseButton and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.is_command_or_control_autoremap() or event.alt_pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				base_spring_length = clamp(base_spring_length - 0.3, 1.5, 7.0)
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				base_spring_length = clamp(base_spring_length + 0.3, 1.5, 7.0)
				get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if catch_lock_active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and not QuestHUD.is_modal_open:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not player or not camera:
		return

	# Сцена поимки: резкий разворот камеры прямо на лицо монстра + сильная тряска
	if catch_lock_active:
		spring_length = lerp(spring_length, 0.35, delta * 18.0)
		camera.fov = lerp(camera.fov, 54.0, delta * 14.0)
		camera.look_at(catch_face_pos, Vector3.UP)
		camera.h_offset = (randf() * 2.0 - 1.0) * 0.14
		camera.v_offset = (randf() * 2.0 - 1.0) * 0.14
		camera.rotation.z += (randf() * 2.0 - 1.0) * 0.18
		return

	var vel: Vector3 = player.velocity if "velocity" in player else Vector3.ZERO
	var horiz_speed := Vector2(vel.x, vel.z).length()
	var is_moving := horiz_speed > 0.8
	var is_sprint: bool = bool(player.get("is_sprinting")) if ("is_sprinting" in player) else false
	var is_sprinting: bool = is_sprint and is_moving
	var is_on_floor: bool = player.is_on_floor() if player.has_method("is_on_floor") else true

	# 1. Приближение камеры при беге
	var target_distance := base_spring_length
	if is_sprinting:
		target_distance = base_spring_length * 0.72
	spring_length = lerp(spring_length, target_distance, delta * 5.0)

	# 2. Динамический FOV
	var target_fov := NORMAL_FOV
	if is_sprinting:
		target_fov = SPRINT_FOV
	elif is_moving:
		target_fov = NORMAL_FOV + 2.0
	if punch_shake > 0.001:
		target_fov += punch_shake * 40.0
	camera.fov = lerp(camera.fov, target_fov, delta * 8.0)

	# 3. Покачивание камеры при ходьбе + паническая тряска при погоне
	var target_v_offset := SHOULDER_OFFSET_V
	var target_h_offset := SHOULDER_OFFSET_H
	var target_roll := 0.0

	if is_on_floor and is_moving:
		var bob_speed := 10.5
		var v_amp := 0.025
		var h_amp := 0.015
		var roll_amp := deg_to_rad(0.5)
		if is_sprinting:
			bob_speed = 15.5
			v_amp = 0.065
			h_amp = 0.045
			roll_amp = deg_to_rad(1.4)
		bob_timer += delta * bob_speed
		target_v_offset = SHOULDER_OFFSET_V + sin(bob_timer) * v_amp
		target_h_offset = SHOULDER_OFFSET_H + cos(bob_timer * 0.5) * h_amp
		target_roll = sin(bob_timer * 0.5) * roll_amp
	else:
		bob_timer = 0.0

	var total_shake = punch_shake + panic_shake
	if total_shake > 0.001:
		target_v_offset += (randf() * 2.0 - 1.0) * total_shake
		target_h_offset += (randf() * 2.0 - 1.0) * total_shake
		target_roll += (randf() * 2.0 - 1.0) * panic_shake * 1.4
		punch_shake = lerp(punch_shake, 0.0, delta * 14.0)

	camera.v_offset = lerp(camera.v_offset, target_v_offset, delta * 12.0)
	camera.h_offset = lerp(camera.h_offset, target_h_offset, delta * 12.0)
	camera.rotation.z = lerp(camera.rotation.z, target_roll, delta * 10.0)

func _toggle_mouse_capture() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
