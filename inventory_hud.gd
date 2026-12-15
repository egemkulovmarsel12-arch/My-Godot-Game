extends CanvasLayer

signal slot_changed(slot_index: int, item_data: Dictionary)

const NUM_SLOTS: int = 8
var current_slot: int = 0

# 8 пустых слотов инвентаря на старте
var inventory_data: Array = []

# UI Ноды
var root_control: Control
var hotbar_container: HBoxContainer
var selector_box: Panel
var item_name_label: Label
var pickup_notify_label: Label
var crosshair: Control

var slot_panels: Array = []
var slot_icon_labels: Array = []
var slot_count_labels: Array = []
var label_tween: Tween
var notify_tween: Tween

func _ready() -> void:
	layer = 10
	_init_empty_inventory()
	_build_ui()
	select_slot(0, true)

func _init_empty_inventory() -> void:
	inventory_data.clear()
	for i in range(NUM_SLOTS):
		inventory_data.append({
			"id": "",
			"name": "",
			"icon": "",
			"count": 0,
			"stackable": false,
			"color": Color.WHITE
		})

func _build_ui() -> void:
	# 1. Корневой Control на весь экран
	root_control = Control.new()
	root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)

	# 2. Прицел в стиле Minecraft (+) по центру экрана
	crosshair = CrosshairControl.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.custom_minimum_size = Vector2(24, 24)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(crosshair)

	# 3. Плавающая плашка с названием выбранного предмета (над хотбаром)
	item_name_label = Label.new()
	item_name_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	item_name_label.offset_top = -92
	item_name_label.offset_bottom = -68
	item_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var label_settings = LabelSettings.new()
	label_settings.font_size = 18
	label_settings.font_color = Color(1.0, 1.0, 1.0, 1.0)
	label_settings.outline_size = 4
	label_settings.outline_color = Color(0.08, 0.08, 0.08, 0.9)
	label_settings.shadow_size = 3
	label_settings.shadow_color = Color(0, 0, 0, 0.8)
	label_settings.shadow_offset = Vector2(1, 2)
	item_name_label.label_settings = label_settings
	root_control.add_child(item_name_label)

	# 4. Уведомление о подборе предмета (+1 Алмазный меч)
	pickup_notify_label = Label.new()
	pickup_notify_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pickup_notify_label.offset_top = -120
	pickup_notify_label.offset_bottom = -96
	pickup_notify_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pickup_notify_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pickup_notify_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pickup_notify_label.modulate.a = 0.0
	
	var notif_settings = LabelSettings.new()
	notif_settings.font_size = 17
	notif_settings.font_color = Color(0.3, 1.0, 0.45, 1.0) # Ярко-зеленый
	notif_settings.outline_size = 3
	notif_settings.outline_color = Color(0.05, 0.05, 0.05, 1.0)
	notif_settings.shadow_size = 3
	notif_settings.shadow_color = Color(0, 0, 0, 0.9)
	pickup_notify_label.label_settings = notif_settings
	root_control.add_child(pickup_notify_label)

	# 5. Внешний контейнер хотбара (Minecraft Hotbar Panel)
	var hotbar_panel = Panel.new()
	hotbar_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	var total_w = NUM_SLOTS * 50 + (NUM_SLOTS - 1) * 4 + 12
	var total_h = 60
	hotbar_panel.offset_left = -total_w * 0.5
	hotbar_panel.offset_right = total_w * 0.5
	hotbar_panel.offset_top = -70
	hotbar_panel.offset_bottom = -10
	hotbar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Стиль рамки хотбара в духе Minecraft
	var panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.14, 0.14, 0.14, 0.88)
	panel_style.border_width_left = 3
	panel_style.border_width_top = 3
	panel_style.border_width_right = 3
	panel_style.border_width_bottom = 3
	panel_style.border_color = Color(0.28, 0.28, 0.28, 1.0)
	panel_style.corner_radius_top_left = 4
	panel_style.corner_radius_top_right = 4
	panel_style.corner_radius_bottom_left = 4
	panel_style.corner_radius_bottom_right = 4
	hotbar_panel.add_theme_stylebox_override("panel", panel_style)
	root_control.add_child(hotbar_panel)

	# 6. HBoxContainer для 8 слотов
	hotbar_container = HBoxContainer.new()
	hotbar_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	hotbar_container.offset_left = 6
	hotbar_container.offset_top = 5
	hotbar_container.offset_right = -6
	hotbar_container.offset_bottom = -5
	hotbar_container.add_theme_constant_override("separation", 4)
	hotbar_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotbar_panel.add_child(hotbar_container)

	# Создаем 8 пустых слотов
	for i in range(NUM_SLOTS):
		var slot = _create_slot(i)
		hotbar_container.add_child(slot)
		slot_panels.append(slot)

	# 7. Рамка активного слота (Minecraft Selector Highlight)
	selector_box = Panel.new()
	selector_box.custom_minimum_size = Vector2(56, 56)
	selector_box.size = Vector2(56, 56)
	selector_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var sel_style = StyleBoxFlat.new()
	sel_style.draw_center = false
	sel_style.border_width_left = 4
	sel_style.border_width_top = 4
	sel_style.border_width_right = 4
	sel_style.border_width_bottom = 4
	sel_style.border_color = Color(1.0, 1.0, 1.0, 0.95)
	sel_style.corner_radius_top_left = 3
	sel_style.corner_radius_top_right = 3
	sel_style.corner_radius_bottom_left = 3
	sel_style.corner_radius_bottom_right = 3
	sel_style.expand_margin_left = 2
	sel_style.expand_margin_top = 2
	sel_style.expand_margin_right = 2
	sel_style.expand_margin_bottom = 2
	selector_box.add_theme_stylebox_override("panel", sel_style)
	hotbar_panel.add_child(selector_box)

