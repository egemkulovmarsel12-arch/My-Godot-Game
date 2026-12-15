extends Node3D
class_name QuestPressurePuzzle

# Головоломка с 3 нажимными плитами (Испытание 3 на Улице 4)

var sequence_input: Array = []
const CORRECT_SEQUENCE: Array = [0, 1, 2] # Синяя (0) -> Желтая (1) -> Зеленая (2)
var is_solved: bool = false

var plates: Array = []
var plate_meshes: Array = []
var plate_lights: Array = []
const PLATE_COLORS = [
	Color(0.2, 0.6, 1.0), # Синий
	Color(1.0, 0.85, 0.1), # Желтый
	Color(0.2, 1.0, 0.4)  # Зеленый
]

func _ready() -> void:
	_build_puzzle()
	
	await get_tree().process_frame
	var qm = QuestManager.instance
	if qm and qm.puzzle_plates_solved:
		is_solved = true
		for l in plate_lights:
			l.light_energy = 2.0

func _build_puzzle() -> void:
	# 3 плиты в ряд с интервалом 2.4м
	for i in range(3):
		var plate_node = Node3D.new()
		plate_node.position.x = (i - 1) * 2.4
		add_child(plate_node)
		plates.append(plate_node)
		
		# Каменная окантовка плиты
		var rim = MeshInstance3D.new()
		var rm = BoxMesh.new()
		rm.size = Vector3(1.6, 0.08, 1.6)
		var mat_rim = StandardMaterial3D.new()
		mat_rim.albedo_color = Color(0.25, 0.28, 0.32)
		rim.mesh = rm
		rim.material_override = mat_rim
		rim.position.y = 0.04
		plate_node.add_child(rim)
		
		# Подвижная нажимная платформа
		var pad = MeshInstance3D.new()
		var pm = BoxMesh.new()
		pm.size = Vector3(1.3, 0.08, 1.3)
		var mat_pad = StandardMaterial3D.new()
		var col = PLATE_COLORS[i]
		mat_pad.albedo_color = col
		mat_pad.emission_enabled = true
		mat_pad.emission = col
		mat_pad.emission_energy_multiplier = 0.6
		pad.mesh = pm
		pad.material_override = mat_pad
		pad.position.y = 0.08
		plate_node.add_child(pad)
		plate_meshes.append(pad)
		
		# Подсветка
		var light = OmniLight3D.new()
		light.light_color = col
		light.light_energy = 0.5
		light.omni_range = 2.5
		light.position.y = 0.4
		plate_node.add_child(light)
		plate_lights.append(light)
		
		# Триггер наступания
		var area = Area3D.new()
		var col_shape = CollisionShape3D.new()
		var box = BoxShape3D.new()
		box.size = Vector3(1.3, 0.5, 1.3)
		col_shape.shape = box
		col_shape.position.y = 0.25
		area.add_child(col_shape)
		plate_node.add_child(area)
		
		var plate_idx = i
		area.body_entered.connect(func(body): _on_plate_stepped(body, plate_idx))

func _on_plate_stepped(body: Node, plate_idx: int) -> void:
	if is_solved or not (body.is_in_group("player") or body.name == "Player"):
		return
		
	# Анимация вдавливания плиты
	var pad = plate_meshes[plate_idx]
	var tw = create_tween()
	tw.tween_property(pad, "position:y", 0.02, 0.1)
	tw.tween_interval(0.3)
	tw.tween_property(pad, "position:y", 0.08, 0.15)
	
	var expected = CORRECT_SEQUENCE[sequence_input.size()]
	if plate_idx == expected:
		sequence_input.append(plate_idx)
		ProceduralAudio.play_sound(self, "switch_click")
		plate_lights[plate_idx].light_energy = 2.5
		
		if sequence_input.size() == CORRECT_SEQUENCE.size():
			# Все 3 плиты активированы в верном порядке!
			is_solved = true
			ProceduralAudio.play_sound(self, "puzzle_success")
			
			# Спавн Реликвии 3 по центру
			var drop_script = load("res://item_drop.gd")
			if drop_script and drop_script.has_method("spawn_drop"):
				var spawn_pos = global_position + Vector3(0, 0.6, 1.8)
				drop_script.spawn_drop(get_parent(), spawn_pos, "artifact_3", 1, 0.2)
				
			var qm = QuestManager.instance
			if qm:
				qm.puzzle_plates_solved = true
				qm.save_game()
	else:
		# Ошибка — сброс
		sequence_input.clear()
		ProceduralAudio.play_sound(self, "switch_error")
		for l in plate_lights:
			l.light_energy = 0.5
