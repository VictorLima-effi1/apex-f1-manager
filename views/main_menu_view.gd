extends Control

var title_node: Label
var subtitle_node: Label
var button_container: VBoxContainer
var active_modal: Control = null

# Referências para tradução dinâmica
var btn_new: Button
var btn_load: Button
var btn_opts: Button
var btn_exit: Button

func _ready() -> void:
	MusicManager.play_main_menu_music()
	if Database.has_signal("language_changed"):
		if not Database.language_changed.is_connected(_update_texts):
			Database.language_changed.connect(_update_texts)
	
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply_saved_settings()
	build_ui()
	_animate_menu_entrance()
	_add_splash_text_to_menu()
	_set_splash_visible(true)

func _set_splash_visible(is_visible: bool) -> void:
	if not is_instance_valid(splash_label):
		return

	splash_label.visible = is_visible

	# Pausa ou retoma o Tween para não gastar processamento escondido
	if is_instance_valid(splash_pulse_tween):
		if is_visible:
			splash_pulse_tween.play()
		else:
			splash_pulse_tween.pause()

func _apply_saved_settings() -> void:
	var window = get_window()
	window.content_scale_factor = Database.ui_scale
	
	match Database.window_mode_index:
		0:
			window.mode = Window.MODE_WINDOWED
			window.borderless = false
		1:
			window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		2:
			window.mode = Window.MODE_WINDOWED
			window.borderless = true
	
	if Database.window_mode_index != 1:
		match Database.aspect_index:
			0: window.size = Vector2i(1920, 1080)
			1: window.size = Vector2i(1920, 1200)
			2: window.size = Vector2i(2560, 1080)
			3: window.size = Vector2i(1440, 1080)

func _input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.ctrl_pressed and (key_event.keycode == KEY_D or key_event.physical_keycode == KEY_D) \
	and not is_instance_valid(active_modal):
		_set_splash_visible(false)
		_show_debug_password_modal()
		get_viewport().set_input_as_handled()

func _show_debug_password_modal() -> void:
	active_modal = ColorRect.new()
	active_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.color = Color(0, 0, 0, 0.82)
	active_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(active_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(380, 210)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.12, 0.98)
	style.border_width_top = 4
	style.border_color = Color("#ef4444")
	style.set_corner_radius_all(8)
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	card.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)

	var title := Label.new()
	title.text = "MODO DE DEPURACAO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#ef4444"))
	title.add_theme_font_size_override("font_size", 18)
	layout.add_child(title)

	var error_label := Label.new()
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	error_label.add_theme_color_override("font_color", Color("#f87171"))
	layout.add_child(error_label)

	var password_input := LineEdit.new()
	password_input.placeholder_text = "Senha do desenvolvedor"
	password_input.secret = true
	password_input.text_submitted.connect(func(_text: String): _submit_debug_password(password_input, error_label))
	layout.add_child(password_input)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	layout.add_child(actions)

	var cancel_button := Button.new()
	cancel_button.text = "Cancelar"
	cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_button.pressed.connect(_close_debug_password_modal)
	actions.add_child(cancel_button)

	var confirm_button := Button.new()
	confirm_button.text = "Desbloquear"
	confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_button.pressed.connect(_submit_debug_password.bind(password_input, error_label))
	actions.add_child(confirm_button)

	password_input.call_deferred("grab_focus")

func _submit_debug_password(password_input: LineEdit, error_label: Label) -> void:
	if password_input.text == "APEX":
		Database.developer_debug_mode = true
		_close_debug_password_modal()
	else:
		error_label.text = "Senha incorreta."
		password_input.clear()
		password_input.grab_focus()

func _close_debug_password_modal() -> void:
	if is_instance_valid(active_modal):
		_set_splash_visible(true)
		active_modal.queue_free()
		active_modal = null

