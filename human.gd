extends CharacterBody3D

const WALK_SPEED = 8.0
const SPRINT_SPEED = 14.5
const CROUCH_SPEED = 4.2
const JUMP_VELOCITY = 7.5

# Естественная гравитация (быстрое и четкое приземление)
const GRAVITY_UP_MULTIPLIER = 2.2
const GRAVITY_FALL_MULTIPLIER = 2.6

# Состояние автобега и сидения
var is_sprinting: bool = false
var is_crouching: bool = false

# Система ударов кулаками "раз-два" в стиле Free Fire
var punch_state: int = 0 # 0 = нет, 1 = левый удар (раз), 2 = правый удар (два)
var punch_timer: float = 0.0
const PUNCH_DURATION: float = 0.22 # Молниеносный удар
var combo_buffered: bool = false
var combo_reset_timer: float = 0.0
const COMBO_WINDOW: float = 0.38 # Окно для продолжения комбо "раз-два"

# Ноды тела персонажа
@onready var model: Node3D = $Model
@onready var torso: MeshInstance3D = $Model/Torso
@onready var head_pivot: Node3D = $Model/HeadPivot

@onready var left_arm_pivot: Node3D = $Model/LeftArmPivot
@onready var left_forearm_pivot: Node3D = $Model/LeftArmPivot/LeftForearmPivot
@onready var left_hand: MeshInstance3D = $Model/LeftArmPivot/LeftForearmPivot/LeftHand
@onready var left_punch_fx: MeshInstance3D = $Model/LeftArmPivot/LeftForearmPivot/LeftPunchFX

@onready var right_arm_pivot: Node3D = $Model/RightArmPivot
@onready var right_forearm_pivot: Node3D = $Model/RightArmPivot/RightForearmPivot
@onready var right_hand: MeshInstance3D = $Model/RightArmPivot/RightForearmPivot/RightHand
@onready var right_punch_fx: MeshInstance3D = $Model/RightArmPivot/RightForearmPivot/RightPunchFX

@onready var left_leg_pivot: Node3D = $Model/LeftLegPivot
@onready var left_knee_pivot: Node3D = $Model/LeftLegPivot/LeftKneePivot
@onready var right_leg_pivot: Node3D = $Model/RightLegPivot
@onready var right_knee_pivot: Node3D = $Model/RightLegPivot/RightKneePivot

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var spring_arm: SpringArm3D = $SpringArm3D

# Инвентарь на 8 слотов (как в Minecraft) и оружие в руках
@onready var inventory_hud: CanvasLayer = get_node_or_null("InventoryHUD")
@onready var item_holder: Node3D = get_node_or_null("Model/RightArmPivot/RightForearmPivot/RightHand/ItemHolder")

var active_slot: int = 0
var active_item_id: String = "fists"

# Взмах оружием / инструментом
var weapon_swing_state: int = 0
var weapon_swing_timer: float = 0.0
const WEAPON_SWING_DURATION: float = 0.25

var default_col_height: float = 1.85
var crouch_col_height: float = 1.15
var default_arm_y: float = 1.45
var crouch_arm_y: float = 0.95

var anim_timer: float = 0.0
var idle_timer: float = 0.0
var was_in_air: bool = false
var landing_dip: float = 0.0

# Хоррор-системы: удержание [E], фонарик [F/R], выносливость, шаги + эффект лишнего шага
const HOLD_INTERACT_DURATION: float = 4.2
var hold_target: Node = null
var hold_progress: float = 0.0

var flashlight_light: SpotLight3D = null
var flashlight_on: bool = true
var flashlight_battery: float = 100.0
var recharge_cooldown: float = 0.0

var stamina: float = 100.0
var is_exhausted: bool = false
var breath_timer: float = 0.0

var player_step_audio: AudioStreamPlayer3D = null
var phantom_step_audio: AudioStreamPlayer3D = null
var player_step_timer: float = 0.0
var was_moving_horiz: bool = false
var extra_step_cooldown: float = 0.0
var pending_extra_step_timer: float = -1.0

func _ready() -> void:
	add_to_group("player")
	if collision_shape and collision_shape.shape:
		collision_shape.shape = collision_shape.shape.duplicate()

	# Настройки плавного прохождения любых лестниц и склонов (без прыжков и застреваний!)
	floor_snap_length = 0.45
	floor_constant_speed = true
	floor_max_angle = deg_to_rad(54.0)
	floor_stop_on_slope = true

	_setup_horror_gear()

	# Инициализация хотбара инвентаря
	if has_node("InventoryHUD"):
		inventory_hud = $InventoryHUD
		inventory_hud.slot_changed.connect(_on_inventory_slot_changed)
		_update_held_item(inventory_hud.current_slot)

func _on_inventory_slot_changed(slot_idx: int, item_data: Dictionary) -> void:
	active_slot = slot_idx
	active_item_id = str(item_data.get("id", ""))
	_update_held_item(slot_idx)

func _update_held_item(slot_idx: int) -> void:
	if not item_holder:
		item_holder = get_node_or_null("Model/RightArmPivot/RightForearmPivot/RightHand/ItemHolder")
	if not item_holder:
		return
		
	for child in item_holder.get_children():
		child.visible = false
		
	if not inventory_hud or slot_idx >= inventory_hud.inventory_data.size():
		active_item_id = ""
		return
		
	var item = inventory_hud.inventory_data[slot_idx]
	var item_id = item.get("id", "")
	active_item_id = item_id
	
	if item_id == "" or item.get("count", 0) <= 0:
		active_item_id = ""
		return

	match item_id:
		"sword":
			var s = item_holder.get_node_or_null("HeldSword")
			if s: s.visible = true
		"block":
			var b = item_holder.get_node_or_null("HeldBlock")
			if b: b.visible = true
		"apple":
			var a = item_holder.get_node_or_null("HeldApple")
			if a: a.visible = true
		"bow":
			var bw = item_holder.get_node_or_null("HeldBow")
			if bw: bw.visible = true
		"pickaxe":
			var p = item_holder.get_node_or_null("HeldPickaxe")
			if p: p.visible = true
		"food":
			var f = item_holder.get_node_or_null("HeldFood")
			if f: f.visible = true
		"compass":
			var c = item_holder.get_node_or_null("HeldCompass")
			if c: c.visible = true

