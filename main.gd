extends Control

var content_container: PanelContainer
var current_view_node: Node = null
var nav_buttons: Dictionary = {}
var esc_modal: Control = null
var tutorial_overlay: TutorialOverlay
var financial_alert_dialog: Window

var views = {
	"dashboard": preload("res://views/dashboard_view.gd"),
	"race": preload("res://views/race_view.gd"),
	"dev": preload("res://views/dev_view.gd"),
	"market": preload("res://views/market_view.gd"),
	"editor": preload("res://views/editor_view.gd"),
	"team": preload("res://views/team_view.gd"),
	"history": preload("res://views/history_view.gd")
}

# Configura o tipo de jogo selecionado na tela inicial
func start_game_mode(selected_mode: String) -> void:
	Database.reset_database(selected_mode)
	
	if Database.game_mode == "observer":
		# No Modo Observador, limpa a equipe criada pelo jogador para manter apenas as 11 equipes oficiais
		Database.user_team = {}
		
		# Filtra a lista de equipes para remover a 12ª equipe
		var clean_teams: Array = []
		for t in Database.teams:
			if not t.get("is_custom", false) and str(t.get("Nome", "")) != "Apex Grand Prix":
				clean_teams.append(t)
		Database.teams = clean_teams
	else:
		# No Modo Manager, inicializa a 12ª equipe do jogador caso não exista
		if Database.user_team.is_empty():
			Database._create_default_user_team()
			
	# Carrega o Dashboard da temporada
	switch_view("dashboard")

func _ready() -> void:
	MusicManager.play_dashboard_music()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var bg_style = StyleBoxFlat.new()
	bg_style.bg_color = Color("#0c0d0e")
	add_theme_stylebox_override("panel", bg_style)

	if not Database.manager_capital_injection_suggested.is_connected(_on_manager_capital_injection_suggested):
		Database.manager_capital_injection_suggested.connect(_on_manager_capital_injection_suggested)
	if not Database.manager_bankruptcy_declared.is_connected(_on_manager_bankruptcy_declared):
		Database.manager_bankruptcy_declared.connect(_on_manager_bankruptcy_declared)
	
	setup_layout()
	
	var start_view = Database.current_view if Database.current_view != "" else "dashboard"
	
	if Database.has_signal("language_changed") and not Database.language_changed.is_connected(_on_language_changed):
		Database.language_changed.connect(_on_language_changed)
	
	switch_view(start_view)
	Database.check_manager_bankruptcy(true)

func _on_language_changed() -> void:
	var active_view := Database.current_view
	setup_layout()
	switch_view(active_view)

