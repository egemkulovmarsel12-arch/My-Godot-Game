extends CanvasLayer
class_name QuestHUD

# Графический интерфейс квестов: карточка задания со списком оставшихся дел,
# подсказки взаимодействия [E], система помощи [H] с математическими задачами,
# 3D-маяк и экранный маркер цели, диалог загадки, записки, таймер спринта и победа.

static var is_modal_open: bool = false

var quest_card: PanelContainer
var title_lbl: Label
var obj_lbl: Label
var progress_bar: ProgressBar
var progress_lbl: Label
var checklist_lbl: Label
var help_hint_lbl: Label

var prompt_panel: PanelContainer
var prompt_lbl: Label

var note_modal: PanelContainer
var note_title_lbl: Label
var note_body_lbl: Label
var note_close_btn: Button

var riddle_modal: PanelContainer
var riddle_quest_lbl: Label
var riddle_btns: Array = []
var riddle_callback: Callable

var math_modal: PanelContainer
var math_target_lbl: Label
var math_problem_lbl: Label
var math_input: LineEdit
var math_feedback_lbl: Label
var math_current_answer: int = 0
var math_pending_target: Dictionary = {}

var guidance_banner: PanelContainer
var guidance_lbl: Label

var waypoint_panel: PanelContainer
var waypoint_lbl: Label

var timer_panel: PanelContainer
var timer_lbl: Label

var victory_modal: PanelContainer

# Хоррор HUD: прогресс удержания [E], фонарик, выносливость, виньетка опасности
var hold_panel: PanelContainer
var hold_bar: ProgressBar
var hold_lbl: Label
var resource_panel: PanelContainer
var battery_bar: ProgressBar
var stamina_bar: ProgressBar
var danger_overlay: ColorRect
var vignette_mat: ShaderMaterial
var caught_lbl: Label
var dev_mode_lbl: Label
var death_modal: PanelContainer

var quest_mgr: QuestManager = null

# Активный маяк-подсказка после решения математической задачи
var active_hint_id: String = ""
var active_hint_name: String = ""
var active_hint_text: String = ""
var active_hint_pos: Vector3 = Vector3.ZERO
var active_hint_timer: float = 0.0
var beacon_node: Node3D = null
var beacon_ring: MeshInstance3D = null
var beacon_pulse_t: float = 0.0
var checklist_refresh_timer: float = 0.0

func _ready() -> void:
	layer = 10 # Поверх обычных элементов
	is_modal_open = false
	_build_ui()
	
	# Подключение к QuestManager
	await get_tree().process_frame
	quest_mgr = QuestManager.instance
	if not quest_mgr:
		var root = get_tree().current_scene if get_tree().current_scene else get_tree().root
		quest_mgr = root.find_child("QuestManager", true, false)
		
	if quest_mgr:
		quest_mgr.quest_updated.connect(_on_quest_updated)
		quest_mgr.interaction_prompt_changed.connect(_on_interaction_prompt_changed)
		quest_mgr.clue_shown.connect(_on_clue_shown)
		quest_mgr.riddle_requested.connect(_on_riddle_requested)
		quest_mgr.time_trial_started.connect(_on_time_trial_started)
		quest_mgr.time_trial_updated.connect(_on_time_trial_updated)
		quest_mgr.time_trial_ended.connect(_on_time_trial_ended)
		quest_mgr.victory_achieved.connect(_on_victory)
		_on_quest_updated(quest_mgr.get_current_quest_data())
	
	# Подключение к HorrorDirector (Dev Mode и экран смерти)
	await get_tree().process_frame
	if HorrorDirector.instance:
		HorrorDirector.instance.dev_mode_changed.connect(_on_dev_mode_changed)
		HorrorDirector.instance.death_screen_requested.connect(_on_death_screen_requested)

func _process(delta: float) -> void:
	# Периодически обновляем чеклист и проверяем, не выполнена ли активная цель маяка
	checklist_refresh_timer += delta
	if checklist_refresh_timer >= 0.4:
		checklist_refresh_timer = 0.0
		_refresh_checklist()
		_check_active_hint_completion()
	
	# Обновление 3D-маяка и экранного маркера цели
	if not active_hint_id.is_empty():
		active_hint_timer -= delta
		beacon_pulse_t += delta
		if active_hint_timer <= 0.0:
			_clear_active_hint()
		else:
			_update_beacon_and_waypoint()
	
	# Обновление Хоррор-HUD
	_update_horror_hud()

func _get_player() -> Node3D:
	var tree = get_tree()
	if not tree:
		return null
	var players = tree.get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]):
		return players[0]
	var root = tree.current_scene if tree.current_scene else tree.root
	return root.find_child("Player", true, false)

