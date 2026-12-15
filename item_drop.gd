extends Area3D
class_name ItemDrop

@export var item_id: String = "sword"
@export var item_name: String = "Алмазный меч"
@export var item_icon: String = "🗡️"
@export var count: int = 1
@export var is_stackable: bool = false
@export var item_color: Color = Color(0.3, 0.9, 0.9)

var pickup_cooldown: float = 0.0
var base_y: float = 0.35
var anim_time: float = 0.0
var is_being_picked_up: bool = false

var model_node: Node3D
var shadow_mesh: MeshInstance3D

# Словарь с базовыми данными всех предметов
const ITEM_DEFINITIONS = {
	"sword": {
		"name": "Алмазный меч",
		"icon": "🗡️",
		"stackable": false,
		"color": Color(0.25, 0.92, 0.95)
	},
	"block": {
		"name": "Строительный блок",
		"icon": "🧱",
		"stackable": true,
		"color": Color(0.82, 0.48, 0.28)
	},
	"apple": {
		"name": "Золотое яблоко",
		"icon": "🍎",
		"stackable": true,
		"color": Color(1.0, 0.84, 0.15)
	},
	"bow": {
		"name": "Охотничий лук",
		"icon": "🏹",
		"stackable": false,
		"color": Color(0.55, 0.35, 0.18)
	},
	"pickaxe": {
		"name": "Алмазная кирка",
		"icon": "⛏️",
		"stackable": false,
		"color": Color(0.25, 0.92, 0.95)
	},
	"food": {
		"name": "Жареный стейк",
		"icon": "🥩",
		"stackable": true,
		"color": Color(0.72, 0.32, 0.22)
	},
	"compass": {
		"name": "Тактический компас",
		"icon": "🧭",
		"stackable": false,
		"color": Color(0.85, 0.85, 0.9)
	},
	"crystal_1": {
		"name": "Энергокристалл (Альфа)",
		"icon": "💎",
		"stackable": false,
		"color": Color(0.2, 0.9, 1.0)
	},
	"crystal_2": {
		"name": "Энергокристалл (Бета)",
		"icon": "💎",
		"stackable": false,
		"color": Color(0.2, 1.0, 0.45)
	},
	"crystal_3": {
		"name": "Энергокристалл (Гамма)",
		"icon": "💎",
		"stackable": false,
		"color": Color(0.95, 0.35, 1.0)
	},
	"lockpick": {
		"name": "Отмычка",
		"icon": "🗝️",
		"stackable": false,
		"color": Color(0.85, 0.75, 0.2)
	},
	"gate_key": {
		"name": "Золотой ключ от ворот",
		"icon": "🔑",
		"stackable": false,
		"color": Color(1.0, 0.85, 0.1)
	},
	"artifact_1": {
		"name": "Часть артефакта I",
		"icon": "🔮",
		"stackable": false,
		"color": Color(0.25, 0.85, 1.0)
	},
	"artifact_2": {
		"name": "Часть артефакта II",
		"icon": "🔮",
		"stackable": false,
		"color": Color(1.0, 0.8, 0.2)
	},
	"artifact_3": {
		"name": "Часть артефакта III",
		"icon": "🔮",
		"stackable": false,
		"color": Color(0.2, 1.0, 0.5)
	},
	"artifact_4": {
		"name": "Часть артефакта IV",
		"icon": "🔮",
		"stackable": false,
		"color": Color(1.0, 0.3, 0.8)
	}
}

func _ready() -> void:
	collision_layer = 4 # Item drop layer
	collision_mask = 1  # Player layer
	
	# Применяем данные предмета из реестра, если задан id
	if ITEM_DEFINITIONS.has(item_id):
		var def = ITEM_DEFINITIONS[item_id]
		item_name = def["name"]
		item_icon = def["icon"]
		is_stackable = def["stackable"]
		item_color = def["color"]

	base_y = position.y
	_build_visuals()
	_build_collision()

func _build_collision() -> void:
	var col = CollisionShape3D.new()
	var sphere = SphereShape3D.new()
	sphere.radius = 0.8
	col.shape = sphere
	add_child(col)

