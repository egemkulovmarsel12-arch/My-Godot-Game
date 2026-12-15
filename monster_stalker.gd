extends CharacterBody3D
class_name StalkerMonster

const MonsterNav = preload("res://monster_nav.gd")

# Сбалансированный ИИ монстра-преследователя (Stalker AI):
# - Не преследует игрока постоянно! По умолчанию спокойно патрулирует улицу (ROAMING).
# - Реальная проверка видимости (Raycast): дома, стены и заборы реально прячут игрока.
# - Состояния:
#   1. ROAMING (Патруль): бродит по улице сам по себе, не зная где игрок.
#   2. STALKING (Выслеживание): если услышал шум или мельком заметил — осторожно подходит к месту.
#   3. DETECTED (Обнаружение): bass drop + замирает на 1.0 сек, прежде чем броситься.
#   4. CHASE (Погоня): преследует не дольше 11 сек (скорость 6.8 — можно убежать!),
#      теряет игрока за стенами/в домах за 2.5 сек.
#   5. RETREATING (Отступление / передышка): уходит в другой конец улицы на 18–26 сек,
#      давая игроку спокойно выполнять задания.

enum AIState { ROAMING, STALKING, DETECTED, CHASE, RETREATING, CAUGHT_POSE }

const ROAM_SPEED: float = 2.5
const STALK_SPEED: float = 3.5
const CHASE_SPEED: float = 6.9      # Меньше ходьбы (8.0) и спринта (14.5) — всегда можно убежать!
const RETREAT_SPEED: float = 4.2
const CATCH_DISTANCE: float = 1.65
const HEARING_MULTIPLIER: float = 1.75
const SIGHT_LIGHT_ON: float = 46.0
const SIGHT_LIGHT_OFF: float = 34.0
const DETECT_TRIGGER_DIST: float = 30.0
const CLOSE_SENSE_RADIUS: float = 13.0
const CHASE_BREAK_DISTANCE: float = 58.0

var state: int = AIState.ROAMING
var state_timer: float = 0.0
var grace_timer: float = 3.5       # Короткая стартовая передышка, чтобы не умирать в первые секунды
var chase_max_timer: float = 0.0
var lose_sight_timer: float = 0.0
var retreat_cooldown: float = 0.0

var street_x: float = -90.0
var home_street_x: float = -90.0
var spawn_position: Vector3 = Vector3(-90.0, 0.2, 46.0)
var patrol_z_points: Array = [-24.0, 2.0, 28.0, 52.0]
var patrol_idx: int = 2
var patrol_direction: int = 1
var move_target: Vector3 = Vector3(-90.0, 0.2, 34.0)
var last_known_pos: Vector3 = Vector3.ZERO
var _configured: bool = false
var street_graph: Dictionary = {}
var nav_path: Array[Vector3] = []
var repath_timer: float = 0.0
var avoid_sign: float = 1.0
var stuck_timer: float = 0.0
var stuck_check_timer: float = 0.0
var last_check_pos: Vector3 = Vector3.ZERO

# Части модели для рваной, неестественной анимации
var model_root: Node3D
var torso_node: Node3D
var head_pivot: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D

var anim_t: float = 0.0
var twitch_timer: float = 0.0
var head_snap_angle: Vector3 = Vector3.ZERO

# 3D-позиционированный звук
var step_audio: AudioStreamPlayer3D
var rasp_audio: AudioStreamPlayer3D
var step_timer: float = 0.0
var rasp_timer: float = 0.0

func configure_on_street(assigned_street_x: float, start_pos: Vector3, start_patrol_idx: int = 0, dir_step: int = 1) -> void:
	home_street_x = assigned_street_x
	street_x = assigned_street_x
	spawn_position = start_pos
	patrol_idx = wrapi(start_patrol_idx, 0, patrol_z_points.size())
	patrol_direction = 1 if dir_step >= 0 else -1
	avoid_sign = float(patrol_direction)
	_configured = true

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_build_visuals()
	_build_audio()
	
	# Старт на назначенной улице в режиме свободного патруля по всей улице
	if not _configured:
		home_street_x = street_x
		spawn_position = Vector3(street_x, 0.2, 46.0)
	position = spawn_position
	last_check_pos = position
	street_graph = MonsterNav.build_street_graph(home_street_x)
	_set_destination(_pick_roam_target())
	grace_timer = 3.5
	
	await get_tree().process_frame
	if HorrorDirector.instance:
		HorrorDirector.instance.noise_emitted.connect(_on_noise_heard)