func _sync_modal_state() -> void:
	is_modal_open = (
		(note_modal and note_modal.visible)
		or (riddle_modal and riddle_modal.visible)
		or (math_modal and math_modal.visible)
		or (victory_modal and victory_modal.visible)
		or (death_modal and death_modal.visible)
	)
	if is_modal_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_ui() -> void:
	# 1. КАРТОЧКА ЗАДАНИЯ (Сверху-Слева)
	quest_card = PanelContainer.new()
	quest_card.name = "QuestCard"
	quest_card.position = Vector2(24, 24)
	quest_card.custom_minimum_size = Vector2(375, 130)
	
	var card_style = StyleBoxFlat.new()
	card_style.bg_color = Color(0.08, 0.1, 0.14, 0.88)
	card_style.set_corner_radius_all(10)
	card_style.border_width_left = 4
	card_style.border_color = Color(0.2, 0.8, 1.0) # Неоново-голубой акцент
	card_style.content_margin_left = 16
	card_style.content_margin_top = 12
	card_style.content_margin_right = 16
	card_style.content_margin_bottom = 12
	quest_card.add_theme_stylebox_override("panel", card_style)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	quest_card.add_child(vbox)
	
	title_lbl = Label.new()
	title_lbl.text = "ЗАДАНИЕ: УЛИЦА 1"
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2)) # Золотистый заголовок
	vbox.add_child(title_lbl)
	
	obj_lbl = Label.new()
	obj_lbl.text = "Исследуйте территорию..."
	obj_lbl.add_theme_font_size_override("font_size", 12)
	obj_lbl.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(obj_lbl)
	
	var prog_vbox = VBoxContainer.new()
	prog_vbox.add_theme_constant_override("separation", 3)
	
	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size = Vector2(335, 10)
	progress_bar.max_value = 1.0
	progress_bar.value = 0.0
	progress_bar.show_percentage = false
	
	var pb_bg = StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.15, 0.18, 0.22, 0.8)
	pb_bg.set_corner_radius_all(4)
	progress_bar.add_theme_stylebox_override("background", pb_bg)
	
	var pb_fill = StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.2, 0.85, 0.5) # Изумрудный прогресс
	pb_fill.set_corner_radius_all(4)
	progress_bar.add_theme_stylebox_override("fill", pb_fill)
	prog_vbox.add_child(progress_bar)
	
	progress_lbl = Label.new()
	progress_lbl.text = "0 / 3"
	progress_lbl.add_theme_font_size_override("font_size", 11)
	progress_lbl.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
	prog_vbox.add_child(progress_lbl)
	
	vbox.add_child(prog_vbox)
	
	# Список оставшихся дел на текущей улице
	checklist_lbl = Label.new()
	checklist_lbl.text = ""
	checklist_lbl.add_theme_font_size_override("font_size", 11)
	checklist_lbl.add_theme_color_override("font_color", Color(0.82, 0.92, 0.98))
	checklist_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(checklist_lbl)
	
	# Подсказка о клавише [H] для математической помощи
	help_hint_lbl = Label.new()
	help_hint_lbl.text = "💡 [H] Помощь — реши задачу, чтобы увидеть где цель"
	help_hint_lbl.add_theme_font_size_override("font_size", 11)
	help_hint_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
	vbox.add_child(help_hint_lbl)
	
	add_child(quest_card)
	
	# 2. ПОДСКАЗКА ВЗАИМОДЕЙСТВИЯ (Центр-Снизу, чисто над хотбаром)
	prompt_panel = PanelContainer.new()
	prompt_panel.name = "InteractionPrompt"
	prompt_panel.visible = false
	prompt_panel.position = Vector2(576 - 200, 480)
	prompt_panel.custom_minimum_size = Vector2(400, 40)
	
	var p_style = StyleBoxFlat.new()
	p_style.bg_color = Color(0.05, 0.07, 0.1, 0.92)
	p_style.set_corner_radius_all(20)
	p_style.border_width_left = 2
	p_style.border_width_right = 2
	p_style.border_width_top = 2
	p_style.border_width_bottom = 2
	p_style.border_color = Color(1.0, 0.82, 0.2, 0.95)
	p_style.content_margin_left = 24
	p_style.content_margin_right = 24
	p_style.content_margin_top = 8
	p_style.content_margin_bottom = 8
	prompt_panel.add_theme_stylebox_override("panel", p_style)
	
	prompt_lbl = Label.new()
	prompt_lbl.text = "[E] Взаимодействовать"
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_lbl.add_theme_font_size_override("font_size", 14)
	prompt_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	prompt_panel.add_child(prompt_lbl)
	add_child(prompt_panel)
	
	# 3. БАННЕР АКТИВНОГО МАЯКА (Сверху-Справа / Центр)
	guidance_banner = PanelContainer.new()
	guidance_banner.name = "GuidanceBanner"
	guidance_banner.visible = false
	guidance_banner.custom_minimum_size = Vector2(420, 46)
	
	var g_style = StyleBoxFlat.new()
	g_style.bg_color = Color(0.06, 0.14, 0.18, 0.92)
	g_style.set_corner_radius_all(10)
	g_style.border_width_left = 3
	g_style.border_width_right = 3
	g_style.border_width_top = 2
	g_style.border_width_bottom = 2
	g_style.border_color = Color(1.0, 0.82, 0.2, 0.95)
	g_style.content_margin_left = 16
	g_style.content_margin_right = 16
	g_style.content_margin_top = 8
	g_style.content_margin_bottom = 8
	guidance_banner.add_theme_stylebox_override("panel", g_style)
	
	guidance_lbl = Label.new()
	guidance_lbl.text = ""
	guidance_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guidance_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guidance_lbl.add_theme_font_size_override("font_size", 13)
	guidance_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	guidance_banner.add_child(guidance_lbl)
	add_child(guidance_banner)
	
	# 4. ЭКРАННЫЙ МАРКЕР ЦЕЛИ (виден сквозь стены)
	waypoint_panel = PanelContainer.new()
	waypoint_panel.name = "WaypointMarker"
	waypoint_panel.visible = false
	waypoint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var wp_style = StyleBoxFlat.new()
	wp_style.bg_color = Color(0.08, 0.1, 0.14, 0.86)
	wp_style.set_corner_radius_all(12)
	wp_style.border_width_left = 2
	wp_style.border_width_right = 2
	wp_style.border_width_top = 2
	wp_style.border_width_bottom = 2
	wp_style.border_color = Color(1.0, 0.85, 0.15, 0.98)
	wp_style.content_margin_left = 10
	wp_style.content_margin_right = 10
	wp_style.content_margin_top = 4
	wp_style.content_margin_bottom = 4
	waypoint_panel.add_theme_stylebox_override("panel", wp_style)
	
	waypoint_lbl = Label.new()
	waypoint_lbl.text = "📍 Цель • 0 м"
	waypoint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	waypoint_lbl.add_theme_font_size_override("font_size", 12)
	waypoint_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.3))
	waypoint_panel.add_child(waypoint_lbl)
	add_child(waypoint_panel)
	
	# 5. ТАЙМЕР СПРИНТА (Сверху по центру)
	timer_panel = PanelContainer.new()
	timer_panel.visible = false
	timer_panel.position = Vector2(490, 24)
	timer_panel.custom_minimum_size = Vector2(240, 50)
	
	var t_style = StyleBoxFlat.new()
	t_style.bg_color = Color(0.85, 0.15, 0.15, 0.9)
	t_style.set_corner_radius_all(8)
	timer_panel.add_theme_stylebox_override("panel", t_style)
	
	timer_lbl = Label.new()
	timer_lbl.text = "⏱️ СПРИНТ: 25.0s"
	timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	timer_lbl.add_theme_font_size_override("font_size", 16)
	timer_panel.add_child(timer_lbl)
	add_child(timer_panel)
	
	# 6. ХОРРОР HUD (Удержание [E], Ресурсы, Виньетка опасности)
	_build_horror_hud()
	
	# 7. МОДАЛКИ
	_build_note_modal()
	_build_riddle_modal()
	_build_math_modal()
	_build_victory_modal()