func _create_slot(index: int) -> Control:
	var slot = Panel.new()
	slot.custom_minimum_size = Vector2(50, 50)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Стиль слота: вдавленный пиксельный квадрат Minecraft
	var slot_style = StyleBoxFlat.new()
	slot_style.bg_color = Color(0.22, 0.22, 0.22, 0.92)
	slot_style.border_width_left = 2
	slot_style.border_width_top = 2
	slot_style.border_width_right = 2
	slot_style.border_width_bottom = 2
	slot_style.border_color = Color(0.1, 0.1, 0.1, 1.0)
	slot_style.corner_radius_top_left = 2
	slot_style.corner_radius_top_right = 2
	slot_style.corner_radius_bottom_left = 2
	slot_style.corner_radius_bottom_right = 2
	slot.add_theme_stylebox_override("panel", slot_style)

	# Номер слота (1..8) в левом верхнем углу
	var num_label = Label.new()
	num_label.text = str(index + 1)
	num_label.position = Vector2(4, 2)
	var num_settings = LabelSettings.new()
	num_settings.font_size = 11
	num_settings.font_color = Color(0.65, 0.65, 0.65, 0.8)
	num_label.label_settings = num_settings
	num_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(num_label)

	# Иконка предмета по центру (пустая на старте)
	var icon_label = Label.new()
	icon_label.text = ""
	icon_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var icon_settings = LabelSettings.new()
	icon_settings.font_size = 22
	icon_label.label_settings = icon_settings
	icon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon_label)
	slot_icon_labels.append(icon_label)

	# Количество предметов (Stack size) в правом нижнем углу
	var count_label = Label.new()
	count_label.text = ""
	count_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	count_label.offset_left = -28
	count_label.offset_top = -18
	count_label.offset_right = -4
	count_label.offset_bottom = -2
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var cnt_settings = LabelSettings.new()
	cnt_settings.font_size = 12
	cnt_settings.font_color = Color(1.0, 1.0, 1.0, 1.0)
	cnt_settings.outline_size = 2
	cnt_settings.outline_color = Color(0.08, 0.08, 0.08, 1.0)
	cnt_settings.shadow_size = 2
	cnt_settings.shadow_color = Color(0, 0, 0, 0.9)
	count_label.label_settings = cnt_settings
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(count_label)
	slot_count_labels.append(count_label)

	return slot

func update_slot_ui(index: int) -> void:
	if index < 0 or index >= NUM_SLOTS:
		return
	var item = inventory_data[index]
	var icon_label = slot_icon_labels[index]
	var count_label = slot_count_labels[index]

	if item["id"] == "" or item["count"] <= 0:
		icon_label.text = ""
		count_label.text = ""
	else:
		icon_label.text = item["icon"]
		if item["count"] > 1:
			count_label.text = str(item["count"])
		else:
			count_label.text = ""

func add_item(item_data: Dictionary) -> bool:
	var item_id = item_data.get("id", "")
	if item_id == "":
		return false
	var item_count = item_data.get("count", 1)
	var is_stack = item_data.get("stackable", false)

	# 1. Если предмет стакается, пробуем добавить в существующий слот
	if is_stack:
		for i in range(NUM_SLOTS):
			if inventory_data[i]["id"] == item_id and inventory_data[i]["count"] < 64:
				inventory_data[i]["count"] += item_count
				update_slot_ui(i)
				_show_pickup_notification(item_data["name"], item_count)
				if i == current_slot:
					select_slot(i, true)
				return true

	# 2. Ищем первый свободный слот
	for i in range(NUM_SLOTS):
		if inventory_data[i]["id"] == "" or inventory_data[i]["count"] <= 0:
			inventory_data[i] = {
				"id": item_id,
				"name": item_data.get("name", "Предмет"),
				"icon": item_data.get("icon", "📦"),
				"count": item_count,
				"stackable": is_stack,
				"color": item_data.get("color", Color.WHITE)
			}
			update_slot_ui(i)
			_show_pickup_notification(item_data["name"], item_count)
			if i == current_slot:
				select_slot(i, true)
			return true

	# Инвентарь полон
	return false