func _build_visuals() -> void:
	model_node = Node3D.new()
	add_child(model_node)
	
	# Тень на земле под предметом
	shadow_mesh = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.28
	cyl.height = 0.01
	var shadow_mat = StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.05, 0.05, 0.05, 0.45)
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.roughness = 1.0
	shadow_mesh.mesh = cyl
	shadow_mesh.material_override = shadow_mat
	shadow_mesh.position.y = -base_y + 0.03
	add_child(shadow_mesh)

	# 3D Моделька предмета (стилизованная, парящая и вращающаяся)
	match item_id:
		"sword":
			_create_sword_model()
		"block":
			_create_block_model()
		"apple":
			_create_apple_model()
		"bow":
			_create_bow_model()
		"pickaxe":
			_create_pickaxe_model()
		"food":
			_create_food_model()
		"compass":
			_create_compass_model()
		"crystal_1":
			_create_crystal_model(Color(0.2, 0.9, 1.0))
		"crystal_2":
			_create_crystal_model(Color(0.2, 1.0, 0.45))
		"crystal_3":
			_create_crystal_model(Color(0.95, 0.35, 1.0))
		"lockpick":
			_create_lockpick_model()
		"gate_key":
			_create_key_model()
		"artifact_1":
			_create_artifact_model(Color(0.25, 0.85, 1.0))
		"artifact_2":
			_create_artifact_model(Color(1.0, 0.8, 0.2))
		"artifact_3":
			_create_artifact_model(Color(0.2, 1.0, 0.5))
		"artifact_4":
			_create_artifact_model(Color(1.0, 0.3, 0.8))
		_:
			_create_generic_model()

func _create_sword_model() -> void:
	var root = Node3D.new()
	root.scale = Vector3(0.65, 0.65, 0.65)
	root.rotation_degrees = Vector3(25, 0, 30)
	model_node.add_child(root)
	
	# Лезвие (Алмаз)
	var blade = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.09, 0.65, 0.02)
	var mat_b = StandardMaterial3D.new()
	mat_b.albedo_color = Color(0.25, 0.92, 0.95)
	mat_b.roughness = 0.2
	mat_b.emission_enabled = true
	mat_b.emission = Color(0.1, 0.45, 0.55)
	mat_b.emission_energy_multiplier = 0.8
	blade.mesh = bm
	blade.material_override = mat_b
	blade.position.y = 0.32
	root.add_child(blade)
	
	# Гарда (Золото)
	var guard = MeshInstance3D.new()
	var gm = BoxMesh.new()
	gm.size = Vector3(0.22, 0.04, 0.05)
	var mat_g = StandardMaterial3D.new()
	mat_g.albedo_color = Color(0.96, 0.78, 0.16)
	mat_g.metallic = 0.7
	guard.mesh = gm
	guard.material_override = mat_g
	guard.position.y = 0.01
	root.add_child(guard)
	
	# Рукоять (Дерево)
	var handle = MeshInstance3D.new()
	var hm = CylinderMesh.new()
	hm.top_radius = 0.025
	hm.bottom_radius = 0.025
	hm.height = 0.16
	var mat_h = StandardMaterial3D.new()
	mat_h.albedo_color = Color(0.42, 0.26, 0.14)
	handle.mesh = hm
	handle.material_override = mat_h
	handle.position.y = -0.09
	root.add_child(handle)

func _create_block_model() -> void:
	var box = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.32, 0.32, 0.32)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.48, 0.28)
	mat.roughness = 0.7
	box.mesh = bm
	box.material_override = mat
	model_node.add_child(box)

func _create_apple_model() -> void:
	var apple = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.34
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.84, 0.15)
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = Color(0.8, 0.6, 0.1)
	mat.emission_energy_multiplier = 0.6
	apple.mesh = sm
	apple.material_override = mat
	model_node.add_child(apple)

func _create_bow_model() -> void:
	var bow = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.05, 0.65, 0.14)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.35, 0.18)
	bow.mesh = bm
	bow.material_override = mat
	model_node.add_child(bow)

func _create_pickaxe_model() -> void:
	var root = Node3D.new()
	root.scale = Vector3(0.65, 0.65, 0.65)
	root.rotation_degrees = Vector3(25, 0, 30)
	model_node.add_child(root)

	var handle = MeshInstance3D.new()
	var hm = CylinderMesh.new()
	hm.top_radius = 0.025
	hm.bottom_radius = 0.025
	hm.height = 0.45
	var mat_h = StandardMaterial3D.new()
	mat_h.albedo_color = Color(0.42, 0.26, 0.14)
	handle.mesh = hm
	handle.material_override = mat_h
	handle.position.y = 0.1
	root.add_child(handle)

	var head = MeshInstance3D.new()
	var head_m = BoxMesh.new()
	head_m.size = Vector3(0.38, 0.08, 0.06)
	var mat_head = StandardMaterial3D.new()
	mat_head.albedo_color = Color(0.25, 0.92, 0.95)
	mat_head.emission_enabled = true
	mat_head.emission = Color(0.1, 0.45, 0.55)
	head.mesh = head_m
	head.material_override = mat_head
	head.position.y = 0.32
	root.add_child(head)

