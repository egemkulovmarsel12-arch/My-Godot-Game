extends CharacterBody3D

const WALK_SPEED = 8.0
const SPRINT_SPEED = 14.5
const CROUCH_SPEED = 4.0
const JUMP_VELOCITY = 7.5

# Естественная гравитация
const GRAVITY_UP_MULTIPLIER = 2.2
const GRAVITY_FALL_MULTIPLIER = 2.6

# Состояние автобега и сидения
var is_sprinting: bool = false
var is_crouching: bool = false

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var spring_arm: SpringArm3D = $SpringArm3D

func _ready() -> void:
	if collision_shape and collision_shape.shape:
		collision_shape.shape = collision_shape.shape.duplicate()

func _unhandled_input(event: InputEvent) -> void:
	# Клавиша C переключает приседание / сидение
	if event.is_action_pressed("crouch") and not event.is_echo() \
	or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_C or event.physical_keycode == KEY_C)):
		is_crouching = !is_crouching
		if is_crouching:
			is_sprinting = false

	# Одиночное нажатие на Shift (не нужно удерживать) включает / выключает автобег
	if (event.is_action_pressed("sprint") and not event.is_echo()) \
	or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_SHIFT or event.physical_keycode == KEY_SHIFT)):
		if is_crouching:
			is_crouching = false
		is_sprinting = !is_sprinting

	# Нажатие любой клавиши ходьбы (W, A, S, D) отменяет бег
	if event.is_action_pressed("forward") or event.is_action_pressed("backwards") \
	or event.is_action_pressed("left") or event.is_action_pressed("right"):
		is_sprinting = false

func _physics_process(delta: float) -> void:
	# Естественная гравитация
	if not is_on_floor():
		var grav = get_gravity()
		if velocity.y < 0:
			velocity += grav * GRAVITY_FALL_MULTIPLIER * delta
		else:
			velocity += grav * GRAVITY_UP_MULTIPLIER * delta

	# Прыжок
	if Input.is_action_just_pressed("jump") and is_on_floor():
		if is_crouching:
			is_crouching = false
		velocity.y = JUMP_VELOCITY

	# Плавное изменение высоты коллизии и камеры при сидении
	var target_h = 1.15 if is_crouching else 2.0
	var target_cam_y = 0.95 if is_crouching else 1.4

	if collision_shape and collision_shape.shape:
		collision_shape.shape.height = lerp(collision_shape.shape.height, target_h, delta * 10.0)
		collision_shape.position.y = collision_shape.shape.height * 0.5

	if spring_arm:
		spring_arm.position.y = lerp(spring_arm.position.y, target_cam_y, delta * 10.0)

	# Проверяем ручной ввод клавиш ходьбы (WASD)
	var input_dir := Input.get_vector("left", "right", "forward", "backwards")

	var target_speed := WALK_SPEED
	var move_direction := Vector3.ZERO

	if input_dir != Vector2.ZERO:
		is_sprinting = false
		move_direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		target_speed = CROUCH_SPEED if is_crouching else WALK_SPEED
	elif is_sprinting and not is_crouching:
		move_direction = -transform.basis.z
		target_speed = SPRINT_SPEED

	# Плавный разгон и торможение с инерцией для ощущения скорости
	if move_direction != Vector3.ZERO:
		velocity.x = move_toward(velocity.x, move_direction.x * target_speed, target_speed * 7.5 * delta)
		velocity.z = move_toward(velocity.z, move_direction.z * target_speed, target_speed * 7.5 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPRINT_SPEED * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, SPRINT_SPEED * 8.0 * delta)

	move_and_slide()

	# Визуальный наклон тела персонажа вперед при беге и приседание
	if mesh_instance:
		var target_scale_y = 0.6 if is_crouching else 1.0
		mesh_instance.scale.y = lerp(mesh_instance.scale.y, target_scale_y, delta * 10.0)

		var horiz_speed := Vector2(velocity.x, velocity.z).length()
		var target_lean := 0.0
		if is_on_floor() and horiz_speed > 1.0 and not is_crouching:
			if is_sprinting:
				target_lean = deg_to_rad(12.0)
			else:
				target_lean = deg_to_rad(3.5)
		mesh_instance.rotation.x = lerp(mesh_instance.rotation.x, target_lean, delta * 8.0)
