extends RefCounted

# Умная графовая навигация и локальный обход препятствий для монстров:
# - Граф реальных проходов всей улицы (дорога, тротуары, переулки, задние проходы, калитки и дома)
# - Поиск кратчайшего пути (A*/Дейкстра) в обход заборов и стен домов
# - Широкие лучи по радиусу капсулы (чтобы края тела не цеплялись за косяки, столбы и углы)
# - Скольжение вдоль стен и подъём на бордюры/фундаменты (как у игрока)

const MAX_STEP_HEIGHT: float = 0.38
const CAPSULE_HALF_WIDTH: float = 0.30

static func build_street_graph(street_x: float) -> Dictionary:
	var nodes: Array[Vector3] = []
	var adj: Array = []
	var idx_map: Dictionary = {}
	
	var z_lanes = [-35.0, -22.0, -10.0, 2.0, 14.0, 26.0, 38.0, 50.0, 60.5]
	
	# Вспомогательная лямбда добавления узла
	var add_node = func(key: String, pos: Vector3) -> int:
		if idx_map.has(key):
			return idx_map[key]
		var id = nodes.size()
		nodes.append(pos)
		adj.append([])
		idx_map[key] = id
		return id
		
	var connect_keys = func(k1: String, k2: String) -> void:
		if not idx_map.has(k1) or not idx_map.has(k2):
			return
		var a = idx_map[k1]
		var b = idx_map[k2]
		if not adj[a].has(b):
			adj[a].append(b)
		if not adj[b].has(a):
			adj[b].append(a)
			
	# 1. Дорога (dx=0), левый/правый тротуары (dx=±5.0) и внешние проходы за домами (dx=±23.0)
	for zi in range(z_lanes.size()):
		var z = z_lanes[zi]
		add_node.call("R_%d" % zi, Vector3(street_x, 0.2, z))
		add_node.call("SL_%d" % zi, Vector3(street_x - 5.0, 0.2, z))
		add_node.call("SR_%d" % zi, Vector3(street_x + 5.0, 0.2, z))
		add_node.call("BL_%d" % zi, Vector3(street_x - 23.0, 0.2, z))
		add_node.call("BR_%d" % zi, Vector3(street_x + 23.0, 0.2, z))
		
		# Поперёк улицы (тротуар <-> дорога <-> тротуар)
		connect_keys.call("SL_%d" % zi, "R_%d" % zi)
		connect_keys.call("R_%d" % zi, "SR_%d" % zi)
		
		# Вдоль улицы по Z
		if zi > 0:
			connect_keys.call("R_%d" % (zi - 1), "R_%d" % zi)
			connect_keys.call("SL_%d" % (zi - 1), "SL_%d" % zi)
			connect_keys.call("SR_%d" % (zi - 1), "SR_%d" % zi)
			connect_keys.call("BL_%d" % (zi - 1), "BL_%d" % zi)
			connect_keys.call("BR_%d" % (zi - 1), "BR_%d" % zi)
			
	# 2. Сквозные переулки между огороженными участками домов (z = -35, -10, 14, 38, 60.5)
	for zi in [0, 2, 4, 6, 8]:
		var z = z_lanes[zi]
		add_node.call("AL1_%d" % zi, Vector3(street_x - 10.5, 0.2, z))
		add_node.call("AL2_%d" % zi, Vector3(street_x - 16.5, 0.2, z))
		connect_keys.call("SL_%d" % zi, "AL1_%d" % zi)
		connect_keys.call("AL1_%d" % zi, "AL2_%d" % zi)
		connect_keys.call("AL2_%d" % zi, "BL_%d" % zi)
		
		add_node.call("AR1_%d" % zi, Vector3(street_x + 10.5, 0.2, z))
		add_node.call("AR2_%d" % zi, Vector3(street_x + 16.5, 0.2, z))
		connect_keys.call("SR_%d" % zi, "AR1_%d" % zi)
		connect_keys.call("AR1_%d" % zi, "AR2_%d" % zi)
		connect_keys.call("AR2_%d" % zi, "BR_%d" % zi)
		
	# 3. Передние дворы (через калитки) и 1-е этажи домов (z = -22, 2, 26, 50)
	for zi in [1, 3, 5, 7]:
		var z = z_lanes[zi]
		add_node.call("YL_%d" % zi, Vector3(street_x - 8.0, 0.2, z))
		connect_keys.call("SL_%d" % zi, "YL_%d" % zi)
		add_node.call("HL_%d" % zi, Vector3(street_x - 12.2, 0.2, z))
		connect_keys.call("YL_%d" % zi, "HL_%d" % zi)
		
		add_node.call("YR_%d" % zi, Vector3(street_x + 8.0, 0.2, z))
		connect_keys.call("SR_%d" % zi, "YR_%d" % zi)
		# На Улице 3 (X=30) комната дома по (43.5, 26) закрыта на SecureDoor до взлома
		if not (absf(street_x - 30.0) < 1.0 and zi == 5):
			add_node.call("HR_%d" % zi, Vector3(street_x + 12.2, 0.2, z))
			connect_keys.call("YR_%d" % zi, "HR_%d" % zi)
			
	return {"nodes": nodes, "adj": adj}