func try_pickup_item(item_data: Dictionary) -> bool:
	if inventory_hud and inventory_hud.has_method("add_item"):
		var accepted = inventory_hud.add_item(item_data)
		if accepted:
			_update_held_item(inventory_hud.current_slot)
			return true
	return false

func has_item(id: String) -> bool:
	if inventory_hud and inventory_hud.has_method("has_item"):
		return inventory_hud.has_item(id)
	return false

func remove_item(id: String, count: int = 1) -> bool:
	if inventory_hud and inventory_hud.has_method("remove_item_by_id"):
		var res = inventory_hud.remove_item_by_id(id, count)
		_update_held_item(active_slot)
		return res
	return false

func get_best_interactable() -> Node:
	var tree = get_tree()
	if not tree: return null
	var interactables = tree.get_nodes_in_group("interactable")
	var best_obj: Node = null
	var min_dist: float = 3.2
	for obj in interactables:
		if is_instance_valid(obj) and obj is Node3D:
			var d = global_position.distance_to(obj.global_position)
			if d < min_dist:
				min_dist = d
				best_obj = obj
	return best_obj

func try_interact() -> void:
	var target = get_best_interactable()
	if target and target.has_method("interact"):
		target.interact(self)

func drop_current_item() -> void:
	if not inventory_hud or not inventory_hud.has_method("remove_item_from_current_slot"):
		return
	var dropped = inventory_hud.remove_item_from_current_slot(1)
	if dropped.is_empty() or dropped.get("id", "") == "":
		return
	
	# Спавним 3D-предмет на земле перед персонажем в стиле Minecraft
	var spawn_pos = global_position - transform.basis.z * 1.5 + Vector3(0, 0.4, 0)
	var drop_script = load("res://item_drop.gd")
	if drop_script and drop_script.has_method("spawn_drop"):
		var parent_node = get_parent() if get_parent() else self
		drop_script.spawn_drop(parent_node, spawn_pos, dropped["id"], 1, 1.2)
	
	trigger_weapon_swing()

func trigger_action() -> void:
	if active_item_id == "" or active_item_id == "fists":
		trigger_punch()
	else:
		trigger_weapon_swing()

func trigger_weapon_swing() -> void:
	if weapon_swing_state == 0:
		weapon_swing_state = 1
		weapon_swing_timer = 0.0
		# Кинетический микро-шаг вперед с рубящим ударом
		velocity += -transform.basis.z * 1.5
		if spring_arm and spring_arm.has_method("on_punch_impact"):
			spring_arm.on_punch_impact(0.055)

func trigger_punch() -> void:
	# Вызывается при клике ЛКМ с кулаками
	if punch_state == 0:
		# Начинаем удар 1: Левый хук / джеб ("Раз!")
		punch_state = 1
		punch_timer = 0.0
		combo_buffered = false
		combo_reset_timer = COMBO_WINDOW
		# Кинетический микро-шаг вперед с ударом
		velocity += -transform.basis.z * 1.6
		if spring_arm and spring_arm.has_method("on_punch_impact"):
			spring_arm.on_punch_impact(0.045)
	elif punch_state == 1:
		# Буферизуем удар 2 ("Два!") для мгновенного перехода в комбо
		combo_buffered = true
	elif punch_state == 2:
		# Буферизуем продолжение комбо
		combo_buffered = true

func _unhandled_input(event: InputEvent) -> void:
	if QuestHUD.is_modal_open:
		return

	# ЛКМ (Левая кнопка мыши) — Действие / Атака в зависимости от активного слота
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			trigger_action()

	# Клавиша C — переключение сидения / приседания в стиле Free Fire
	if event.is_action_pressed("crouch") and not event.is_echo() \
	or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_C or event.physical_keycode == KEY_C)):
		is_crouching = !is_crouching
		if is_crouching:
			is_sprinting = false

	# Одиночное нажатие Shift — автобег в сторону взгляда
	if (event.is_action_pressed("sprint") and not event.is_echo()) \
	or (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_SHIFT or event.physical_keycode == KEY_SHIFT)):
		if is_crouching:
			is_crouching = false
		is_sprinting = !is_sprinting

	# Нажатие клавиш движения (WASD) — переход в обычную ходьбу
	if event.is_action_pressed("forward") or event.is_action_pressed("backwards") \
	or event.is_action_pressed("left") or event.is_action_pressed("right"):
		is_sprinting = false

	# Клавиша E — Взаимодействие (быстрое для записок/терминалов, долгое удержание для опасных объектов)
	if (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_E or event.physical_keycode == KEY_E)):
		var target = get_best_interactable()
		if target and not _requires_hold_interact(target):
			try_interact()

	# Клавиша F — Включить / выключить фонарик
	if (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_F or event.physical_keycode == KEY_F)):
		toggle_flashlight()

	# Клавиша R — Шумная подзарядка фонарика (выдает позицию монстрам!)
	if (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_R or event.physical_keycode == KEY_R)):
		recharge_flashlight()

	# Клавиша Q — Выбросить выбранный предмет из рук
	if (event is InputEventKey and event.pressed and not event.is_echo() and (event.keycode == KEY_Q or event.physical_keycode == KEY_Q)):
		drop_current_item()