func setup_layout() -> void:
	# Limpa filhos anteriores da sidebar ao trocar o idioma
	nav_buttons.clear()
	for c in get_children():
		c.queue_free()

	var main_hbox = HBoxContainer.new()
	main_hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_hbox.add_theme_constant_override("separation", 0)
	add_child(main_hbox)
	
	var sidebar = PanelContainer.new()
	sidebar.custom_minimum_size.x = 240
	var sidebar_style = StyleBoxFlat.new()
	sidebar_style.bg_color = Color("#121417")
	sidebar_style.border_width_right = 2
	sidebar_style.border_color = Color("#ef4444")
	sidebar.add_theme_stylebox_override("panel", sidebar_style)
	main_hbox.add_child(sidebar)
	
	var sidebar_vbox = VBoxContainer.new()
	sidebar_vbox.add_theme_constant_override("separation", 10)
	sidebar.add_child(sidebar_vbox)
	
	# --- LOGO DO JOGO NO LUGAR DO TEXTO ---
	var logo_texture = TextureRect.new()
	logo_texture.texture = load("res://apexlogo.png.jpg")
	logo_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_texture.custom_minimum_size = Vector2(210, 90)
	sidebar_vbox.add_child(logo_texture)
	
	var nav_items = [
		{"label": Database.tr_text("NAV_DASHBOARD"), "view": "dashboard"},
		{"label": Database.tr_text("NAV_RACE"), "view": "race"},
		{"label": Database.tr_text("NAV_DEV"), "view": "dev"},
		{"label": Database.tr_text("NAV_MARKET"), "view": "market"}
	]
	if str(Database.game_mode) == "manager":
		nav_items.append({"label": Database.tr_text("NAV_TEAM"), "view": "team"})
	else:
		nav_items.append({"label": Database.tr_text("NAV_EDITOR"), "view": "editor"})
	nav_items.append({"label": Database.tr_text("NAV_HISTORY"), "view": "history"})
	
	for item in nav_items:
		var btn = Button.new()
		btn.text = "  " + item["label"]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size.y = 40
		btn.add_theme_color_override("font_color", Color("#e2e8f0"))
		btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
		btn.add_theme_font_size_override("font_size", 14)
		
		var view_target = item["view"]
		nav_buttons[view_target] = btn
		btn.pressed.connect(switch_view.bind(view_target))
		sidebar_vbox.add_child(btn)
	
	sidebar_vbox.add_child(HSeparator.new())

	# Botão Salvar Jogo
	var btn_save = Button.new()
	btn_save.text = "  " + Database.tr_text("NAV_SAVE")
	btn_save.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_save.custom_minimum_size.y = 40
	btn_save.flat = true
	btn_save.add_theme_color_override("font_color", Color("#22c55e"))
	btn_save.add_theme_font_size_override("font_size", 14)
	btn_save.pressed.connect(_on_save_game_pressed)
	sidebar_vbox.add_child(btn_save)

	var btn_menu = Button.new()
	btn_menu.text = "  " + Database.tr_text("NAV_MAIN_MENU")
	btn_menu.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_menu.custom_minimum_size.y = 40
	btn_menu.flat = true
	btn_menu.add_theme_color_override("font_color", Color("#f59e0b"))
	btn_menu.add_theme_font_size_override("font_size", 14)
	btn_menu.pressed.connect(func():
		_show_esc_pause_modal()
	)
	sidebar_vbox.add_child(btn_menu)
		
	content_container = PanelContainer.new()
	content_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	var margin_container = MarginContainer.new()
	margin_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin_container.add_theme_constant_override("margin_left", 20)
	margin_container.add_theme_constant_override("margin_top", 15)
	margin_container.add_theme_constant_override("margin_right", 20)
	margin_container.add_theme_constant_override("margin_bottom", 15)
	
	var content_style = StyleBoxFlat.new()
	content_style.bg_color = Color("#0c0d0e", 0.0)
	content_container.add_theme_stylebox_override("panel", content_style)
	
	content_container.add_child(margin_container)
	main_hbox.add_child(content_container)

# Função auxiliar para garantir que o nome da equipe nunca retorne vazio
func _get_safe_team_name(team_dict: Dictionary) -> String:
	if team_dict.has("nome") and str(team_dict["nome"]).strip_edges() != "":
		return str(team_dict["nome"])
	elif team_dict.has("Nome") and str(team_dict["Nome"]).strip_edges() != "":
		return str(team_dict["Nome"])
	return "Equipe"

func update_sidebar_active_tab(active_view: String) -> void:
	var style_active = StyleBoxFlat.new()
	style_active.bg_color = Color("#000000")
	style_active.border_color = Color("#ef4444")
	style_active.border_width_left = 4
	style_active.border_width_top = 0
	style_active.border_width_right = 0
	style_active.border_width_bottom = 0
	style_active.set_corner_radius_all(4)

	var style_inactive = StyleBoxFlat.new()
	style_inactive.bg_color = Color(0, 0, 0, 0)

	for view_name in nav_buttons.keys():
		var btn: Button = nav_buttons[view_name]
		if view_name == active_view:
			btn.add_theme_stylebox_override("normal", style_active)
			btn.add_theme_stylebox_override("hover", style_active)
			btn.add_theme_stylebox_override("pressed", style_active)
			btn.add_theme_stylebox_override("focus", style_active)
			btn.add_theme_color_override("font_color", Color("#ffffff"))
		else:
			btn.add_theme_stylebox_override("normal", style_inactive)
			btn.add_theme_stylebox_override("hover", style_inactive)
			btn.add_theme_stylebox_override("pressed", style_inactive)
			btn.add_theme_stylebox_override("focus", style_inactive)
			btn.add_theme_color_override("font_color", Color("#94a3b8"))

