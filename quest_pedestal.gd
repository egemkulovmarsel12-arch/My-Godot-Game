extends Node3D
class_name QuestPedestal

# Пьедестал для кристаллов (Улица 1) или реликвий Алтаря (Улица 4)

@export var pedestal_type: String = "crystal" # "crystal" или "artifact"
@export var slot_index: int = 0
@export var required_item_id: String = "crystal_1"
@export var display_name: String = "Энергетический кристалл #1"
@export var glow_color: Color = Color(0.2, 0.9, 1.0)
@export var target_gate: QuestGate = null

var is_activated: bool = false
var socket_gem: Node3D = null
var pedestal_light: OmniLight3D = null

func _ready() -> void:
	add_to_group("interactable")
	_build_pedestal_model()
	
	# Проверка сохранения
	await get_tree().process_frame
	var qm = QuestManager.instance
	if qm:
		if pedestal_type == "crystal":
			if qm.gate_1_opened or qm.crystals_inserted > slot_index:
				activate_instant()
		elif pedestal_type == "artifact":
			if qm.gate_4_opened or (slot_index < qm.artifact_slots.size() and qm.artifact_slots[slot_index]):
				activate_instant()

func _build_pedestal_model() -> void:
	# Колонна-пьедестал
	var pillar = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = 0.32
	cm.bottom_radius = 0.42
	cm.height = 1.0
	var pmat = StandardMaterial3D.new()
	pmat.albedo_color = Color(0.2, 0.22, 0.26)
	pmat.roughness = 0.6
	pillar.mesh = cm
	pillar.material_override = pmat
	pillar.position.y = 0.5
	add_child(pillar)
	
	# Чаша-гнездо наверху
	var bowl = MeshInstance3D.new()
	var bm = CylinderMesh.new()
	bm.top_radius = 0.4
	bm.bottom_radius = 0.3
	bm.height = 0.15
	var bmat = StandardMaterial3D.new()
	bmat.albedo_color = Color(0.35, 0.38, 0.45)
	bmat.metallic = 0.8
	bowl.mesh = bm
	bowl.material_override = bmat
	bowl.position.y = 1.05
	add_child(bowl)
	
	# Светящееся гнездо (пока тусклое)
	pedestal_light = OmniLight3D.new()
	pedestal_light.light_color = glow_color
	pedestal_light.light_energy = 0.2
	pedestal_light.omni_range = 2.0
	pedestal_light.position.y = 1.3
	add_child(pedestal_light)

func get_prompt(player: Node) -> String:
	if is_activated:
		return "✓ " + display_name + " установлен"
	if player and player.has_method("has_item") and player.has_item(required_item_id):
		return "[E] Вставить: " + display_name
	return "Нужен предмет: " + display_name

func interact(player: Node) -> void:
	if is_activated:
		return
	if not player or not player.has_method("has_item"):
		return
		
	if player.has_item(required_item_id):
		player.remove_item(required_item_id, 1)
		activate()

func activate() -> void:
	if is_activated:
		return
	is_activated = true
	_spawn_floating_gem()
	
	# Вспышка света и звук активации
	pedestal_light.light_energy = 1.8
	pedestal_light.omni_range = 4.5
	ProceduralAudio.play_sound(self, "puzzle_success")
	
	var qm = QuestManager.instance
	if qm:
		if pedestal_type == "crystal":
			qm.register_crystal_inserted(slot_index)
			if qm.crystals_inserted >= 3 and target_gate:
				target_gate.open_gate()
		elif pedestal_type == "artifact":
			qm.insert_artifact(slot_index)
			if qm.artifacts_inserted >= 4 and target_gate:
				target_gate.open_gate()

func activate_instant() -> void:
	is_activated = true
	_spawn_floating_gem()
	pedestal_light.light_energy = 1.5
	pedestal_light.omni_range = 4.0

func _spawn_floating_gem() -> void:
	if socket_gem:
		return
	socket_gem = Node3D.new()
	socket_gem.position.y = 1.35
	add_child(socket_gem)
	
	# Модель кристалла или сферы
	var gem_mesh = MeshInstance3D.new()
	var sm = SphereMesh.new() if pedestal_type == "artifact" else CylinderMesh.new()
	if pedestal_type == "crystal":
		sm.top_radius = 0.0
		sm.bottom_radius = 0.18
		sm.height = 0.38
		sm.radial_segments = 6
	else:
		sm.radius = 0.18
		sm.height = 0.36
	
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.9)
	mat.emission_enabled = true
	mat.emission = glow_color
	mat.emission_energy_multiplier = 2.5
	gem_mesh.mesh = sm
	gem_mesh.material_override = mat
	socket_gem.add_child(gem_mesh)
	
	# Плавная анимация вращения кристалла
	var tw = create_tween().set_loops()
	tw.tween_property(socket_gem, "rotation:y", TAU, 3.0).as_relative()