func _create_food_model() -> void:
	var food = MeshInstance3D.new()
	var fm = BoxMesh.new()
	fm.size = Vector3(0.26, 0.10, 0.34)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.32, 0.22)
	mat.roughness = 0.5
	food.mesh = fm
	food.material_override = mat
	model_node.add_child(food)

func _create_compass_model() -> void:
	var comp = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.16
	cm.height = 0.05
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.2, 0.24)
	mat.metallic = 0.8
	comp.mesh = cm
	comp.material_override = mat
	model_node.add_child(comp)

func _create_crystal_model(col: Color) -> void:
	var root = Node3D.new()
	model_node.add_child(root)
	
	# Верхний конус кристалла
	var top_cone = MeshInstance3D.new()
	var cm1 = CylinderMesh.new()
	cm1.top_radius = 0.0
	cm1.bottom_radius = 0.16
	cm1.height = 0.28
	cm1.radial_segments = 6
	top_cone.mesh = cm1
	top_cone.position.y = 0.14
	
	# Нижний конус кристалла
	var bot_cone = MeshInstance3D.new()
	var cm2 = CylinderMesh.new()
	cm2.top_radius = 0.16
	cm2.bottom_radius = 0.0
	cm2.height = 0.28
	cm2.radial_segments = 6
	bot_cone.mesh = cm2
	bot_cone.position.y = -0.14
	
	# Материал светящегося кристалла
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.88)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.1
	mat.metallic = 0.3
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	
	top_cone.material_override = mat
	bot_cone.material_override = mat
	root.add_child(top_cone)
	root.add_child(bot_cone)
	
	# Мягкое свечение
	var light = OmniLight3D.new()
	light.light_color = col
	light.light_energy = 0.8
	light.omni_range = 2.5
	root.add_child(light)

func _create_lockpick_model() -> void:
	var root = Node3D.new()
	root.scale = Vector3(0.7, 0.7, 0.7)
	root.rotation_degrees = Vector3(0, 0, 45)
	model_node.add_child(root)
	
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.85, 0.9)
	mat.metallic = 0.95
	mat.roughness = 0.25
	
	# Рукоять
	var handle = MeshInstance3D.new()
	var hm = BoxMesh.new()
	hm.size = Vector3(0.06, 0.22, 0.02)
	handle.mesh = hm
	handle.material_override = mat
	handle.position.y = -0.1
	root.add_child(handle)
	
	# Стержень отмычки
	var rod = MeshInstance3D.new()
	var rm = BoxMesh.new()
	rm.size = Vector3(0.02, 0.25, 0.02)
	rod.mesh = rm
	rod.material_override = mat
	rod.position.y = 0.12
	root.add_child(rod)
	
	# Изогнутый кончик
	var tip = MeshInstance3D.new()
	var tm = BoxMesh.new()
	tm.size = Vector3(0.06, 0.02, 0.02)
	tip.mesh = tm
	tip.material_override = mat
	tip.position = Vector3(0.03, 0.24, 0.0)
	root.add_child(tip)

func _create_key_model() -> void:
	var root = Node3D.new()
	root.scale = Vector3(0.75, 0.75, 0.75)
	root.rotation_degrees = Vector3(0, 0, 45)
	model_node.add_child(root)
	
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.84, 0.12)
	mat.metallic = 0.95
	mat.roughness = 0.2
	mat.emission_enabled = true
	mat.emission = Color(0.4, 0.3, 0.05)
	mat.emission_energy_multiplier = 0.6
	
	# Кольцо ключа
	var ring = MeshInstance3D.new()
	var tm = TorusMesh.new()
	tm.inner_radius = 0.06
	tm.outer_radius = 0.12
	ring.mesh = tm
	ring.material_override = mat
	ring.rotation_degrees.x = 90
	ring.position.y = 0.18
	root.add_child(ring)
	
	# Стержень ключа
	var shaft = MeshInstance3D.new()
	var sm = CylinderMesh.new()
	sm.top_radius = 0.025
	sm.bottom_radius = 0.025
	sm.height = 0.32
	shaft.mesh = sm
	shaft.material_override = mat
	shaft.position.y = -0.04
	root.add_child(shaft)
	
	# Зубцы
	var bit1 = MeshInstance3D.new()
	var bm1 = BoxMesh.new()
	bm1.size = Vector3(0.07, 0.04, 0.02)
	bit1.mesh = bm1
	bit1.material_override = mat
	bit1.position = Vector3(0.04, -0.14, 0.0)
	root.add_child(bit1)
	
	var bit2 = MeshInstance3D.new()
	var bm2 = BoxMesh.new()
	bm2.size = Vector3(0.05, 0.03, 0.02)
	bit2.mesh = bm2
	bit2.material_override = mat
	bit2.position = Vector3(0.03, -0.07, 0.0)
	root.add_child(bit2)