static func pick_random_destination(from_pos: Vector3, graph: Dictionary, current_target: Vector3) -> Vector3:
	var nodes: Array = graph.get("nodes", [])
	if nodes.is_empty():
		return current_target
	var candidates: Array[Vector3] = []
	for pt in nodes:
		var d = Vector2(pt.x - from_pos.x, pt.z - from_pos.z).length()
		if d >= 10.0 and Vector2(pt.x - current_target.x, pt.z - current_target.z).length() >= 4.0:
			candidates.append(pt)
	if candidates.is_empty():
		return nodes[randi() % nodes.size()]
	return candidates[randi() % candidates.size()]

static func pick_retreat_destination(player_pos: Vector3, graph: Dictionary) -> Vector3:
	var nodes: Array = graph.get("nodes", [])
	if nodes.is_empty():
		return player_pos
	var want_south = player_pos.z < 12.0
	var candidates: Array[Vector3] = []
	for pt in nodes:
		if (want_south and pt.z >= 30.0) or (not want_south and pt.z <= -2.0):
			candidates.append(pt)
	if candidates.is_empty():
		return nodes[randi() % nodes.size()]
	return candidates[randi() % candidates.size()]

static func find_path(graph: Dictionary, from_pos: Vector3, to_pos: Vector3, space: PhysicsDirectSpaceState3D, exclude_rids: Array) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if Vector2(to_pos.x - from_pos.x, to_pos.z - from_pos.z).length() < 1.0:
		result.append(to_pos)
		return result
		
	if space and _is_corridor_clear(space, from_pos, to_pos, exclude_rids):
		result.append(to_pos)
		return result
		
	var nodes: Array = graph.get("nodes", [])
	var adj: Array = graph.get("adj", [])
	if nodes.is_empty():
		result.append(to_pos)
		return result
		
	var start_idx = _find_nearest_node(nodes, from_pos, space, exclude_rids)
	var goal_idx = _find_nearest_node(nodes, to_pos, space, exclude_rids)
	if start_idx == -1 or goal_idx == -1:
		result.append(to_pos)
		return result
		
	if start_idx == goal_idx:
		result.append(nodes[start_idx])
		result.append(to_pos)
		return result
		
	# A* по графу улицы
	var n = nodes.size()
	var g_score: PackedFloat32Array = PackedFloat32Array()
	g_score.resize(n)
	var parent: PackedInt32Array = PackedInt32Array()
	parent.resize(n)
	var closed: PackedByteArray = PackedByteArray()
	closed.resize(n)
	for i in range(n):
		g_score[i] = 1e9
		parent[i] = -1
		closed[i] = 0
		
	g_score[start_idx] = 0.0
	var open: Array[int] = [start_idx]
	var goal_pos: Vector3 = nodes[goal_idx]
	
	while not open.is_empty():
		var best_i = 0
		var best_u = open[0]
		var best_f = g_score[best_u] + nodes[best_u].distance_to(goal_pos)
		for oi in range(1, open.size()):
			var u = open[oi]
			var f = g_score[u] + nodes[u].distance_to(goal_pos)
			if f < best_f:
				best_f = f
				best_u = u
				best_i = oi
		open.remove_at(best_i)
		
		if best_u == goal_idx:
			break
		if closed[best_u] == 1:
			continue
		closed[best_u] = 1
		
		for v in adj[best_u]:
			if closed[v] == 1:
				continue
			var tent_g = g_score[best_u] + nodes[best_u].distance_to(nodes[v])
			if tent_g < g_score[v]:
				g_score[v] = tent_g
				parent[v] = best_u
				if not open.has(v):
					open.append(v)
					
	if parent[goal_idx] == -1:
		result.append(nodes[start_idx])
		result.append(to_pos)
		return result
		
	var rev: Array[Vector3] = []
	var cur = goal_idx
	while cur != -1:
		rev.append(nodes[cur])
		cur = parent[cur]
	rev.reverse()
	
	# Пропускаем стартовый узел, если он уже почти под ногами монстра или следующий виден напрямую
	if rev.size() >= 2:
		if Vector2(rev[0].x - from_pos.x, rev[0].z - from_pos.z).length() < 1.8:
			rev.remove_at(0)
		elif space and _is_corridor_clear(space, from_pos, rev[1], exclude_rids):
			rev.remove_at(0)
			
	for pt in rev:
		result.append(pt)
	if Vector2(result[result.size() - 1].x - to_pos.x, result[result.size() - 1].z - to_pos.z).length() > 0.8:
		result.append(to_pos)
	return result

