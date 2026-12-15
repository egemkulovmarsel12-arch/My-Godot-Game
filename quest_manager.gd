extends Node
class_name QuestManager

# Глобальный менеджер сюжетных квестов и состояния игры

signal quest_updated(quest_data: Dictionary)
signal interaction_prompt_changed(prompt_text: String)
signal clue_shown(title: String, content: String)
signal riddle_requested(question: String, options: Array, correct_index: int, callback: Callable)
signal time_trial_started(duration: float)
signal time_trial_updated(time_left: float)
signal time_trial_ended(success: bool)
signal victory_achieved()

enum QuestStage {
	STREET_1_CRYSTALS = 1,
	STREET_2_SWITCHES = 2,
	STREET_3_KEY_ESCAPE = 3,
	STREET_4_FINAL_ARTIFACTS = 4,
	COMPLETED = 5
}

static var instance: QuestManager = null

# Текущее состояние
var current_stage: int = QuestStage.STREET_1_CRYSTALS

# Состояние Улицы 1
var crystals_collected: int = 0
var crystals_inserted: int = 0
var gate_1_opened: bool = false

# Состояние Улицы 2
var switches_state: Array = [false, false, false, false]
var switches_input_sequence: Array = []
const SWITCHES_CORRECT_SEQUENCE: Array = [2, 0, 3, 1] # Переключатели: 3, 1, 4, 2 (индексы 0..3)
var gate_2_opened: bool = false

# Состояние Улицы 3
var has_lockpick: bool = false
var secure_room_unlocked: bool = false
var has_gate_key: bool = false
var gate_3_opened: bool = false

# Состояние Улицы 4
var artifacts_inserted: int = 0
var artifact_slots: Array = [false, false, false, false]
var riddle_solved: bool = false
var puzzle_plates_solved: bool = false
var time_trial_active: bool = false
var time_trial_time_left: float = 0.0
var time_trial_duration: float = 25.0
var time_trial_completed: bool = false
var gate_4_opened: bool = false

# Путь сохранения
const SAVE_PATH = "user://quest_save.json"

func _init() -> void:
	instance = self

func _ready() -> void:
	load_game()
	emit_current_quest()

func _process(delta: float) -> void:
	if time_trial_active:
		time_trial_time_left -= delta
		time_trial_updated.emit(max(0.0, time_trial_time_left))
		if time_trial_time_left <= 0.0:
			fail_time_trial()

# --- КВЕСТОВАЯ ИНФОРМАЦИЯ И ОБНОВЛЕНИЯ ---

func get_current_quest_data() -> Dictionary:
	var data = {
		"stage": current_stage,
		"title": "",
		"objective": "",
		"progress_text": "",
		"progress_ratio": 0.0
	}
	
	match current_stage:
		QuestStage.STREET_1_CRYSTALS:
			data["title"] = "УЛИЦА 1: ЭНЕРГЕТИЧЕСКИЕ КРИСТАЛЛЫ"
			data["objective"] = "Найдите 3 кристалла и активируйте пьедесталы у ворот"
			data["progress_text"] = "Пьедесталов активировано: %d / 3" % crystals_inserted
			data["progress_ratio"] = float(crystals_inserted) / 3.0
			
		QuestStage.STREET_2_SWITCHES:
			data["title"] = "УЛИЦА 2: ЭЛЕКТРИЧЕСКАЯ ЦЕПЬ"
			data["objective"] = "Активируйте 4 переключателя в правильном порядке (подсказка на стене)"
			var active_cnt = 0
			for s in switches_state:
				if s: active_cnt += 1
			data["progress_text"] = "Введено: %d / 4 (Цепь: %s)" % [switches_input_sequence.size(), _get_switches_display_str()]
			data["progress_ratio"] = float(switches_input_sequence.size()) / 4.0
			
		QuestStage.STREET_3_KEY_ESCAPE:
			data["title"] = "УЛИЦА 3: ПОИСК КЛЮЧА И ПОБЕГ"
			if not secure_room_unlocked:
				data["objective"] = "Найдите отмычку и взломайте запертое хранилище"
				data["progress_text"] = "Отмычка в инвентаре: " + ("ЕСТЬ (откройте хранилище)" if has_lockpick else "ИЩИТЕ (в ящиках/домах)")
				data["progress_ratio"] = 0.33 if has_lockpick else 0.1
			elif not gate_3_opened:
				data["objective"] = "Заберите Золотой Ключ из комнаты и отоприте ворота"
				data["progress_text"] = "Золотой Ключ: " + ("ЕСТЬ (идите к воротам)" if has_gate_key else "В ХРАНИЛИЩЕ")
				data["progress_ratio"] = 0.75 if has_gate_key else 0.5
			else:
				data["objective"] = "Ворота открыты! Пройдите на Улицу 4"
				data["progress_text"] = "Выполнено!"
				data["progress_ratio"] = 1.0
				
		QuestStage.STREET_4_FINAL_ARTIFACTS:
			data["title"] = "УЛИЦА 4: ФИНАЛЬНОЕ ИСПЫТАНИЕ"
			data["objective"] = "Пройдите 4 испытания (Загадка, Поиск, Плиты, Спринт) и вставьте реликвии в Алтарь"
			data["progress_text"] = "Частей реликвии в Алтаре: %d / 4" % artifacts_inserted
			data["progress_ratio"] = float(artifacts_inserted) / 4.0
			
		QuestStage.COMPLETED:
			data["title"] = "МИССИЯ ВЫПОЛНЕНА!"
			data["objective"] = "Все улицы освобождены, врата открыты!"
			data["progress_text"] = "4 / 4 Завершено (ПОБЕДА)"
			data["progress_ratio"] = 1.0
			
	return data