func _build_note_modal() -> void:
	note_modal = PanelContainer.new()
	note_modal.visible = false
	note_modal.position = Vector2(380, 180)
	note_modal.custom_minimum_size = Vector2(440, 260)
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.14, 0.18, 0.96)
	style.set_corner_radius_all(12)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = Color(0.3, 0.7, 1.0)
	style.content_margin_left = 24
	style.content_margin_top = 20
	style.content_margin_right = 24
	style.content_margin_bottom = 20
	note_modal.add_theme_stylebox_override("panel", style)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	
	note_title_lbl = Label.new()
	note_title_lbl.text = "ТАБЛИЧКА С ПОДСКАЗКОЙ"
	note_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_title_lbl.add_theme_font_size_override("font_size", 16)
	note_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	vbox.add_child(note_title_lbl)
	
	note_body_lbl = Label.new()
	note_body_lbl.text = "Текст..."
	note_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_body_lbl.add_theme_font_size_override("font_size", 14)
	note_body_lbl.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	vbox.add_child(note_body_lbl)
	
	note_close_btn = Button.new()
	note_close_btn.text = "Закрыть [E / Esc]"
	note_close_btn.custom_minimum_size = Vector2(140, 36)
	note_close_btn.pressed.connect(func(): close_note())
	vbox.add_child(note_close_btn)
	
	note_modal.add_child(vbox)
	add_child(note_modal)

func _build_riddle_modal() -> void:
	riddle_modal = PanelContainer.new()
	riddle_modal.visible = false
	riddle_modal.position = Vector2(340, 150)
	riddle_modal.custom_minimum_size = Vector2(500, 340)
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.12, 0.17, 0.96)
	style.set_corner_radius_all(14)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = Color(0.8, 0.4, 1.0)
	style.content_margin_left = 28
	style.content_margin_top = 22
	style.content_margin_right = 28
	style.content_margin_bottom = 22
	riddle_modal.add_theme_stylebox_override("panel", style)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	
	var header = Label.new()
	header.text = "🔮 ТЕРМИНАЛ ДРЕВНЕЙ МУДРОСТИ"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 17)
	header.add_theme_color_override("font_color", Color(0.9, 0.5, 1.0))
	vbox.add_child(header)
	
	riddle_quest_lbl = Label.new()
	riddle_quest_lbl.text = "Загадка..."
	riddle_quest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	riddle_quest_lbl.add_theme_font_size_override("font_size", 14)
	vbox.add_child(riddle_quest_lbl)
	
	var btn_vbox = VBoxContainer.new()
	btn_vbox.add_theme_constant_override("separation", 8)
	
	for i in range(4):
		var btn = Button.new()
		btn.text = "Вариант %d" % (i + 1)
		btn.custom_minimum_size = Vector2(400, 34)
		var btn_idx = i
		btn.pressed.connect(func(): _on_riddle_btn_pressed(btn_idx))
		btn_vbox.add_child(btn)
		riddle_btns.append(btn)
		
	vbox.add_child(btn_vbox)
	riddle_modal.add_child(vbox)
	add_child(riddle_modal)