func switch_view(view_name: String) -> void:
	if view_name == "dashboard" and Database.game_mode == "manager" \
	and Database.has_completed_season and Database.current_session == "manager_offseason":
		Database.current_view = "preseason"
		call_deferred("_open_manager_offseason")
		return

	if not views.has(view_name):
		push_error("Tela desconhecida: %s" % view_name)
		return
	if content_container == null or content_container.get_child_count() == 0:
		push_error("Não foi possível trocar de tela: o contêiner principal ainda não está pronto.")
		return

	Database.current_view = view_name
	
	update_sidebar_active_tab(view_name)
	
	var margin_node := content_container.get_child(0)
	if is_instance_valid(current_view_node):
		current_view_node.queue_free()

	current_view_node = views[view_name].new()
	if current_view_node.has_signal("request_advance_gp"):
		current_view_node.request_advance_gp.connect(_advance_gp)
	margin_node.add_child(current_view_node)
	call_deferred("_try_start_tutorial", view_name)
func _try_start_tutorial(view_name: String) -> void:
	if not Database.tutorial_enabled \
	or bool(Database.tutorial_completed_screens.get(view_name, false)) \
	or is_instance_valid(tutorial_overlay):
		return

	await get_tree().process_frame
	if view_name != Database.current_view or not is_instance_valid(current_view_node):
		return

	var tutorial_steps: Array[Dictionary] = []
	var navigation_text := {
		"dashboard": "TUTORIAL_DASHBOARD",
		"race": "TUTORIAL_RACE_NAV",
		"dev": "TUTORIAL_DEV",
		"market": "TUTORIAL_MARKET",
		"history": "TUTORIAL_HISTORY",
		"editor": "TUTORIAL_EDITOR",
		"team": "TUTORIAL_TEAM"
	}
	var navigation_button := nav_buttons.get(view_name) as Control
	if is_instance_valid(navigation_button) and navigation_text.has(view_name):
		tutorial_steps.append({
			"target": navigation_button,
			"text": Database.tr_text(navigation_text[view_name]) if Database.has_method("tr_text") else str(navigation_text[view_name])
		})

	if current_view_node.has_method("get_tutorial_steps"):
		var view_steps: Variant = current_view_node.call("get_tutorial_steps")
		if view_steps is Array:
			for step in view_steps:
				if not (step is Dictionary):
					continue
				var step_target: Variant = step.get("target")
				if step_target is Control and is_instance_valid(step_target):
					tutorial_steps.append(step)

	if tutorial_steps.is_empty():
		return

	Database.tutorial_completed_screens[view_name] = true
	var tutorial_script := preload("res://components/tutorial_overlay.gd")
	tutorial_overlay = tutorial_script.new()
	add_child(tutorial_overlay)
	tutorial_overlay.tutorial_finished.connect(_on_tutorial_finished)
	tutorial_overlay.start_tutorial(tutorial_steps)

func _on_tutorial_finished() -> void:
	tutorial_overlay = null

func _open_manager_offseason() -> void:
	var scene_error := get_tree().change_scene_to_file("res://views/pre_season_view.tscn")
	if scene_error != OK:
		push_error("Não foi possível abrir a criação da equipe para a nova temporada. Erro: %d" % scene_error)

func _advance_gp() -> void:
	Database.process_ai_team_upgrades()
	if Database.current_gp >= Database.tracks.size():
		Database.end_season_and_advance_year()
	else:
		Database.current_gp += 1
		
	Database.race_finished = false
	Database.active_engine = null
	Database.active_engine_state.clear()
	switch_view("dashboard")