func _pick_roam_target() -> Vector3:
	return MonsterNav.pick_random_destination(global_position, street_graph, move_target)

func _set_destination(dest: Vector3) -> void:
	move_target = dest
	var space = get_world_3d().direct_space_state if get_world_3d() else null
	nav_path = MonsterNav.find_path(street_graph, global_position, dest, space, [get_rid()])
	repath_timer = 0.55

func _follow_path_dir(dest: Vector3, allow_repath: bool, delta: float) -> Vector3:
	if allow_repath:
		repath_timer -= delta
		if repath_timer <= 0.0 or nav_path.is_empty():
			var space = get_world_3d().direct_space_state if get_world_3d() else null
			nav_path = MonsterNav.find_path(street_graph, global_position, dest, space, [get_rid()])
			repath_timer = 0.55
	while not nav_path.is_empty() and _horiz_dist(nav_path[0]) < 1.35:
		nav_path.remove_at(0)
	var step_target = nav_path[0] if not nav_path.is_empty() else dest
	return _dir_to(step_target)

func _build_visuals() -> void:
	var col = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.33
	cap.height = 2.05
	col.shape = cap
	col.position.y = 1.025
	add_child(col)
	
	model_root = Node3D.new()
	add_child(model_root)
	
	# Почти абсолютно чёрный матовый силуэт — сливается с тенями
	var shadow_mat = StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.014, 0.014, 0.018)
	shadow_mat.roughness = 0.98
	shadow_mat.metallic = 0.05
	
	# Тусклые белёсые глаза-точки (видны в последний момент)
	var eye_mat = StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.92, 0.94, 1.0)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(0.82, 0.88, 1.0)
	eye_mat.emission_energy_multiplier = 1.7
	
	# Бледный искажённый оскал (ловит луч фонарика)
	var teeth_mat = StandardMaterial3D.new()
	teeth_mat.albedo_color = Color(0.62, 0.6, 0.56)
	teeth_mat.roughness = 0.4
	
	for side in [-1.0, 1.0]:
		var leg_p = Node3D.new()
		leg_p.position = Vector3(side * 0.16, 1.28, 0)
		model_root.add_child(leg_p)
		
		var leg = MeshInstance3D.new()
		var lm = CapsuleMesh.new()
		lm.radius = 0.065
		lm.height = 1.28
		leg.mesh = lm
		leg.material_override = shadow_mat
		leg.position.y = -0.64
		leg_p.add_child(leg)
		if side < 0:
			left_leg = leg_p
		else:
			right_leg = leg_p
			
	torso_node = Node3D.new()
	torso_node.position = Vector3(0, 1.32, 0)
	model_root.add_child(torso_node)
	
	var torso = MeshInstance3D.new()
	var tm = CapsuleMesh.new()
	tm.radius = 0.18
	tm.height = 0.92
	torso.mesh = tm
	torso.material_override = shadow_mat
	torso.position.y = 0.42
	torso_node.add_child(torso)
	
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0, 0.92, -0.06)
	torso_node.add_child(head_pivot)
	
	var neck = MeshInstance3D.new()
	var nm = CylinderMesh.new()
	nm.top_radius = 0.055
	nm.bottom_radius = 0.07
	nm.height = 0.24
	neck.mesh = nm
	neck.material_override = shadow_mat
	neck.position.y = 0.08
	head_pivot.add_child(neck)
	
	var head = MeshInstance3D.new()
	var hm = SphereMesh.new()
	hm.radius = 0.17
	hm.height = 0.46
	head.mesh = hm
	head.material_override = shadow_mat
	head.position = Vector3(0, 0.30, -0.02)
	head_pivot.add_child(head)
	
	for ex in [-0.062, 0.062]:
		var eye = MeshInstance3D.new()
		var sm = SphereMesh.new()
		sm.radius = 0.022
		sm.height = 0.044
		eye.mesh = sm
		eye.material_override = eye_mat
		eye.position = Vector3(ex, 0.34, -0.17)
		head_pivot.add_child(eye)
		
	var mouth = MeshInstance3D.new()
	var mm = BoxMesh.new()
	mm.size = Vector3(0.16, 0.06, 0.04)
	mouth.mesh = mm
	mouth.material_override = teeth_mat
	mouth.position = Vector3(0, 0.19, -0.155)
	head_pivot.add_child(mouth)
	
	for side in [-1.0, 1.0]:
		var arm_p = Node3D.new()
		arm_p.position = Vector3(side * 0.26, 0.82, 0)
		torso_node.add_child(arm_p)
		
		var upper = MeshInstance3D.new()
		var um = CapsuleMesh.new()
		um.radius = 0.05
		um.height = 1.45
		upper.mesh = um
		upper.material_override = shadow_mat
		upper.position = Vector3(0, -0.68, -0.08)
		arm_p.add_child(upper)
		
		if side < 0:
			left_arm = arm_p
		else:
			right_arm = arm_p