func _build_math_modal() -> void:
	math_modal = PanelContainer.new()
	math_modal.name = "MathHelpModal"
	math_modal.visible = false
	math_modal.custom_minimum_size = Vector2(480, 310)
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.11, 0.16, 0.97)
	style.set_corner_radius_all(14)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = Color(1.0, 0.82, 0.2)
	style.content_margin_left = 26
	style.content_margin_top = 20
	style.content_margin_right = 26
	style.content_margin_bottom = 20
	math_modal.add_theme_stylebox_override("panel", style)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	
	var header = Label.new()
	header.text = "🧠 ПОМОЩЬ: РЕШИ ЗАДАЧУ, ЧТОБЫ НАЙТИ ЦЕЛЬ"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 15)
	header.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	vbox.add_child(header)
	
	math_target_lbl = Label.new()
	math_target_lbl.text = "Покажет расположение цели"
	math_target_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	math_target_lbl.add_theme_font_size_override("font_size", 13)
	math_target_lbl.add_theme_color_override("font_color", Color(0.65, 0.9, 1.0))
	vbox.add_child(math_target_lbl)
	
	math_problem_lbl = Label.new()
	math_problem_lbl.text = "12 × 7 - 19 = ?"
	math_problem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	math_problem_lbl.add_theme_font_size_override("font_size", 24)
	math_problem_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	vbox.add_child(math_problem_lbl)
	
	math_input = LineEdit.new()
	math_input.placeholder_text = "Введите ответ (число) и нажмите Enter..."
	math_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	math_input.custom_minimum_size = Vector2(360, 40)
	math_input.add_theme_font_size_override("font_size", 16)
	math_input.text_submitted.connect(func(_t): _submit_math_answer())
	vbox.add_child(math_input)
	
	math_feedback_lbl = Label.new()
	math_feedback_lbl.text = ""
	math_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	math_feedback_lbl.add_theme_font_size_override("font_size", 13)
	math_feedback_lbl.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
	vbox.add_child(math_feedback_lbl)
	
	var btn_hbox = HBoxContainer.new()
	btn_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_hbox.add_theme_constant_override("separation", 10)
	
	var check_btn = Button.new()
	check_btn.text = "Проверить [Enter]"
	check_btn.custom_minimum_size = Vector2(150, 36)
	check_btn.pressed.connect(_submit_math_answer)
	btn_hbox.add_child(check_btn)
	
	var reroll_btn = Button.new()
	reroll_btn.text = "Другая задача"
	reroll_btn.custom_minimum_size = Vector2(125, 36)
	reroll_btn.pressed.connect(_generate_math_problem)
	btn_hbox.add_child(reroll_btn)
	
	var close_btn = Button.new()
	close_btn.text = "Закрыть [Esc]"
	close_btn.custom_minimum_size = Vector2(115, 36)
	close_btn.pressed.connect(close_math_modal)
	btn_hbox.add_child(close_btn)
	
	vbox.add_child(btn_hbox)
	math_modal.add_child(vbox)
	add_child(math_modal)

func _build_victory_modal() -> void:
	victory_modal = PanelContainer.new()
	victory_modal.visible = false
	victory_modal.position = Vector2(320, 140)
	victory_modal.custom_minimum_size = Vector2(560, 360)
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.12, 0.98)
	style.set_corner_radius_all(18)
	style.border_width_left = 4
	style.border_width_top = 4
	style.border_width_right = 4
	style.border_width_bottom = 4
	style.border_color = Color(1.0, 0.84, 0.0) # Золотая рамка триумфа
	style.content_margin_left = 32
	style.content_margin_top = 28
	style.content_margin_right = 32
	style.content_margin_bottom = 28
	victory_modal.add_theme_stylebox_override("panel", style)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	
	var title = Label.new()
	title.text = "🏆 ПОБЕДА! ВСЕ УЛИЦЫ ОСВОБОЖДЕНЫ!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.1))
	vbox.add_child(title)
	
	var desc = Label.new()
	desc.text = "Вы успешно решили все 4 испытания:\n" + \
		"✓ Улица 1: 3 Энергетических кристалла собраны\n" + \
		"✓ Улица 2: Электрическая цепь 3→1→4→2 разгадана\n" + \
		"✓ Улица 3: Хранилище взломано и Золотой Ключ применен\n" + \
		"✓ Улица 4: 4 реликвии древних установлены в Великий Алтарь!\n\n" + \
		"Все ворота открыты, свободный проход по всем 4 улицам обеспечен!"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	vbox.add_child(desc)
	
	var close_btn = Button.new()
	close_btn.text = "Продолжить исследование мира"
	close_btn.custom_minimum_size = Vector2(240, 42)
	close_btn.pressed.connect(func():
		victory_modal.visible = false
		_sync_modal_state()
	)
	vbox.add_child(close_btn)
	
	victory_modal.add_child(vbox)
	add_child(victory_modal)

# --- ЧЕКЛИСТ ОСТАВШИХСЯ ЗАДАЧ ---

func _refresh_checklist() -> void:
	if not quest_mgr or not checklist_lbl:
		return
	if quest_mgr.current_stage == QuestManager.QuestStage.COMPLETED:
		checklist_lbl.text = "✓ Все задания пройдены!"
		help_hint_lbl.visible = false
		return
	help_hint_lbl.visible = true
	var player = _get_player()
	var tasks = quest_mgr.get_remaining_tasks(player)
	var lines: Array = []
	for t in tasks:
		var prefix = "✓ " if t.get("done", false) else ("◆ " if t.get("in_inventory", false) else "○ ")
		lines.append(prefix + str(t.get("label", "")))
	checklist_lbl.text = "\n".join(lines)

# --- МАТЕМАТИЧЕСКАЯ ПОМОЩЬ [H] ---

func open_math_help() -> void:
	if not quest_mgr:
		return
	if quest_mgr.current_stage == QuestManager.QuestStage.COMPLETED:
		return
	var player = _get_player()
	var target = quest_mgr.get_next_hint_target(player)
	if target.is_empty():
		return
	math_pending_target = target
	math_target_lbl.text = "Покажет на карте и маяком: " + str(target.get("target_name", "Цель"))
	_generate_math_problem()
	
	var vp_size = get_viewport().get_visible_rect().size
	math_modal.position = (vp_size - math_modal.custom_minimum_size) * 0.5
	math_modal.visible = true
	_sync_modal_state()
	math_input.grab_focus()

func close_math_modal() -> void:
	math_modal.visible = false
	_sync_modal_state()