func _on_save_game_pressed() -> void:
	var modal = SaveSlotModal.new()
	modal.open_modal(self, SaveSlotModal.Mode.SAVE, func():
		_show_bottom_popup("💾 Jogo salvo com sucesso!")
	)

func _on_auto_save_shortcut() -> void:
	if not Database.has_active_save:
		_show_bottom_popup(Database.tr_text("HOTKEY_NO_ACTIVE_SAVE"), Color("#f59e0b"))
		return
	if Database.save_auto_save():
		_show_bottom_popup(Database.tr_text("HOTKEY_AUTOSAVE_COMPLETE"))
	else:
		_show_bottom_popup(Database.tr_text("HOTKEY_AUTOSAVE_FAILED"), Color("#ef4444"))

func _show_bottom_popup(msg: String, accent_color: Color = Color("#22c55e")) -> void:
	var old_popup = get_node_or_null("SaveToastPopup")
	if old_popup:
		old_popup.queue_free()
		
	var popup = PanelContainer.new()
	popup.name = "SaveToastPopup"
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.11, 0.16, 0.95)
	style.border_width_left = 4
	style.border_color = accent_color
	style.set_corner_radius_all(6)
	style.shadow_size = 14
	style.shadow_color = Color(0, 0, 0, 0.5)
	popup.add_theme_stylebox_override("panel", style)
	
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	
	var lbl = Label.new()
	lbl.text = msg
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	margin.add_child(lbl)
	popup.add_child(margin)
	
	add_child(popup)
	
	var vp_size = get_viewport_rect().size
	var popup_size = popup.get_combined_minimum_size()
	var target_x = vp_size.x - popup_size.x - 24
	var target_y = vp_size.y - popup_size.y - 24
	var start_x = vp_size.x + 30
	
	popup.position = Vector2(start_x, target_y)
	popup.modulate.a = 0.0
	
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position:x", target_x, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(popup, "modulate:a", 1.0, 0.25)
	
	var sequence = create_tween()
	sequence.tween_interval(5.0)
	sequence.tween_property(popup, "modulate:a", 0.0, 0.4)
	sequence.tween_callback(popup.queue_free)

# --- CAPTURA E MODAL DE TECLA ESC ---

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if key_event.keycode != KEY_SPACE:
		return
	if _is_text_entry_focused():
		return
	if not is_instance_valid(current_view_node) \
	or not current_view_node.has_method("handle_keyboard_shortcut"):
		return

	var focused_control := get_viewport().gui_get_focus_owner()
	if focused_control != null and not current_view_node.is_ancestor_of(focused_control):
		return
	if key_event.pressed and not key_event.echo:
		var shortcut_handled: bool = bool(
			current_view_node.call("handle_keyboard_shortcut", key_event)
		)
		if not shortcut_handled:
			return
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		if _is_text_entry_focused():
			if key_event.is_action_pressed("ui_cancel"):
				if is_instance_valid(esc_modal):
					_close_esc_modal()
				else:
					_show_esc_pause_modal()
				get_viewport().set_input_as_handled()
			return

		if (key_event.keycode in [KEY_1, KEY_2] \
		or key_event.physical_keycode in [KEY_1, KEY_2]) \
		and is_instance_valid(current_view_node) \
		and current_view_node.has_method("handle_keyboard_shortcut") \
		and current_view_node.call("handle_keyboard_shortcut", key_event):
			get_viewport().set_input_as_handled()
			return

		if key_event.ctrl_pressed and key_event.keycode == KEY_S:
			_on_save_game_pressed()
			get_viewport().set_input_as_handled()
			return

		if key_event.is_action_pressed("tab_dashboard"):
			switch_view("dashboard")
		elif key_event.is_action_pressed("tab_race"):
			switch_view("race")
		elif key_event.is_action_pressed("tab_dev"):
			switch_view("dev")
		elif key_event.is_action_pressed("tab_market"):
			switch_view("market")
		elif key_event.is_action_pressed("tab_editor"):
			switch_view("team" if Database.game_mode == "manager" else "editor")
		elif key_event.is_action_pressed("tab_history"):
			switch_view("history")
		elif key_event.keycode == KEY_S:
			_on_auto_save_shortcut()
		elif is_instance_valid(current_view_node) \
		and current_view_node.has_method("handle_keyboard_shortcut") \
		and current_view_node.call("handle_keyboard_shortcut", key_event):
			get_viewport().set_input_as_handled()
			return
		elif key_event.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			if _scroll_current_view(key_event.keycode):
				get_viewport().set_input_as_handled()
				return

		if key_event.is_action_pressed("ui_cancel"):
			if is_instance_valid(esc_modal):
				_close_esc_modal()
			else:
				_show_esc_pause_modal()
			get_viewport().set_input_as_handled()
			return

		if key_event.is_action_pressed("tab_dashboard") \
		or key_event.is_action_pressed("tab_race") \
		or key_event.is_action_pressed("tab_dev") \
		or key_event.is_action_pressed("tab_market") \
		or key_event.is_action_pressed("tab_editor") \
		or key_event.is_action_pressed("tab_history") \
		or key_event.keycode == KEY_S:
			get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(esc_modal):
			_close_esc_modal()
		else:
			_show_esc_pause_modal()

