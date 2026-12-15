extends CharacterBody3D
class_name BlindHunterMonster

const MonsterNav = preload("res://monster_nav.gd")

# Монстр «Слепой охотник» (реагирует на звук и вибрации в большом радиусе)
# Патрулирует свою улицу; при любом шуме (шаги, бег, зарядка фонарика, тяжелое дыхание, объект)
# улавливает координаты издалека и мчится к источнику звука.

enum AIState { PATROL, INVESTIGATE, CHASE_SOUND, SEARCH, CAUGHT_POSE }

@export var patrol_points: Array[Vector3] = [
	Vector3(-90.0, 0.2, 42.0),
	Vector3(-90.0, 0.2, 12.0),
	Vector3(-90.0, 0.2, -16.0),
	Vector3(-90.0, 0.2, 22.0)
]

const BASE_PATROL_SPEED: float = 2.8
const BASE_INVESTIGATE_SPEED: float = 5.8
const BASE_CHASE_SPEED: float = 7.6
const HEARING_MULTIPLIER: float = 2.6
const CLOSE_SENSE_RADIUS: float = 12.0
const THERMAL_SIGHT_LIGHT_ON: float = 28.0
const THERMAL_SIGHT_LIGHT_OFF: float = 18.0
const CATCH_DISTANCE: float = 1.75

var state: int = AIState.PATROL
var patrol_idx: int = 0
var patrol_direction: int = 1
var home_street_x: float = -90.0
var spawn_position: Vector3 = Vector3(-90.0, 0.2, 28.0)
var _configured: bool = false
var target_point: Vector3 = Vector3.ZERO
var search_timer: float = 0.0
var alert_cooldown: float = 0.0
var grace_timer: float = 3.5
var street_graph: Dictionary = {}
var nav_path: Array[Vector3] = []
var repath_timer: float = 0.0
var avoid_sign: float = 1.0
var stuck_timer: float = 0.0
var stuck_check_timer: float = 0.0
var last_check_pos: Vector3 = Vector3.ZERO

var model_root: Node3D
var head_node: Node3D
var left_arm: Node3D
var right_arm: Node3D
var anim_t: float = 0.0

var step_audio: AudioStreamPlayer3D
var voice_audio: AudioStreamPlayer3D
var step_timer: float = 0.0

func configure_on_street(assigned_street_x: float, start_pos: Vector3, start_patrol_idx: int = 0, dir_step: int = 1) -> void:
	home_street_x = assigned_street_x
	spawn_position = start_pos
	patrol_points = [
		Vector3(assigned_street_x - 1.8, 0.2, -20.0),
		Vector3(assigned_street_x + 1.8, 0.2, 6.0),
		Vector3(assigned_street_x - 1.8, 0.2, 32.0),
		Vector3(assigned_street_x + 1.8, 0.2, 52.0)
	]
	patrol_idx = wrapi(start_patrol_idx, 0, patrol_points.size())
	patrol_direction = 1 if dir_step >= 0 else -1
	avoid_sign = float(patrol_direction)
	_configured = true

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_build_visuals()
	_build_audio()
	
	if not _configured:
		spawn_position = Vector3(home_street_x, 0.2, 42.0)
	position = spawn_position
	last_check_pos = position
	street_graph = MonsterNav.build_street_graph(home_street_x)
	_set_destination(_pick_roam_target())
	grace_timer = 3.5
	
	await get_tree().process_frame
	if HorrorDirector.instance:
		HorrorDirector.instance.noise_emitted.connect(_on_noise_heard)

func _pick_roam_target() -> Vector3:
	return MonsterNav.pick_random_destination(global_position, street_graph, target_point)