func _generate_math_problem() -> void:
	math_input.text = ""
	math_feedback_lbl.text = ""
	var kind = randi() % 5
	match kind:
		0:
			# Умножение + сложение/вычитание: a * b ± c
			var a = randi_range(6, 16)
			var b = randi_range(4, 9)
			var c = randi_range(12, 39)
			if randi() % 2 == 0:
				math_current_answer = a * b + c
				math_problem_lbl.text = "%d × %d + %d = ?" % [a, b, c]
			else:
				math_current_answer = a * b - c
				math_problem_lbl.text = "%d × %d − %d = ?" % [a, b, c]
		1:
			# Выражение со скобками
			if randi() % 2 == 0:
				var a = randi_range(14, 38)
				var b = randi_range(11, 29)
				var c = randi_range(3, 6)
				math_current_answer = (a + b) * c
				math_problem_lbl.text = "(%d + %d) × %d = ?" % [a, b, c]
			else:
				var c = randi_range(4, 9)
				var q = randi_range(6, 15)
				var b = randi_range(12, 35)
				var a = c * q + b
				math_current_answer = q
				math_problem_lbl.text = "(%d − %d) ÷ %d = ?" % [a, b, c]
		2:
			# Линейное уравнение: a*x ± b = rhs
			var a = randi_range(3, 8)
			var x = randi_range(4, 15)
			var b = randi_range(7, 29)
			math_current_answer = x
			if randi() % 2 == 0:
				var rhs = a * x + b
				math_problem_lbl.text = "%dx + %d = %d   →   x = ?" % [a, b, rhs]
			else:
				var rhs = a * x - b
				math_problem_lbl.text = "%dx − %d = %d   →   x = ?" % [a, b, rhs]
		3:
			# Проценты от числа
			var percents = [15, 20, 25, 30, 35, 40]
			var p = percents[randi() % percents.size()]
			var base = randi_range(4, 15) * 20
			math_current_answer = int((p * base) / 100)
			math_problem_lbl.text = "%d%% от %d = ?" % [p, base]
		4:
			# Квадрат числа ± число
			var a = randi_range(6, 13)
			var b = randi_range(13, 45)
			if randi() % 2 == 0:
				math_current_answer = a * a + b
				math_problem_lbl.text = "%d² + %d = ?" % [a, b]
			else:
				math_current_answer = a * a - b
				math_problem_lbl.text = "%d² − %d = ?" % [a, b]
	math_input.grab_focus()

func _submit_math_answer() -> void:
	var raw = math_input.text.strip_edges()
	if not raw.is_valid_int():
		math_feedback_lbl.text = "Введите целое число!"
		ProceduralAudio.play_sound(self, "switch_error")
		return
	var val = raw.to_int()
	if val == math_current_answer:
		ProceduralAudio.play_sound(self, "puzzle_success")
		close_math_modal()
		_activate_hint_beacon(math_pending_target)
	else:
		math_feedback_lbl.text = "❌ Неверно! Попробуйте ещё раз или нажмите «Другая задача»"
		ProceduralAudio.play_sound(self, "switch_error")
		math_input.select_all()
		math_input.grab_focus()

# --- 3D МАЯК И ЭКРАННЫЙ МАРКЕР ---

func _activate_hint_beacon(target: Dictionary) -> void:
	_clear_active_hint()
	active_hint_id = str(target.get("id", ""))
	active_hint_name = str(target.get("target_name", "Цель"))
	active_hint_text = str(target.get("hint_text", ""))
	active_hint_pos = target.get("target_pos", Vector3.ZERO)
	active_hint_timer = 90.0
	beacon_pulse_t = 0.0
	
	# Создаём 3D-луч света в небе и кольцо вокруг цели
	var root = get_tree().current_scene if get_tree().current_scene else get_tree().root
	beacon_node = Node3D.new()
	beacon_node.name = "HintBeacon3D"
	beacon_node.position = active_hint_pos
	root.add_child(beacon_node)
	
	var beam = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.18
	cyl.bottom_radius = 0.42
	cyl.height = 36.0
	var bmat = StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.85, 0.2, 0.32)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.82, 0.18)
	bmat.emission_energy_multiplier = 2.5
	beam.mesh = cyl
	beam.material_override = bmat
	beam.position.y = 18.0
	beacon_node.add_child(beam)
	
	beacon_ring = MeshInstance3D.new()
	var torus = TorusMesh.new()
	torus.inner_radius = 0.65
	torus.outer_radius = 0.85
	var rmat = StandardMaterial3D.new()
	rmat.albedo_color = Color(0.2, 0.95, 1.0, 0.85)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.emission_enabled = true
	rmat.emission = Color(0.2, 0.95, 1.0)
	rmat.emission_energy_multiplier = 3.0
	beacon_ring.mesh = torus
	beacon_ring.material_override = rmat
	beacon_ring.position.y = 0.5
	beacon_node.add_child(beacon_ring)
	
	guidance_banner.visible = true
	waypoint_panel.visible = true
	_update_beacon_and_waypoint()

func _clear_active_hint() -> void:
	active_hint_id = ""
	active_hint_timer = 0.0
	if beacon_node and is_instance_valid(beacon_node):
		beacon_node.queue_free()
	beacon_node = null
	beacon_ring = null
	if guidance_banner:
		guidance_banner.visible = false
	if waypoint_panel:
		waypoint_panel.visible = false