func build_ui() -> void:
	for c in get_children():
		c.queue_free()
		
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(420, 440)
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.12, 0.94)
	style.border_width_left = 4
	style.border_color = Color("#ef4444")
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 25
	card.add_theme_stylebox_override("panel", style)
	
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 35)
	margin.add_theme_constant_override("margin_bottom", 35)
	
	var main_vbox = VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 24)
	
	var header_vbox = VBoxContainer.new()
	header_vbox.add_theme_constant_override("separation", 6)
	
	title_node = Label.new()
	title_node.text = "APEX F1 MANAGER"
	title_node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_node.add_theme_font_size_override("font_size", 24)
	title_node.add_theme_color_override("font_color", Color("#ef4444"))
	header_vbox.add_child(title_node)
	
	subtitle_node = Label.new()
	subtitle_node.text = Database.tr_text("MENU_SUBTITLE") if Database.has_method("tr_text") else "SEASON MANAGEMENT SIMULATOR"
	subtitle_node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_node.add_theme_font_size_override("font_size", 10)
	subtitle_node.add_theme_color_override("font_color", Color("#64748b"))
	header_vbox.add_child(subtitle_node)
	
	main_vbox.add_child(header_vbox)
	
	button_container = VBoxContainer.new()
	button_container.add_theme_constant_override("separation", 10)
	
	# Instancia e armazena a referência aos botões
	var txt_new = Database.tr_text("MENU_NEW_GAME") if Database.has_method("tr_text") else "🚀 NOVO JOGO"
	var txt_load = Database.tr_text("MENU_LOAD_GAME") if Database.has_method("tr_text") else "📂 CARREGAR JOGO"
	var txt_opts = Database.tr_text("MENU_OPTIONS") if Database.has_method("tr_text") else "⚙️ OPÇÕES"
	var txt_exit = Database.tr_text("MENU_EXIT") if Database.has_method("tr_text") else "❌ SAIR DO JOGO"
	
	btn_new = _create_styled_button(txt_new, _on_btn_new_game_pressed)
	btn_load = _create_styled_button(txt_load, _on_load_game)
	btn_opts = _create_styled_button(txt_opts, _on_options)
	btn_exit = _create_styled_button(txt_exit, _on_exit)
	
	main_vbox.add_child(button_container)
	margin.add_child(main_vbox)
	card.add_child(margin)
	center.add_child(card)
	
	var footer = Label.new()
	footer.text = "v0.1.4 • Apex F1 SimEngine"
	footer.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	footer.position = Vector2(-160, -35)
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color("516176ff"))
	add_child(footer)
	
	_add_champion_bottom_left_image()
	
func _create_styled_button(text: String, callable: Callable) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.custom_minimum_size.y = 44
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.add_theme_font_size_override("font_size", 13)
	
	var style_normal = StyleBoxFlat.new()
	style_normal.bg_color = Color(0.11, 0.14, 0.20, 0.9)
	style_normal.set_corner_radius_all(4)
	
	var style_hover = StyleBoxFlat.new()
	style_hover.bg_color = Color(0.18, 0.22, 0.32, 1.0)
	style_hover.border_width_left = 3
	style_hover.border_color = Color("#ef4444")
	style_hover.set_corner_radius_all(4)
	
	btn.add_theme_stylebox_override("normal", style_normal)
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_stylebox_override("pressed", style_hover)
	btn.add_theme_color_override("font_color", Color("#e2e8f0"))
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	
	btn.pressed.connect(callable)
	button_container.add_child(btn)
	return btn

# FUNÇÃO QUE ATUALIZA APENAS OS TEXTOS (SEGURO)
func _update_texts() -> void:
	if not Database.has_method("tr_text"):
		return
		
	if is_instance_valid(subtitle_node):
		subtitle_node.text = Database.tr_text("MENU_SUBTITLE")
	if is_instance_valid(btn_new):
		btn_new.text = Database.tr_text("MENU_NEW_GAME")
	if is_instance_valid(btn_load):
		btn_load.text = Database.tr_text("MENU_LOAD_GAME")
	if is_instance_valid(btn_opts):
		btn_opts.text = Database.tr_text("MENU_OPTIONS")
	if is_instance_valid(btn_exit):
		btn_exit.text = Database.tr_text("MENU_EXIT")

func _animate_menu_entrance() -> void:
	if not is_instance_valid(title_node) or not is_instance_valid(button_container):
		return
		
	title_node.modulate.a = 0.0
	subtitle_node.modulate.a = 0.0
	button_container.modulate.a = 0.0
	
	var tween = create_tween().set_parallel(true)
	tween.tween_property(title_node, "modulate:a", 1.0, 0.5)
	tween.tween_property(subtitle_node, "modulate:a", 1.0, 0.6)
	tween.tween_property(button_container, "modulate:a", 1.0, 0.7)

# --- FLUXO DE ESCOLHA DE MODO DE JOGO ---

