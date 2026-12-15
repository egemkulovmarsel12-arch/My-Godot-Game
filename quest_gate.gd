extends Node3D
class_name QuestGate

# Скрипт массивных защитных ворот между улицами с физической коллизией,
# световой индикацией (красный/зеленый), звуком и плавной анимацией открытия.

@export var gate_id: int = 1
@export var width: float = 3.6
@export var height: float = 4.8
@export var thickness: float = 0.5

enum State { CLOSED, OPENING, OPEN }
var state: int = State.CLOSED

var left_door: MeshInstance3D
var right_door: MeshInstance3D
var collider: CollisionShape3D
var static_body: StaticBody3D
var status_light_left: OmniLight3D
var status_light_right: OmniLight3D
var light_mesh_left: MeshInstance3D
var light_mesh_right: MeshInstance3D

var mat_light_red: StandardMaterial3D
var mat_light_green: StandardMaterial3D

func _ready() -> void:
	_create_materials()
	_build_gate_geometry()
	
	# Проверка в QuestManager, не были ли ворота уже открыты в сохранении
	await get_tree().process_frame
	var qm = QuestManager.instance
	if qm:
		if (gate_id == 1 and qm.gate_1_opened) or \
		   (gate_id == 2 and qm.gate_2_opened) or \
		   (gate_id == 3 and qm.gate_3_opened) or \
		   (gate_id == 4 and qm.gate_4_opened):
			open_instant()

func _create_materials() -> void:
	mat_light_red = StandardMaterial3D.new()
	mat_light_red.albedo_color = Color(1.0, 0.15, 0.15)
	mat_light_red.emission_enabled = true
	mat_light_red.emission = Color(1.0, 0.1, 0.1)
	mat_light_red.emission_energy_multiplier = 3.0

	mat_light_green = StandardMaterial3D.new()
	mat_light_green.albedo_color = Color(0.2, 1.0, 0.3)
	mat_light_green.emission_enabled = true
	mat_light_green.emission = Color(0.2, 1.0, 0.3)
	mat_light_green.emission_energy_multiplier = 3.0

func _build_gate_geometry() -> void:
	# Статическое тело для гарантированной непроницаемости
	static_body = StaticBody3D.new()
	static_body.name = "GateCollider"
	add_child(static_body)
	
	collider = CollisionShape3D.new()
	var box_shape = BoxShape3D.new()
	box_shape.size = Vector3(width + 0.2, height, thickness + 0.4)
	collider.shape = box_shape
	collider.position.y = height * 0.5
	static_body.add_child(collider)
	
	# Материал створок ворот (тяжелая бронесталь с заклепками)
	var mat_door = StandardMaterial3D.new()
	mat_door.albedo_color = Color(0.22, 0.24, 0.28)
	mat_door.metallic = 0.85
	mat_door.roughness = 0.35
	
	var door_half_w = width * 0.5
	
	# Левая створка
	left_door = MeshInstance3D.new()
	left_door.name = "LeftDoor"
	var bm_left = BoxMesh.new()
	bm_left.size = Vector3(door_half_w, height, thickness)
	left_door.mesh = bm_left
	left_door.material_override = mat_door
	left_door.position = Vector3(-door_half_w * 0.5, height * 0.5, 0)
	add_child(left_door)
	
	# Правая створка
	right_door = MeshInstance3D.new()
	right_door.name = "RightDoor"
	var bm_right = BoxMesh.new()
	bm_right.size = Vector3(door_half_w, height, thickness)
	right_door.mesh = bm_right
	right_door.material_override = mat_door
	right_door.position = Vector3(door_half_w * 0.5, height * 0.5, 0)
	add_child(right_door)
	
	# Декоративные ребра жесткости
	for i in range(3):
		var rib_y = 1.0 + i * 1.4
		var rib_l = MeshInstance3D.new()
		var rib_m = BoxMesh.new()
		rib_m.size = Vector3(door_half_w - 0.1, 0.14, thickness + 0.08)
		rib_l.mesh = rib_m
		var rmat = StandardMaterial3D.new()
		rmat.albedo_color = Color(0.12, 0.14, 0.17)
		rmat.metallic = 0.9
		rib_l.material_override = rmat
		rib_l.position.y = rib_y - height * 0.5
		left_door.add_child(rib_l)
		
		var rib_r = rib_l.duplicate()
		right_door.add_child(rib_r)

	# Световые индикаторы блокировки (красные)
	_build_status_lights()

func _build_status_lights() -> void:
	var sphere = SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	
	light_mesh_left = MeshInstance3D.new()
	light_mesh_left.mesh = sphere
	light_mesh_left.material_override = mat_light_red
	light_mesh_left.position = Vector3(-width * 0.5 - 0.2, height - 0.4, 0.3)
	add_child(light_mesh_left)
	
	status_light_left = OmniLight3D.new()
	status_light_left.light_color = Color(1.0, 0.2, 0.2)
	status_light_left.light_energy = 1.5
	status_light_left.omni_range = 3.5
	status_light_left.position = light_mesh_left.position
	add_child(status_light_left)
	
	light_mesh_right = MeshInstance3D.new()
	light_mesh_right.mesh = sphere
	light_mesh_right.material_override = mat_light_red
	light_mesh_right.position = Vector3(width * 0.5 + 0.2, height - 0.4, 0.3)
	add_child(light_mesh_right)
	
	status_light_right = OmniLight3D.new()
	status_light_right.light_color = Color(1.0, 0.2, 0.2)
	status_light_right.light_energy = 1.5
	status_light_right.omni_range = 3.5
	status_light_right.position = light_mesh_right.position
	add_child(status_light_right)

func open_gate() -> void:
	if state != State.CLOSED:
		return
	state = State.OPENING
	
	# Смена световых индикаторов на зеленый
	light_mesh_left.material_override = mat_light_green
	light_mesh_right.material_override = mat_light_green
	status_light_left.light_color = Color(0.2, 1.0, 0.3)
	status_light_right.light_color = Color(0.2, 1.0, 0.3)
	
	# Звук тяжелого механизма открытия
	ProceduralAudio.play_sound(self, "gate_open")
	
	# Плавная анимация раздвижения створок
	var door_half_w = width * 0.5
	var tw = create_tween().set_parallel(true)
	tw.tween_property(left_door, "position:x", -door_half_w * 0.5 - door_half_w - 0.4, 2.2)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(right_door, "position:x", door_half_w * 0.5 + door_half_w + 0.4, 2.2)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	
	tw.chain().tween_callback(func():
		state = State.OPEN
		# Отключение физической коллизии для свободного прохода игрока
		collider.set_deferred("disabled", true)
	)

func open_instant() -> void:
	state = State.OPEN
	var door_half_w = width * 0.5
	left_door.position.x = -door_half_w * 0.5 - door_half_w - 0.4
	right_door.position.x = door_half_w * 0.5 + door_half_w + 0.4
	if collider:
		collider.set_deferred("disabled", true)
	if light_mesh_left:
		light_mesh_left.material_override = mat_light_green
		light_mesh_right.material_override = mat_light_green
		status_light_left.light_color = Color(0.2, 1.0, 0.3)
		status_light_right.light_color = Color(0.2, 1.0, 0.3)
