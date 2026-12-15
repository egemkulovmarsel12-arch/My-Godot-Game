extends Node3D
class_name WorldInit

# Инициализатор квестового мира: расстановка квестовых предметов на улицах,
# привязка ворот к пьедесталам, рубильникам и консолям.

@onready var quest_mgr: QuestManager = $QuestManager
@onready var quest_hud: QuestHUD = $QuestHUD

func _ready() -> void:
	print("[WorldInit] Initializing 4-Street Quest Progression World...")
	
	# Привязка ворот к механизмам
	_setup_gate_links()
	
	# Спавн квестовых предметов на земле в 3D
	_spawn_street_1_crystals()
	_spawn_street_3_items()
	_spawn_street_4_balcony_artifact()
	
	# Сброс сохранения если нужно начать заново (или загрузка)
	if quest_mgr:
		quest_mgr.load_game()
		quest_mgr.emit_current_quest()
		
	# Запуск режиссёра хоррора (туман, тишина, сердцебиение, ИИ монстров)
	var hd_script = load("res://horror_director.gd")
	if hd_script and not find_child("HorrorDirector", true, false):
		var hd = hd_script.new()
		hd.name = "HorrorDirector"
		add_child(hd)

func _setup_gate_links() -> void:
	var gate_1 = find_child("QuestGate_1", true, false)
	var gate_2 = find_child("QuestGate_2", true, false)
	var gate_3 = find_child("QuestGate_3", true, false)
	var gate_4 = find_child("QuestGate_4", true, false)
	
	# Привязка пьедесталов Улицы 1 к Воротам 1
	for i in range(1, 4):
		var ped = find_child("Pedestal_Crystal_" + str(i), true, false)
		if ped and gate_1:
			ped.target_gate = gate_1
			
	# Привязка 4 рубильников Улицы 2 к Воротам 2
	for i in range(1, 5):
		var sw = find_child("Switch_" + str(i), true, false)
		if sw and gate_2:
			sw.target_gate = gate_2
			
	# Привязка замка Улицы 3 к Воротам 3
	var key_console = find_child("QuestKeyConsole", true, false)
	if key_console and gate_3:
		key_console.target_gate = gate_3
		
	# Привязка 4 ячеек Алтаря Улицы 4 к Финальным Воротам 4
	for i in range(1, 5):
		var alt = find_child("Altar_Slot_" + str(i), true, false)
		if alt and gate_4:
			alt.target_gate = gate_4

func _spawn_street_1_crystals() -> void:
	# Если ворота 1 уже открыты, предметы на улице спавнить не нужно
	if quest_mgr and quest_mgr.gate_1_opened:
		return
		
	var item_drop_script = load("res://item_drop.gd")
	if not item_drop_script:
		return
		
	var drops_parent = find_child("Quest_Drops", true, false)
	if not drops_parent:
		drops_parent = Node3D.new()
		drops_parent.name = "Quest_Drops"
		add_child(drops_parent)
		
	# Кристалл 1: Внутри дома 2 (первый этаж, гостиная)
	item_drop_script.spawn_drop(drops_parent, Vector3(-76.5, 0.45, -22.0), "crystal_1", 1, 0.0)
	
	# Кристалл 2: На балконе 2-го этажа дома 5 (нужно подняться по внутренней лестнице)
	item_drop_script.spawn_drop(drops_parent, Vector3(-97.0, 3.45, 26.0), "crystal_2", 1, 0.0)
	
	# Кристалл 3: На заднем дворе дома 7 (возле ящиков и дерева)
	item_drop_script.spawn_drop(drops_parent, Vector3(-107.5, 0.45, 54.0), "crystal_3", 1, 0.0)

func _spawn_street_3_items() -> void:
	if quest_mgr and quest_mgr.gate_3_opened:
		return
		
	var item_drop_script = load("res://item_drop.gd")
	if not item_drop_script:
		return
		
	var drops_parent = find_child("Quest_Drops", true, false)
	if not drops_parent:
		drops_parent = Node3D.new()
		drops_parent.name = "Quest_Drops"
		add_child(drops_parent)
		
	# Отмычка: спрятана на складе/во дворе дома 3 на вершине ящика
	if not (quest_mgr and quest_mgr.secure_room_unlocked):
		item_drop_script.spawn_drop(drops_parent, Vector3(17.0, 0.95, 6.0), "lockpick", 1, 0.0)
		
	# Золотой Ключ: лежит внутри защищенного хранилища (комнаты дома 6)
	item_drop_script.spawn_drop(drops_parent, Vector3(43.5, 0.45, 26.0), "gate_key", 1, 0.0)

func _spawn_street_4_balcony_artifact() -> void:
	if quest_mgr and quest_mgr.gate_4_opened:
		return
		
	var item_drop_script = load("res://item_drop.gd")
	if not item_drop_script:
		return
		
	var drops_parent = find_child("Quest_Drops", true, false)
	if not drops_parent:
		drops_parent = Node3D.new()
		drops_parent.name = "Quest_Drops"
		add_child(drops_parent)
		
	# Реликвия 2 (Солнце): на балконе 2-го этажа дома 6 на Улице 4
	item_drop_script.spawn_drop(drops_parent, Vector3(103.5, 3.45, 26.0), "artifact_2", 1, 0.0)