func _is_text_entry_focused() -> bool:
	var focused_control := get_viewport().gui_get_focus_owner()
	return focused_control is LineEdit or focused_control is TextEdit

func _scroll_current_view(keycode: int) -> bool:
	if not is_instance_valid(current_view_node):
		return false
	var scroll_containers := find_children("*", "ScrollContainer", true, false)
	var mouse_position := get_viewport().get_mouse_position()
	var candidates: Array[ScrollContainer] = []
	for node in scroll_containers:
		if node is ScrollContainer and node.is_visible_in_tree():
			candidates.append(node)
	candidates.sort_custom(func(a: ScrollContainer, b: ScrollContainer) -> bool:
		return a.get_global_rect().has_point(mouse_position) \
			and not b.get_global_rect().has_point(mouse_position)
	)
	for scroll_container in candidates:
		var horizontal := keycode in [KEY_LEFT, KEY_RIGHT]
		var bar: Range = scroll_container.get_h_scroll_bar() if horizontal else scroll_container.get_v_scroll_bar()
		var maximum := maxf(0.0, bar.max_value - bar.page)
		if maximum <= 0.0:
			continue
		var direction := -1.0 if keycode in [KEY_UP, KEY_LEFT] else 1.0
		bar.value = clampf(bar.value + direction * maxf(120.0, bar.page * 0.75), 0.0, maximum)
		return true
	return false