func emit_current_quest() -> void:
	quest_updated.emit(get_current_quest_data())

func _get_switches_display_str() -> String:
	if switches_input_sequence.is_empty():
		return "---"
	var res = []
	for idx in switches_input_sequence:
		res.append(str(idx + 1))
	return " → ".join(res)

# --- СОБЫТИЯ УЛИЦЫ 1 ---

func register_crystal_inserted(crystal_index: int) -> void:
	crystals_inserted += 1
	save_game()
	emit_current_quest()
	
	if crystals_inserted >= 3 and not gate_1_opened:
		gate_1_opened = true
		advance_to_stage(QuestStage.STREET_2_SWITCHES)

# --- СОБЫТИЯ УЛИЦЫ 2 ---

func toggle_switch(switch_idx: int) -> bool:
	if current_stage != QuestStage.STREET_2_SWITCHES:
		return false
	if gate_2_opened:
		return false
		
	var expected_idx = SWITCHES_CORRECT_SEQUENCE[switches_input_sequence.size()]
	if switch_idx == expected_idx:
		# Правильный шаг
		switches_input_sequence.append(switch_idx)
		switches_state[switch_idx] = true
		ProceduralAudio.play_sound(self, "switch_click")
		
		if switches_input_sequence.size() == SWITCHES_CORRECT_SEQUENCE.size():
			# Все 4 введены правильно!
			gate_2_opened = true
			ProceduralAudio.play_sound(self, "puzzle_success")
			advance_to_stage(QuestStage.STREET_3_KEY_ESCAPE)
		else:
			emit_current_quest()
		return true
	else:
		# Ошибка! Сброс всей цепочки
		switches_input_sequence.clear()
		for i in range(4):
			switches_state[i] = false
		ProceduralAudio.play_sound(self, "switch_error")
		emit_current_quest()
		return false

# --- ПОДБОР ПРЕДМЕТОВ И СПИСОК ОСТАВШИХСЯ ЗАДАЧ ---

func on_item_picked_up(item_id: String) -> void:
	match item_id:
		"crystal_1", "crystal_2", "crystal_3":
			crystals_collected += 1
		"lockpick":
			has_lockpick = true
		"gate_key":
			has_gate_key = true
	emit_current_quest()

func _find_live_drop_pos(item_id: String, fallback: Vector3) -> Vector3:
	var tree = get_tree()
	if not tree:
		return fallback
	var root = tree.current_scene if tree.current_scene else tree.root
	var drops_parent = root.find_child("Quest_Drops", true, false)
	if drops_parent:
		for child in drops_parent.get_children():
			if "item_id" in child and child.item_id == item_id and is_instance_valid(child):
				return child.global_position
	# Также проверяем в Quest_Objects (куда спавнятся награды за испытания Улицы 4)
	var q_objs = root.find_child("Quest_Objects", true, false)
	if q_objs:
		for child in q_objs.get_children():
			if "item_id" in child and child.item_id == item_id and is_instance_valid(child):
				return child.global_position
	return fallback

func _find_node_pos(node_name: String, fallback: Vector3) -> Vector3:
	var tree = get_tree()
	if not tree:
		return fallback
	var root = tree.current_scene if tree.current_scene else tree.root
	var n = root.find_child(node_name, true, false)
	if n and n is Node3D:
		return n.global_position
	return fallback

