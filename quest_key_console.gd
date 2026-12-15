extends Node3D
class_name QuestKeyConsole

# Терминал замка ворот Улицы 3 (требует Золотой Ключ)

@export var target_gate: QuestGate = null

var is_unlocked: bool = false
var lock_light: OmniLight3D
var lamp_mesh: MeshInstance3D

func _ready() -> void:
	add_to_group("interactable")
	_build_model()
	
	await get_tree().process_frame
	var qm = QuestManager.instance
	if qm and qm.gate_3_opened:
		is_unlocked = true
		_set_green()

func _build_model() -> void:
	# Стойка терминала
	var pillar = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.22
	cm.height = 1.1
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.22, 0.25)
	mat.metallic = 0.8
	pillar.mesh = cm
	pillar.material_override = mat
	pillar.position.y = 0.55
	add_child(pillar)
	
	# Золотое гнездо для ключа
	lamp_mesh = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.3, 0.2, 0.15)
	var mat_lock = StandardMaterial3D.new()
	mat_lock.albedo_color = Color(1.0, 0.8, 0.1) # Золотая окантовка
	mat_lock.metallic = 0.95
	lamp_mesh.mesh = bm
	lamp_mesh.material_override = mat_lock
	lamp_mesh.position.y = 1.15
	add_child(lamp_mesh)
	
	# Скважина для ключа
	var keyhole = MeshInstance3D.new()
	var km = BoxMesh.new()
	km.size = Vector3(0.04, 0.12, 0.05)
	var mat_kh = StandardMaterial3D.new()
	mat_kh.albedo_color = Color(0.02, 0.02, 0.02)
	keyhole.mesh = km
	keyhole.material_override = mat_kh
	keyhole.position = Vector3(0, 1.15, 0.08)
	add_child(keyhole)
	
	lock_light = OmniLight3D.new()
	lock_light.light_color = Color(1.0, 0.8, 0.1)
	lock_light.light_energy = 0.8
	lock_light.omni_range = 2.5
	lock_light.position.y = 1.25
	add_child(lock_light)

func get_prompt(player: Node) -> String:
	if is_unlocked:
		return "✓ Ворота отперты Золотым Ключом"
	if player and player.has_method("has_item") and player.has_item("gate_key"):
		return "[E] Вставить Золотой Ключ в замок"
	return "Нужен Золотой Ключ (спрятан в Хранилище)"

func interact(player: Node) -> void:
	if is_unlocked:
		return
	if not player or not player.has_method("has_item"):
		return
		
	if player.has_item("gate_key"):
		player.remove_item("gate_key", 1)
		is_unlocked = true
		_set_green()
		
		var qm = QuestManager.instance
		if qm:
			qm.unlock_gate_3()
		if target_gate:
			target_gate.open_gate()
	else:
		ProceduralAudio.play_sound(self, "switch_error")

func _set_green() -> void:
	if lock_light:
		lock_light.light_color = Color(0.2, 1.0, 0.3)
		lock_light.light_energy = 1.5
