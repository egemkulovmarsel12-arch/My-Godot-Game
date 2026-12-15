extends Node3D
class_name HorrorDirector

# Центральный режиссёр хоррора:
# - Чит-код разработки 1 -> 2 -> 3 (яркий свет + бесконечный бег + надпись DEV MODE: ON)
# - Кромешная тьма + густой туман + эскалация напряжения + сердцебиение
# - Шина шума (3D-координаты для ИИ монстров)
# - Тишина перед опасностью + дальний наблюдатель
# - Кинематографичная сцена поимки (разворот камеры на лицо, тряска, стробоскоп, экран смерти)

signal noise_emitted(pos: Vector3, radius: float, source_tag: String)
signal danger_updated(danger_ratio: float, caught: bool)
signal dev_mode_changed(enabled: bool)
signal death_screen_requested()

static var instance: HorrorDirector = null

var ambient_player: AudioStreamPlayer
var heartbeat_player: AudioStreamPlayer
var heartbeat_timer: float = 0.0
var ambient_target_db: float = -13.0

# Темнота и туман (в обычном режиме — почти кромешная тьма)
var base_fog_density: float = 0.048
var current_danger: float = 0.0
var chase_intensity: float = 0.0
var active_monsters: Array = []

# Чит-код разработчика: 1 -> 2 -> 3 в пределах 2 секунд
var dev_mode: bool = false
var cheat_step: int = 0
var cheat_timer: float = 0.0
const CHEAT_WINDOW: float = 2.0

# Событие "Наблюдение без атаки"
var observer_node: Node3D = null
var observer_cooldown: float = 20.0
var observer_retreating: bool = false
var observer_retreat_dir: Vector3 = Vector3.ZERO
var observer_life: float = 0.0

# Сцена поимки
var is_in_catch_sequence: bool = false
var catch_timer: float = 0.0
var catch_monster: Node3D = null
var catch_strobe: OmniLight3D = null

func _init() -> void:
	instance = self

static func is_dev_mode() -> bool:
	return instance != null and instance.dev_mode

func _ready() -> void:
	_apply_atmosphere_mode()
	_setup_audio()
	await get_tree().process_frame
	_spawn_stalker_monster()

func _input(event: InputEvent) -> void:
	# Отслеживаем последовательность 1 -> 2 -> 3 (не срабатывает при вводе ответа в окне задачи)
	if QuestHUD.is_modal_open:
		return
	if event is InputEventKey and event.pressed and not event.is_echo():
		var k = event.keycode
		var pk = event.physical_keycode
		var is_1 = (k == KEY_1 or pk == KEY_1 or k == KEY_KP_1)
		var is_2 = (k == KEY_2 or pk == KEY_2 or k == KEY_KP_2)
		var is_3 = (k == KEY_3 or pk == KEY_3 or k == KEY_KP_3)
		
		if is_1:
			cheat_step = 1
			cheat_timer = CHEAT_WINDOW
		elif is_2 and cheat_step == 1 and cheat_timer > 0.0:
			cheat_step = 2
			cheat_timer = CHEAT_WINDOW
		elif is_3 and cheat_step == 2 and cheat_timer > 0.0:
			cheat_step = 0
			cheat_timer = 0.0
			toggle_dev_mode()
		elif is_2 or is_3:
			cheat_step = 0
			cheat_timer = 0.0

func toggle_dev_mode() -> void:
	dev_mode = !dev_mode
	_apply_atmosphere_mode()
	dev_mode_changed.emit(dev_mode)
	ProceduralAudio.play_sound(self, "switch_click")

func _apply_atmosphere_mode() -> void:
	var root = get_tree().current_scene if get_tree().current_scene else get_tree().root
	var world_env: WorldEnvironment = root.find_child("WorldEnvironment", true, false)
	var dir_light: DirectionalLight3D = root.find_child("DirectionalLight3D", true, false)
	
	if dev_mode:
		# DEV MODE: яркий равномерный свет, туман и темнота полностью выключены
		if world_env and world_env.environment:
			var env = world_env.environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.55, 0.68, 0.85)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.95, 0.96, 1.0)
			env.ambient_light_energy = 1.55
			env.fog_enabled = false
		if dir_light:
			dir_light.light_color = Color(1.0, 0.98, 0.95)
			dir_light.light_energy = 1.25
	else:
		# ХОРРОР РЕЖИМ: ambient почти в ноль, густой тёмный туман, видно только луч фонарика
		if world_env and world_env.environment:
			var env = world_env.environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.004, 0.005, 0.008)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.025, 0.03, 0.045)
			env.ambient_light_energy = 0.04
			env.fog_enabled = true
			env.fog_light_color = Color(0.008, 0.01, 0.015)
			env.fog_density = base_fog_density
			env.fog_sky_affect = 1.0
		if dir_light:
			dir_light.light_color = Color(0.28, 0.35, 0.55)
			dir_light.light_energy = 0.03