func _is_pedestal_activated(node_name: String) -> bool:
	var tree = get_tree()
	if not tree:
		return false
	var root = tree.current_scene if tree.current_scene else tree.root
	var n = root.find_child(node_name, true, false)
	if n and "is_activated" in n:
		return bool(n.is_activated)
	return false

func _player_has(player: Node, item_id: String) -> bool:
	if player and player.has_method("has_item"):
		return player.has_item(item_id)
	return false

func get_remaining_tasks(player: Node) -> Array:
	var tasks: Array = []
	match current_stage:
		QuestStage.STREET_1_CRYSTALS:
			var crystals = [
				{
					"id": "crystal_1", "ped": "Pedestal_Crystal_1",
					"name": "Синий кристалл", "ped_name": "Пьедестал 1 (Синий)",
					"pos": Vector3(-76.5, 0.45, -22.0), "ped_pos": Vector3(-70.5, 0.5, 11.5),
					"hint": "Дом 2 (справа в начале улицы), 1-й этаж, гостиная"
				},
				{
					"id": "crystal_2", "ped": "Pedestal_Crystal_2",
					"name": "Зелёный кристалл", "ped_name": "Пьедестал 2 (Зелёный)",
					"pos": Vector3(-97.0, 3.45, 26.0), "ped_pos": Vector3(-70.5, 0.5, 14.0),
					"hint": "Дом 5 (слева), поднимитесь по лестнице на балкон 2-го этажа"
				},
				{
					"id": "crystal_3", "ped": "Pedestal_Crystal_3",
					"name": "Пурпурный кристалл", "ped_name": "Пьедестал 3 (Пурпурный)",
					"pos": Vector3(-107.5, 0.45, 54.0), "ped_pos": Vector3(-70.5, 0.5, 16.5),
					"hint": "Задний двор дома 7 (слева в конце улицы), возле ящиков и дерева"
				}
			]
			for c in crystals:
				var done = gate_1_opened or _is_pedestal_activated(c["ped"])
				var has_it = (not done) and _player_has(player, c["id"])
				var t_pos = _find_node_pos(c["ped"], c["ped_pos"]) if has_it else _find_live_drop_pos(c["id"], c["pos"])
				var t_name = c["ped_name"] if has_it else c["name"]
				var t_hint = "Вставьте кристалл в пьедестал у Ворот 1" if has_it else c["hint"]
				var label = c["name"] + (" (вставлен)" if done else (" — отнести к пьедесталу" if has_it else " — найти"))
				tasks.append({
					"id": c["id"], "label": label, "done": done, "in_inventory": has_it,
					"target_pos": t_pos, "target_name": t_name, "hint_text": t_hint
				})

		QuestStage.STREET_2_SWITCHES:
			var seq_names = ["1-й рубильник цепи", "2-й рубильник цепи", "3-й рубильник цепи", "4-й рубильник цепи"]
			var switch_hints = [
				"Рубильник №1 (слева в начале улицы, у дома)",
				"Рубильник №2 (справа в первой половине улицы)",
				"Рубильник №3 (слева во второй половине улицы)",
				"Рубильник №4 (справа в конце улицы)"
			]
			var switch_fallbacks = [
				Vector3(-43, 1.0, -20),
				Vector3(-17, 1.0, 4),
				Vector3(-43, 1.0, 28),
				Vector3(-17, 1.0, 52)
			]
			for step in range(4):
				var done = gate_2_opened or (step < switches_input_sequence.size())
				var sw_idx = SWITCHES_CORRECT_SEQUENCE[step]
				var sw_node = "Switch_" + str(sw_idx + 1)
				var t_pos = _find_node_pos(sw_node, switch_fallbacks[sw_idx])
				var label = seq_names[step] + (" (активирован)" if done else "")
				tasks.append({
					"id": "switch_step_" + str(step), "label": label, "done": done, "in_inventory": false,
					"target_pos": t_pos, "target_name": "Рубильник №%d (шаг %d/4)" % [sw_idx + 1, step + 1],
					"hint_text": switch_hints[sw_idx]
				})

		QuestStage.STREET_3_KEY_ESCAPE:
			var got_lockpick = secure_room_unlocked or has_lockpick or _player_has(player, "lockpick")
			tasks.append({
				"id": "lockpick",
				"label": "Отмычка" + (" (найдена)" if got_lockpick else " — найти"),
				"done": got_lockpick, "in_inventory": false,
				"target_pos": _find_live_drop_pos("lockpick", Vector3(17.0, 0.95, 6.0)),
				"target_name": "Отмычка",
				"hint_text": "Во дворе дома 3 (слева на Улице 3), лежит наверху ящика"
			})
			tasks.append({
				"id": "secure_door",
				"label": "Взломать дверь хранилища" + (" (открыта)" if secure_room_unlocked else ""),
				"done": secure_room_unlocked, "in_inventory": false,
				"target_pos": _find_node_pos("SecureDoor", Vector3(43.5, 1.0, 26.0)),
				"target_name": "Дверь хранилища",
				"hint_text": "Дом 6 (справа во второй половине Улицы 3) — нажмите [E] с отмычкой"
			})
			var got_key = gate_3_opened or has_gate_key or _player_has(player, "gate_key")
			tasks.append({
				"id": "gate_key",
				"label": "Золотой ключ" + (" (в инвентаре)" if got_key else " — забрать в хранилище"),
				"done": got_key, "in_inventory": false,
				"target_pos": _find_live_drop_pos("gate_key", Vector3(43.5, 0.45, 26.0)),
				"target_name": "Золотой ключ",
				"hint_text": "Внутри взломанного хранилища (Дом 6, 1-й этаж)"
			})
			tasks.append({
				"id": "gate_3_console",
				"label": "Открыть Ворота 3 консолью" + (" (открыты)" if gate_3_opened else ""),
				"done": gate_3_opened, "in_inventory": false,
				"target_pos": _find_node_pos("QuestKeyConsole", Vector3(49.0, 1.0, 12.0)),
				"target_name": "Консоль Ворот 3",
				"hint_text": "Возле закрытых Ворот 3 — подойдите и нажмите [E] с ключом"
			})

		QuestStage.STREET_4_FINAL_ARTIFACTS:
			var art_defs = [
				{
					"slot": 0, "id": "artifact_1", "altar": "Altar_Slot_1",
					"name": "Сфера Воды (Загадка)",
					"node": "RiddleTerminal", "pos": Vector3(76.5, 1.0, -18.0),
					"hint": "Терминал Загадки в начале Улицы 4 (слева) — решите загадку и заберите сферу"
				},
				{
					"slot": 1, "id": "artifact_2", "altar": "Altar_Slot_2",
					"name": "Сфера Солнца (Поиск)",
					"node": "", "pos": Vector3(103.5, 3.45, 26.0),
					"hint": "Дом 6 на Улице 4 (справа), поднимитесь по лестнице на 2-й этаж"
				},
				{
					"slot": 2, "id": "artifact_3", "altar": "Altar_Slot_3",
					"name": "Сфера Земли (Плиты)",
					"node": "PressurePuzzle", "pos": Vector3(76.5, 0.5, 6.0),
					"hint": "3 цветные плиты (слева на Улице 4): наступите по порядку Синяя → Жёлтая → Зелёная"
				},
				{
					"slot": 3, "id": "artifact_4", "altar": "Altar_Slot_4",
					"name": "Сфера Огня (Спринт)",
					"node": "SprintStartBeacon", "pos": Vector3(90.0, 1.0, -30.0),
					"hint": "Старт спринта в начале дороги Улицы 4 — активируйте [E] и добегите до финиша"
				}
			]
			for a in art_defs:
				var slot_i = a["slot"]
				var done = gate_4_opened or (slot_i < artifact_slots.size() and artifact_slots[slot_i]) or _is_pedestal_activated(a["altar"])
				var has_it = (not done) and _player_has(player, a["id"])
				var t_pos: Vector3
				var t_name: String
				var t_hint: String
				if has_it:
					t_pos = _find_node_pos(a["altar"], Vector3(63.5, 1.0, 10.0))
					t_name = "Алтарь: " + a["name"]
					t_hint = "Отнесите сферу в Великий Алтарь на Улице 4 и нажмите [E]"
				else:
					var drop_pos = _find_live_drop_pos(a["id"], Vector3.INF)
					if drop_pos != Vector3.INF:
						t_pos = drop_pos
						t_name = a["name"]
						t_hint = a["hint"]
					elif a["slot"] == 3 and time_trial_active:
						t_pos = _find_node_pos("SprintFinishBeacon", Vector3(90.0, 1.0, 45.0))
						t_name = "Финиш спринта!"
						t_hint = "Бегите по дороге вперёд к финишному маяку!"
					elif a["node"] != "":
						t_pos = _find_node_pos(a["node"], a["pos"])
						t_name = a["name"]
						t_hint = a["hint"]
					else:
						t_pos = a["pos"]
						t_name = a["name"]
						t_hint = a["hint"]
				var label = a["name"] + (" (в Алтаре)" if done else (" — отнести в Алтарь" if has_it else ""))
				tasks.append({
					"id": a["id"], "label": label, "done": done, "in_inventory": has_it,
					"target_pos": t_pos, "target_name": t_name, "hint_text": t_hint
				})
	return tasks