static func _find_nearest_node(nodes: Array, pos: Vector3, space: PhysicsDirectSpaceState3D, exclude_rids: Array) -> int:
	var best_clear_idx = -1
	var best_clear_dist = 1e9
	var best_any_idx = -1
	var best_any_dist = 1e9
	for i in range(nodes.size()):
		var pt: Vector3 = nodes[i]
		var d = Vector2(pt.x - pos.x, pt.z - pos.z).length()
		if d < best_any_dist:
			best_any_dist = d
			best_any_idx = i
		if space and d < best_clear_dist and d < 28.0 and _is_corridor_clear(space, pos, pt, exclude_rids):
			best_clear_dist = d
			best_clear_idx = i
	return best_clear_idx if best_clear_idx != -1 else best_any_idx

static func _is_corridor_clear(space: PhysicsDirectSpaceState3D, from_pos: Vector3, to_pos: Vector3, exclude_rids: Array) -> bool:
	var delta = Vector3(to_pos.x - from_pos.x, 0.0, to_pos.z - from_pos.z)
	var dist = delta.length()
	if dist < 0.25:
		return true
	var dir = delta / dist
	var side = Vector3(-dir.z, 0.0, dir.x) * CAPSULE_HALF_WIDTH
	var p_from = Vector3(from_pos.x, from_pos.y, from_pos.z)
	var p_to = Vector3(to_pos.x, from_pos.y, to_pos.z)
	for h in [0.48, 1.05]:
		for s in [-1.0, 0.0, 1.0]:
			var off = side * s + Vector3(0.0, h, 0.0)
			var q = PhysicsRayQueryParameters3D.create(p_from + off, p_to + off)
			q.collision_mask = 1
			q.exclude = exclude_rids
			if not space.intersect_ray(q).is_empty():
				return false
	return true

static func steer_direction(body: CharacterBody3D, desired_dir: Vector3, avoid_sign: float) -> Vector3:
	if desired_dir.length_squared() < 0.001:
		return Vector3.ZERO
	var flat_dir = Vector3(desired_dir.x, 0.0, desired_dir.z).normalized()
	
	# Если только что упёрлись в стену/угол — плавно скользим вдоль касательной
	for ci in range(body.get_slide_collision_count()):
		var col = body.get_slide_collision(ci)
		var n = col.get_normal()
		if absf(n.y) < 0.5:
			n.y = 0.0
			if n.length_squared() > 0.05:
				n = n.normalized()
				if n.dot(flat_dir) < -0.35:
					var slid = flat_dir.slide(n)
					if slid.length_squared() > 0.05:
						flat_dir = slid.normalized()
					else:
						var tang = Vector3(-n.z, 0.0, n.x) * (1.0 if avoid_sign >= 0.0 else -1.0)
						flat_dir = tang.normalized()
					break
				
	var world = body.get_world_3d()
	if not world:
		return flat_dir
	var space = world.direct_space_state
	if not space:
		return flat_dir
		
	var exclude_rids: Array = [body.get_rid()]
	var probe_dist: float = 1.65
	if _wide_ray_clear(space, body.global_position, flat_dir, probe_dist, exclude_rids):
		return flat_dir
		
	var s = 1.0 if avoid_sign >= 0.0 else -1.0
	var angle_offsets = [
		deg_to_rad(25.0 * s),
		deg_to_rad(-25.0 * s),
		deg_to_rad(52.0 * s),
		deg_to_rad(-52.0 * s),
		deg_to_rad(82.0 * s),
		deg_to_rad(-82.0 * s),
		deg_to_rad(115.0 * s),
		deg_to_rad(-115.0 * s)
	]
	for ang in angle_offsets:
		var cand = flat_dir.rotated(Vector3.UP, ang)
		if _wide_ray_clear(space, body.global_position, cand, probe_dist, exclude_rids):
			return cand
			
	return flat_dir.rotated(Vector3.UP, deg_to_rad(100.0 * s))

static func _wide_ray_clear(space: PhysicsDirectSpaceState3D, base_pos: Vector3, dir: Vector3, dist: float, exclude_rids: Array) -> bool:
	var side = Vector3(-dir.z, 0.0, dir.x) * CAPSULE_HALF_WIDTH
	for h in [0.48, 1.05]:
		for s in [-1.0, 0.0, 1.0]:
			var origin = base_pos + side * s + Vector3(0.0, h, 0.0)
			var q = PhysicsRayQueryParameters3D.create(origin, origin + dir * dist)
			q.collision_mask = 1
			q.exclude = exclude_rids
			if not space.intersect_ray(q).is_empty():
				return false
	return true

static func step_climb_assist(body: CharacterBody3D, delta: float) -> void:
	var horiz_vel := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if horiz_vel.is_zero_approx():
		return
	var horiz_step := horiz_vel * delta
	if body.test_move(body.global_transform, horiz_step):
		for h in [0.20, 0.30, MAX_STEP_HEIGHT]:
			var up_trans := body.global_transform.translated(Vector3(0.0, h, 0.0))
			if not body.test_move(up_trans, horiz_step):
				body.global_position.y += h
				break