func _physics_process(delta: float) -> void:
	# Обновление подсказки взаимодействия в HUD
	var current_interactable = get_best_interactable()
	if current_interactable and current_interactable.has_method("get_prompt"):
		var prompt = current_interactable.get_prompt(self)
		if QuestManager.instance:
			QuestManager.instance.interaction_prompt_changed.emit(prompt)
	else:
		if QuestManager.instance:
			QuestManager.instance.interaction_prompt_changed.emit("")

	# Обновление таймеров ударов кулаками "раз-два"
	if punch_state > 0:
		punch_timer += delta
		if punch_timer >= PUNCH_DURATION:
			if punch_state == 1:
				if combo_buffered:
					# Мгновенно переходим во второй удар ("Два!")
					punch_state = 2
					punch_timer = 0.0
					combo_buffered = false
					combo_reset_timer = COMBO_WINDOW
					velocity += -transform.basis.z * 1.8
					if spring_arm and spring_arm.has_method("on_punch_impact"):
						spring_arm.on_punch_impact(0.065)
				else:
					punch_state = 0
			elif punch_state == 2:
				if combo_buffered:
					# Циклический переход обратно в первый удар
					punch_state = 1
					punch_timer = 0.0
					combo_buffered = false
					combo_reset_timer = COMBO_WINDOW
					velocity += -transform.basis.z * 1.6
					if spring_arm and spring_arm.has_method("on_punch_impact"):
						spring_arm.on_punch_impact(0.045)
				else:
					punch_state = 0
	else:
		if combo_reset_timer > 0.0:
			combo_reset_timer -= delta

	# Обновление таймера взмаха оружием / инструментом
	if weapon_swing_state > 0:
		weapon_swing_timer += delta
		if weapon_swing_timer >= WEAPON_SWING_DURATION:
			weapon_swing_state = 0

	# Включение / выключение визуальных эффектов рассечения воздуха кулаком
	if left_punch_fx:
		left_punch_fx.visible = (punch_state == 1 and punch_timer > 0.02 and punch_timer < 0.20)
	if right_punch_fx:
		right_punch_fx.visible = (punch_state == 2 and punch_timer > 0.02 and punch_timer < 0.20)

	# Гравитация
	var on_ground := is_on_floor()
	if not on_ground:
		var grav = get_gravity()
		if velocity.y < 0:
			velocity += grav * GRAVITY_FALL_MULTIPLIER * delta
		else:
			velocity += grav * GRAVITY_UP_MULTIPLIER * delta

	# Прыжок
	if not QuestHUD.is_modal_open and Input.is_action_just_pressed("jump") and on_ground:
		if is_crouching:
			is_crouching = false
		velocity.y = JUMP_VELOCITY

	# Детекция удара о землю при приземлении
	if on_ground and was_in_air:
		landing_dip = 0.15 # Пружинящее приседание при приземлении
	was_in_air = !on_ground
	landing_dip = lerp(landing_dip, 0.0, delta * 12.0)

	# Плавная подстройка коллизии и высоты камеры под сидение / стояние
	var target_col_h = crouch_col_height if is_crouching else default_col_height
	var target_arm_y = crouch_arm_y if is_crouching else default_arm_y

	if collision_shape and collision_shape.shape:
		collision_shape.shape.height = lerp(collision_shape.shape.height, target_col_h, delta * 10.0)
		collision_shape.position.y = collision_shape.shape.height * 0.5

	if spring_arm:
		spring_arm.position.y = lerp(spring_arm.position.y, target_arm_y, delta * 10.0)

	# Обработка долгого удержания [E] для опасных заданий
	_update_hold_interact(delta, current_interactable)

	# Проверяем ручной ввод с клавиатуры (WASD)
	var input_dir := Vector2.ZERO
	if not QuestHUD.is_modal_open and hold_target == null:
		input_dir = Input.get_vector("left", "right", "forward", "backwards")
	else:
		is_sprinting = false

	if is_exhausted:
		is_sprinting = false

	var target_speed := WALK_SPEED
	var move_direction := Vector3.ZERO

	if input_dir != Vector2.ZERO:
		is_sprinting = false
		move_direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		target_speed = CROUCH_SPEED if is_crouching else WALK_SPEED
	elif is_sprinting and not is_crouching:
		move_direction = -transform.basis.z
		target_speed = SPRINT_SPEED

	# Плавный разгон и торможение с инерцией
	if move_direction != Vector3.ZERO:
		velocity.x = move_toward(velocity.x, move_direction.x * target_speed, target_speed * 7.5 * delta)
		velocity.z = move_toward(velocity.z, move_direction.z * target_speed, target_speed * 7.5 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPRINT_SPEED * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, SPRINT_SPEED * 8.0 * delta)

	# Автоматический подъем по ступеням при ходьбе и беге
	if on_ground and (velocity.x != 0.0 or velocity.z != 0.0):
		_step_climb_assist(delta)

	move_and_slide()

	# Хоррор-системы: фонарик, выносливость, шаги и эффект лишнего шага
	_update_horror_systems(delta, on_ground)

	# Анимации в стиле Free Fire (ноги, торс, голова, удары кулаками)
	_animate_free_fire(delta)

func _setup_horror_gear() -> void:
	# Узкий, слегка дрожащий луч фонарика на камере
	if spring_arm and spring_arm.has_node("Camera3D"):
		var cam = spring_arm.get_node("Camera3D")
		flashlight_light = SpotLight3D.new()
		flashlight_light.name = "HorrorFlashlight"
		flashlight_light.light_color = Color(1.0, 0.94, 0.80)
		flashlight_light.light_energy = 4.2
		flashlight_light.spot_range = 25.0
		flashlight_light.spot_angle = 26.0
		flashlight_light.spot_attenuation = 1.35
		flashlight_light.shadow_enabled = true
		cam.add_child(flashlight_light)
	
	# 3D-аудио для шагов игрока и эффекта «лишнего шага» за спиной
	player_step_audio = AudioStreamPlayer3D.new()
	player_step_audio.stream = ProceduralAudio.gen_player_step()
	player_step_audio.volume_db = -8.0
	add_child(player_step_audio)
	
	phantom_step_audio = AudioStreamPlayer3D.new()
	phantom_step_audio.stream = ProceduralAudio.gen_player_step()
	phantom_step_audio.position = Vector3(0, 0.1, 1.35) # Позади спины игрока!
	phantom_step_audio.volume_db = -4.0
	phantom_step_audio.pitch_scale = 0.88
	add_child(phantom_step_audio)