func get_next_hint_target(player: Node) -> Dictionary:
	var tasks = get_remaining_tasks(player)
	for t in tasks:
		if not t.get("done", false):
			return t
	return {}

# --- СОБЫТИЯ УЛИЦЫ 3 ---

func unlock_secure_room() -> void:
	secure_room_unlocked = true
	ProceduralAudio.play_sound(self, "lockpick")
	save_game()
	emit_current_quest()

func unlock_gate_3() -> void:
	gate_3_opened = true
	ProceduralAudio.play_sound(self, "key_unlock")
	advance_to_stage(QuestStage.STREET_4_FINAL_ARTIFACTS)

# --- СОБЫТИЯ УЛИЦЫ 4 ---

func insert_artifact(slot_idx: int) -> void:
	if slot_idx >= 0 and slot_idx < 4 and not artifact_slots[slot_idx]:
		artifact_slots[slot_idx] = true
		artifacts_inserted += 1
		ProceduralAudio.play_sound(self, "pickup")
		emit_current_quest()
		save_game()
		
		if artifacts_inserted >= 4 and not gate_4_opened:
			gate_4_opened = true
			advance_to_stage(QuestStage.COMPLETED)
			victory_achieved.emit()
			ProceduralAudio.play_sound(self, "victory")

# Спринт испытание на время
func start_time_trial() -> void:
	if time_trial_active or time_trial_completed:
		return
	time_trial_active = true
	time_trial_time_left = time_trial_duration
	time_trial_started.emit(time_trial_duration)
	ProceduralAudio.play_sound(self, "switch_click")