func _setup_audio() -> void:
	ambient_player = AudioStreamPlayer.new()
	ambient_player.name = "HorrorAmbient"
	ambient_player.stream = ProceduralAudio.gen_horror_ambient()
	ambient_player.volume_db = -13.0
	add_child(ambient_player)
	ambient_player.play()
	
	heartbeat_player = AudioStreamPlayer.new()
	heartbeat_player.name = "HorrorHeartbeat"
	heartbeat_player.stream = ProceduralAudio.gen_heartbeat()
	heartbeat_player.volume_db = -24.0
	add_child(heartbeat_player)

const STREET_X_POSITIONS: Array = [-90.0, -30.0, 30.0, 90.0]
const MONSTERS_PER_STREET: int = 3

func _spawn_stalker_monster() -> void:
	var stalker_script = load("res://monster_stalker.gd")
	var blind_script = load("res://monster_blind_hunter.gd")
	var watcher_script = load("res://monster_watcher.gd")
	var monster_archetypes = [
		{"script": stalker_script, "label": "ShadowStalker"},
		{"script": blind_script, "label": "BlindHunter"},
		{"script": watcher_script, "label": "NightWatcher"}
	]
	var spawn_configs = [
		{"dx": -2.2, "z": 2.0, "patrol_idx": 1, "dir": 1},
		{"dx": 2.2, "z": 28.0, "patrol_idx": 2, "dir": -1},
		{"dx": 0.0, "z": 52.0, "patrol_idx": 3, "dir": 1}
	]
	for s_idx in range(STREET_X_POSITIONS.size()):
		var sx = STREET_X_POSITIONS[s_idx]
		for m_idx in range(MONSTERS_PER_STREET):
			var arch = monster_archetypes[(s_idx + m_idx) % monster_archetypes.size()]
			var m_script = arch["script"] if arch["script"] else stalker_script
			if not m_script:
				continue
			var cfg = spawn_configs[m_idx % spawn_configs.size()]
			var monster = m_script.new()
			monster.name = "%s_S%d_%d" % [arch["label"], s_idx + 1, m_idx + 1]
			var start_pos = Vector3(sx + cfg["dx"], 0.2, cfg["z"])
			if monster.has_method("configure_on_street"):
				monster.configure_on_street(sx, start_pos, cfg["patrol_idx"], cfg["dir"])
			else:
				monster.position = start_pos
			add_child(monster)
			register_monster(monster)

func register_monster(monster: Node3D) -> void:
	if not active_monsters.has(monster):
		active_monsters.append(monster)

func emit_noise(pos: Vector3, radius: float, source_tag: String = "generic") -> void:
	noise_emitted.emit(pos, radius, source_tag)

func get_escalation_ratio() -> float:
	var qm = QuestManager.instance
	if not qm:
		return 0.0
	var data = qm.get_current_quest_data()
	return clamp(float(data.get("progress_ratio", 0.0)), 0.0, 1.0)

func get_escalation_speed_multiplier() -> float:
	return 1.0 + get_escalation_ratio() * 0.35

func _get_player() -> Node3D:
	var tree = get_tree()
	if not tree:
		return null
	var players = tree.get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]):
		return players[0]
	var root = tree.current_scene if tree.current_scene else tree.root
	return root.find_child("Player", true, false)

func _get_street_road_x(pos_x: float) -> float:
	if pos_x < -60.0:
		return -90.0
	elif pos_x < 0.0:
		return -30.0
	elif pos_x < 60.0:
		return 30.0
	return 90.0

