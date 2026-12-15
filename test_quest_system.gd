extends SceneTree

# Автоматический тестовый скрипт для верификации всех 4 испытаний и ворот

const QuestManager = preload("res://quest_manager.gd")
const QuestGate = preload("res://quest_gate.gd")
const QuestPedestal = preload("res://quest_pedestal.gd")
const QuestSwitch = preload("res://quest_switch.gd")
const QuestDoor = preload("res://quest_door.gd")
const QuestKeyConsole = preload("res://quest_key_console.gd")
const QuestTerminal = preload("res://quest_terminal.gd")
const QuestPressurePuzzle = preload("res://quest_pressure_puzzle.gd")
const QuestSprintTrial = preload("res://quest_sprint_trial.gd")
const QuestFinishBeacon = preload("res://quest_finish_beacon.gd")

func _init() -> void:
	print("==================================================")
	print("STARTING QUEST SYSTEM VERIFICATION SUITE")
	print("==================================================")
	
	# Сброс старого сохранения для чистого теста с нуля
	if FileAccess.file_exists("user://quest_save.json"):
		DirAccess.remove_absolute("user://quest_save.json")
	print("[TEST 0] Save file cleared to ensure clean state.")
	
	# 1. Загрузка сцены qw.tscn
	var scene_res = load("res://qw.tscn")
	if not scene_res:
		printerr("FAIL: Could not load res://qw.tscn!")
		quit(1)
		return
	print("[TEST 1] Successfully loaded res://qw.tscn PackedScene.")
	
	var world = scene_res.instantiate()
	root.add_child(world)
	print("[TEST 2] Successfully instantiated world tree.")
	
	# Ждем кадр для выполнения _ready()
	await process_frame
	await process_frame
	
	var qm: QuestManager = QuestManager.instance
	if not qm:
		printerr("FAIL: QuestManager instance not found!")
		quit(1)
		return
	print("[TEST 3] QuestManager is active. Initial stage: ", qm.current_stage)
	assert(qm.current_stage == QuestManager.QuestStage.STREET_1_CRYSTALS, "Stage must be STREET_1_CRYSTALS")
	
	var player = world.find_child("Player", true, false)
	assert(player != null, "Player must exist in scene")
	print("[TEST 4] Player found at: ", player.global_position)
	assert(abs(player.global_position.x - (-90.0)) < 1.0, "Player must spawn on Street 1 (X = -90)")
	
	# --- ПРОВЕРКА ВОРОТ 1 И НЕПРОНИЦАЕМОСТИ ---
	var gate_1: QuestGate = world.find_child("QuestGate_1", true, false)
	assert(gate_1 != null, "QuestGate_1 must exist")
	assert(gate_1.state == QuestGate.State.CLOSED, "Gate 1 must be initially CLOSED")
	assert(gate_1.collider.disabled == false, "Gate 1 collider must be ACTIVE when closed")
	print("[TEST 5] Gate 1 verified: CLOSED and COLLIDER ACTIVE (impassable).")
	
	# --- ПРОВЕРКА УЛИЦЫ 1: КРИСТАЛЛЫ ---
	print("[TEST 6] Simulating Street 1 crystal collection and insertion...")
	var ped_1: QuestPedestal = world.find_child("Pedestal_Crystal_1", true, false)
	var ped_2: QuestPedestal = world.find_child("Pedestal_Crystal_2", true, false)
	var ped_3: QuestPedestal = world.find_child("Pedestal_Crystal_3", true, false)
	assert(ped_1 != null and ped_2 != null and ped_3 != null, "All 3 pedestals must exist")
	
	# Подбираем кристаллы в инвентарь игрока
	player.try_pickup_item({"id": "crystal_1", "name": "Кристалл 1", "icon": "", "count": 1, "stackable": false, "color": Color.CYAN})
	player.try_pickup_item({"id": "crystal_2", "name": "Кристалл 2", "icon": "", "count": 1, "stackable": false, "color": Color.GREEN})
	player.try_pickup_item({"id": "crystal_3", "name": "Кристалл 3", "icon": "", "count": 1, "stackable": false, "color": Color.MAGENTA})
	assert(player.has_item("crystal_1"), "Player must have crystal_1")
	assert(player.has_item("crystal_2"), "Player must have crystal_2")
	assert(player.has_item("crystal_3"), "Player must have crystal_3")
	print("[TEST 7] Player collected all 3 crystals into inventory.")
	
	# Вставляем кристаллы
	ped_1.interact(player)
	assert(ped_1.is_activated, "Pedestal 1 must be activated")
	assert(qm.crystals_inserted == 1, "1 crystal inserted")
	
	ped_2.interact(player)
	assert(ped_2.is_activated, "Pedestal 2 must be activated")
	assert(qm.crystals_inserted == 2, "2 crystals inserted")
	
	ped_3.interact(player)
	assert(ped_3.is_activated, "Pedestal 3 must be activated")
	assert(qm.crystals_inserted == 3, "3 crystals inserted")
	
	# Проверка открытия Ворот 1
	assert(gate_1.state != QuestGate.State.CLOSED, "Gate 1 must be opening or open")
	assert(qm.current_stage == QuestManager.QuestStage.STREET_2_SWITCHES, "Stage must advance to STREET_2_SWITCHES")
	print("[TEST 8] Gate 1 successfully unlocked! Stage advanced to: STREET_2_SWITCHES.")
	
	# --- ПРОВЕРКА УЛИЦЫ 2: ЭЛЕКТРИЧЕСКАЯ ЦЕПЬ ---
	print("[TEST 9] Simulating Street 2 electrical puzzle...")
	var gate_2: QuestGate = world.find_child("QuestGate_2", true, false)
	assert(gate_2 != null, "QuestGate_2 must exist")
	assert(gate_2.state == QuestGate.State.CLOSED, "Gate 2 must be CLOSED")
	
	var sw_1: QuestSwitch = world.find_child("Switch_1", true, false)
	var sw_2: QuestSwitch = world.find_child("Switch_2", true, false)
	var sw_3: QuestSwitch = world.find_child("Switch_3", true, false)
	var sw_4: QuestSwitch = world.find_child("Switch_4", true, false)
	assert(sw_1 and sw_2 and sw_3 and sw_4, "All 4 switches must exist")
	
	# Проверка ошибки при неправильном порядке (нажатие 1 вместо 3)
	sw_1.interact(player)
	assert(qm.switches_input_sequence.is_empty(), "Sequence must be reset on wrong input")
	print("[TEST 10] Wrong sequence correctly triggers error reset.")
	
	# Вводим правильный порядок: 3 -> 1 -> 4 -> 2
	sw_3.interact(player)
	assert(qm.switches_input_sequence.size() == 1, "Switch 3 accepted")
	sw_1.interact(player)
	assert(qm.switches_input_sequence.size() == 2, "Switch 1 accepted")
	sw_4.interact(player)
	assert(qm.switches_input_sequence.size() == 3, "Switch 4 accepted")
	sw_2.interact(player)
	assert(qm.gate_2_opened, "Gate 2 must be marked opened")
	assert(gate_2.state != QuestGate.State.CLOSED, "Gate 2 must be opening or open")
	assert(qm.current_stage == QuestManager.QuestStage.STREET_3_KEY_ESCAPE, "Stage must advance to STREET_3_KEY_ESCAPE")
	print("[TEST 11] Electrical sequence 3->1->4->2 solved! Gate 2 opened.")
	
	# --- ПРОВЕРКА УЛИЦЫ 3: ОТМЫЧКА, ХРАНИЛИЩЕ, ЗОЛОТОЙ КЛЮЧ ---
	print("[TEST 12] Simulating Street 3 escape puzzle...")
	var gate_3: QuestGate = world.find_child("QuestGate_3", true, false)
	assert(gate_3 != null, "QuestGate_3 must exist")
	assert(gate_3.state == QuestGate.State.CLOSED, "Gate 3 must be CLOSED")
	
	var secure_door: QuestDoor = world.find_child("SecureDoor", true, false)
	assert(secure_door != null, "SecureDoor must exist in House 6")
	assert(not secure_door.is_unlocked, "SecureDoor must be locked initially")
	
	# Попытка открыть дверь без отмычки
	secure_door.interact(player)
	assert(not secure_door.is_unlocked, "Door must not open without lockpick")
	
	# Подбираем отмычку
	player.try_pickup_item({"id": "lockpick", "name": "Отмычка", "icon": "", "count": 1, "stackable": false, "color": Color.WHITE})
	assert(player.has_item("lockpick"), "Player has lockpick")
	
	# Взламываем дверь
	secure_door.interact(player)
	assert(secure_door.is_unlocked, "Door must unlock with lockpick")
	assert(not player.has_item("lockpick"), "Lockpick consumed on use")
	assert(qm.secure_room_unlocked, "Secure room unlocked in QuestManager")
	print("[TEST 13] Vault door successfully picked with lockpick.")
	
	# Забираем Золотой Ключ и открываем Ворота 3
	player.try_pickup_item({"id": "gate_key", "name": "Золотой Ключ", "icon": "", "count": 1, "stackable": false, "color": Color.GOLD})
	var key_console: QuestKeyConsole = world.find_child("QuestKeyConsole", true, false)
	assert(key_console != null, "QuestKeyConsole must exist")
	key_console.interact(player)
	assert(key_console.is_unlocked, "Key console unlocked")
	assert(gate_3.state != QuestGate.State.CLOSED, "Gate 3 opened")
	assert(qm.current_stage == QuestManager.QuestStage.STREET_4_FINAL_ARTIFACTS, "Stage must advance to STREET_4_FINAL_ARTIFACTS")
	print("[TEST 14] Golden Key used! Gate 3 opened. Stage: STREET_4_FINAL_ARTIFACTS.")
	
	# --- ПРОВЕРКА УЛИЦЫ 4: 4 РЕЛИКВИИ И ФИНАЛЬНЫЙ АЛТАРЬ ---
	print("[TEST 15] Simulating Street 4 trials...")
	var gate_4: QuestGate = world.find_child("QuestGate_4", true, false)
	assert(gate_4 != null, "Final Gate 4 must exist")
	assert(gate_4.state == QuestGate.State.CLOSED, "Final Gate 4 must be CLOSED initially")
	
	# Испытание 1: Загадка
	var terminal: QuestTerminal = world.find_child("RiddleTerminal", true, false)
	assert(terminal != null, "RiddleTerminal must exist")
	terminal._on_riddle_answered(QuestTerminal.CORRECT_INDEX) # Ответ: Река
	assert(terminal.is_solved, "Terminal riddle solved")
	assert(qm.riddle_solved, "Riddle solved in QuestManager")
	player.try_pickup_item({"id": "artifact_1", "name": "Сфера Воды", "icon": "", "count": 1, "stackable": false, "color": Color.CYAN})
	
	# Испытание 2: Поиск на балконе
	player.try_pickup_item({"id": "artifact_2", "name": "Сфера Солнца", "icon": "", "count": 1, "stackable": false, "color": Color.GOLD})
	
	# Испытание 3: Нажимные плиты
	var puzzle: QuestPressurePuzzle = world.find_child("PressurePuzzle", true, false)
	assert(puzzle != null, "PressurePuzzle must exist")
	puzzle._on_plate_stepped(player, 0)
	puzzle._on_plate_stepped(player, 1)
	puzzle._on_plate_stepped(player, 2)
	assert(puzzle.is_solved, "Pressure plates puzzle solved")
	player.try_pickup_item({"id": "artifact_3", "name": "Сфера Земли", "icon": "", "count": 1, "stackable": false, "color": Color.GREEN})
	
	# Испытание 4: Спринт
	var sprint: QuestSprintTrial = world.find_child("SprintStartBeacon", true, false)
	var finish: QuestFinishBeacon = world.find_child("SprintFinishBeacon", true, false)
	assert(sprint != null and finish != null, "Sprint beacons must exist")
	sprint.interact(player)
	assert(qm.time_trial_active, "Time trial active")
	finish._on_body_entered(player)
	assert(qm.time_trial_completed, "Time trial completed")
	player.try_pickup_item({"id": "artifact_4", "name": "Сфера Огня", "icon": "", "count": 1, "stackable": false, "color": Color.MAGENTA})
	print("[TEST 16] All 4 artifact trials completed! 4 artifacts in inventory.")
	
	# Вставляем 4 артефакта в Великий Алтарь
	for i in range(1, 5):
		var slot: QuestPedestal = world.find_child("Altar_Slot_" + str(i), true, false)
		assert(slot != null, "Altar slot " + str(i) + " must exist")
		slot.interact(player)
		assert(slot.is_activated, "Altar slot " + str(i) + " activated")
		
	assert(qm.artifacts_inserted == 4, "All 4 artifacts inserted into Grand Altar")
	assert(gate_4.state != QuestGate.State.CLOSED, "Final Gate 4 must open")
	assert(qm.current_stage == QuestManager.QuestStage.COMPLETED, "Game completed!")
	print("[TEST 17] Grand Altar fully activated! Final Gate 4 opened! VICTORY!")
	
	print("==================================================")
	print("ALL 17 TESTS PASSED PERFECTLY WITH 100% SUCCESS!")
	print("==================================================")
	quit(0)
