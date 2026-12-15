extends Node3D
class_name QuestFinishBeacon

# Финишный маяк испытания на время на Улице 4

var is_finished: bool = false
var beacon_light: OmniLight3D
var beacon_mesh: MeshInstance3D

func _ready() -> void:
	_build_beacon()
	
	await get_tree().process_frame
	var qm = QuestManager.instance
	if qm and qm.time_trial_completed:
		is_finished = true
		_set_green()

func _build_beacon() -> void:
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
	
	beacon_mesh = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	var bmat = StandardMaterial3D.new()
	bmat.albedo_color = Color(0.2, 0.8, 1.0)
	bmat.emission_enabled = true
	bmat.emission = Color(0.2, 0.8, 1.0)
	bmat.emission_energy_multiplier = 2.0
	beacon_mesh.mesh = sm
	beacon_mesh.material_override = bmat
	beacon_mesh.position.y = 1.55
	add_child(beacon_mesh)
	
	beacon_light = OmniLight3D.new()
	beacon_light.light_color = Color(0.2, 0.8, 1.0)
	beacon_light.light_energy = 1.5
	beacon_light.omni_range = 4.0
	beacon_light.position = beacon_mesh.position
	add_child(beacon_light)
	
	# Зона детекции финиша
	var area = Area3D.new()
	var col = CollisionShape3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = 2.2
	col.shape = sphere
	col.position.y = 1.0
	area.add_child(col)
	area.body_entered.connect(_on_body_entered)
	add_child(area)

func _on_body_entered(body: Node) -> void:
	if is_finished or not (body.is_in_group("player") or body.name == "Player"):
		return
		
	var qm = QuestManager.instance
	if qm and qm.time_trial_active:
		var reached = qm.finish_time_trial_reached()
		if reached:
			is_finished = true
			_set_green()
			
			# Спавним Реликвию 4
			var drop_script = load("res://item_drop.gd")
			if drop_script and drop_script.has_method("spawn_drop"):
				var spawn_pos = global_position + Vector3(0, 0.6, 1.2)
				drop_script.spawn_drop(get_parent(), spawn_pos, "artifact_4", 1, 0.2)

func _set_green() -> void:
	if beacon_mesh:
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 1.0, 0.3)
		mat.emission_enabled = true
		mat.emission = Color(0.2, 1.0, 0.3)
		mat.emission_energy_multiplier = 2.5
		beacon_mesh.material_override = mat
	if beacon_light:
		beacon_light.light_color = Color(0.2, 1.0, 0.3)
		beacon_light.light_energy = 2.0