func _process(delta: float) -> void:
	if cheat_timer > 0.0:
		cheat_timer -= delta
		if cheat_timer <= 0.0:
			cheat_step = 0
			
	var player = _get_player()
	if not player:
		return
		
	# Обработка кинематографичной сцены поимки
	if is_in_catch_sequence:
		_process_catch_sequence(delta, player)
		return
		
	# 1. Расстояние до ближайшего монстра на текущей улице и уровень погони
	var player_street_x = _get_street_road_x(player.global_position.x)
	var min_dist: float = 999.0
	var any_chasing: bool = false
	for m in active_monsters:
		if is_instance_valid(m) and m.visible:
			if "home_street_x" in m and absf(m.home_street_x - player_street_x) > 1.0:
				continue
			var d = player.global_position.distance_to(m.global_position)
			if d < min_dist:
				min_dist = d
			if m.has_method("is_chasing") and m.is_chasing():
				any_chasing = true
				
	var esc = get_escalation_ratio()
	var prox_danger = clamp(1.0 - ((min_dist - 4.0) / 44.0), 0.0, 1.0)
	current_danger = clamp(max(prox_danger, esc * 0.35), 0.0, 1.0)
	chase_intensity = lerp(chase_intensity, (1.0 if any_chasing else 0.0), delta * 4.0)
	danger_updated.emit(current_danger, false)
	
	# Передаем тряску паники камере при погоне
	var spring_arm = player.get_node_or_null("SpringArm3D")
	if spring_arm and spring_arm.has_method("set_panic_shake"):
		spring_arm.set_panic_shake(chase_intensity * (0.045 + prox_danger * 0.055))
	
	# 2. Сгущение тумана (только вне Dev Mode)
	if not dev_mode:
		var root = get_tree().current_scene if get_tree().current_scene else get_tree().root
		var world_env: WorldEnvironment = root.find_child("WorldEnvironment", true, false)
		if world_env and world_env.environment:
			var target_fog = base_fog_density + esc * 0.022 + prox_danger * 0.02
			world_env.environment.fog_density = lerp(world_env.environment.fog_density, target_fog, delta * 1.6)
	
	# 3. Тишина перед опасностью
	if min_dist < 44.0 or any_chasing:
		ambient_target_db = -58.0
	else:
		ambient_target_db = -13.0
	if ambient_player:
		ambient_player.volume_db = lerp(ambient_player.volume_db, ambient_target_db, delta * 1.6)
		if not ambient_player.playing:
			ambient_player.play()
			
	# 4. Нарастающий стук сердца от расстояния до монстра
	if current_danger > 0.14:
		var bpm = lerpf(58.0, 162.0, current_danger)
		var interval = 60.0 / bpm
		heartbeat_timer -= delta
		if heartbeat_timer <= 0.0:
			heartbeat_timer = interval
			heartbeat_player.volume_db = lerpf(-22.0, 0.0, current_danger)
			heartbeat_player.play()
	else:
		heartbeat_timer = 0.2
		
	# 5. Редкое событие "Наблюдение без атаки"
	if not dev_mode:
		_update_distant_observer(delta, player)

func _update_distant_observer(delta: float, player: Node3D) -> void:
	if observer_node and is_instance_valid(observer_node):
		observer_life -= delta
		var cam = get_viewport().get_camera_3d()
		if not observer_retreating and cam:
			var to_obs = (observer_node.global_position + Vector3(0, 1.6, 0) - cam.global_position).normalized()
			var cam_fwd = -cam.global_transform.basis.z.normalized()
			var dot = cam_fwd.dot(to_obs)
			if dot > 0.90 or player.global_position.distance_to(observer_node.global_position) < 15.0:
				observer_retreating = true
				observer_life = min(observer_life, 2.0)
		if observer_retreating:
			observer_node.global_position += observer_retreat_dir * 2.8 * delta
		if observer_life <= 0.0:
			observer_node.queue_free()
			observer_node = null
			observer_cooldown = randf_range(30.0, 50.0)
	else:
		observer_cooldown -= delta
		if observer_cooldown <= 0.0 and current_danger < 0.55:
			_spawn_distant_observer(player)

func _spawn_distant_observer(player: Node3D) -> void:
	var cam = get_viewport().get_camera_3d()
	if not cam:
		observer_cooldown = 10.0
		return
	var fwd = -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3(0, 0, 1)
	fwd = fwd.normalized()
	var right = Vector3(-fwd.z, 0, fwd.x)
	var side_sign = -1.0 if randi() % 2 == 0 else 1.0
	
	var spawn_pos = player.global_position + fwd * randf_range(26.0, 36.0) + right * side_sign * randf_range(2.2, 4.5)
	spawn_pos.y = 0.1
	
	observer_node = Node3D.new()
	observer_node.name = "DistantObserver"
	observer_node.position = spawn_pos
	
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.01, 0.01, 0.015)
	mat.roughness = 1.0
	
	var body = MeshInstance3D.new()
	var bm = CapsuleMesh.new()
	bm.radius = 0.22
	bm.height = 2.6
	body.mesh = bm
	body.material_override = mat
	body.position.y = 1.3
	observer_node.add_child(body)
	
	var eye_mat = StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.9, 0.92, 1.0)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(0.85, 0.9, 1.0)
	eye_mat.emission_energy_multiplier = 1.2
	for ex in [-0.06, 0.06]:
		var eye = MeshInstance3D.new()
		var sm = SphereMesh.new()
		sm.radius = 0.022
		eye.mesh = sm
		eye.material_override = eye_mat
		eye.position = Vector3(ex, 2.32, 0.19)
		observer_node.add_child(eye)
		
	add_child(observer_node)
	observer_node.look_at(Vector3(player.global_position.x, spawn_pos.y, player.global_position.z), Vector3.UP)
	observer_retreating = false
	observer_retreat_dir = right * side_sign
	observer_life = 12.0