func _build_audio() -> void:
	step_audio = AudioStreamPlayer3D.new()
	step_audio.stream = ProceduralAudio.gen_monster_step()
	step_audio.max_distance = 40.0
	step_audio.unit_size = 6.5
	step_audio.volume_db = 2.0
	add_child(step_audio)
	
	rasp_audio = AudioStreamPlayer3D.new()
	rasp_audio.stream = ProceduralAudio.gen_stalker_rasp()
	rasp_audio.max_distance = 32.0
	rasp_audio.unit_size = 5.5
	rasp_audio.volume_db = 1.5
	add_child(rasp_audio)

func is_chasing() -> bool:
	return state == AIState.CHASE

func _get_player() -> Node3D:
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]):
		return players[0]
	return null

func _get_current_street_road_x(player_x: float) -> float:
	if player_x < -60.0:
		return -90.0
	elif player_x < 0.0:
		return -30.0
	elif player_x < 60.0:
		return 30.0
	return 90.0

func _is_on_home_street(pos: Vector3) -> bool:
	return absf(_get_current_street_road_x(pos.x) - home_street_x) < 1.0

func _has_line_of_sight(player: Node3D) -> bool:
	# Реальная проверка прямой видимости: стены домов и заборы прячут игрока!
	var space = get_world_3d().direct_space_state
	if not space:
		return false
	var from_pt = global_position + Vector3(0, 1.9, 0)
	var to_pt = player.global_position + Vector3(0, 1.1, 0)
	var query = PhysicsRayQueryParameters3D.create(from_pt, to_pt)
	query.collision_mask = 1
	query.exclude = [get_rid()]
	var hit = space.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider = hit.get("collider")
	return collider == player or (collider is Node and collider.is_in_group("player"))

func _on_noise_heard(pos: Vector3, radius: float, source_tag: String) -> void:
	if state == AIState.CAUGHT_POSE or grace_timer > 0.0:
		return
	if not _is_on_home_street(pos):
		return
	# Во время отступления игнорирует мелкий шум (реагирует только на громкий шум задания)
	if state == AIState.RETREATING and source_tag != "objective":
		return
	var dist = global_position.distance_to(pos)
	if dist <= radius * HEARING_MULTIPLIER or (source_tag == "objective" and dist < 75.0):
		last_known_pos = Vector3(pos.x, global_position.y, pos.z)
		if state == AIState.ROAMING or state == AIState.RETREATING:
			state = AIState.STALKING
			_set_destination(last_known_pos)
			state_timer = 8.5
		elif state == AIState.STALKING and (source_tag == "objective" or source_tag == "sprint" or dist < 20.0):
			_set_destination(last_known_pos)

func _trigger_detection(target_pos: Vector3) -> void:
	state = AIState.DETECTED
	state_timer = 1.0 # Замирает на 1 секунду после bass drop
	last_known_pos = target_pos
	ProceduralAudio.play_sound(self, "bass_drop")
	if rasp_audio:
		rasp_audio.play()

func _start_retreat(player: Node3D) -> void:
	state = AIState.RETREATING
	retreat_cooldown = randf_range(16.0, 24.0)
	# Уходит в противоположный конец улицы по графу переулков
	_set_destination(MonsterNav.pick_retreat_destination(player.global_position, street_graph))