func _check_active_hint_completion() -> void:
	if active_hint_id.is_empty() or not quest_mgr:
		return
	var player = _get_player()
	var tasks = quest_mgr.get_remaining_tasks(player)
	for t in tasks:
		if str(t.get("id", "")) == active_hint_id:
			if t.get("done", false):
				_clear_active_hint()
				return
			# Обновляем позицию на случай если предмет подобрали (теперь цель — пьедестал/алтарь)
			var new_pos: Vector3 = t.get("target_pos", active_hint_pos)
			var new_name: String = str(t.get("target_name", active_hint_name))
			if new_name != active_hint_name:
				# Предмет подобран! Снимаем старый маяк
				_clear_active_hint()
				return
			active_hint_pos = new_pos
			if beacon_node and is_instance_valid(beacon_node):
				beacon_node.position = active_hint_pos
			return
	# Этап сменился
	_clear_active_hint()

func _update_beacon_and_waypoint() -> void:
	if beacon_ring and is_instance_valid(beacon_ring):
		beacon_ring.rotation.y += 0.06
		var s = 1.0 + sin(beacon_pulse_t * 4.0) * 0.18
		beacon_ring.scale = Vector3(s, s, s)
	
	var player = _get_player()
	var dist_m = 0
	if player:
		dist_m = int(round(player.global_position.distance_to(active_hint_pos)))
	
	var vp_size = get_viewport().get_visible_rect().size
	guidance_lbl.text = "🧭 МАЯК: %s (%d м) — %s" % [active_hint_name, dist_m, active_hint_text]
	guidance_banner.position.x = vp_size.x - guidance_banner.size.x - 24
	guidance_banner.position.y = 24
	
	var cam = get_viewport().get_camera_3d()
	if not cam:
		waypoint_panel.visible = false
		return
	
	var world_pt = active_hint_pos + Vector3(0, 1.4, 0)
	var behind = cam.is_position_behind(world_pt)
	var screen_pos = cam.unproject_position(world_pt)
	
	if behind:
		# Если цель сзади — переворачиваем к краю экрана
		screen_pos.x = vp_size.x - screen_pos.x
		screen_pos.y = vp_size.y - 48.0
	
	var margin = 48.0
	var clamped_x = clamp(screen_pos.x, margin, vp_size.x - margin)
	var clamped_y = clamp(screen_pos.y, margin, vp_size.y - margin)
	
	var arrow = "📍 "
	if behind:
		arrow = "▼ "
	elif screen_pos.x < margin:
		arrow = "◀ "
	elif screen_pos.x > vp_size.x - margin:
		arrow = "▶ "
	elif screen_pos.y < margin:
		arrow = "▲ "
	
	waypoint_lbl.text = "%s%s • %d м" % [arrow, active_hint_name, dist_m]
	waypoint_panel.visible = true
	waypoint_panel.position = Vector2(clamped_x - waypoint_panel.size.x * 0.5, clamped_y - waypoint_panel.size.y * 0.5)

# --- ОБРАБОТЧИКИ СИГНАЛОВ ---

func _on_quest_updated(data: Dictionary) -> void:
	if not title_lbl:
		return
	title_lbl.text = data.get("title", "")
	obj_lbl.text = data.get("objective", "")
	progress_lbl.text = data.get("progress_text", "")
	progress_bar.value = data.get("progress_ratio", 0.0)
	_refresh_checklist()
	_check_active_hint_completion()

func _on_interaction_prompt_changed(text: String) -> void:
	if not prompt_panel:
		return
	if text.is_empty() or is_modal_open:
		prompt_panel.visible = false
	else:
		prompt_lbl.text = text
		prompt_panel.visible = true
		var vp_size = get_viewport().get_visible_rect().size
		prompt_panel.position.x = (vp_size.x - prompt_panel.size.x) * 0.5
		prompt_panel.position.y = vp_size.y - 180

func _on_clue_shown(p_title: String, content: String) -> void:
	note_title_lbl.text = p_title
	note_body_lbl.text = content
	note_modal.visible = true
	_sync_modal_state()

func close_note() -> void:
	note_modal.visible = false
	_sync_modal_state()

func _on_riddle_requested(question: String, options: Array, _correct_index: int, callback: Callable) -> void:
	riddle_quest_lbl.text = question
	riddle_callback = callback
	for i in range(4):
		if i < options.size():
			riddle_btns[i].text = "%d) %s" % [i + 1, options[i]]
			riddle_btns[i].visible = true
		else:
			riddle_btns[i].visible = false
	riddle_modal.visible = true
	_sync_modal_state()

func _on_riddle_btn_pressed(btn_idx: int) -> void:
	riddle_modal.visible = false
	_sync_modal_state()
	if riddle_callback.is_valid():
		riddle_callback.call(btn_idx)

func _on_time_trial_started(duration: float) -> void:
	timer_panel.visible = true
	timer_lbl.text = "⏱️ СПРИНТ: %.1fs" % duration

func _on_time_trial_updated(time_left: float) -> void:
	if not timer_panel.visible:
		return
	timer_lbl.text = "⏱️ СПРИНТ: %.1fs" % time_left
	if time_left < 6.0:
		timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.2, 0.2))
	else:
		timer_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))

func _on_time_trial_ended(_success: bool) -> void:
	timer_panel.visible = false

func _on_victory() -> void:
	_clear_active_hint()
	victory_modal.visible = true
	_sync_modal_state()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.is_echo():
		if death_modal and death_modal.visible:
			if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
				_on_respawn_pressed()
				get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			if math_modal and math_modal.visible:
				close_math_modal()
				get_viewport().set_input_as_handled()
			elif note_modal and note_modal.visible:
				close_note()
				get_viewport().set_input_as_handled()
			elif riddle_modal and riddle_modal.visible:
				riddle_modal.visible = false
				_sync_modal_state()
				get_viewport().set_input_as_handled()
			elif victory_modal and victory_modal.visible:
				victory_modal.visible = false
				_sync_modal_state()
				get_viewport().set_input_as_handled()
		elif (event.keycode == KEY_H or event.physical_keycode == KEY_H) and not is_modal_open:
			open_math_help()
			get_viewport().set_input_as_handled()

