extends SceneTree

# Захват скриншотов всех 4 испытаний и ворот для демонстрации пользователю

const OUTPUT_DIR = "/Users/ICT1STUDENT12/.gemini/antigravity/brain/4a791d92-14b8-49d3-b45a-ffe7b492cc33/"

func _init() -> void:
	print("[SHOWCASE] Initializing screenshot capture...")
	
	if FileAccess.file_exists("user://quest_save.json"):
		DirAccess.remove_absolute("user://quest_save.json")
		
	var scene_res = load("res://qw.tscn")
	var world = scene_res.instantiate()
	root.add_child(world)
	
	await process_frame
	await process_frame
	
	# Настраиваем рендер-камеру
	var cam = Camera3D.new()
	cam.current = true
	cam.fov = 72.0
	world.add_child(cam)
	
	# 1. Скриншот: Улица 1 — Ворота 1 и 3 пьедестала кристаллов
	cam.global_position = Vector3(-76.0, 2.2, 14.0)
	cam.look_at(Vector3(-69.0, 2.0, 14.0), Vector3.UP)
	await _wait_and_capture("showcase_street1_gate.png")
	
	# 2. Скриншот: Кристалл энергии внутри дома 2
	cam.global_position = Vector3(-79.0, 1.8, -20.5)
	cam.look_at(Vector3(-76.5, 0.8, -22.0), Vector3.UP)
	await _wait_and_capture("showcase_street1_crystal.png")
	
	# 3. Скриншот: Улица 2 — Электрические переключатели и памятка на стене
	cam.global_position = Vector3(-14.0, 2.0, 24.0)
	cam.look_at(Vector3(-17.0, 1.4, 24.0), Vector3.UP)
	await _wait_and_capture("showcase_street2_clue.png")
	
	# 4. Скриншот: Улица 3 — Запертая защищенная комната и Ворота 3 с золотой скважиной
	cam.global_position = Vector3(45.0, 2.2, 13.0)
	cam.look_at(Vector3(51.0, 2.0, 14.0), Vector3.UP)
	await _wait_and_capture("showcase_street3_gate.png")
	
	# 5. Скриншот: Улица 4 — Великий Алтарь и Финальные врата
	cam.global_position = Vector3(90.0, 3.2, 54.0)
	cam.look_at(Vector3(90.0, 2.8, 68.0), Vector3.UP)
	await _wait_and_capture("showcase_street4_grand_altar.png")
	
	print("[SHOWCASE] All 5 showcase screenshots captured successfully!")
	quit(0)

func _wait_and_capture(filename: String) -> void:
	for i in range(5):
		await process_frame
	var img = root.get_viewport().get_texture().get_image()
	if img:
		var path = OUTPUT_DIR + filename
		var err = img.save_png(path)
		if err == OK:
			print("Saved: ", path)
		else:
			printerr("Failed to save: ", path)
