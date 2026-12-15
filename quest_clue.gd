extends Node3D
class_name QuestClue

# Интерактивная табличка / записка с подсказкой к головоломкам

@export var clue_title: String = "ТАБЛИЧКА С ПОДСКАЗКОЙ"
@export_multiline var clue_content: String = "Последовательность: 3 → 1 → 4 → 2"
@export var prompt_action: String = "Прочитать подсказку"

func _ready() -> void:
	add_to_group("interactable")
	_build_model()

func _build_model() -> void:
	# Металлическая или деревянная рамка таблички
	var frame = MeshInstance3D.new()
	var fm = BoxMesh.new()
	fm.size = Vector3(0.8, 0.55, 0.08)
	var mat_frame = StandardMaterial3D.new()
	mat_frame.albedo_color = Color(0.2, 0.16, 0.12)
	mat_frame.roughness = 0.8
	frame.mesh = fm
	frame.material_override = mat_frame
	frame.position.y = 1.4
	add_child(frame)
	
	# Лист бумаги / медная пластина
	var plate = MeshInstance3D.new()
	var pm = BoxMesh.new()
	pm.size = Vector3(0.72, 0.47, 0.04)
	var mat_plate = StandardMaterial3D.new()
	mat_plate.albedo_color = Color(0.9, 0.82, 0.65)
	mat_plate.emission_enabled = true
	mat_plate.emission = Color(0.3, 0.25, 0.15)
	plate.mesh = pm
	plate.material_override = mat_plate
	plate.position = Vector3(0, 1.4, 0.04)
	add_child(plate)
	
	# Небольшой точечный свет для привлечения внимания игрока
	var light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.9, 0.7)
	light.light_energy = 0.5
	light.omni_range = 2.0
	light.position = Vector3(0, 1.4, 0.25)
	add_child(light)

func get_prompt(player: Node) -> String:
	return "[E] " + prompt_action

func interact(player: Node) -> void:
	var qm = QuestManager.instance
	if qm:
		qm.clue_shown.emit(clue_title, clue_content)