func _show_esc_pause_modal() -> void:
	_close_esc_modal()

	esc_modal = ColorRect.new()
	esc_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	esc_modal.color = Color(0, 0, 0, 0.8)
	add_child(esc_modal)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	esc_modal.add_child(center)

	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(400, 210)

	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.11, 0.16, 0.98)
	style.border_width_top = 3
	style.border_color = Color("#ef4444")
	style.set_corner_radius_all(6)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 20
	card.add_theme_stylebox_override("panel", style)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)

	var lbl_title = Label.new()
	lbl_title.text = Database.tr_text("PAUSE_MENU_TITLE")
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.add_theme_font_size_override("font_size", 16)
	lbl_title.add_theme_color_override("font_color", Color("#ef4444"))
	vbox.add_child(lbl_title)

	var lbl_msg = Label.new()
	lbl_msg.text = Database.tr_text("PAUSE_MENU_PROMPT")
	lbl_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_msg.add_theme_font_size_override("font_size", 13)
	lbl_msg.add_theme_color_override("font_color", Color("#cbd5e1"))
	vbox.add_child(lbl_msg)

	var btn_vbox = VBoxContainer.new()
	btn_vbox.add_theme_constant_override("separation", 10)

	var btn_hbox_actions = HBoxContainer.new()
	btn_hbox_actions.add_theme_constant_override("separation", 12)

	# Botão 1: Voltar ao Menu
	var btn_menu = Button.new()
	btn_menu.text = Database.tr_text("PAUSE_RETURN_MAIN")
	btn_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_menu.custom_minimum_size.y = 38
	btn_menu.add_theme_font_size_override("font_size", 12)

	var style_menu = StyleBoxFlat.new()
	style_menu.bg_color = Color(0.8, 0.15, 0.15, 1.0)
	style_menu.set_corner_radius_all(4)
	btn_menu.add_theme_stylebox_override("normal", style_menu)

	btn_menu.pressed.connect(func():
		_close_esc_modal()
		Database.current_view = "main_menu"
		Database.active_engine = null
		call_deferred("_return_to_main_menu_scene")
	)

	# Botão 2: Ver Opções
	var btn_options = Button.new()
	btn_options.text = Database.tr_text("PAUSE_OPTIONS")
	btn_options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_options.custom_minimum_size.y = 38
	btn_options.add_theme_font_size_override("font_size", 12)

	var style_options = StyleBoxFlat.new()
	style_options.bg_color = Color(0.18, 0.22, 0.30, 1.0)
	style_options.set_corner_radius_all(4)
	btn_options.add_theme_stylebox_override("normal", style_options)

	btn_options.pressed.connect(func():
		_close_esc_modal()
		var options_script = preload("res://views/options_view.gd")
		var options_node = options_script.new()
		add_child(options_node)
	)

	btn_hbox_actions.add_child(btn_menu)
	btn_hbox_actions.add_child(btn_options)
	btn_vbox.add_child(btn_hbox_actions)

	# Botão 3: Continuar Jogando
	var btn_cancel = Button.new()
	btn_cancel.text = Database.tr_text("PAUSE_CONTINUE")
	btn_cancel.custom_minimum_size.y = 32
	btn_cancel.add_theme_font_size_override("font_size", 11)

	var style_cancel = StyleBoxFlat.new()
	style_cancel.bg_color = Color(0.12, 0.15, 0.22, 0.8)
	style_cancel.set_corner_radius_all(4)
	btn_cancel.add_theme_stylebox_override("normal", style_cancel)

	btn_cancel.pressed.connect(_close_esc_modal)
	btn_vbox.add_child(btn_cancel)

	vbox.add_child(btn_vbox)
	margin.add_child(vbox)
	card.add_child(margin)
	center.add_child(card)

func _close_esc_modal() -> void:
	if is_instance_valid(esc_modal):
		esc_modal.queue_free()
		esc_modal = null

func _return_to_main_menu_scene() -> void:
	var scene_error := get_tree().change_scene_to_file("res://views/main_menu_view.tscn")
	if scene_error != OK:
		push_error("Não foi possível voltar ao menu principal. Erro: %d" % scene_error)

