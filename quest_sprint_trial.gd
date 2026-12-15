extends Node3D
class_name QuestSprintTrial

# Скоростной забег на время (Испытание 4 на Улице 4)

@export var finish_beacon: Node3D = null

var start_beacon_light: OmniLight3D
var finish_beacon_light: OmniLight3D
var is_completed: bool = false

func _ready() -> void:
	add_to_group("interactable")
	_build_start_beacon()
	
	await get_tree().process_frame
	var qm = QuestManager.instance
	if qm:
		qm.time_trial_ended.connect(_on_trial_ended)
		if qm.time_trial_completed:
			is_completed = true
			if start_beacon_light: start_beacon_light.light_color = Color(0.2, 1.0, 0.3)

func _build_start_beacon() -> void:
	# Колонна-маяк старта
	var pillar = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 0.35
	cm.height = 1.4
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.2, 0.25)
	mat.metallic = 0.8
	pillar.mesh = cm
	pillar.material_override = mat
	pillar.position.y = 0.7
	add_child(pillar)
	
	# Светящийся маяк
	var beacon = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	var bmat = StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.4, 0.1)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.4, 0.1)
	bmat.emission_energy_multiplier = 2.0
	beacon.mesh = sm
	beacon.material_override = bmat
	beacon.position.y = 1.55
	add_child(beacon)
	
	start_beacon_light = OmniLight3D.new()
	start_beacon_light.light_color = Color(1.0, 0.4, 0.1)
	start_beacon_light.light_energy = 1.2
	start_beacon_light.omni_range = 3.5
	start_beacon_light.position = beacon.position
	add_child(start_beacon_light)

func get_prompt(player: Node) -> String:
	if is_completed:
		return "✓ Скоростной забег пройден (Реликвия получена)"
	var qm = QuestManager.instance
	if qm and qm.time_trial_active:
		return "Бегите к Финишному Маяку!"
	return "[E] Начать Скоростной Забег (25 сек)"

func interact(player: Node) -> void:
	if is_completed:
		return
	var qm = QuestManager.instance
	if qm and not qm.time_trial_active:
		qm.start_time_trial()

func _on_trial_ended(success: bool) -> void:
	if success:
		is_completed = true
		if start_beacon_light:
			start_beacon_light.light_color = Color(0.2, 1.0, 0.3)