# --- ХОРРОР HUD: УДЕРЖАНИЕ [E], ФОНАРИК, ВЫНОСЛИВОСТЬ, ВИНЬЕТКА ---

func _build_horror_hud() -> void:
	# Радиальная виньетка по краям экрана (темнеет и пульсирует при близости монстра)
	danger_overlay = ColorRect.new()
	danger_overlay.name = "DangerOverlay"
	danger_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	danger_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh = Shader.new()
	sh.code = "shader_type canvas_item;\nuniform float intensity : hint_range(0.0, 1.0) = 0.28;\nuniform float red_tint : hint_range(0.0, 1.0) = 0.0;\nvoid fragment() {\n\tvec2 uv = UV - vec2(0.5);\n\tfloat d = length(uv) * 1.45;\n\tfloat vig = smoothstep(0.32, 1.05, d) * intensity;\n\tvec3 col = mix(vec3(0.0, 0.0, 0.0), vec3(0.45, 0.02, 0.03), red_tint);\n\tCOLOR = vec4(col, clamp(vig, 0.0, 0.92));\n}"
	vignette_mat = ShaderMaterial.new()
	vignette_mat.shader = sh
	danger_overlay.material = vignette_mat
	add_child(danger_overlay)
	move_child(danger_overlay, 0)
	
	# Маленькая незаметная надпись DEV MODE: ON в углу экрана
	dev_mode_lbl = Label.new()
	dev_mode_lbl.name = "DevModeLabel"
	dev_mode_lbl.text = "DEV MODE: ON"
	dev_mode_lbl.visible = false
	dev_mode_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dev_mode_lbl.add_theme_font_size_override("font_size", 11)
	dev_mode_lbl.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65, 0.72))
	add_child(dev_mode_lbl)
	
	# Экран смерти после сцены поимки
	death_modal = PanelContainer.new()
	death_modal.name = "DeathModal"
	death_modal.visible = false
	death_modal.custom_minimum_size = Vector2(460, 230)
	var d_style = StyleBoxFlat.new()
	d_style.bg_color = Color(0.04, 0.01, 0.02, 0.96)
	d_style.set_corner_radius_all(12)
	d_style.border_width_left = 3
	d_style.border_width_right = 3
	d_style.border_width_top = 3
	d_style.border_width_bottom = 3
	d_style.border_color = Color(0.85, 0.1, 0.12)
	d_style.content_margin_left = 28
	d_style.content_margin_right = 28
	d_style.content_margin_top = 24
	d_style.content_margin_bottom = 24
	death_modal.add_theme_stylebox_override("panel", d_style)
	var dvbox = VBoxContainer.new()
	dvbox.add_theme_constant_override("separation", 16)
	var dtitle = Label.new()
	dtitle.text = "ВЫ ПОГИБЛИ"
	dtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dtitle.add_theme_font_size_override("font_size", 30)
	dtitle.add_theme_color_override("font_color", Color(0.95, 0.15, 0.15))
	dvbox.add_child(dtitle)
	var dsub = Label.new()
	dsub.text = "Оно услышало вас в темноте...\nПриседайте [C], берегите выносливость и не шумите рядом."
	dsub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dsub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dsub.add_theme_font_size_override("font_size", 13)
	dsub.add_theme_color_override("font_color", Color(0.82, 0.78, 0.8))
	dvbox.add_child(dsub)
	var retry_btn = Button.new()
	retry_btn.text = "Попробовать снова [Space / Enter]"
	retry_btn.custom_minimum_size = Vector2(260, 40)
	retry_btn.pressed.connect(_on_respawn_pressed)
	dvbox.add_child(retry_btn)
	death_modal.add_child(dvbox)
	add_child(death_modal)
	
	caught_lbl = Label.new()
	caught_lbl.text = "ВАС НАШЛИ..."
	caught_lbl.visible = false
	caught_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caught_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caught_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caught_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	caught_lbl.add_theme_font_size_override("font_size", 42)
	caught_lbl.add_theme_color_override("font_color", Color(0.95, 0.15, 0.15, 0.95))
	add_child(caught_lbl)
	
	# Панель прогресса долгого удержания [E] (по центру экрана)
	hold_panel = PanelContainer.new()
	hold_panel.name = "HoldInteractPanel"
	hold_panel.visible = false
	hold_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_panel.custom_minimum_size = Vector2(360, 62)
	var h_style = StyleBoxFlat.new()
	h_style.bg_color = Color(0.06, 0.07, 0.1, 0.92)
	h_style.set_corner_radius_all(10)
	h_style.border_width_left = 2
	h_style.border_width_right = 2
	h_style.border_width_top = 2
	h_style.border_width_bottom = 2
	h_style.border_color = Color(1.0, 0.55, 0.15)
	h_style.content_margin_left = 14
	h_style.content_margin_right = 14
	h_style.content_margin_top = 8
	h_style.content_margin_bottom = 8
	hold_panel.add_theme_stylebox_override("panel", h_style)
	
	var hvbox = VBoxContainer.new()
	hvbox.add_theme_constant_override("separation", 5)
	hold_lbl = Label.new()
	hold_lbl.text = "Удерживайте [E]... (отпустите, чтобы убежать!)"
	hold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hold_lbl.add_theme_font_size_override("font_size", 12)
	hold_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	hvbox.add_child(hold_lbl)
	
	hold_bar = ProgressBar.new()
	hold_bar.custom_minimum_size = Vector2(320, 14)
	hold_bar.max_value = 1.0
	hold_bar.value = 0.0
	hold_bar.show_percentage = false
	var hb_fill = StyleBoxFlat.new()
	hb_fill.bg_color = Color(1.0, 0.45, 0.15)
	hb_fill.set_corner_radius_all(4)
	hold_bar.add_theme_stylebox_override("fill", hb_fill)
	hvbox.add_child(hold_bar)
	hold_panel.add_child(hvbox)
	add_child(hold_panel)
	
	# Панель ресурсов (снизу слева): Фонарик и Выносливость
	resource_panel = PanelContainer.new()
	resource_panel.name = "HorrorResourcePanel"
	resource_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resource_panel.custom_minimum_size = Vector2(230, 74)
	var r_style = StyleBoxFlat.new()
	r_style.bg_color = Color(0.06, 0.08, 0.12, 0.84)
	r_style.set_corner_radius_all(8)
	r_style.border_width_left = 3
	r_style.border_color = Color(0.9, 0.72, 0.2)
	r_style.content_margin_left = 12
	r_style.content_margin_right = 12
	r_style.content_margin_top = 8
	r_style.content_margin_bottom = 8
	resource_panel.add_theme_stylebox_override("panel", r_style)
	
	var rvbox = VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 5)
	
	var bat_lbl = Label.new()
	bat_lbl.text = "🔦 Фонарик [F] / Зарядка [R]"
	bat_lbl.add_theme_font_size_override("font_size", 11)
	bat_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
	rvbox.add_child(bat_lbl)
	
	battery_bar = ProgressBar.new()
	battery_bar.custom_minimum_size = Vector2(200, 8)
	battery_bar.max_value = 100.0
	battery_bar.value = 100.0
	battery_bar.show_percentage = false
	var bf = StyleBoxFlat.new()
	bf.bg_color = Color(1.0, 0.84, 0.2)
	bf.set_corner_radius_all(3)
	battery_bar.add_theme_stylebox_override("fill", bf)
	rvbox.add_child(battery_bar)
	
	var sta_lbl = Label.new()
	sta_lbl.text = "🫁 Выносливость (тише в приседе [C])"
	sta_lbl.add_theme_font_size_override("font_size", 11)
	sta_lbl.add_theme_color_override("font_color", Color(0.7, 0.92, 1.0))
	rvbox.add_child(sta_lbl)
	
	stamina_bar = ProgressBar.new()
	stamina_bar.custom_minimum_size = Vector2(200, 8)
	stamina_bar.max_value = 100.0
	stamina_bar.value = 100.0
	stamina_bar.show_percentage = false
	var sf = StyleBoxFlat.new()
	sf.bg_color = Color(0.25, 0.85, 0.95)
	sf.set_corner_radius_all(3)
	stamina_bar.add_theme_stylebox_override("fill", sf)
	rvbox.add_child(stamina_bar)
	
	resource_panel.add_child(rvbox)
	add_child(resource_panel)