func _set_destination(dest: Vector3) -> void:
	target_point = dest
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
	while not nav_path.is_empty() and _horizontal_dist(nav_path[0]) < 1.35:
		nav_path.remove_at(0)
	var step_target = nav_path[0] if not nav_path.is_empty() else dest
	var d = Vector3(step_target.x - global_position.x, 0.0, step_target.z - global_position.z)
	return d.normalized() if d.length_squared() > 0.01 else Vector3.ZERO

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
	
	var dark_mat = StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.05, 0.05, 0.06)
	dark_mat.roughness = 0.92
	
	var accent_mat = StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.85, 0.15, 0.15)
	accent_mat.emission_enabled = true
	accent_mat.emission = Color(0.95, 0.15, 0.1)
	accent_mat.emission_energy_multiplier = 2.2
	
	# Вытянутое сгорбленное туловище
	var torso = MeshInstance3D.new()
	var tm = CapsuleMesh.new()
	tm.radius = 0.28
	tm.height = 1.55
	torso.mesh = tm
	torso.material_override = dark_mat
	torso.position = Vector3(0, 1.15, 0)
	torso.rotation_degrees.x = 12.0
	model_root.add_child(torso)
	
	# Слепая голова (без глаз, с пульсирующей слуховой щелью)
	head_node = Node3D.new()
	head_node.position = Vector3(0, 2.02, -0.15)
	model_root.add_child(head_node)
	
	var skull = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.56
	skull.mesh = sm
	skull.material_override = dark_mat
	head_node.add_child(skull)
	
	var sensor = MeshInstance3D.new()
	var sens_m = BoxMesh.new()
	sens_m.size = Vector3(0.32, 0.05, 0.08)
	sensor.mesh = sens_m
	sensor.material_override = accent_mat
	sensor.position = Vector3(0, 0.04, -0.22)
	head_node.add_child(sensor)
	
	# Длинные костлявые руки
	for side in [-1.0, 1.0]:
		var arm_pivot = Node3D.new()
		arm_pivot.position = Vector3(side * 0.36, 1.72, -0.08)
		model_root.add_child(arm_pivot)
		
		var arm = MeshInstance3D.new()
		var am = CapsuleMesh.new()
		am.radius = 0.08
		am.height = 1.15
		arm.mesh = am
		arm.material_override = dark_mat
		arm.position = Vector3(0, -0.52, -0.1)
		arm_pivot.add_child(arm)
		
		if side < 0:
			left_arm = arm_pivot
		else:
			right_arm = arm_pivot
			
	# Тусклый красный свет вокруг головы, чтобы силуэт читался в густом тумане
	var light = OmniLight3D.new()
	light.light_color = Color(0.9, 0.15, 0.1)
	light.light_energy = 0.55
	light.omni_range = 4.5
	light.position = Vector3(0, 2.0, -0.3)
	model_root.add_child(light)

func _build_audio() -> void:
	step_audio = AudioStreamPlayer3D.new()
	step_audio.stream = ProceduralAudio.gen_monster_step()
	step_audio.max_distance = 38.0
	step_audio.unit_size = 6.0
	step_audio.volume_db = 2.0
	add_child(step_audio)
	
	voice_audio = AudioStreamPlayer3D.new()
	voice_audio.stream = ProceduralAudio.gen_monster_alert()
	voice_audio.max_distance = 55.0
	voice_audio.unit_size = 10.0
	voice_audio.volume_db = 3.0
	add_child(voice_audio)

func _get_street_road_x(pos_x: float) -> float:
	if pos_x < -60.0:
		return -90.0
	elif pos_x < 0.0:
		return -30.0
	elif pos_x < 60.0:
		return 30.0
	return 90.0

func _is_on_home_street(pos: Vector3) -> bool:
	return absf(_get_street_road_x(pos.x) - home_street_x) < 1.0

func _has_line_of_sight(player: Node3D) -> bool:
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

func _get_player() -> Node3D:
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]):
		return players[0]
	return null

func is_chasing() -> bool:
	return state == AIState.CHASE_SOUND

func enter_catch_pose() -> void:
	state = AIState.CAUGHT_POSE
	velocity = Vector3.ZERO

func _on_noise_heard(pos: Vector3, radius: float, source_tag: String) -> void:
	if state == AIState.CAUGHT_POSE or grace_timer > 0.0:
		return
	if not _is_on_home_street(pos):
		return
	# Слышит шум в увеличенном радиусе (или любой громкий шум от задания на своей улице)
	var dist = global_position.distance_to(pos)
	var effective_radius = radius * HEARING_MULTIPLIER
	if dist <= effective_radius or source_tag == "objective":
		var dest = Vector3(pos.x, global_position.y, pos.z)
		if source_tag == "objective" or source_tag == "sprint" or source_tag == "recharge" or dist < 18.0:
			state = AIState.CHASE_SOUND
			_set_destination(dest)
		else:
			if state != AIState.CHASE_SOUND:
				state = AIState.INVESTIGATE
				_set_destination(dest)
			else:
				target_point = dest
		search_timer = 6.0
		if alert_cooldown <= 0.0:
			alert_cooldown = 4.0
			voice_audio.play()