func _create_artifact_model(col: Color) -> void:
	var root = Node3D.new()
	model_node.add_child(root)
	
	# Центральная сфера-реликвия
	var orb = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.26
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.9)
	mat.roughness = 0.15
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.2
	orb.mesh = sm
	orb.material_override = mat
	root.add_child(orb)
	
	# Орбитальное кольцо с рунами
	var ring = MeshInstance3D.new()
	var tm = TorusMesh.new()
	tm.inner_radius = 0.18
	tm.outer_radius = 0.24
	var mat_ring = StandardMaterial3D.new()
	mat_ring.albedo_color = Color(0.2, 0.2, 0.28)
	mat_ring.metallic = 0.8
	ring.mesh = tm
	ring.material_override = mat_ring
	ring.rotation_degrees = Vector3(30, 20, 0)
	root.add_child(ring)
	
	var light = OmniLight3D.new()
	light.light_color = col
	light.light_energy = 0.9
	light.omni_range = 3.0
	root.add_child(light)

func _create_generic_model() -> void:
	var box = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.25, 0.25, 0.25)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = item_color
	box.mesh = bm
	box.material_override = mat
	model_node.add_child(box)

func _physics_process(delta: float) -> void:
	if is_being_picked_up:
		return

	# Кулдаун подбора (например, сразу после того как выбросил на Q)
	if pickup_cooldown > 0.0:
		pickup_cooldown -= delta

	# Вращение и плавное парение над землей в стиле Minecraft
	anim_time += delta
	if model_node:
		model_node.rotation.y += delta * 2.2
		model_node.position.y = sin(anim_time * 3.5) * 0.08

	# Поиск игрока поблизости (магнитный подбор как в Minecraft)
	var player = _find_nearby_player()
	if player and pickup_cooldown <= 0.0:
		var dist = global_position.distance_to(player.global_position + Vector3(0, 0.8, 0))
		if dist < 2.4:
			# Магнитное притяжение к игроку
			var target_pos = player.global_position + Vector3(0, 0.8, 0)
			global_position = global_position.lerp(target_pos, delta * 14.0)
			if dist < 0.65:
				_pickup(player)

func _find_nearby_player() -> Node3D:
	var tree = get_tree()
	if not tree:
		return null
	var players = tree.get_nodes_in_group("player")
	if players.size() > 0:
		return players[0]
	# Поиск по имени
	var root = tree.current_scene if tree.current_scene else tree.root
	return root.find_child("Player", true, false)

func _pickup(player: Node3D) -> void:
	if is_being_picked_up:
		return
	is_being_picked_up = true
	
	var item_dict = {
		"id": item_id,
		"name": item_name,
		"icon": item_icon,
		"count": count,
		"stackable": is_stackable,
		"color": item_color
	}
	
	if player.has_method("try_pickup_item"):
		var accepted = player.try_pickup_item(item_dict)
		if accepted:
			ProceduralAudio.play_sound(player, "pickup")
			if QuestManager.instance and QuestManager.instance.has_method("on_item_picked_up"):
				QuestManager.instance.on_item_picked_up(item_id)
			# Анимация исчезновения и подбора (вспышка и удаление)
			var tw = create_tween()
			tw.tween_property(self, "scale", Vector3.ZERO, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(queue_free)
		else:
			# Инвентарь полон, возвращаем возможность подбора
			is_being_picked_up = false
			pickup_cooldown = 0.5
	else:
		is_being_picked_up = false

# Статический метод для спавна предмета на земле
static func spawn_drop(parent: Node, pos: Vector3, p_item_id: String, p_count: int = 1, p_cooldown: float = 0.0) -> ItemDrop:
	var drop = ItemDrop.new()
	drop.item_id = p_item_id
	drop.count = p_count
	drop.pickup_cooldown = p_cooldown
	drop.position = pos
	parent.add_child(drop)
	return drop