func _update_horror_hud() -> void:
	var vp_size = get_viewport().get_visible_rect().size
	if resource_panel:
		resource_panel.position = Vector2(24, vp_size.y - resource_panel.size.y - 24)
	
	var player = _get_player()
	if player:
		if battery_bar and "flashlight_battery" in player:
			battery_bar.value = player.flashlight_battery
		if stamina_bar and "stamina" in player:
			stamina_bar.value = player.stamina
		if hold_panel and "hold_progress" in player and "hold_target" in player:
			if player.hold_target != null and player.hold_progress > 0.0:
				hold_panel.visible = true
				hold_bar.value = clamp(player.hold_progress, 0.0, 1.0)
				hold_panel.position = Vector2((vp_size.x - hold_panel.size.x) * 0.5, vp_size.y * 0.58)
			else:
				hold_panel.visible = false
	
	if dev_mode_lbl:
		dev_mode_lbl.position = Vector2(vp_size.x - 118, vp_size.y - 26)
	
	if vignette_mat and HorrorDirector.instance:
		var is_dev = HorrorDirector.instance.dev_mode
		var d = HorrorDirector.instance.current_danger
		var is_caught = HorrorDirector.instance.is_in_catch_sequence
		if is_dev and not is_caught:
			vignette_mat.set_shader_parameter("intensity", 0.0)
		else:
			var pulse = 0.12 * sin(Time.get_ticks_msec() * 0.013) if d > 0.30 else 0.0
			var vig = clamp(0.32 + d * 0.55 + pulse, 0.25, 0.95)
			if is_caught:
				vig = 0.95
			vignette_mat.set_shader_parameter("intensity", vig)
			vignette_mat.set_shader_parameter("red_tint", clamp(d * 1.15 if not is_caught else 1.0, 0.0, 1.0))
		if caught_lbl:
			caught_lbl.visible = false

func _on_dev_mode_changed(enabled: bool) -> void:
	if dev_mode_lbl:
		dev_mode_lbl.visible = enabled

func _on_death_screen_requested() -> void:
	if death_modal:
		var vp_size = get_viewport().get_visible_rect().size
		death_modal.position = (vp_size - death_modal.custom_minimum_size) * 0.5
		death_modal.visible = true
		_sync_modal_state()

func _on_respawn_pressed() -> void:
	if death_modal:
		death_modal.visible = false
	if HorrorDirector.instance:
		HorrorDirector.instance.respawn_after_death()
	_sync_modal_state()