func enter_catch_pose() -> void:
	state = AIState.CAUGHT_POSE
	velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	var player = _get_player()
	if not player:
		return
		
	if state == AIState.CAUGHT_POSE:
		_animate_twitch(delta, 0.0, true)
		return
		
	if HorrorDirector.instance and HorrorDirector.instance.is_in_catch_sequence:
		velocity = Vector3.ZERO
		return
		
	if grace_timer > 0.0:
		grace_timer -= delta
		
	street_x = home_street_x
	var player_on_street = _is_on_home_street(player.global_position)
		
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0
		
	var to_player = player.global_position - global_position
	var horiz_to_player = Vector3(to_player.x, 0.0, to_player.z)
	var dist = horiz_to_player.length()
	var dir_to_player = horiz_to_player.normalized() if dist > 0.01 else Vector3(0, 0, -1)
	
	# Дальность зрения зависит от того, присел ли игрок и включён ли фонарик
	var player_crouched = bool(player.get("is_crouching")) if ("is_crouching" in player) else false
	var player_light_on = bool(player.get("flashlight_on")) if ("flashlight_on" in player) else false
	var sight_range = SIGHT_LIGHT_ON if player_light_on else SIGHT_LIGHT_OFF
	if player_crouched:
		sight_range *= 0.7
		
	var can_see_player = player_on_street and (grace_timer <= 0.0) and (dist < sight_range) and _has_line_of_sight(player)
	var close_sensed = player_on_street and (grace_timer <= 0.0) and (dist < CLOSE_SENSE_RADIUS)
	
	var speed_mult = 1.0 + (HorrorDirector.instance.get_escalation_ratio() * 0.18 if HorrorDirector.instance else 0.0)
	var move_dir = Vector3.ZERO
	var speed = 0.0
	
	match state:
		AIState.ROAMING:
			# Свободный патруль по графу улицы (дорога, тротуары, дворы, переулки, дома)
			speed = ROAM_SPEED
			if _horiz_dist(move_target) < 2.2 or nav_path.is_empty():
				_set_destination(_pick_roam_target())
			move_dir = _follow_path_dir(move_target, false, delta)
			
			if can_see_player:
				if dist < DETECT_TRIGGER_DIST:
					_trigger_detection(player.global_position)
				else:
					state = AIState.STALKING
					_set_destination(player.global_position)
					state_timer = 8.0
			elif close_sensed:
				state = AIState.STALKING
				_set_destination(player.global_position)
				state_timer = 7.0
					
		AIState.STALKING:
			# Осторожно подходит к услышанному/увиденному месту по графу в обход заборов и стен
			speed = STALK_SPEED * speed_mult
			state_timer -= delta
			if not player_on_street:
				state = AIState.ROAMING
				_set_destination(_pick_roam_target())
			elif can_see_player:
				move_target = player.global_position
				if dist < DETECT_TRIGGER_DIST:
					_trigger_detection(player.global_position)
			elif close_sensed:
				move_target = player.global_position
			move_dir = _follow_path_dir(move_target, true, delta)
			if _horiz_dist(move_target) < 2.0 or state_timer <= 0.0:
				state = AIState.ROAMING
				_set_destination(_pick_roam_target())
				
		AIState.DETECTED:
			speed = 0.0
			state_timer -= delta
			var face_yaw = atan2(-dir_to_player.x, -dir_to_player.z)
			rotation.y = lerp_angle(rotation.y, face_yaw, delta * 14.0)
			if not player_on_street:
				state = AIState.ROAMING
				_set_destination(_pick_roam_target())
			elif state_timer <= 0.0:
				state = AIState.CHASE
				chase_max_timer = 13.0
				lose_sight_timer = 3.0
				_set_destination(last_known_pos)
				
		AIState.CHASE:
			chase_max_timer -= delta
			if player_on_street and (can_see_player or dist < CLOSE_SENSE_RADIUS):
				last_known_pos = player.global_position
				lose_sight_timer = 3.0
			else:
				lose_sight_timer -= delta
				
			move_dir = _follow_path_dir(last_known_pos, true, delta)
			speed = CHASE_SPEED * speed_mult
			
			rasp_timer -= delta
			if rasp_timer <= 0.0:
				rasp_timer = randf_range(1.2, 1.8)
				if rasp_audio:
					rasp_audio.pitch_scale = randf_range(0.85, 1.1)
					rasp_audio.play()
					
			if not player_on_street or chase_max_timer <= 0.0 or lose_sight_timer <= 0.0 or dist > CHASE_BREAK_DISTANCE:
				_start_retreat(player)
				
		AIState.RETREATING:
			retreat_cooldown -= delta
			if _horiz_dist(move_target) > 2.5 and not nav_path.is_empty():
				speed = RETREAT_SPEED
				move_dir = _follow_path_dir(move_target, false, delta)
			else:
				speed = 0.0
			if retreat_cooldown <= 0.0:
				state = AIState.ROAMING
				_set_destination(_pick_roam_target())
				
	if speed > 0.05 and move_dir.length_squared() > 0.01:
		move_dir = MonsterNav.steer_direction(self, move_dir, avoid_sign)
		velocity.x = move_dir.x * speed
		velocity.z = move_dir.z * speed
		var target_yaw = atan2(-move_dir.x, -move_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, delta * 7.0)
		
		stuck_check_timer += delta
		if stuck_check_timer >= 0.35:
			var moved = Vector2(global_position.x - last_check_pos.x, global_position.z - last_check_pos.z).length()
			last_check_pos = global_position
			stuck_check_timer = 0.0
			if moved < 0.22:
				stuck_timer += 0.35
				if stuck_timer >= 0.7:
					avoid_sign = -avoid_sign
					repath_timer = 0.0
					nav_path.clear()
				if stuck_timer >= 1.4:
					if state == AIState.ROAMING or state == AIState.RETREATING:
						_set_destination(_pick_roam_target())
						stuck_timer = 0.0
					elif stuck_timer >= 2.2 and state == AIState.STALKING:
						state = AIState.ROAMING
						_set_destination(_pick_roam_target())
						stuck_timer = 0.0
			else:
				stuck_timer = 0.0
	else:
		stuck_timer = 0.0
		stuck_check_timer = 0.0
		last_check_pos = global_position
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		
	MonsterNav.step_climb_assist(self, delta)
	move_and_slide()
	
	var h_speed = Vector2(velocity.x, velocity.z).length()
	_animate_twitch(delta, h_speed, state == AIState.DETECTED or state == AIState.CHASE)
	
	# 3D-шаги слышны с той стороны, где идёт монстр
	if h_speed > 0.4:
		step_timer -= delta
		if step_timer <= 0.0:
			step_timer = clamp(1.35 / max(h_speed, 1.0), 0.24, 0.65)
			if step_audio and dist < 42.0:
				step_audio.pitch_scale = randf_range(0.82, 1.05)
				step_audio.play()
				
	# Поимка (только в активной погоне или если вплотную наткнуться вне передышки)
	if player_on_street and grace_timer <= 0.0 and state != AIState.RETREATING and dist < CATCH_DISTANCE:
		if HorrorDirector.instance and not HorrorDirector.instance.is_in_catch_sequence:
			HorrorDirector.instance.on_player_caught(self)