func _requires_hold_interact(target: Node) -> bool:
	if not target:
		return false
	# Опасные объекты требуют долгого удержания [E] (4.2 сек)
	if target is QuestSwitch:
		return not target.is_active
	if target is QuestPedestal:
		return (not target.is_activated) and has_item(target.required_item_id)
	if target is QuestDoor:
		return (not target.is_unlocked) and has_item("lockpick")
	if target.get_class() == "Node3D" and target.name == "QuestKeyConsole":
		return has_item("gate_key")
	return false

func _update_hold_interact(delta: float, current_interactable: Node) -> void:
	var e_held = (not QuestHUD.is_modal_open) and Input.is_physical_key_pressed(KEY_E)
	if e_held and current_interactable and _requires_hold_interact(current_interactable):
		if hold_target != current_interactable:
			hold_target = current_interactable
			hold_progress = 0.0
		hold_progress += delta / HOLD_INTERACT_DURATION
		# Во время удержания слышен тихий шум возни
		if HorrorDirector.instance and fmod(hold_progress, 0.25) < delta:
			HorrorDirector.instance.emit_noise(global_position, 14.0, "work")
		if hold_progress >= 1.0:
			var completed = hold_target
			hold_target = null
			hold_progress = 0.0
			if completed and completed.has_method("interact"):
				completed.interact(self)
			# Громкий шум при завершении — мгновенно передает координаты ближайшему монстру!
			ProceduralAudio.play_sound(self, "objective_siren")
			if HorrorDirector.instance:
				HorrorDirector.instance.emit_noise(global_position, 52.0, "objective")
	else:
		hold_target = null
		hold_progress = 0.0

func toggle_flashlight() -> void:
	flashlight_on = !flashlight_on
	ProceduralAudio.play_sound(self, "flashlight_click")
	if flashlight_light:
		flashlight_light.visible = flashlight_on and flashlight_battery > 0.5

func recharge_flashlight() -> void:
	if recharge_cooldown > 0.0 or flashlight_battery >= 99.0:
		return
	recharge_cooldown = 1.2
	flashlight_battery = min(100.0, flashlight_battery + 35.0)
	ProceduralAudio.play_sound(self, "flashlight_crank")
	# Подзарядка фонарика издает громкий механический скрежет!
	if HorrorDirector.instance:
		HorrorDirector.instance.emit_noise(global_position, 28.0, "recharge")

func _update_horror_systems(delta: float, on_ground: bool) -> void:
	if recharge_cooldown > 0.0:
		recharge_cooldown -= delta
	if extra_step_cooldown > 0.0:
		extra_step_cooldown -= delta
	
	var is_dev = HorrorDirector.is_dev_mode()
	
	# 1. Разряд, дрожание и мерцание узкого луча фонарика
	if not is_dev and flashlight_on and flashlight_battery > 0.0:
		flashlight_battery = max(0.0, flashlight_battery - delta * 1.45)
	if flashlight_light:
		if is_dev or not flashlight_on or flashlight_battery <= 0.1:
			flashlight_light.visible = false
		else:
			flashlight_light.visible = true
			var t_sec = Time.get_ticks_msec() * 0.001
			var danger = HorrorDirector.instance.current_danger if HorrorDirector.instance else 0.0
			var tremor = 0.006 + danger * 0.022
			flashlight_light.rotation.x = sin(t_sec * 6.5) * tremor
			flashlight_light.rotation.y = cos(t_sec * 5.2) * tremor
			var flicker_chance = 0.16 if flashlight_battery < 20.0 else (0.09 if danger > 0.72 else 0.0)
			if flicker_chance > 0.0 and randf() < flicker_chance:
				flashlight_light.light_energy = randf_range(0.2, 1.4)
			else:
				flashlight_light.light_energy = 4.2
	
	# 2. Выносливость и тяжелое дыхание (в Dev Mode — бесконечный бег!)
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_dev:
		stamina = 100.0
		is_exhausted = false
	else:
		if is_sprinting and horiz_speed > 2.0:
			stamina = max(0.0, stamina - delta * 24.0)
			if stamina <= 2.0:
				is_exhausted = true
				is_sprinting = false
		else:
			stamina = min(100.0, stamina + delta * (11.0 if horiz_speed < 0.5 else 6.0))
			if is_exhausted and stamina >= 35.0:
				is_exhausted = false
		
		if is_exhausted or stamina < 22.0:
			breath_timer -= delta
			if breath_timer <= 0.0:
				breath_timer = 1.6
				ProceduralAudio.play_sound(self, "heavy_breath")
				if HorrorDirector.instance:
					HorrorDirector.instance.emit_noise(global_position, 16.0, "breath")
	
	# 3. Шаги игрока + передача шума + Эффект лишнего шага (0.42–0.50 сек после резкой остановки)
	var moving_now = on_ground and horiz_speed > 0.7
	if moving_now:
		pending_extra_step_timer = -1.0
		player_step_timer -= delta
		if player_step_timer <= 0.0:
			player_step_timer = 0.28 if is_sprinting else (0.62 if is_crouching else 0.42)
			if player_step_audio:
				player_step_audio.volume_db = -3.0 if is_sprinting else (-18.0 if is_crouching else -10.0)
				player_step_audio.pitch_scale = randf_range(0.92, 1.08)
				player_step_audio.play()
			if HorrorDirector.instance:
				var n_rad = 24.0 if is_sprinting else (2.5 if is_crouching else 9.0)
				var n_tag = "sprint" if is_sprinting else ("crouch" if is_crouching else "walk")
				HorrorDirector.instance.emit_noise(global_position, n_rad, n_tag)
	elif was_moving_horiz and extra_step_cooldown <= 0.0:
		# Резкая остановка — 35% шанс «лишнего шага» сзади!
		if randf() < 0.35:
			pending_extra_step_timer = randf_range(0.42, 0.50)
			extra_step_cooldown = 12.0
	was_moving_horiz = moving_now
	
	if pending_extra_step_timer > 0.0:
		pending_extra_step_timer -= delta
		if pending_extra_step_timer <= 0.0:
			pending_extra_step_timer = -1.0
			if phantom_step_audio:
				phantom_step_audio.play()