func _on_btn_new_game_pressed() -> void:
	_show_tutorial_choice_modal()

func _show_tutorial_choice_modal() -> void:
	if is_instance_valid(active_modal):
		active_modal.queue_free()

	active_modal = ColorRect.new()
	active_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.color = Color(0, 0, 0, 0.85)
	add_child(active_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 260)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.11, 0.16, 0.98)
	style.border_width_top = 4
	style.border_color = Color("#ef4444")
	style.set_corner_radius_all(8)
	style.shadow_size = 24
	card.add_theme_stylebox_override("panel", style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)

	var title := Label.new()
	title.text = Database.tr_text("TUTORIAL_TITLE") if Database.has_method("tr_text") else "TUTORIAL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#ef4444"))
	layout.add_child(title)

	var description := Label.new()
	description.text = Database.tr_text("TUTORIAL_PROMPT") if Database.has_method("tr_text") else "Deseja conhecer as principais áreas do jogo com um tutorial guiado?"
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 14)
	description.add_theme_color_override("font_color", Color("#cbd5e1"))
	layout.add_child(description)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	for option in [
		{"text": Database.tr_text("TUTORIAL_START") if Database.has_method("tr_text") else "▶ VER TUTORIAL", "enabled": true},
		{"text": Database.tr_text("TUTORIAL_SKIP") if Database.has_method("tr_text") else "PULAR", "enabled": false}
	]:
		var button := Button.new()
		button.text = str(option["text"])
		button.custom_minimum_size = Vector2(190, 42)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(_on_tutorial_choice.bind(bool(option["enabled"])))
		actions.add_child(button)
	layout.add_child(actions)

	margin.add_child(layout)
	card.add_child(margin)
	center.add_child(card)

func _on_tutorial_choice(should_enable: bool) -> void:
	Database.tutorial_enabled = should_enable
	Database.tutorial_completed_screens.clear()
	_show_mode_selection_modal()