func _horiz_dist(pt: Vector3) -> float:
	return Vector2(global_position.x - pt.x, global_position.z - pt.z).length()

func _dir_to(pt: Vector3) -> Vector3:
	var d = Vector3(pt.x - global_position.x, 0.0, pt.z - global_position.z)
	return d.normalized() if d.length_squared() > 0.01 else Vector3.ZERO

func _animate_twitch(delta: float, h_speed: float, intense: bool) -> void:
	twitch_timer -= delta
	if twitch_timer <= 0.0:
		twitch_timer = randf_range(0.06, 0.16) if intense else randf_range(0.25, 0.7)
		var amp = 0.45 if intense else 0.2
		head_snap_angle = Vector3(
			randf_range(-amp * 0.6, amp * 0.6),
			randf_range(-amp, amp),
			randf_range(-amp * 1.1, amp * 1.1)
		)
	if head_pivot:
		head_pivot.rotation = head_pivot.rotation.lerp(head_snap_angle, delta * 26.0)
		
	if h_speed > 0.3:
		anim_t += delta * (h_speed * 1.65)
		var snapped_t = floor(anim_t * 4.5) / 4.5 if intense else anim_t
		if left_leg and right_leg:
			left_leg.rotation.x = sin(snapped_t) * 0.65
			right_leg.rotation.x = -sin(snapped_t) * 0.65
		if left_arm and right_arm:
			left_arm.rotation.x = -sin(snapped_t) * 0.85 - (0.55 if intense else 0.15)
			right_arm.rotation.x = sin(snapped_t) * 0.85 - (0.55 if intense else 0.15)
		if torso_node:
			torso_node.rotation.z = sin(snapped_t * 2.0) * (0.14 if intense else 0.06)
			torso_node.rotation.x = 0.22 if intense else 0.1
	else:
		if left_arm and right_arm:
			left_arm.rotation.x = lerp(left_arm.rotation.x, -0.45 if intense else 0.0, delta * 10.0)
			right_arm.rotation.x = lerp(right_arm.rotation.x, -0.45 if intense else 0.0, delta * 10.0)

func reset_after_catch() -> void:
	street_x = home_street_x
	global_position = spawn_position
	last_check_pos = spawn_position
	stuck_timer = 0.0
	state = AIState.ROAMING
	_set_destination(_pick_roam_target())
	grace_timer = 5.0
	velocity = Vector3.ZERO
