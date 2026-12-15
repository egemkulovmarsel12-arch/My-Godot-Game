extends SceneTree

# Захват скриншотов модалок, подсказки [E], открытых ворот и экрана победы

const OUTPUT_DIR = "/Users/ICT1STUDENT12/.gemini/antigravity/brain/4a791d92-14b8-49d3-b45a-ffe7b492cc33/"

func _init() -> void:
	if FileAccess.file_exists("user://quest_save.json"):
		DirAccess.remove_absolute("user://quest_save.json")
		
	var scene_res = load("res://qw.tscn")
	var world = scene_res.instantiate()
	root.add_child(world)
	
	for i in range(10):
		await process_frame
		
	var player = world.find_child("Player", true, false)
	var qm: QuestManager = QuestManager.instance
	var qhud: QuestHUD = world.find_child("QuestHUD", true, false)
	var vp = root.get_viewport()
	
	# Shot 1: Подсказка взаимодействия [E]
	player.global_position = Vector3(-71.5, 0.2, 12.8)
	player.rotation_degrees = Vector3(0, 180, 0)
	player.try_pickup_item({"id": "crystal_1", "name": "Кристалл Энергии 1", "icon": "", "count": 1, "stackable": false, "color": Color.CYAN})
	for i in range(12):
		await process_frame
	var img1 = vp.get_texture().get_image()
	if img1:
		img1.save_png(OUTPUT_DIR + "showcase_interact_prompt.png")
		print("Saved showcase_interact_prompt.png")
		
	# Shot 2: Открытые ворота 1 после установки кристаллов
	var ped_1: QuestPedestal = world.find_child("Pedestal_Crystal_1", true, false)
	var ped_2: QuestPedestal = world.find_child("Pedestal_Crystal_2", true, false)
	var ped_3: QuestPedestal = world.find_child("Pedestal_Crystal_3", true, false)
	ped_1.activate_instant()
	ped_2.activate_instant()
	ped_3.activate_instant()
	var gate_1: QuestGate = world.find_child("QuestGate_1", true, false)
	gate_1.open_instant()
	player.global_position = Vector3(-74.0, 1.2, 14.0)
	player.rotation_degrees = Vector3(0, -90, 0) # Смотрим на восток сквозь ворота
	for i in range(12):
		await process_frame
	var img2 = vp.get_texture().get_image()
	if img2:
		img2.save_png(OUTPUT_DIR + "showcase_gate_opened.png")
		print("Saved showcase_gate_opened.png")
		
	# Shot 3: Модальное окно терминала загадки
	var term: QuestTerminal = world.find_child("RiddleTerminal", true, false)
	term.interact(player)
	for i in range(10):
		await process_frame
	var img3 = vp.get_texture().get_image()
	if img3:
		img3.save_png(OUTPUT_DIR + "showcase_riddle_modal.png")
		print("Saved showcase_riddle_modal.png")
		
	# Shot 4: Экран Победы (Victory Celebration)
	if qhud and qhud.riddle_modal:
		qhud.riddle_modal.visible = false
	qm.advance_to_stage(QuestManager.QuestStage.COMPLETED)
	qm.victory_achieved.emit()
	for i in range(10):
		await process_frame
	var img4 = vp.get_texture().get_image()
	if img4:
		img4.save_png(OUTPUT_DIR + "showcase_victory_screen.png")
		print("Saved showcase_victory_screen.png")
		
	print("All interaction showcase shots saved!")
	quit(0)
