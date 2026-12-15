extends Node3D
class_name QuestTerminal

# Терминал древней мудрости (Испытание 1 на Улице 4: Загадка)

var is_solved: bool = false
var screen_mesh: MeshInstance3D
var light: OmniLight3D

const RIDDLE_QUESTION = "Что всегда бежит, но никогда не устает? Что имеет русло, но не постель?"
const RIDDLE_OPTIONS = ["Ветер", "Река", "Огонь", "Часы"]
const CORRECT_INDEX = 1 # Река

func _ready() -> void:
	add_to_group("interactable")
	_build_terminal()
	
	await get_tree().process_frame
	var qm = QuestManager.instance
	if qm and qm.riddle_solved:
		is_solved = true
		_set_solved_visuals()

func _build_terminal() -> void:
	# Футуристический монолит/консоль
	var body = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.8, 1.4, 0.5)
	var mat_b = StandardMaterial3D.new()
	mat_b.albedo_color = Color(0.12, 0.14, 0.18)
	mat_b.metallic = 0.9
	body.mesh = bm
	body.material_override = mat_b
	body.position.y = 0.7
	add_child(body)
	
	# Наклонный экран
	screen_mesh = MeshInstance3D.new()
	var sm = BoxMesh.new()
	sm.size = Vector3(0.65, 0.45, 0.05)
	var mat_s = StandardMaterial3D.new()
	mat_s.albedo_color = Color(0.1, 0.4, 0.8)
	mat_s.emission_enabled = true
	mat_s.emission = Color(0.2, 0.5, 1.0)
	mat_s.emission_energy_multiplier = 1.6
	screen_mesh.mesh = sm
	screen_mesh.material_override = mat_s
	screen_mesh.position = Vector3(0, 1.15, 0.22)
	screen_mesh.rotation_degrees.x = -20
	add_child(screen_mesh)
	
	light = OmniLight3D.new()
	light.light_color = Color(0.3, 0.6, 1.0)
	light.light_energy = 1.0
	light.omni_range = 3.0
	light.position = Vector3(0, 1.2, 0.4)
	add_child(light)

func get_prompt(player: Node) -> String:
	if is_solved:
		return "✓ Терминал разгадан (Реликвия получена)"
	return "[E] Активировать Терминал Загадки"

func interact(player: Node) -> void:
	if is_solved:
		return
	var qm = QuestManager.instance
	if qm:
		qm.riddle_requested.emit(RIDDLE_QUESTION, RIDDLE_OPTIONS, CORRECT_INDEX, _on_riddle_answered)

func _on_riddle_answered(selected_idx: int) -> void:
	if selected_idx == CORRECT_INDEX:
		is_solved = true
		_set_solved_visuals()
		ProceduralAudio.play_sound(self, "puzzle_success")
		
		# Спавним Реликвию 1 перед терминалом
		var drop_script = load("res://item_drop.gd")
		if drop_script and drop_script.has_method("spawn_drop"):
			var spawn_pos = global_position + transform.basis.z * 1.2 + Vector3(0, 0.5, 0)
			drop_script.spawn_drop(get_parent(), spawn_pos, "artifact_1", 1, 0.2)
			
		var qm = QuestManager.instance
		if qm:
			qm.riddle_solved = true
			qm.save_game()
	else:
		ProceduralAudio.play_sound(self, "switch_error")

func _set_solved_visuals() -> void:
	if screen_mesh:
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.9, 0.4)
		mat.emission_enabled = true
		mat.emission = Color(0.2, 0.9, 0.4)
		mat.emission_energy_multiplier = 2.0
		screen_mesh.material_override = mat
	if light:
		light.light_color = Color(0.2, 1.0, 0.4)