func _show_mode_selection_modal() -> void:
	if is_instance_valid(active_modal):
		active_modal.queue_free()
		
	active_modal = ColorRect.new()
	active_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.color = Color(0, 0, 0, 0.85)
	add_child(active_modal)
	
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.add_child(center)
	
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(650, 480)
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.11, 0.16, 0.98)
	style.border_width_top = 4
	style.border_color = Color("#ef4444")
	style.set_corner_radius_all(8)
	style.shadow_size = 25
	card.add_theme_stylebox_override("panel", style)
	
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	
	# Título traduzido
	var lbl_title = Label.new()
	lbl_title.text = Database.tr_text("MODE_TITLE") if Database.has_method("tr_text") else "ESCOLHA O MODO DE JOGO"
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.add_theme_font_size_override("font_size", 22)
	lbl_title.add_theme_color_override("font_color", Color("#ef4444"))
	vbox.add_child(lbl_title)
	
	var btn_vbox = VBoxContainer.new()
	btn_vbox.add_theme_constant_override("separation", 14)
	
	var desc_card = PanelContainer.new()
	desc_card.custom_minimum_size.y = 120
	var desc_style = StyleBoxFlat.new()
	desc_style.bg_color = Color(0.06, 0.08, 0.12, 0.95)
	desc_style.border_width_left = 4
	desc_style.border_color = Color("#ef4444")
	desc_style.set_corner_radius_all(6)
	desc_card.add_theme_stylebox_override("panel", desc_style)
	
	var desc_margin = MarginContainer.new()
	desc_margin.add_theme_constant_override("margin_left", 18)
	desc_margin.add_theme_constant_override("margin_right", 18)
	desc_margin.add_theme_constant_override("margin_top", 14)
	desc_margin.add_theme_constant_override("margin_bottom", 14)
	
	# Obtenção das descrições traduzidas
	var txt_default = Database.tr_text("MODE_DEFAULT_DESC") if Database.has_method("tr_text") else "Passe o mouse sobre um modo de jogo para ver os detalhes."
	var txt_obs = Database.tr_text("MODE_OBSERVER_DESC") if Database.has_method("tr_text") else "Observador: Para quem quer deixar a simulação seguir de forma independente..."
	var txt_man = Database.tr_text("MODE_MANAGER_DESC") if Database.has_method("tr_text") else "Manager: Permite escolher/criar uma equipe..."

	var lbl_desc = Label.new()
	lbl_desc.text = txt_default
	lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_desc.add_theme_font_size_override("font_size", 13)
	lbl_desc.add_theme_color_override("font_color", Color("#94a3b8"))
	desc_margin.add_child(lbl_desc)
	desc_card.add_child(desc_margin)

	# Botão Modo Observador traduzido
	var btn_obs = Button.new()
	btn_obs.text = Database.tr_text("MODE_OBSERVER_BTN") if Database.has_method("tr_text") else "MODO OBSERVADOR"
	btn_obs.custom_minimum_size.y = 52
	btn_obs.add_theme_font_size_override("font_size", 16)
	
	var style_obs = StyleBoxFlat.new()
	style_obs.bg_color = Color(0.012, 0.412, 0.0, 1.0)
	style_obs.set_corner_radius_all(6)
	btn_obs.add_theme_stylebox_override("normal", style_obs)
	
	btn_obs.mouse_entered.connect(func():
		lbl_desc.text = txt_obs
		lbl_desc.add_theme_color_override("font_color", Color("#e2e8f0"))
	)
	btn_obs.mouse_exited.connect(func():
		lbl_desc.text = txt_default
		lbl_desc.add_theme_color_override("font_color", Color("#94a3b8"))
	)
	btn_obs.pressed.connect(func():
		if is_instance_valid(active_modal):
			active_modal.queue_free()
		_start_observer_mode()
	)
	btn_vbox.add_child(btn_obs)
	
	# Botão Modo Manager traduzido
	var btn_man = Button.new()
	btn_man.text = Database.tr_text("MODE_MANAGER_BTN") if Database.has_method("tr_text") else "MODO MANAGER"
	btn_man.custom_minimum_size.y = 52
	btn_man.add_theme_font_size_override("font_size", 16)
	
	var style_man = StyleBoxFlat.new()
	style_man.bg_color = Color(0.745, 0.331, 0.0, 1.0)
	style_man.set_corner_radius_all(6)
	btn_man.add_theme_stylebox_override("normal", style_man)
	
	btn_man.mouse_entered.connect(func():
		lbl_desc.text = txt_man
		lbl_desc.add_theme_color_override("font_color", Color("#e2e8f0"))
	)
	btn_man.mouse_exited.connect(func():
		lbl_desc.text = txt_default
		lbl_desc.add_theme_color_override("font_color", Color("#94a3b8"))
	)
	btn_man.pressed.connect(func():
		_show_manager_difficulty_modal()
	)
	btn_vbox.add_child(btn_man)
	
	vbox.add_child(btn_vbox)
	vbox.add_child(desc_card)
	
	# Botão Voltar traduzido
	var btn_cancel = Button.new()
	btn_cancel.text = Database.tr_text("BTN_BACK") if Database.has_method("tr_text") else "VOLTAR"
	btn_cancel.custom_minimum_size.y = 42
	btn_cancel.add_theme_font_size_override("font_size", 13)
	
	var style_cancel = StyleBoxFlat.new()
	style_cancel.bg_color = Color(0.18, 0.22, 0.30, 0.8)
	style_cancel.set_corner_radius_all(4)
	btn_cancel.add_theme_stylebox_override("normal", style_cancel)
	
	btn_cancel.pressed.connect(func():
		if is_instance_valid(active_modal):
			active_modal.queue_free()
			active_modal = null
		_set_splash_visible(true)
	)
	vbox.add_child(btn_cancel)
	
	margin.add_child(vbox)
	card.add_child(margin)
	center.add_child(card)