# --- СЦЕНА ПОИМКИ И ЭКРАН СМЕРТИ ---

func on_player_caught(monster: Node3D) -> void:
	if is_in_catch_sequence:
		return
	var player = _get_player()
	if not player:
		return
		
	is_in_catch_sequence = true
	catch_timer = 1.65
	catch_monster = monster
	QuestHUD.is_modal_open = true
	
	# Резкий искажённый крик
	ProceduralAudio.play_sound(self, "catch_scream")
	danger_updated.emit(1.0, true)
	
	# Ставим монстра прямо перед лицом игрока
	var cam = get_viewport().get_camera_3d()
	var fwd = -player.transform.basis.z
	if cam:
		fwd = -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3(0, 0, -1)
	fwd = fwd.normalized()
	
	if catch_monster and is_instance_valid(catch_monster):
		catch_monster.global_position = player.global_position + fwd * 1.15
		catch_monster.global_position.y = player.global_position.y
		catch_monster.look_at(Vector3(player.global_position.x, catch_monster.global_position.y, player.global_position.z), Vector3.UP)
		if catch_monster.has_method("enter_catch_pose"):
			catch_monster.enter_catch_pose()
		
		# Стробоскопический свет прямо на лицо монстра
		catch_strobe = OmniLight3D.new()
		catch_strobe.light_color = Color(1.0, 0.2, 0.15)
		catch_strobe.light_energy = 7.0
		catch_strobe.omni_range = 6.0
		catch_strobe.position = Vector3(0, 2.2, -0.55)
		catch_monster.add_child(catch_strobe)
		
		# Жёстко разворачиваем камеру на лицо монстра с сильной тряской
		var spring_arm = player.get_node_or_null("SpringArm3D")
		if spring_arm and spring_arm.has_method("start_catch_face_lock"):
			var face_pos = catch_monster.global_position + Vector3(0, 2.25, 0)
			spring_arm.start_catch_face_lock(face_pos)

func _process_catch_sequence(delta: float, player: Node3D) -> void:
	catch_timer -= delta
	if catch_strobe and is_instance_valid(catch_strobe):
		# Мигающий стробоскоп (белый / красный / тьма)
		var strobe_on = int(Time.get_ticks_msec() / 55) % 2 == 0
		catch_strobe.light_energy = 8.5 if strobe_on else 0.0
		catch_strobe.light_color = Color(1.0, 0.95, 0.95) if (int(Time.get_ticks_msec() / 110) % 2 == 0) else Color(1.0, 0.12, 0.1)
	if catch_monster and is_instance_valid(catch_monster):
		var spring_arm = player.get_node_or_null("SpringArm3D")
		if spring_arm and spring_arm.has_method("start_catch_face_lock"):
			spring_arm.start_catch_face_lock(catch_monster.global_position + Vector3(0, 2.25, 0))
	if catch_timer <= 0.0:
		if catch_strobe and is_instance_valid(catch_strobe):
			catch_strobe.queue_free()
		catch_strobe = null
		death_screen_requested.emit()

func respawn_after_death() -> void:
	is_in_catch_sequence = false
	var player = _get_player()
	if player:
		var spring_arm = player.get_node_or_null("SpringArm3D")
		if spring_arm and spring_arm.has_method("stop_catch_face_lock"):
			spring_arm.stop_catch_face_lock()
		var qm = QuestManager.instance
		var respawn_pos = Vector3(-90.0, 0.5, -34.0)
		if qm:
			match qm.current_stage:
				QuestManager.QuestStage.STREET_2_SWITCHES:
					respawn_pos = Vector3(-30.0, 0.5, -34.0)
				QuestManager.QuestStage.STREET_3_KEY_ESCAPE:
					respawn_pos = Vector3(30.0, 0.5, -34.0)
				QuestManager.QuestStage.STREET_4_FINAL_ARTIFACTS:
					respawn_pos = Vector3(90.0, 0.5, -34.0)
		player.global_position = respawn_pos
		if "velocity" in player:
			player.velocity = Vector3.ZERO
		if "stamina" in player:
			player.stamina = 100.0
			player.is_exhausted = false
	for m in active_monsters:
		if is_instance_valid(m) and m.has_method("reset_after_catch"):
			m.reset_after_catch()
	catch_monster = null
