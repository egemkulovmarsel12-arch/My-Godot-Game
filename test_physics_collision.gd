extends SceneTree

# Тест физической непроницаемости закрытых ворот и свободного прохода после открытия

const QuestGate = preload("res://quest_gate.gd")
const QuestPedestal = preload("res://quest_pedestal.gd")

func _init() -> void:
	print("--- TESTING PHYSICAL GATE COLLISION AND PASSAGE ---")
	
	if FileAccess.file_exists("user://quest_save.json"):
		DirAccess.remove_absolute("user://quest_save.json")
		
	var scene_res = load("res://qw.tscn")
	var world = scene_res.instantiate()
	root.add_child(world)
	
	await process_frame
	await process_frame
	
	var player: CharacterBody3D = world.find_child("Player", true, false)
	var gate_1: QuestGate = world.find_child("QuestGate_1", true, false)
	
	# Помещаем игрока перед закрытыми воротами 1 (X = -72.0, Z = 14.0)
	player.global_position = Vector3(-72.0, 0.5, 14.0)
	player.velocity = Vector3.ZERO
	
	print("[PHYSICS TEST 1] Player placed in front of CLOSED Gate 1 at X = -72.0")
	
	# Симулируем 60 физических тиков движения игрока на восток (+X) сквозь ворота со скоростью 8.0 м/с
	for i in range(60):
		player.velocity = Vector3(8.0, 0, 0)
		player.move_and_slide()
		await physics_frame
		
	print("[PHYSICS TEST 2] After moving into closed gate, player position is: ", player.global_position)
	# Ворота на X = -69.0 с толщиной и радиусом игрока 0.45 должны остановить его на X <= -69.4
	assert(player.global_position.x < -69.0, "Player MUST NOT pass through closed gate!")
	print("✓ PASS: Gate 1 physically BLOCKED the player! Impossibility to pass closed gate verified.")
	
	# Теперь открываем Ворота 1
	print("[PHYSICS TEST 3] Opening Gate 1...")
	gate_1.open_instant()
	await process_frame
	
	# Симулируем движение игрока сквозь открытые ворота
	for i in range(60):
		player.velocity = Vector3(8.0, 0, 0)
		player.move_and_slide()
		await physics_frame
		
	print("[PHYSICS TEST 4] After gate opened, player position is: ", player.global_position)
	assert(player.global_position.x > -65.0, "Player must freely pass through opened gate into vacuum corridor!")
	print("✓ PASS: Player walked straight through opened gate into Avenue 2 corridor without any obstruction!")
	
	print("--- ALL PHYSICAL IMPASSABILITY TESTS PASSED WITH 100% SUCCESS! ---")
	quit(0)