func _show_manager_difficulty_modal() -> void:
	if is_instance_valid(active_modal):
		active_modal.queue_free()

	active_modal = ColorRect.new()
	active_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.color = Color(0, 0, 0, 0.88)
	add_child(active_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820, 650)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.06, 0.08, 0.12, 0.98)
	card_style.border_width_top = 4
	card_style.border_color = Color("#ef4444")
	card_style.set_corner_radius_all(8)
	card.add_theme_stylebox_override("panel", card_style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	card.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)

	var title := Label.new()
	title.text = Database.tr_text("DIFFICULTY_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#ef4444"))
	layout.add_child(title)

	var subtitle := Label.new()
	subtitle.text = Database.tr_text("DIFFICULTY_SUBTITLE")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", Color("#94a3b8"))
	layout.add_child(subtitle)

	var difficulties := [
		{
			"id": "easy",
			"name": Database.tr_text("DIFFICULTY_EASY_NAME"),
			"color": Color("#34d399"),
			"description": Database.tr_text("DIFFICULTY_EASY_DESC")
		},
		{
			"id": "normal",
			"name": Database.tr_text("DIFFICULTY_NORMAL_NAME"),
			"color": Color("#e2e8f0"),
			"recommended": true,
			"description": Database.tr_text("DIFFICULTY_NORMAL_DESC")
		},
		{
			"id": "hard",
			"name": Database.tr_text("DIFFICULTY_HARD_NAME"),
			"color": Color("e75f03ff"),
			"description": Database.tr_text("DIFFICULTY_HARD_DESC")
		},
		{
			"id": "extreme",
			"name": Database.tr_text("DIFFICULTY_EXTREME_NAME"),
			"color": Color("#ef4444"),
			"description": Database.tr_text("DIFFICULTY_EXTREME_DESC")
		}
	]

	for difficulty in difficulties:
		var option := Button.new()
		option.custom_minimum_size.y = 90
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.text = "%s%s\n%s" % [
			str(difficulty["name"]),
			"  " + Database.tr_text("DIFFICULTY_RECOMMENDED") if bool(difficulty.get("recommended", false)) else "",
			str(difficulty["description"])
		]
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		option.add_theme_font_size_override("font_size", 13)
		var option_color: Color = Color("#facc15") if bool(difficulty.get("recommended", false)) else difficulty["color"]
		option.add_theme_color_override("font_color", option_color)
		option.add_theme_color_override("font_hover_color", Color("#ffffff"))
		option.pressed.connect(_start_manager_mode.bind(str(difficulty["id"])))
		layout.add_child(option)

	var back_button := Button.new()
	back_button.text = Database.tr_text("BTN_BACK")
	back_button.custom_minimum_size.y = 38
	back_button.pressed.connect(func():
		if is_instance_valid(active_modal):
			active_modal.queue_free()
			active_modal = null
	)
	layout.add_child(back_button)

	center.add_child(card)

func _start_manager_mode(difficulty: String) -> void:
	Database.reset_database("manager")
	Database.manager_difficulty = difficulty
	var pre_season_script = load("res://views/pre_season_view.gd")
	if pre_season_script == null:
		push_error("Não foi possível carregar a tela de pré-temporada do Modo Manager.")
		return
	var new_view = pre_season_script.new()
	get_tree().root.add_child(new_view)
	if is_instance_valid(active_modal):
		active_modal.queue_free()
		active_modal = null
	queue_free()

func _apply_custom_option_button_styles(opt_btn: OptionButton) -> void:
	var st_norm = StyleBoxFlat.new()
	st_norm.bg_color = Color(0.09, 0.12, 0.18, 1.0)
	st_norm.set_border_width_all(1)
	st_norm.border_color = Color(0.2, 0.25, 0.35, 1.0)
	st_norm.set_corner_radius_all(6)

	var st_hover = StyleBoxFlat.new()
	st_hover.bg_color = Color(0.14, 0.18, 0.26, 1.0)
	st_hover.border_width_left = 3
	st_hover.border_color = Color("#ef4444")
	st_hover.set_corner_radius_all(6)

	opt_btn.add_theme_stylebox_override("normal", st_norm)
	opt_btn.add_theme_stylebox_override("hover", st_hover)
	opt_btn.add_theme_stylebox_override("pressed", st_hover)
	opt_btn.add_theme_color_override("font_color", Color("#f8fafc"))
	opt_btn.add_theme_color_override("font_hover_color", Color("#ffffff"))

	var popup = opt_btn.get_popup()
	var popup_style = StyleBoxFlat.new()
	popup_style.bg_color = Color(0.08, 0.10, 0.15, 0.98)
	popup_style.set_border_width_all(1)
	popup_style.border_color = Color("#ef4444")
	popup_style.set_corner_radius_all(6)
	popup_style.set_content_margin_all(8)
	
	popup.add_theme_stylebox_override("panel", popup_style)
	popup.add_theme_color_override("font_color", Color("#cbd5e1"))
	popup.add_theme_color_override("font_hover_color", Color("#ffffff"))
	popup.add_theme_color_override("font_radio_color", Color("#ef4444"))
	popup.add_theme_font_size_override("font_size", 13)