const MAX_STEP_HEIGHT: float = 0.42

func _step_climb_assist(delta: float) -> void:
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if horiz_vel.is_zero_approx():
		return

	var horiz_step := horiz_vel * delta
	if test_move(global_transform, horiz_step):
		for h in [0.2, 0.32, MAX_STEP_HEIGHT]:
			var up_trans := global_transform.translated(Vector3(0.0, h, 0.0))
			if not test_move(up_trans, horiz_step):
				global_position.y += h
				break

func _animate_free_fire(delta: float) -> void:
	if not model or not left_arm_pivot or not left_leg_pivot:
		return

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var on_ground := is_on_floor()

	# --- 1. АНИМАЦИЯ НОГ, КОРПУСА И ГОЛОВЫ ---
	if is_crouching:
		# РЕАЛИСТИЧНЫЙ ТАКТИЧЕСКИЙ ПРИСЕД / СИДЕНИЕ В СТИЛЕ FREE FIRE
		var target_y := -0.44 - landing_dip
		model.position.y = lerp(model.position.y, target_y, delta * 14.0)

		if horiz_speed > 0.4:
			# Скрытное тактическое перемещение в приседе (Crouch-creep)
			anim_timer += delta * (horiz_speed * 1.6)
			var leg_step := sin(anim_timer) * deg_to_rad(24.0)
			left_leg_pivot.rotation.x = lerp(left_leg_pivot.rotation.x, deg_to_rad(62.0) + leg_step, delta * 12.0)
			right_leg_pivot.rotation.x = lerp(right_leg_pivot.rotation.x, deg_to_rad(62.0) - leg_step, delta * 12.0)
			left_leg_pivot.rotation.z = lerp(left_leg_pivot.rotation.z, deg_to_rad(12.0), delta * 8.0)
			right_leg_pivot.rotation.z = lerp(right_leg_pivot.rotation.z, deg_to_rad(-12.0), delta * 8.0)
			left_knee_pivot.rotation.x = lerp(left_knee_pivot.rotation.x, deg_to_rad(-82.0), delta * 12.0)
			right_knee_pivot.rotation.x = lerp(right_knee_pivot.rotation.x, deg_to_rad(-82.0), delta * 12.0)
			model.rotation.x = lerp(model.rotation.x, deg_to_rad(-14.0), delta * 10.0)
			model.position.z = lerp(model.position.z, -0.05, delta * 10.0)
			if head_pivot:
				head_pivot.rotation.x = lerp(head_pivot.rotation.x, deg_to_rad(14.0), delta * 10.0)
		else:
			# Реалистичное сидение в боевом приседе (устойчивый присед, руки на коленях, голова вперед)
			idle_timer += delta * 2.0
			var breathe := sin(idle_timer) * deg_to_rad(1.2)

			# Ноги согнуты в бедрах и коленях, ступни стоят на земле, колени вперед
			left_leg_pivot.rotation.x = lerp(left_leg_pivot.rotation.x, deg_to_rad(70.0), delta * 14.0)
			left_leg_pivot.rotation.y = lerp(left_leg_pivot.rotation.y, deg_to_rad(-8.0), delta * 10.0)
			left_leg_pivot.rotation.z = lerp(left_leg_pivot.rotation.z, deg_to_rad(14.0), delta * 10.0)
			left_knee_pivot.rotation.x = lerp(left_knee_pivot.rotation.x, deg_to_rad(-88.0), delta * 14.0)

			right_leg_pivot.rotation.x = lerp(right_leg_pivot.rotation.x, deg_to_rad(70.0), delta * 14.0)
			right_leg_pivot.rotation.y = lerp(right_leg_pivot.rotation.y, deg_to_rad(8.0), delta * 10.0)
			right_leg_pivot.rotation.z = lerp(right_leg_pivot.rotation.z, deg_to_rad(-14.0), delta * 10.0)
			right_knee_pivot.rotation.x = lerp(right_knee_pivot.rotation.x, deg_to_rad(-88.0), delta * 14.0)

			# Корпус естественно наклонен вперед над коленями
			model.rotation.x = lerp(model.rotation.x, deg_to_rad(-14.0) + breathe * 0.5, delta * 10.0)
			model.rotation.z = lerp(model.rotation.z, 0.0, delta * 8.0)
			model.position.z = lerp(model.position.z, -0.04, delta * 10.0)

			# Голова поднята вперед, смотрит прямо перед собой на горизонт
			if head_pivot:
				head_pivot.rotation.x = lerp(head_pivot.rotation.x, deg_to_rad(14.0) - breathe * 0.3, delta * 10.0)
	elif not on_ground:
		# ПОЛЕТ / ПРЫЖОК В ВОЗДУХЕ
		model.position.y = lerp(model.position.y, 0.0, delta * 8.0)
		model.position.z = lerp(model.position.z, -0.04, delta * 8.0)
		# Ноги согнуты в коленях назад
		left_leg_pivot.rotation.x = lerp(left_leg_pivot.rotation.x, deg_to_rad(-18.0), delta * 10.0)
		right_leg_pivot.rotation.x = lerp(right_leg_pivot.rotation.x, deg_to_rad(-14.0), delta * 10.0)
		left_knee_pivot.rotation.x = lerp(left_knee_pivot.rotation.x, deg_to_rad(-55.0), delta * 10.0)
		right_knee_pivot.rotation.x = lerp(right_knee_pivot.rotation.x, deg_to_rad(-45.0), delta * 10.0)
		model.rotation.x = lerp(model.rotation.x, deg_to_rad(-8.0), delta * 8.0)
		if head_pivot:
			head_pivot.rotation.x = lerp(head_pivot.rotation.x, deg_to_rad(6.0), delta * 8.0)
	elif horiz_speed > 0.5:
		if is_sprinting:
			# СПРИНТ В СТИЛЕ FREE FIRE (агрессивный наклон торса вперед!)
			anim_timer += delta * (horiz_speed * 1.35)
			var leg_phase := sin(anim_timer)
			var hip_swing := leg_phase * deg_to_rad(54.0)

			left_leg_pivot.rotation.x = lerp(left_leg_pivot.rotation.x, hip_swing, delta * 14.0)
			right_leg_pivot.rotation.x = lerp(right_leg_pivot.rotation.x, -hip_swing, delta * 14.0)

			# Задняя нога сгибается в колене НАЗАД (-X) на высокий захлест
			var left_knee: float = -maxf(0.0, -leg_phase) * deg_to_rad(85.0)
			var right_knee: float = -maxf(0.0, leg_phase) * deg_to_rad(85.0)
			left_knee_pivot.rotation.x = lerp(left_knee_pivot.rotation.x, left_knee, delta * 16.0)
			right_knee_pivot.rotation.x = lerp(right_knee_pivot.rotation.x, right_knee, delta * 16.0)

			# Наклон торса и всего тела ВПЕРЕД по ходу бега (-X)
			model.rotation.x = lerp(model.rotation.x, deg_to_rad(-22.0), delta * 12.0)
			model.rotation.z = lerp(model.rotation.z, leg_phase * deg_to_rad(2.5), delta * 10.0)
			model.position.z = lerp(model.position.z, -0.09, delta * 10.0)
			if head_pivot:
				head_pivot.rotation.x = lerp(head_pivot.rotation.x, deg_to_rad(14.0), delta * 12.0)

			var step_bounce: float = absf(sin(anim_timer)) * 0.055 - landing_dip
			model.position.y = lerp(model.position.y, step_bounce, delta * 12.0)
		else:
			# ОБЫЧНАЯ ХОДЬБА (естественный наклон торса вперед)
			anim_timer += delta * (horiz_speed * 1.55)
			var leg_phase := sin(anim_timer)
			var hip_swing := leg_phase * deg_to_rad(34.0)

			left_leg_pivot.rotation.x = lerp(left_leg_pivot.rotation.x, hip_swing, delta * 12.0)
			right_leg_pivot.rotation.x = lerp(right_leg_pivot.rotation.x, -hip_swing, delta * 12.0)

			var left_knee: float = -maxf(0.0, -leg_phase) * deg_to_rad(50.0)
			var right_knee: float = -maxf(0.0, leg_phase) * deg_to_rad(50.0)
			left_knee_pivot.rotation.x = lerp(left_knee_pivot.rotation.x, left_knee, delta * 14.0)
			right_knee_pivot.rotation.x = lerp(right_knee_pivot.rotation.x, right_knee, delta * 14.0)

			# Наклон торса вперед при ходьбе
			model.rotation.x = lerp(model.rotation.x, deg_to_rad(-7.5), delta * 8.0)
			model.rotation.z = lerp(model.rotation.z, leg_phase * deg_to_rad(1.2), delta * 8.0)
			model.position.z = lerp(model.position.z, -0.04, delta * 10.0)
			if head_pivot:
				head_pivot.rotation.x = lerp(head_pivot.rotation.x, deg_to_rad(5.0), delta * 8.0)

			var step_bounce: float = absf(sin(anim_timer)) * 0.03 - landing_dip
			model.position.y = lerp(model.position.y, step_bounce, delta * 10.0)
	else:
		# ПОКОЙ НА МЕСТЕ (FREE FIRE COMBAT STANCE)
		idle_timer += delta * 2.2
		var breathe := sin(idle_timer) * deg_to_rad(1.8)

		left_leg_pivot.rotation.x = lerp(left_leg_pivot.rotation.x, 0.0, delta * 8.0)
		right_leg_pivot.rotation.x = lerp(right_leg_pivot.rotation.x, 0.0, delta * 8.0)
		left_leg_pivot.rotation.z = lerp(left_leg_pivot.rotation.z, deg_to_rad(4.0), delta * 8.0)
		right_leg_pivot.rotation.z = lerp(right_leg_pivot.rotation.z, deg_to_rad(-4.0), delta * 8.0)

		# Колени пружинят назад (-X)
		left_knee_pivot.rotation.x = lerp(left_knee_pivot.rotation.x, deg_to_rad(-8.0), delta * 8.0)
		right_knee_pivot.rotation.x = lerp(right_knee_pivot.rotation.x, deg_to_rad(-8.0), delta * 8.0)

		model.rotation.x = lerp(model.rotation.x, -breathe * 0.5, delta * 6.0)
		model.rotation.z = lerp(model.rotation.z, 0.0, delta * 6.0)
		model.position.z = lerp(model.position.z, 0.0, delta * 10.0)
		model.position.y = lerp(model.position.y, -landing_dip, delta * 10.0)
		if head_pivot:
			head_pivot.rotation.x = lerp(head_pivot.rotation.x, breathe * 0.4, delta * 6.0)

	# --- 2. АНИМАЦИЯ РУК И КУЛАКОВ (FREE FIRE FISTS & PUNCH COMBO) ---
	if punch_state == 1:
		# === УДАР 1: ЛЕВЫЙ ХУК / ДЖЕБ "РАЗ!" ===
		var p_progress := punch_timer / PUNCH_DURATION
		# Резкий выброс кулака вперед (0..0.45) и возвращение (0.45..1.0)
		var punch_curve: float
		if p_progress < 0.45:
			punch_curve = sin((p_progress / 0.45) * (PI * 0.5))
		else:
			punch_curve = cos(((p_progress - 0.45) / 0.55) * (PI * 0.5))

		# Левая рука выстреливает вперед в центр экрана к прицелу
		var l_arm_x: float = lerpf(deg_to_rad(24.0), deg_to_rad(86.0), punch_curve)
		var l_arm_y: float = lerpf(deg_to_rad(-10.0), deg_to_rad(14.0), punch_curve)
		var l_fore_x: float = lerpf(deg_to_rad(74.0), deg_to_rad(10.0), punch_curve) # Выпрямление локтя вперед!

		left_arm_pivot.rotation.x = l_arm_x
		left_arm_pivot.rotation.y = l_arm_y
		left_arm_pivot.rotation.z = deg_to_rad(-8.0)
		left_forearm_pivot.rotation.x = l_fore_x

		# Правая рука прижата к челюсти в плотной защите
		right_arm_pivot.rotation.x = lerp(right_arm_pivot.rotation.x, deg_to_rad(24.0), delta * 16.0)
		right_arm_pivot.rotation.y = lerp(right_arm_pivot.rotation.y, deg_to_rad(14.0), delta * 16.0)
		right_arm_pivot.rotation.z = lerp(right_arm_pivot.rotation.z, deg_to_rad(10.0), delta * 16.0)
		right_forearm_pivot.rotation.x = lerp(right_forearm_pivot.rotation.x, deg_to_rad(80.0), delta * 16.0)

		# Скручивание торса в сторону удара
		if torso:
			torso.rotation.y = lerp(torso.rotation.y, -punch_curve * deg_to_rad(18.0), delta * 20.0)

	elif punch_state == 2:
		# === УДАР 2: ПРАВЫЙ МОЩНЫЙ КРОСС / СИЛОВОЙ УДАР "ДВА!" ===
		var p_progress := punch_timer / PUNCH_DURATION
		var punch_curve: float
		if p_progress < 0.45:
			punch_curve = sin((p_progress / 0.45) * (PI * 0.5))
		else:
			punch_curve = cos(((p_progress - 0.45) / 0.55) * (PI * 0.5))

		# Правая рука с силой выстреливает вперед
		var r_arm_x: float = lerpf(deg_to_rad(20.0), deg_to_rad(88.0), punch_curve)
		var r_arm_y: float = lerpf(deg_to_rad(10.0), deg_to_rad(-16.0), punch_curve)
		var r_fore_x: float = lerpf(deg_to_rad(76.0), deg_to_rad(8.0), punch_curve) # Выпрямление локтя вперед!

		right_arm_pivot.rotation.x = r_arm_x
		right_arm_pivot.rotation.y = r_arm_y
		right_arm_pivot.rotation.z = deg_to_rad(8.0)
		right_forearm_pivot.rotation.x = r_fore_x

		# Левая рука возвращается на защиту подбородка
		left_arm_pivot.rotation.x = lerp(left_arm_pivot.rotation.x, deg_to_rad(26.0), delta * 16.0)
		left_arm_pivot.rotation.y = lerp(left_arm_pivot.rotation.y, deg_to_rad(-14.0), delta * 16.0)
		left_arm_pivot.rotation.z = lerp(left_arm_pivot.rotation.z, deg_to_rad(-10.0), delta * 16.0)
		left_forearm_pivot.rotation.x = lerp(left_forearm_pivot.rotation.x, deg_to_rad(82.0), delta * 16.0)

		# Мощное скручивание торса плечом вперед
		if torso:
			torso.rotation.y = lerp(torso.rotation.y, punch_curve * deg_to_rad(22.0), delta * 20.0)

	else:
		# === БОЕВАЯ СТОЙКА С КУЛАКАМИ FREE FIRE (КОГДА НЕ БЬЕМ) ===
		if horiz_speed > 0.5 and not is_crouching:
			# Руки при беге и ходьбе: кулаки сжаты, согнуты вперед в локтях и качают в ритм
			var leg_phase := sin(anim_timer)
			var arm_swing := -leg_phase * (deg_to_rad(48.0) if is_sprinting else deg_to_rad(28.0))
			var elbow_bend := deg_to_rad(75.0) if is_sprinting else deg_to_rad(65.0)

			left_arm_pivot.rotation.x = lerp(left_arm_pivot.rotation.x, arm_swing + deg_to_rad(15.0), delta * 14.0)
			right_arm_pivot.rotation.x = lerp(right_arm_pivot.rotation.x, -arm_swing + deg_to_rad(15.0), delta * 14.0)
			left_arm_pivot.rotation.y = lerp(left_arm_pivot.rotation.y, deg_to_rad(-8.0), delta * 10.0)
			right_arm_pivot.rotation.y = lerp(right_arm_pivot.rotation.y, deg_to_rad(8.0), delta * 10.0)
			left_arm_pivot.rotation.z = lerp(left_arm_pivot.rotation.z, deg_to_rad(-10.0), delta * 10.0)
			right_arm_pivot.rotation.z = lerp(right_arm_pivot.rotation.z, deg_to_rad(10.0), delta * 10.0)

			left_forearm_pivot.rotation.x = lerp(left_forearm_pivot.rotation.x, elbow_bend, delta * 12.0)
			right_forearm_pivot.rotation.x = lerp(right_forearm_pivot.rotation.x, elbow_bend, delta * 12.0)

			if torso:
				var twist_amount := deg_to_rad(8.0) if is_sprinting else deg_to_rad(4.0)
				torso.rotation.y = lerp(torso.rotation.y, -leg_phase * twist_amount, delta * 10.0)
		elif is_crouching:
			# Реалистичное положение рук в приседе: руки лежат на коленях / бедрах
			var breathe := sin(idle_timer) * deg_to_rad(1.2)
			if horiz_speed > 0.4:
				# Перемещение в приседе: руки сжаты и балансируют внизу
				var arm_swing := sin(anim_timer) * deg_to_rad(12.0)
				left_arm_pivot.rotation.x = lerp(left_arm_pivot.rotation.x, deg_to_rad(24.0) + arm_swing, delta * 12.0)
				right_arm_pivot.rotation.x = lerp(right_arm_pivot.rotation.x, deg_to_rad(24.0) - arm_swing, delta * 12.0)
				left_arm_pivot.rotation.y = lerp(left_arm_pivot.rotation.y, deg_to_rad(10.0), delta * 10.0)
				right_arm_pivot.rotation.y = lerp(right_arm_pivot.rotation.y, deg_to_rad(-10.0), delta * 10.0)
				left_arm_pivot.rotation.z = lerp(left_arm_pivot.rotation.z, deg_to_rad(6.0), delta * 10.0)
				right_arm_pivot.rotation.z = lerp(right_arm_pivot.rotation.z, deg_to_rad(-6.0), delta * 10.0)
				left_forearm_pivot.rotation.x = lerp(left_forearm_pivot.rotation.x, deg_to_rad(54.0), delta * 12.0)
				right_forearm_pivot.rotation.x = lerp(right_forearm_pivot.rotation.x, deg_to_rad(54.0), delta * 12.0)
			else:
				# Сидение на месте: руки аккуратно лежат на бедрах и коленях в боевом приседе
				left_arm_pivot.rotation.x = lerp(left_arm_pivot.rotation.x, deg_to_rad(28.0) + breathe, delta * 10.0)
				right_arm_pivot.rotation.x = lerp(right_arm_pivot.rotation.x, deg_to_rad(28.0) + breathe, delta * 10.0)
				left_arm_pivot.rotation.y = lerp(left_arm_pivot.rotation.y, deg_to_rad(14.0), delta * 10.0)
				right_arm_pivot.rotation.y = lerp(right_arm_pivot.rotation.y, deg_to_rad(-14.0), delta * 10.0)
				left_arm_pivot.rotation.z = lerp(left_arm_pivot.rotation.z, deg_to_rad(8.0), delta * 10.0)
				right_arm_pivot.rotation.z = lerp(right_arm_pivot.rotation.z, deg_to_rad(-8.0), delta * 10.0)
				left_forearm_pivot.rotation.x = lerp(left_forearm_pivot.rotation.x, deg_to_rad(50.0), delta * 10.0)
				right_forearm_pivot.rotation.x = lerp(right_forearm_pivot.rotation.x, deg_to_rad(50.0), delta * 10.0)

			if torso:
				torso.rotation.y = lerp(torso.rotation.y, 0.0, delta * 8.0)
		else:
			# Стойка стоя на месте
			if active_item_id != "fists":
				# Держание предмета / оружия в правой руке (в стиле Minecraft)
				var breathe := sin(idle_timer) * deg_to_rad(1.2)
				left_arm_pivot.rotation.x = lerp(left_arm_pivot.rotation.x, deg_to_rad(18.0) + breathe, delta * 8.0)
				left_arm_pivot.rotation.y = lerp(left_arm_pivot.rotation.y, deg_to_rad(-8.0), delta * 8.0)
				left_arm_pivot.rotation.z = lerp(left_arm_pivot.rotation.z, deg_to_rad(-10.0), delta * 8.0)
				left_forearm_pivot.rotation.x = lerp(left_forearm_pivot.rotation.x, deg_to_rad(45.0), delta * 8.0)

				right_arm_pivot.rotation.x = lerp(right_arm_pivot.rotation.x, deg_to_rad(32.0) + breathe, delta * 8.0)
				right_arm_pivot.rotation.y = lerp(right_arm_pivot.rotation.y, deg_to_rad(-12.0), delta * 8.0)
				right_arm_pivot.rotation.z = lerp(right_arm_pivot.rotation.z, deg_to_rad(6.0), delta * 8.0)
				right_forearm_pivot.rotation.x = lerp(right_forearm_pivot.rotation.x, deg_to_rad(55.0), delta * 8.0)
			else:
				# Боевая защитная стойка с кулаками Free Fire
				var breathe := sin(idle_timer) * deg_to_rad(1.8)
				left_arm_pivot.rotation.x = lerp(left_arm_pivot.rotation.x, deg_to_rad(24.0) + breathe, delta * 8.0)
				right_arm_pivot.rotation.x = lerp(right_arm_pivot.rotation.x, deg_to_rad(20.0) + breathe, delta * 8.0)
				left_arm_pivot.rotation.y = lerp(left_arm_pivot.rotation.y, deg_to_rad(-10.0), delta * 8.0)
				right_arm_pivot.rotation.y = lerp(right_arm_pivot.rotation.y, deg_to_rad(10.0), delta * 8.0)
				left_arm_pivot.rotation.z = lerp(left_arm_pivot.rotation.z, deg_to_rad(-12.0), delta * 8.0)
				right_arm_pivot.rotation.z = lerp(right_arm_pivot.rotation.z, deg_to_rad(12.0), delta * 8.0)
				left_forearm_pivot.rotation.x = lerp(left_forearm_pivot.rotation.x, deg_to_rad(74.0), delta * 10.0)
				right_forearm_pivot.rotation.x = lerp(right_forearm_pivot.rotation.x, deg_to_rad(76.0), delta * 10.0)

			if torso:
				torso.rotation.y = lerp(torso.rotation.y, 0.0, delta * 8.0)

	# --- ОВЕРЛЕЙ ВЗМАХА ОРУЖИЕМ (МЕЧ, КИРКА, БЛОК) ---
	if weapon_swing_state > 0:
		var t := weapon_swing_timer / WEAPON_SWING_DURATION
		var swing_progress := sin(t * PI)
		# Динамичный рубящий взмах сверху вниз
		right_arm_pivot.rotation.x = lerpf(deg_to_rad(65.0), deg_to_rad(-50.0), t)
		right_arm_pivot.rotation.y = lerpf(deg_to_rad(-24.0), deg_to_rad(20.0), t)
		right_arm_pivot.rotation.z = deg_to_rad(-14.0)
		right_forearm_pivot.rotation.x = deg_to_rad(35.0)
		if torso:
			torso.rotation.y = lerp(torso.rotation.y, deg_to_rad(16.0) * swing_progress, delta * 20.0)
