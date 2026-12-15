extends Node3D
class_name QuestSwitch

# Промышленный рубильник / переключатель для электрической головоломки на Улице 2

@export var switch_index: int = 0 # 0..3 (Рубильники 1, 2, 3, 4)
@export var target_gate: QuestGate = null

var is_active: bool = false
var lever_pivot: Node3D
var lamp_mesh: MeshInstance3D
var lamp_light: OmniLight3D

var mat_red: StandardMaterial3D
var mat_green: StandardMaterial3D

func _ready() -> void:
	add_to_group("interactable")
	_create_materials()
	_build_switch_model()
	
	# Подключение к сигналу квеста для обновления при сбросе
	await get_tree().process_frame
	var qm = QuestManager.instance
	if qm:
		qm.quest_updated.connect(_on_quest_updated)
		_check_state(qm)

func _create_materials() -> void:
	mat_red = StandardMaterial3D.new()
	mat_red.albedo_color = Color(1.0, 0.15, 0.15)
	mat_red.emission_enabled = true
	mat_red.emission = Color(1.0, 0.1, 0.1)
	mat_red.emission_energy_multiplier = 2.0
	
	mat_green = StandardMaterial3D.new()
	mat_green.albedo_color = Color(0.2, 1.0, 0.3)
	mat_green.emission_enabled = true
	mat_green.emission = Color(0.2, 1.0, 0.3)
	mat_green.emission_energy_multiplier = 2.5

func _build_switch_model() -> void:
	# Корпус электрощитка
	var box = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.5, 0.7, 0.22)
	var mat_box = StandardMaterial3D.new()
	mat_box.albedo_color = Color(0.25, 0.28, 0.32)
	mat_box.metallic = 0.8
	box.mesh = bm
	box.material_override = mat_box
	box.position.y = 1.2
	add_child(box)
	
	# Табличка с номером
	var num_plate = MeshInstance3D.new()
	var npm = BoxMesh.new()
	npm.size = Vector3(0.3, 0.14, 0.04)
	var mat_plate = StandardMaterial3D.new()
	mat_plate.albedo_color = Color(0.85, 0.85, 0.88)
	num_plate.mesh = npm
	num_plate.material_override = mat_plate
	num_plate.position = Vector3(0, 1.4, 0.12)
	add_child(num_plate)
	
	# Лампочка состояния
	lamp_mesh = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	lamp_mesh.mesh = sm
	lamp_mesh.material_override = mat_red
	lamp_mesh.position = Vector3(0, 1.15, 0.13)
	add_child(lamp_mesh)
	
	lamp_light = OmniLight3D.new()
	lamp_light.light_color = Color(1.0, 0.2, 0.2)
	lamp_light.light_energy = 0.8
	lamp_light.omni_range = 2.2
	lamp_light.position = lamp_mesh.position
	add_child(lamp_light)
	
	# Поворотный рычаг рубильника
	lever_pivot = Node3D.new()
	lever_pivot.position = Vector3(0, 0.98, 0.12)
	add_child(lever_pivot)
	
	var handle = MeshInstance3D.new()
	var hm = CylinderMesh.new()
	hm.top_radius = 0.03
	hm.bottom_radius = 0.03
	hm.height = 0.3
	var mat_h = StandardMaterial3D.new()
	mat_h.albedo_color = Color(0.8, 0.2, 0.1) # Красная рукоятка
	handle.mesh = hm
	handle.material_override = mat_h
	handle.position.y = 0.14
	lever_pivot.add_child(handle)
	
	# Исходное положение рычага: вверх (выключен)
	lever_pivot.rotation_degrees.x = -35

func get_prompt(player: Node) -> String:
	if is_active:
		return "✓ Рубильник #%d включен" % (switch_index + 1)
	return "[E] Переключить рубильник #%d" % (switch_index + 1)

func interact(player: Node) -> void:
	var qm = QuestManager.instance
	if not qm:
		return
	if qm.current_stage != QuestManager.QuestStage.STREET_2_SWITCHES:
		return
	if is_active:
		return
		
	var success = qm.toggle_switch(switch_index)
	if success:
		set_state(true)
		if qm.gate_2_opened and target_gate:
			target_gate.open_gate()

func set_state(active: bool) -> void:
	is_active = active
	var target_rot_x = 35.0 if active else -35.0
	var tw = create_tween()
	tw.tween_property(lever_pivot, "rotation_degrees:x", target_rot_x, 0.18)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		
	if active:
		lamp_mesh.material_override = mat_green
		lamp_light.light_color = Color(0.2, 1.0, 0.3)
	else:
		lamp_mesh.material_override = mat_red
		lamp_light.light_color = Color(1.0, 0.2, 0.2)

func _check_state(qm: QuestManager) -> void:
	if qm.gate_2_opened:
		set_state(true)
	elif switch_index < qm.switches_state.size():
		set_state(qm.switches_state[switch_index])

func _on_quest_updated(data: Dictionary) -> void:
	var qm = QuestManager.instance
	if qm and switch_index < qm.switches_state.size():
		set_state(qm.switches_state[switch_index])