func _start_observer_mode() -> void:
	if Database.has_method("reset_database"):
		Database.reset_database("observer")
	Database.current_view = "dashboard"
	MusicManager.play_dashboard_music()
	get_tree().change_scene_to_file("res://main.tscn")

func _on_load_game() -> void:
	if Database.has_any_save():
		var modal = SaveSlotModal.new()
		modal.open_modal(self, SaveSlotModal.Mode.LOAD, func():
			Database.current_view = "dashboard"
			get_tree().change_scene_to_file("res://main.tscn")
		)
	else:
		_show_custom_modal("CARREGAR JOGO", "Nenhum arquivo de save foi encontrado nos slots.")

func _on_options() -> void:
	var options_script = preload("res://views/options_view.gd")
	var options_node = options_script.new()
	_set_splash_visible(false)

	# Quando fechar as opções: atualiza textos E reexibe o splash
	options_node.tree_exited.connect(func():
		_update_texts()
		_set_splash_visible(true)
	)

	add_child(options_node)

func _on_exit() -> void:
	_show_exit_confirmation_modal()
	_set_splash_visible(false)

func _show_exit_confirmation_modal() -> void:
	if is_instance_valid(active_modal):
		active_modal.queue_free()
	active_modal = ColorRect.new()
	active_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.color = Color(0, 0, 0, 0.8)
	add_child(active_modal)
	
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.add_child(center)
	
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(400, 200)
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.11, 0.16, 0.98)
	style.border_width_top = 3
	style.border_color = Color("#ef4444")
	style.set_corner_radius_all(6)
	style.shadow_size = 20
	card.add_theme_stylebox_override("panel", style)
	
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	
	var lbl_title = Label.new()
	lbl_title.text = Database.tr_text("EXIT_MODAL_TITLE") if Database.has_method("tr_text") else "SAIR DO JOGO"
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.add_theme_font_size_override("font_size", 18)
	lbl_title.add_theme_color_override("font_color", Color("#ef4444"))
	vbox.add_child(lbl_title)
	
	var lbl_msg = Label.new()
	lbl_msg.text = Database.tr_text("EXIT_MODAL_MSG") if Database.has_method("tr_text") else "Tem certeza de que deseja sair do Apex F1 Manager?"
	lbl_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_msg.add_theme_font_size_override("font_size", 13)
	lbl_msg.add_theme_color_override("font_color", Color("#cbd5e1"))
	vbox.add_child(lbl_msg)
	
	var btn_hbox = HBoxContainer.new()
	btn_hbox.add_theme_constant_override("separation", 12)
	
	var btn_confirm = Button.new()
	btn_confirm.text = Database.tr_text("EXIT_BTN_YES") if Database.has_method("tr_text") else "Sim, Sair"
	btn_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_confirm.custom_minimum_size.y = 38
	btn_confirm.add_theme_font_size_override("font_size", 12)
	var style_confirm = StyleBoxFlat.new()
	style_confirm.bg_color = Color(0.8, 0.15, 0.15, 1.0)
	style_confirm.set_corner_radius_all(4)
	btn_confirm.add_theme_stylebox_override("normal", style_confirm)
	btn_confirm.pressed.connect(func(): get_tree().quit())
	
	var btn_cancel = Button.new()
	btn_cancel.text = Database.tr_text("EXIT_BTN_NO") if Database.has_method("tr_text") else "Não, Cancelar"
	btn_cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_cancel.custom_minimum_size.y = 38
	btn_cancel.add_theme_font_size_override("font_size", 12)
	var style_cancel = StyleBoxFlat.new()
	style_cancel.bg_color = Color(0.18, 0.22, 0.30, 1.0)
	style_cancel.set_corner_radius_all(4)
	btn_cancel.add_theme_stylebox_override("normal", style_cancel)
	btn_cancel.pressed.connect(func():
		if is_instance_valid(active_modal):
			_set_splash_visible(true)
			active_modal.queue_free()
			active_modal = null
	)
	
	btn_hbox.add_child(btn_confirm)
	btn_hbox.add_child(btn_cancel)
	vbox.add_child(btn_hbox)
	margin.add_child(vbox)
	card.add_child(margin)
	center.add_child(card)

