extends Node3D
class_name QuestDoor

# Запертая защищенная дверь хранилища на Улице 3 (требует отмычку)

@export var door_name: String = "Запертое Хранилище"
@export var width: float = 1.4
@export var height: float = 2.4
@export var thickness: float = 0.15

var is_unlocked: bool = false
var door_pivot: Node3D
var door_mesh: MeshInstance3D
var collider: CollisionShape3D
var static_body: StaticBody3D

func _ready() -> void:
	add_to_group("interactable")
	_build_door()
	
	# Проверка сохранения
	await get_tree().process_frame
	var qm = QuestManager.instance
	if qm and qm.secure_room_unlocked:
		unlock_instant()

func _build_door() -> void:
	static_body = StaticBody3D.new()
	static_body.name = "DoorCollider"
	add_child(static_body)
	
	collider = CollisionShape3D.new()
	var box_shape = BoxShape3D.new()
	box_shape.size = Vector3(width, height, thickness + 0.1)
	collider.shape = box_shape
	collider.position = Vector3(width * 0.5, height * 0.5, 0)
	static_body.add_child(collider)
	
	# Петли двери у левого края
	door_pivot = Node3D.new()
	door_pivot.position = Vector3(0, 0, 0)
	add_child(door_pivot)
	
	door_mesh = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(width, height, thickness)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.22, 0.18) # Тяжелое дерево со стальной оковкой
	mat.roughness = 0.7
	door_mesh.mesh = bm
	door_mesh.material_override = mat
	door_mesh.position = Vector3(width * 0.5, height * 0.5, 0)
	door_pivot.add_child(door_mesh)
	
	# Замок и ручка
	var handle = MeshInstance3D.new()
	var hm = CylinderMesh.new()
	hm.top_radius = 0.04
	hm.bottom_radius = 0.04
	hm.height = 0.18
	var hmat = StandardMaterial3D.new()
	hmat.albedo_color = Color(0.9, 0.75, 0.2)
	hmat.metallic = 0.9
	handle.mesh = hm
	handle.material_override = hmat
	handle.rotation_degrees.z = 90
	handle.position = Vector3(width - 0.15, 1.05, thickness * 0.5 + 0.05)
	door_pivot.add_child(handle)

func get_prompt(player: Node) -> String:
	if is_unlocked:
		return "✓ Дверь открыта"
	if player and player.has_method("has_item") and player.has_item("lockpick"):
		return "[E] Взломать замок отмычкой"
	return "Заперто на сложный замок (нужна отмычка)"

func interact(player: Node) -> void:
	if is_unlocked:
		return
	if not player or not player.has_method("has_item"):
		return
		
	if player.has_item("lockpick"):
		player.remove_item("lockpick", 1)
		unlock()
	else:
		ProceduralAudio.play_sound(self, "switch_error")

func unlock() -> void:
	if is_unlocked:
		return
	is_unlocked = true
	
	# Звук взлома замка
	ProceduralAudio.play_sound(self, "lockpick")
	
	# Плавное распахивание двери
	var tw = create_tween()
	tw.tween_property(door_pivot, "rotation_degrees:y", -105.0, 1.2)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		
	tw.chain().tween_callback(func():
		collider.set_deferred("disabled", true)
	)
	
	var qm = QuestManager.instance
	if qm:
		qm.unlock_secure_room()

func unlock_instant() -> void:
	is_unlocked = true
	door_pivot.rotation_degrees.y = -105.0
	if collider:
		collider.set_deferred("disabled", true)