func _on_manager_capital_injection_suggested(team_name: String, cash_millions: float) -> void:
	if Database.game_mode != "manager":
		return
	if is_instance_valid(financial_alert_dialog):
		return
	var dialog := _create_financial_alert_window(
		Database.tr_text("FINANCIAL_CRISIS_TITLE"),
		ApexUITheme.FINANCIAL_WARNING_COLOR
	)
	financial_alert_dialog = dialog
	dialog.tree_exited.connect(_clear_financial_alert_dialog.bind(dialog))
	dialog.close_requested.connect(dialog.queue_free)

	var message := Label.new()
	message.text = Database.tr_text("FINANCIAL_CRISIS_MESSAGE") % [
		team_name, _format_financial_balance(cash_millions)
	]
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog.get_node("Panel/Margin/Content").add_child(message)

	var description := Label.new()
	description.text = Database.tr_text("TEAM_TAB_CAPITAL_DESC")
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog.get_node("Panel/Margin/Content").add_child(description)

	var amount_input := SpinBox.new()
	amount_input.min_value = 10.0
	amount_input.max_value = 50.0
	amount_input.step = 1.0
	amount_input.value = 10.0
	amount_input.suffix = "M"
	dialog.get_node("Panel/Margin/Content").add_child(amount_input)

	var actions := HBoxContainer.new()
	var inject_button := Button.new()
	inject_button.text = Database.tr_text("TEAM_TAB_CAPITAL_CONFIRM")
	inject_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inject_button.pressed.connect(func():
		if not Database.inject_team_capital(amount_input.value):
			push_warning("A injeção não foi realizada. Verifique a disponibilidade do recurso.")
			return
		dialog.queue_free()
		if is_instance_valid(current_view_node) and current_view_node.has_method("build_ui"):
			current_view_node.build_ui()
	)
	actions.add_child(inject_button)

	var dismiss_button := Button.new()
	dismiss_button.text = Database.tr_text("FINANCIAL_CRISIS_DISMISS")
	dismiss_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dismiss_button.pressed.connect(dialog.queue_free)
	actions.add_child(dismiss_button)
	dialog.get_node("Panel/Margin/Content").add_child(actions)

	get_tree().root.add_child(dialog)
	dialog.popup_centered()

func _on_manager_bankruptcy_declared(team_name: String, cash_millions: float) -> void:
	if Database.game_mode != "manager":
		return
	if is_instance_valid(financial_alert_dialog):
		financial_alert_dialog.queue_free()
	get_tree().paused = true
	var dialog := _create_financial_alert_window(
		Database.tr_text("FINANCIAL_BANKRUPTCY_TITLE"),
		ApexUITheme.BANKRUPTCY_ALERT_COLOR
	)
	financial_alert_dialog = dialog
	dialog.tree_exited.connect(_clear_financial_alert_dialog.bind(dialog))
	dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	dialog.close_requested.connect(_prevent_bankruptcy_dialog_close)

	var message := Label.new()
	message.text = Database.tr_text("FINANCIAL_BANKRUPTCY_MESSAGE") % [team_name, absf(cash_millions)]
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog.get_node("Panel/Margin/Content").add_child(message)

	var restart_button := Button.new()
	restart_button.text = Database.tr_text("FINANCIAL_BANKRUPTCY_NEW_GAME")
	restart_button.custom_minimum_size.y = 40
	restart_button.pressed.connect(func():
		dialog.queue_free()
		get_tree().paused = false
		Database.active_engine = null
		Database.active_engine_state.clear()
		Database.current_view = "main_menu"
		var scene_error := get_tree().change_scene_to_file("res://views/main_menu_view.tscn")
		if scene_error != OK:
			push_error("Não foi possível voltar ao menu principal após a falência. Erro: %d" % scene_error)
	)
	dialog.get_node("Panel/Margin/Content").add_child(restart_button)

	get_tree().root.add_child(dialog)
	dialog.popup_centered()

func _create_financial_alert_window(title_text: String, accent_color: Color) -> Window:
	var dialog := Window.new()
	dialog.title = title_text
	dialog.size = Vector2i(560, 320)
	dialog.exclusive = true
	dialog.process_mode = Node.PROCESS_MODE_ALWAYS

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 14)

	var title := Label.new()
	title.text = title_text
	title.add_theme_color_override("font_color", accent_color)
	title.add_theme_font_size_override("font_size", 18)
	content.add_child(title)
	margin.add_child(content)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", ApexUITheme.create_financial_alert_style(accent_color))
	panel.add_child(margin)
	dialog.add_child(panel)
	return dialog

func _clear_financial_alert_dialog(dialog: Window) -> void:
	if financial_alert_dialog == dialog:
		financial_alert_dialog = null

func _prevent_bankruptcy_dialog_close() -> void:
	pass

func _format_financial_balance(balance_millions: float) -> String:
	if balance_millions < 0.0:
		return "-$%.1fM" % absf(balance_millions)
	return "$%.1fM" % balance_millions