func _show_custom_modal(title: String, message: String) -> void:
	if is_instance_valid(active_modal):
		active_modal.queue_free()
		
	active_modal = ColorRect.new()
	active_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.color = Color(0, 0, 0, 0.8)
	add_child(active_modal)
	
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	active_modal.add_child(center)
	
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(400, 200)
	
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.11, 0.16, 0.98)
	style.border_width_top = 3
	style.border_color = Color("#ef4444")
	style.set_corner_radius_all(6)
	style.shadow_size = 20
	card.add_theme_stylebox_override("panel", style)
	
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	
	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	
	var lbl_title = Label.new()
	lbl_title.text = title
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.add_theme_font_size_override("font_size", 18)
	lbl_title.add_theme_color_override("font_color", Color("#ef4444"))
	vbox.add_child(lbl_title)
	
	var lbl_msg = Label.new()
	lbl_msg.text = message
	lbl_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_msg.add_theme_font_size_override("font_size", 13)
	lbl_msg.add_theme_color_override("font_color", Color("#cbd5e1"))
	vbox.add_child(lbl_msg)
	
	var btn_ok = Button.new()
	btn_ok.text = Database.tr_text("BTN_UNDERSTOOD") if Database.has_method("tr_text") else "ENTENDIDO"
	btn_ok.custom_minimum_size.y = 38
	btn_ok.add_theme_font_size_override("font_size", 12)
	
	var btn_style = StyleBoxFlat.new()
	btn_style.bg_color = Color(0.18, 0.22, 0.30, 1.0)
	btn_style.set_corner_radius_all(4)
	btn_ok.add_theme_stylebox_override("normal", btn_style)
	
	btn_ok.pressed.connect(func():
		if is_instance_valid(active_modal):
			active_modal.queue_free()
			active_modal = null
	)
	
	vbox.add_child(btn_ok)
	margin.add_child(vbox)
	card.add_child(margin)
	center.add_child(card)

const CHAMPION_BG_PATH := "res://assets/icons/nicoh_bg.png"

func _add_champion_bottom_left_image() -> void:
	var tex: Texture2D = load(CHAMPION_BG_PATH)
	if tex == null:
		push_warning("Imagem não encontrada em: " + CHAMPION_BG_PATH)
		return

	var img_rect := TextureRect.new()
	img_rect.name = "ChampionBottomLeftBg"
	img_rect.texture = tex

	# Ignora cliques do mouse para nunca bloquear botões ou modais por cima
	img_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# [AJUSTE 2] Modo de escala e proporção da imagem
	img_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	# Ancora o nó no canto inferior esquerdo da tela/controle pai
	img_rect.anchor_left = 0.0
	img_rect.anchor_right = 0.0
	img_rect.anchor_top = 1.0
	img_rect.anchor_bottom = 1.0

	# [AJUSTE 3] Tamanho do bloco da imagem (largura, altura) em pixels
	var bg_size := Vector2(1260.0, 780.0)

	# margin_x positivo afasta para a direita; margin_y positivo afasta para cima
	var margin_x := -260.0
	var margin_y := -83.0

	img_rect.offset_left = margin_x
	img_rect.offset_right = margin_x + bg_size.x
	img_rect.offset_top = -margin_y - bg_size.y
	img_rect.offset_bottom = -margin_y

	# [AJUSTE 5] Transparência / tom da imagem (1.0 = opacidade total; 0.5 = semi-transparente)
	img_rect.modulate = Color(1.0, 1.0, 1.0, 1.0)

	add_child(img_rect)

	# [AJUSTE 6] Ordem na árvore:
	# - move_child(..., 0) deixa ATRÁS do card central e dos botões (recomendado para fundo)
	# - Se quiser que fique NA FRENTE do fundo quadriculado mas ATRÁS do card central, use move_child(..., 1)
	move_child(img_rect, 0)

const SPLASH_PHRASES: Array[String] = [
	"Just leave me alone, I know what to do",
	"GP2 engine! GP2!",
	"I am stupid",
	"Yabba dabba doo!",
	"Ring ding ding ding",
	"James, it's Valtteri",
	"Simply lovely!",
	"The engine feels good. Much slower than before",
	"Karma!",
	"Bwoah",
	"Where is the drink?",
	"Radio Check",
	"Hammer time",
	"Ki Ki Ki Ra, Sweat Sweat",
	"I think we should go to the garage",
	"If you will talk to me every lap, i will disconnect the radio",
	"All the time you have to leave space!",
	"Mark! Gloves and steering wheel, yeah!",
	"He is on his boat!",
	"Yep! Loosey goosey",
	"Siiiii, Ragazzi!"
]