func remove_item_from_current_slot(amount: int = 1) -> Dictionary:
	var item = inventory_data[current_slot]
	if item["id"] == "" or item["count"] <= 0:
		return {}

	var dropped_item = item.duplicate()
	var take_amount = mini(amount, item["count"])
	dropped_item["count"] = take_amount

	item["count"] -= take_amount
	if item["count"] <= 0:
		inventory_data[current_slot] = {
			"id": "",
			"name": "",
			"icon": "",
			"count": 0,
			"stackable": false,
			"color": Color.WHITE
		}

	update_slot_ui(current_slot)
	select_slot(current_slot, true)
	return dropped_item

func _show_pickup_notification(item_name: String, count: int) -> void:
	if not pickup_notify_label:
		return
	var text_count = ("+" + str(count) + " ") if count > 1 else "+1 "
	pickup_notify_label.text = text_count + item_name
	pickup_notify_label.modulate.a = 1.0

	if notify_tween and notify_tween.is_valid():
		notify_tween.kill()
	notify_tween = create_tween()
	notify_tween.tween_interval(1.2)
	notify_tween.tween_property(pickup_notify_label, "modulate:a", 0.0, 0.5)

func select_slot(index: int, instant: bool = false) -> void:
	if index < 0 or index >= NUM_SLOTS:
		return
	current_slot = index
	var item = inventory_data[current_slot]

	# Перемещаем рамку селектора на выбранный слот
	if slot_panels.size() > current_slot:
		var target_slot = slot_panels[current_slot]
		var target_pos = target_slot.position + Vector2(6 - 3, 5 - 3)
		if instant:
			selector_box.position = target_pos
		else:
			var t = create_tween()
			t.tween_property(selector_box, "position", target_pos, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Название предмета над хотбаром
	if item["id"] != "" and item["count"] > 0:
		item_name_label.text = item["name"]
		item_name_label.modulate.a = 1.0
		if label_tween and label_tween.is_valid():
			label_tween.kill()
		label_tween = create_tween()
		label_tween.tween_interval(1.8)
		label_tween.tween_property(item_name_label, "modulate:a", 0.0, 0.6)
	else:
		item_name_label.text = ""
		item_name_label.modulate.a = 0.0

	emit_signal("slot_changed", current_slot, item)

func _unhandled_input(event: InputEvent) -> void:
	# 1. Цифровые клавиши 1-8 для быстрого выбора слотов
	if event is InputEventKey and event.pressed and not event.is_echo():
		if event.keycode >= KEY_1 and event.keycode <= KEY_8:
			select_slot(event.keycode - KEY_1)
			get_viewport().set_input_as_handled()
		elif event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_8:
			select_slot(event.physical_keycode - KEY_1)
			get_viewport().set_input_as_handled()

	# 2. Колесико мыши для перелистывания слотов хотбара
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			var next_slot = (current_slot - 1 + NUM_SLOTS) % NUM_SLOTS
			select_slot(next_slot)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var next_slot = (current_slot + 1) % NUM_SLOTS
			select_slot(next_slot)
			get_viewport().set_input_as_handled()

func get_current_item() -> Dictionary:
	return inventory_data[current_slot]

func has_item(item_id: String) -> bool:
	for slot in inventory_data:
		if slot.get("id", "") == item_id and slot.get("count", 0) > 0:
			return true
	return false

func count_item(item_id: String) -> int:
	var total = 0
	for slot in inventory_data:
		if slot.get("id", "") == item_id:
			total += slot.get("count", 0)
	return total

func remove_item_by_id(item_id: String, remove_count: int = 1) -> bool:
	for i in range(inventory_data.size()):
		if inventory_data[i].get("id", "") == item_id and inventory_data[i].get("count", 0) >= remove_count:
			inventory_data[i]["count"] -= remove_count
			if inventory_data[i]["count"] <= 0:
				inventory_data[i] = {
					"id": "",
					"name": "",
					"icon": "",
					"count": 0,
					"stackable": false,
					"color": Color.WHITE
				}
			update_slot_ui(i)
			if i == current_slot:
				select_slot(current_slot, true)
			return true
	return false

# Вспомогательный класс для отрисовки прицела Minecraft (+)
class CrosshairControl extends Control:
	func _draw() -> void:
		var center = size * 0.5
		var length = 8.0
		var width = 2.0
		var col = Color(1.0, 1.0, 1.0, 0.85)
		var shadow_col = Color(0.05, 0.05, 0.05, 0.6)

		# Тень для четкости на светлом фоне
		draw_line(center + Vector2(-length - 1, 0), center + Vector2(length + 1, 0), shadow_col, width + 2.0)
		draw_line(center + Vector2(0, -length - 1), center + Vector2(0, length + 1), shadow_col, width + 2.0)

		# Сам белый крестик
		draw_line(center + Vector2(-length, 0), center + Vector2(length, 0), col, width)
		draw_line(center + Vector2(0, -length), center + Vector2(0, length), col, width)
