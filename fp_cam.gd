extends SpringArm3D

@onready var camera: Camera3D = $Camera3D
@onready var player: CharacterBody3D = get_parent()

var sensitivity: float = 0.2
var base_spring_length: float = 3.5

# Настройки FOV
const NORMAL_FOV: float = 75.0
const SPRINT_FOV: float = 90.0

var bob_timer: float = 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if get_parent() is CollisionObject3D:
		add_excluded_object(get_parent().get_rid())

func _input(event: InputEvent) -> void:
	# Вращение камеры мышью
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		get_parent().rotate_y(deg_to_rad(-event.relative.x * sensitivity))
		rotate_x(deg_to_rad(-event.relative.y * sensitivity))
		rotation.x = clamp(rotation.x, deg_to_rad(-75.0), deg_to_rad(45.0))

	# Клавиша Control (или Command / Escape): освобождает курсор наружу
	if event is InputEventKey and event.pressed and not event.is_echo():
		if event.keycode == KEY_CTRL or event.physical_keycode == KEY_CTRL \
		or event.keycode == KEY_META or event.physical_keycode == KEY_META:
			_toggle_mouse_capture()

	if event.is_action_pressed("ui_cancel"):
		_toggle_mouse_capture()

	# Клик мышью в окно возвращает управление персонажем
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Зум колесиком мыши (базовое расстояние)
	if event is InputEventMouseButton and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			base_spring_length = clamp(base_spring_length - 0.3, 1.5, 8.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			base_spring_length = clamp(base_spring_length + 0.3, 1.5, 8.0)

func _process(delta: float) -> void:
	if not player or not camera:
		return

	var horiz_speed := Vector2(player.velocity.x, player.velocity.z).length()
	var is_moving := horiz_speed > 0.8
	var is_sprinting: bool = player.is_sprinting and is_moving
	var is_on_floor: bool = player.is_on_floor()

	# 1. Приближение камеры при беге (камера подтягивается ближе для экшен-эффекта)
	var target_distance := base_spring_length
	if is_sprinting:
		target_distance = base_spring_length * 0.72
	spring_length = lerp(spring_length, target_distance, delta * 5.0)

	# 2. Динамический FOV (расширение поля зрения на скорости)
	var target_fov := NORMAL_FOV
	if is_sprinting:
		target_fov = SPRINT_FOV
	elif is_moving:
		target_fov = NORMAL_FOV + 2.0
	camera.fov = lerp(camera.fov, target_fov, delta * 6.0)

	# 3. Ощутимое покачивание экрана от шагов при ходьбе и беге
	var target_v_offset := 0.0
	var target_h_offset := 0.0
	var target_roll := 0.0

	if is_on_floor and is_moving:
		var bob_speed := 8.0
		var v_amp := 0.025
		var h_amp := 0.015
		var roll_amp := deg_to_rad(0.5)

		if is_sprinting:
			bob_speed = 13.5            # Быстрый шаг бега
			v_amp = 0.065                # Заметный вертикальный кач от ударов стоп
			h_amp = 0.045                # Горизонтальное покачивание корпуса
			roll_amp = deg_to_rad(1.4)   # Наклон камеры в такт шагам

		bob_timer += delta * bob_speed
		target_v_offset = sin(bob_timer) * v_amp
		target_h_offset = cos(bob_timer * 0.5) * h_amp
		target_roll = sin(bob_timer * 0.5) * roll_amp
	else:
		bob_timer = 0.0

	camera.v_offset = lerp(camera.v_offset, target_v_offset, delta * 12.0)
	camera.h_offset = lerp(camera.h_offset, target_h_offset, delta * 12.0)
	camera.rotation.z = lerp(camera.rotation.z, target_roll, delta * 10.0)

func _toggle_mouse_capture() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