var splash_label: Label = null
var splash_rng := RandomNumberGenerator.new()
var splash_pulse_tween: Tween = null

# --- Escolha da fonte por código ---
# Coloque o caminho da sua fonte (.ttf, .otf, .woff2) ou deixe "" para usar a padrão
var splash_font_path: String = "res://assets/fonts/PressStart2P.ttf"
var splash_font_size: int = 20

# --- Posição, inclinação e pulso ---
var splash_offset_from_center := Vector2(180.0, 195.0)
var splash_size := Vector2(460.0, 110.0)
var splash_tilt_degrees := -18.0
var splash_pulse_min_scale: float = 0.98
var splash_pulse_max_scale: float = 1.03
var splash_pulse_duration: float = 0.65 # Tempo de cada ida/volta do pulso

func _add_splash_text_to_menu(parent_control: Control = self) -> Label:
	# Limpa Tween e Label anteriores se o menu for recriado
	if is_instance_valid(splash_pulse_tween):
		splash_pulse_tween.kill()
		splash_pulse_tween = null

	if is_instance_valid(splash_label):
		splash_label.queue_free()
		splash_label = null

	splash_rng.randomize()

	var lbl := Label.new()
	lbl.name = "SplashPhraseLabel"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 1
	lbl.clip_contents = false

	# Sorteia uma frase da lista e adiciona aspas ao redor
	var chosen_phrase: String = SPLASH_PHRASES[splash_rng.randi_range(0, SPLASH_PHRASES.size() - 1)]
	lbl.text = "\"%s\"" % chosen_phrase

	# Tamanho e quebra de linha para frases longas
	lbl.custom_minimum_size = splash_size
	lbl.size = splash_size
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# Aplica a fonte escolhida (se existir)
	_apply_splash_font(lbl)

	# Estilo amarelo com contorno preto
	lbl.add_theme_font_size_override("font_size", splash_font_size)
	lbl.add_theme_color_override("font_color", Color("b5940eff"))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.3))
	lbl.add_theme_constant_override("outline_size", 6)

	# Inclinação diagonal
	lbl.rotation_degrees = splash_tilt_degrees
	parent_control.add_child(lbl)
	splash_label = lbl

	_position_splash_text()
	call_deferred("_position_splash_text")
	_start_splash_pulse_tween()

	if not get_tree().root.size_changed.is_connected(_on_splash_viewport_size_changed):
		get_tree().root.size_changed.connect(_on_splash_viewport_size_changed)

	return lbl

func _apply_splash_font(lbl: Label) -> void:
	if splash_font_path.strip_edges() == "":
		return

	if not ResourceLoader.exists(splash_font_path):
		push_warning("Fonte do splash não encontrada em: " + splash_font_path)
		return

	var loaded_font := load(splash_font_path) as Font
	if loaded_font == null:
		push_warning("Arquivo não é uma fonte válida: " + splash_font_path)
		return

	lbl.add_theme_font_override("font", loaded_font)

func _on_splash_viewport_size_changed() -> void:
	_position_splash_text()

func _position_splash_text() -> void:
	if not is_instance_valid(splash_label):
		return

	var viewport_size := get_viewport_rect().size
	var center := viewport_size * 0.5
	splash_label.size = splash_size
	splash_label.pivot_offset = splash_label.size * 0.5
	splash_label.position = center + splash_offset_from_center - splash_label.pivot_offset

func _start_splash_pulse_tween() -> void:
	if not is_instance_valid(splash_label):
		return

	splash_label.scale = Vector2(splash_pulse_min_scale, splash_pulse_min_scale)

	splash_pulse_tween = create_tween()
	splash_pulse_tween.set_loops() # Repete para sempre
	splash_pulse_tween.set_trans(Tween.TRANS_SINE)
	splash_pulse_tween.set_ease(Tween.EASE_IN_OUT)

	# Cresce até o máximo e depois volta ao mínimo
	splash_pulse_tween.tween_property(
		splash_label,
		"scale",
		Vector2(splash_pulse_max_scale, splash_pulse_max_scale),
		splash_pulse_duration
	)
	splash_pulse_tween.tween_property(
		splash_label,
		"scale",
		Vector2(splash_pulse_min_scale, splash_pulse_min_scale),
		splash_pulse_duration
	)