func finish_time_trial_reached() -> bool:
	if not time_trial_active:
		return false
	time_trial_active = false
	time_trial_completed = true
	time_trial_ended.emit(true)
	ProceduralAudio.play_sound(self, "puzzle_success")
	return true

func fail_time_trial() -> void:
	time_trial_active = false
	time_trial_ended.emit(false)
	ProceduralAudio.play_sound(self, "switch_error")

# --- ПЕРЕХОД ПО ЭТАПАМ ---

func advance_to_stage(new_stage: int) -> void:
	current_stage = new_stage
	save_game()
	emit_current_quest()

# --- СОХРАНЕНИЕ И ЗАГРУЗКА ---

func save_game() -> void:
	var data = {
		"stage": current_stage,
		"gate_1_opened": gate_1_opened,
		"crystals_inserted": crystals_inserted,
		"gate_2_opened": gate_2_opened,
		"secure_room_unlocked": secure_room_unlocked,
		"gate_3_opened": gate_3_opened,
		"artifacts_inserted": artifacts_inserted,
		"artifact_slots": artifact_slots,
		"riddle_solved": riddle_solved,
		"puzzle_plates_solved": puzzle_plates_solved,
		"time_trial_completed": time_trial_completed,
		"gate_4_opened": gate_4_opened
	}
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var content = f.get_as_text()
	f.close()
	
	var json = JSON.new()
	var err = json.parse(content)
	if err == OK and json.data is Dictionary:
		var d = json.data
		current_stage = d.get("stage", QuestStage.STREET_1_CRYSTALS)
		gate_1_opened = d.get("gate_1_opened", false)
		crystals_inserted = d.get("crystals_inserted", 0)
		gate_2_opened = d.get("gate_2_opened", false)
		secure_room_unlocked = d.get("secure_room_unlocked", false)
		gate_3_opened = d.get("gate_3_opened", false)
		artifacts_inserted = d.get("artifacts_inserted", 0)
		artifact_slots = d.get("artifact_slots", [false, false, false, false])
		riddle_solved = d.get("riddle_solved", false)
		puzzle_plates_solved = d.get("puzzle_plates_solved", false)
		time_trial_completed = d.get("time_trial_completed", false)
		gate_4_opened = d.get("gate_4_opened", false)

func reset_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	current_stage = QuestStage.STREET_1_CRYSTALS
	crystals_inserted = 0
	gate_1_opened = false
	gate_2_opened = false
	switches_input_sequence.clear()
	switches_state = [false, false, false, false]
	secure_room_unlocked = false
	gate_3_opened = false
	artifacts_inserted = 0
	artifact_slots = [false, false, false, false]
	riddle_solved = false
	puzzle_plates_solved = false
	time_trial_active = false
	time_trial_completed = false
	gate_4_opened = false
	emit_current_quest()