func _physics_process(delta: float) -> void:
	if state == AIState.CAUGHT_POSE:
		return
	if HorrorDirector.instance and HorrorDirector.instance.is_in_catch_sequence:
		velocity = Vector3.ZERO
		return
	visible = true
	
	if grace_timer > 0.0:
		grace_timer -= delta
	if alert_cooldown > 0.0:
		alert_cooldown -= delta
		
	var player = _get_player()
	var dist_to_player: float = 999.0
	var player_on_street: bool = false
	if player:
		dist_to_player = global_position.distance_to(player.global_position)
		player_on_street = _is_on_home_street(player.global_position)
		var player_light_on = bool(player.get("flashlight_on")) if ("flashlight_on" in player) else false
		var player_crouched = bool(player.get("is_crouching")) if ("is_crouching" in player) else false
		var sense_sight = THERMAL_SIGHT_LIGHT_ON if player_light_on else THERMAL_SIGHT_LIGHT_OFF
		if player_crouched:
			sense_sight *= 0.7
		var spotted_by_sensor = player_on_street and grace_timer <= 0.0 and (dist_to_player < CLOSE_SENSE_RADIUS or (dist_to_player < sense_sight and _has_line_of_sight(player)))
		# Улавливает присутствие и свет фонаря в радиусе сенсора, даже если игрок не шумит
		if spotted_by_sensor:
			var dest = Vector3(player.global_position.x, global_position.y, player.global_position.z)
			if state != AIState.CHASE_SOUND:
				state = AIState.CHASE_SOUND
				_set_destination(dest)
				search_timer = 6.0
				if alert_cooldown <= 0.0:
					alert_cooldown = 4.0
					voice_audio.play()
			else:
				target_point = dest
		
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = 0.0
		
	var speed_mult = HorrorDirector.instance.get_escalation_speed_multiplier() if HorrorDirector.instance else 1.0
	var move_speed = BASE_PATROL_SPEED * speed_mult
	var move_dir = Vector3.ZERO
	
	match state:
		AIState.PATROL:
			move_speed = BASE_PATROL_SPEED * speed_mult
			if _horizontal_dist(target_point) < 2.2 or nav_path.is_empty():
				_set_destination(_pick_roam_target())
			move_dir = _follow_path_dir(target_point, false, delta)
		AIState.INVESTIGATE:
			move_speed = BASE_INVESTIGATE_SPEED * speed_mult
			move_dir = _follow_path_dir(target_point, true, delta)
			if _horizontal_dist(target_point) < 1.8:
				state = AIState.SEARCH
				search_timer = 4.0
		AIState.CHASE_SOUND:
			move_speed = BASE_CHASE_SPEED * speed_mult
			move_dir = _follow_path_dir(target_point, true, delta)
			if _horizontal_dist(target_point) < 1.8:
				state = AIState.SEARCH
				search_timer = 5.0
		AIState.SEARCH:
			move_speed = 0.0
			search_timer -= delta
			if head_node:
				head_node.rotation.y = sin(search_timer * 3.5) * 0.85
			if search_timer <= 0.0:
				state = AIState.PATROL
				_set_destination(_pick_roam_target())
				
	if move_speed > 0.05 and move_dir.length_squared() > 0.01:
		var dir = MonsterNav.steer_direction(self, move_dir, avoid_sign)
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		var target_yaw = atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, delta * 6.0)
		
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
					if state == AIState.PATROL:
						_set_destination(_pick_roam_target())
						stuck_timer = 0.0
					elif stuck_timer >= 2.2:
						state = AIState.PATROL
						_set_destination(_pick_roam_target())
						stuck_timer = 0.0
			else:
				stuck_timer = 0.0
	else:
		stuck_timer = 0.0
		stuck_check_timer = 0.0
		last_check_pos = global_position
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		
	MonsterNav.step_climb_assist(self, delta)
	move_and_slide()
	_animate_and_steps(delta, dist_to_player)
	_check_catch_player(player, player_on_street, dist_to_player)

func _horizontal_dist(pt: Vector3) -> float:
	return Vector2(global_position.x - pt.x, global_position.z - pt.z).length()

func _animate_and_steps(delta: float, dist_to_player: float) -> void:
	var h_speed = Vector2(velocity.x, velocity.z).length()
	if h_speed > 0.3:
		anim_t += delta * (h_speed * 1.4)
		if left_arm and right_arm:
			left_arm.rotation.x = sin(anim_t) * 0.55
			right_arm.rotation.x = -sin(anim_t) * 0.55
		if model_root:
			model_root.position.y = absf(sin(anim_t)) * 0.08
		if head_node:
			head_node.rotation.y = lerp(head_node.rotation.y, 0.0, delta * 5.0)
		step_timer -= delta
		if step_timer <= 0.0:
			step_timer = clamp(1.35 / max(h_speed, 1.0), 0.24, 0.65)
			if step_audio and dist_to_player < 46.0:
				step_audio.pitch_scale = randf_range(0.85, 1.05)
				step_audio.play()
	else:
		if left_arm and right_arm:
			left_arm.rotation.x = lerp(left_arm.rotation.x, 0.0, delta * 5.0)
			right_arm.rotation.x = lerp(right_arm.rotation.x, 0.0, delta * 5.0)

func _check_catch_player(player: Node3D, player_on_street: bool, dist_to_player: float) -> void:
	if not HorrorDirector.instance or HorrorDirector.instance.is_in_catch_sequence:
		return
	if not player or not is_instance_valid(player):
		return
	if player_on_street and grace_timer <= 0.0 and dist_to_player < CATCH_DISTANCE:
		HorrorDirector.instance.on_player_caught(self)

func reset_after_catch() -> void:
	global_position = spawn_position
	last_check_pos = spawn_position
	stuck_timer = 0.0
	state = AIState.PATROL
	_set_destination(_pick_roam_target())
	grace_timer = 5.0
	velocity = Vector3.ZERO
