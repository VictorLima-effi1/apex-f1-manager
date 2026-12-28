extends Control

var opt_window_mode: OptionButton
var opt_resolution: OptionButton
var slider_ui_scale: HSlider
var lbl_scale_val: Label

# Novos elementos de UI
var check_reduce_sc: CheckButton
var opt_language: OptionButton
var btn_credits: Button
var credits_modal: Control = null
var lbl_save_playtime: Label
var lbl_total_playtime: Label
var playtime_refresh_elapsed: float = 0.0
var wishlist_card: TextureRect = null

# Variáveis locais temporárias (salvam a alteração apenas se clicar em Salvar)
var temp_ui_scale: float
var temp_window_mode: int
var temp_resolution_idx: int
var temp_reduce_sc: bool
var temp_language: String
var temp_music_volume: float
var temp_button_sound_volume: float

var previous_view: String = "main_menu"

var resolutions: Array = [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160)
]

func _ready() -> void:
	previous_view = Database.current_view
	
	# Inicializa as variáveis temporárias
	temp_ui_scale = Database.ui_scale
	temp_window_mode = Database.window_mode_index
	temp_reduce_sc = Database.reduce_speed_on_sc
	temp_language = Database.current_language
	temp_music_volume = Database.music_volume
	temp_button_sound_volume = Database.button_sound_volume
	
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	build_ui()

func _process(delta: float) -> void:
	playtime_refresh_elapsed += delta
	if playtime_refresh_elapsed >= 1.0:
		playtime_refresh_elapsed = 0.0
		_refresh_playtime_labels()

func build_ui() -> void:
	for child in get_children():
		child.queue_free()
	wishlist_card = null

	# Fundo do painel
	var bg_panel = PanelContainer.new()
	bg_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_style = StyleBoxFlat.new()
	bg_style.bg_color = Color("#0c0d0e", 0.82)
	bg_panel.add_theme_stylebox_override("panel", bg_style)
	add_child(bg_panel)

	# Banner Wishlist no canto inferior direito (acima do bg_panel, sem bloquear cliques)
	wishlist_card = _add_wishlist_card_bottom_right(self)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_bottom", 30)
	bg_panel.add_child(margin)

	var main_vbox = VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 18)
	margin.add_child(main_vbox)

	var settings_scroll := ScrollContainer.new()
	settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(settings_scroll)
	var settings_content := VBoxContainer.new()
	settings_content.add_theme_constant_override("separation", 18)
	settings_scroll.add_child(settings_content)

	# Título dinâmico por idioma
	var title_lbl = Label.new()
	title_lbl.text = Database.tr_text("OPTIONS_TITLE")
	title_lbl.add_theme_font_size_override("font_size", 24)
	title_lbl.add_theme_color_override("font_color", Color("#ef4444"))
	settings_content.add_child(title_lbl)

	settings_content.add_child(HSeparator.new())

	# Form Container para as opções
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 16)
	settings_content.add_child(grid)

	# --- 1. MODO DE EXIBIÇÃO ---
	_add_field_label(grid, Database.tr_text("DISPLAY_MODE"))
	opt_window_mode = OptionButton.new()
	opt_window_mode.add_item(Database.tr_text("WINDOW_MODE_WINDOWED"), 0)
	opt_window_mode.add_item(Database.tr_text("WINDOW_MODE_FULLSCREEN"), 1)
	opt_window_mode.add_item(Database.tr_text("WINDOW_MODE_BORDERLESS"), 2)
	opt_window_mode.selected = temp_window_mode
	opt_window_mode.item_selected.connect(func(idx): temp_window_mode = idx)
	grid.add_child(opt_window_mode)

	# --- 2. RESOLUÇÃO ---
	_add_field_label(grid, Database.tr_text("RESOLUTION"))
	opt_resolution = OptionButton.new()
	var current_res = DisplayServer.window_get_size()
	temp_resolution_idx = 3

	for i in range(resolutions.size()):
		var r = resolutions[i]
		opt_resolution.add_item("%d x %d" % [r.x, r.y], i)
		if r == current_res:
			temp_resolution_idx = i

	opt_resolution.selected = temp_resolution_idx
	opt_resolution.item_selected.connect(func(idx): temp_resolution_idx = idx)
	grid.add_child(opt_resolution)

	# --- 3. ESCALA DA INTERFACE ---
	_add_field_label(grid, Database.tr_text("UI_SCALE"))
	var hbox_scale = HBoxContainer.new()
	hbox_scale.add_theme_constant_override("separation", 12)

	slider_ui_scale = HSlider.new()
	slider_ui_scale.min_value = 0.8
	slider_ui_scale.max_value = 1.4
	slider_ui_scale.step = 0.05
	slider_ui_scale.value = temp_ui_scale
	slider_ui_scale.custom_minimum_size.x = 200
	slider_ui_scale.value_changed.connect(func(val):
		temp_ui_scale = val
		lbl_scale_val.text = "%d%%" % [int(val * 100.0)]
	)

	lbl_scale_val = Label.new()
	lbl_scale_val.text = "%d%%" % [int(temp_ui_scale * 100.0)]
	lbl_scale_val.add_theme_font_size_override("font_size", 14)
	lbl_scale_val.add_theme_color_override("font_color", Color("#ef4444"))

	hbox_scale.add_child(slider_ui_scale)
	hbox_scale.add_child(lbl_scale_val)
	grid.add_child(hbox_scale)

	# --- VOLUME DA MÚSICA ---
	_add_field_label(grid, Database.tr_text("MUSIC_VOLUME"))
	var hbox_music_volume := HBoxContainer.new()
	hbox_music_volume.add_theme_constant_override("separation", 12)

	var slider_music_volume := HSlider.new()
	slider_music_volume.min_value = 0.0
	slider_music_volume.max_value = 1.0
	slider_music_volume.step = 0.01
	slider_music_volume.value = temp_music_volume
	slider_music_volume.custom_minimum_size.x = 200

	var lbl_music_volume := Label.new()
	lbl_music_volume.text = "%d%%" % int(temp_music_volume * 100.0)
	lbl_music_volume.add_theme_font_size_override("font_size", 14)
	lbl_music_volume.add_theme_color_override("font_color", Color("#ef4444"))
	slider_music_volume.value_changed.connect(func(value: float):
		temp_music_volume = value
		lbl_music_volume.text = "%d%%" % int(value * 100.0)
		MusicManager.set_music_volume(value)
	)

	hbox_music_volume.add_child(slider_music_volume)
	hbox_music_volume.add_child(lbl_music_volume)
	grid.add_child(hbox_music_volume)

	# --- VOLUME DO SOM DOS BOTÕES ---
	_add_field_label(grid, Database.tr_text("BUTTON_SOUND_VOLUME"))
	var hbox_button_sound_volume := HBoxContainer.new()
	hbox_button_sound_volume.add_theme_constant_override("separation", 12)

	var slider_button_sound_volume := HSlider.new()
	slider_button_sound_volume.min_value = 0.0
	slider_button_sound_volume.max_value = 1.0
	slider_button_sound_volume.step = 0.01
	slider_button_sound_volume.value = temp_button_sound_volume
	slider_button_sound_volume.custom_minimum_size.x = 200

	var lbl_button_sound_volume := Label.new()
	lbl_button_sound_volume.text = "%d%%" % int(temp_button_sound_volume * 100.0)
	lbl_button_sound_volume.add_theme_font_size_override("font_size", 14)
	lbl_button_sound_volume.add_theme_color_override("font_color", Color("#ef4444"))
	slider_button_sound_volume.value_changed.connect(func(value: float):
		temp_button_sound_volume = value
		lbl_button_sound_volume.text = "%d%%" % int(value * 100.0)
		MusicManager.set_button_sound_volume(value)
	)

	hbox_button_sound_volume.add_child(slider_button_sound_volume)
	hbox_button_sound_volume.add_child(lbl_button_sound_volume)
	grid.add_child(hbox_button_sound_volume)

	# --- 4. REDUZIR VELOCIDADE NO SAFETY CAR ---
	_add_field_label(grid, Database.tr_text("REDUCE_SC_SPEED"))
	check_reduce_sc = CheckButton.new()
	check_reduce_sc.button_pressed = temp_reduce_sc
	check_reduce_sc.toggled.connect(func(toggled): temp_reduce_sc = toggled)
	grid.add_child(check_reduce_sc)

	# --- 5. IDIOMA DO JOGO ---
	_add_field_label(grid, Database.tr_text("LANGUAGE"))
	opt_language = OptionButton.new()
	opt_language.add_item("Português (Brasil)", 0)
	opt_language.add_item("English", 1)
	opt_language.add_item("Español", 2)

	match temp_language:
		"pt": opt_language.selected = 0
		"en": opt_language.selected = 1
		"es": opt_language.selected = 2

	opt_language.item_selected.connect(func(idx):
		match idx:
			0: temp_language = "pt"
			1: temp_language = "en"
			2: temp_language = "es"
		_update_wishlist_label_language(temp_language)
	)
	grid.add_child(opt_language)

	_add_field_label(grid, Database.tr_text("PLAYTIME_SAVE_LABEL"))
	lbl_save_playtime = Label.new()
	lbl_save_playtime.add_theme_color_override("font_color", Color("#ef4444"))
	grid.add_child(lbl_save_playtime)

	_add_field_label(grid, Database.tr_text("PLAYTIME_TOTAL_LABEL"))
	lbl_total_playtime = Label.new()
	lbl_total_playtime.add_theme_color_override("font_color", Color("#ef4444"))
	grid.add_child(lbl_total_playtime)
	_refresh_playtime_labels()

	# --- 6. CRÉDITOS ---
	_add_field_label(grid, Database.tr_text("SETTINGS_ABOUT"))
	btn_credits = Button.new()
	btn_credits.text = Database.tr_text("CREDITS_BTN")
	btn_credits.custom_minimum_size = Vector2(160, 32)
	btn_credits.pressed.connect(_show_credits_modal)
	grid.add_child(btn_credits)

	_add_keybind_map(settings_content)

	# Botões Inferiores
	var hbox_bottom = HBoxContainer.new()
	hbox_bottom.add_theme_constant_override("separation", 15)

	var btn_save = Button.new()
	btn_save.text = Database.tr_text("SAVE_BTN")
	btn_save.custom_minimum_size = Vector2(180, 40)
	btn_save.add_theme_color_override("font_color", Color("#22c55e"))
	btn_save.pressed.connect(_save_and_close)
	hbox_bottom.add_child(btn_save)

	var btn_back = Button.new()
	btn_back.text = Database.tr_text("BACK_BTN")
	btn_back.custom_minimum_size = Vector2(120, 40)
	btn_back.pressed.connect(_close_options)
	hbox_bottom.add_child(btn_back)

	main_vbox.add_child(hbox_bottom)

#Box de keybinds
func _add_keybind_map(parent: Control) -> void:
	parent.add_child(HSeparator.new())
	var section := PanelContainer.new()
	var section_style := StyleBoxFlat.new()
	section_style.bg_color = Color("101214ff")
	section_style.border_color = Color("#ef4444")
	section_style.set_border_width_all(1)
	section_style.set_corner_radius_all(8)
	section_style.content_margin_left = 16
	section_style.content_margin_top = 14
	section_style.content_margin_right = 16
	section_style.content_margin_bottom = 14
	section.add_theme_stylebox_override("panel", section_style)
	parent.add_child(section)

	var section_content := VBoxContainer.new()
	section_content.add_theme_constant_override("separation", 5)
	section.add_child(section_content)

	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "⌨  " + Database.tr_text("KEYBIND_MAP_TITLE")
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#f1f5f9"))
	heading.add_child(title)
	section_content.add_child(heading)

	var hint := Label.new()
	hint.text = Database.tr_text("KEYBIND_SCROLL_HINT")
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color("#ef4444"))
	section_content.add_child(hint)

	var keybind_scroll := ScrollContainer.new()
	keybind_scroll.custom_minimum_size.y = 355
	keybind_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keybind_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	keybind_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	section_content.add_child(keybind_scroll)

	var category_row := HBoxContainer.new()
	category_row.add_theme_constant_override("separation", 12)
	keybind_scroll.add_child(category_row)

	var categories: Array[Dictionary] = [
		{
			"title": Database.tr_text("KEYBIND_CATEGORY_NAVIGATION"),
			"entries": [
				["1", "KEYBIND_DASHBOARD"],
				["2", "KEYBIND_RACE"],
				["3", "KEYBIND_DEV"],
				["4", "KEYBIND_MARKET"],
				["5", "KEYBIND_TEAM_EDITOR"],
				["6", "KEYBIND_HISTORY"],
				["Esc", "KEYBIND_MAIN_MENU"]
			]
		},
		{
			"title": Database.tr_text("KEYBIND_CATEGORY_SCROLLING"),
			"entries": [
				["↓", "KEYBIND_SCROLL_DOWN"],
				["↑", "KEYBIND_SCROLL_UP"],
				["←", "KEYBIND_SCROLL_LEFT"],
				["→", "KEYBIND_SCROLL_RIGHT"]
			]
		},
		{
			"title": Database.tr_text("KEYBIND_CATEGORY_RACE"),
			"entries": [
				["Space", "KEYBIND_PAUSE"],
				["N", "KEYBIND_DRIVER_ONE"],
				["M", "KEYBIND_DRIVER_TWO"],
				["+", "KEYBIND_SPEED_UP"],
				["-", "KEYBIND_SPEED_DOWN"]
			]
		},
		{
			"title": Database.tr_text("KEYBIND_CATEGORY_SAVES"),
			"entries": [
				["S", "KEYBIND_AUTOSAVE"],
				["Ctrl+S", "KEYBIND_SAVE_MENU"]
			]
		}
	]
	for category in categories:
		_add_keybind_category(
			category_row,
			str(category["title"]),
			category["entries"]
		)

func _add_keybind_category(parent: Control, title_text: String, entries: Array) -> void:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(310, 340)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color("101214ff")
	card_style.border_color = Color("#29384d")
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(6)
	card_style.content_margin_left = 12
	card_style.content_margin_top = 12
	card_style.content_margin_right = 12
	card_style.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", card_style)
	parent.add_child(card)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	card.add_child(content)
	var category_title := Label.new()
	category_title.text = title_text.to_upper()
	category_title.add_theme_font_size_override("font_size", 12)
	category_title.add_theme_color_override("font_color", Color("#ef4444"))
	content.add_child(category_title)
	content.add_child(HSeparator.new())

	for entry in entries:
		_add_keybind_row(content, str(entry[0]), str(entry[1]))

func _add_keybind_row(parent: Control, key_text: String, action_key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)

	var key_group := HBoxContainer.new()
	key_group.add_theme_constant_override("separation", 4)
	key_group.custom_minimum_size.x = 82
	key_group.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(key_group)
	if key_text == "+":
		key_group.add_child(_create_keycap(key_text))
	else:
		var keys := key_text.split("+", false)
		for index in range(keys.size()):
			if index > 0:
				var plus_label := Label.new()
				plus_label.text = "+"
				plus_label.add_theme_color_override("font_color", Color("#94a3b8"))
				key_group.add_child(plus_label)
			key_group.add_child(_create_keycap(str(keys[index])))

	var action_label := Label.new()
	action_label.text = Database.tr_text(action_key)
	action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action_label.add_theme_font_size_override("font_size", 12)
	action_label.add_theme_color_override("font_color", Color("#cbd5e1"))
	row.add_child(action_label)

func _create_keycap(key_text: String) -> Control:
	var keycap := PanelContainer.new()
	keycap.custom_minimum_size = Vector2(34 if key_text.length() <= 2 else 58, 30)
	var key_style := StyleBoxFlat.new()
	key_style.bg_color = Color("#263448")
	key_style.border_color = Color("#52647c")
	key_style.set_border_width_all(1)
	key_style.border_width_bottom = 3
	key_style.set_corner_radius_all(5)
	keycap.add_theme_stylebox_override("panel", key_style)

	var key_label := Label.new()
	key_label.text = key_text
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key_label.add_theme_font_size_override("font_size", 11)
	key_label.add_theme_color_override("font_color", Color("#f8fafc"))
	keycap.add_child(key_label)
	return keycap

func _add_field_label(parent: Control, text: String) -> void:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	parent.add_child(lbl)

func _refresh_playtime_labels() -> void:
	if is_instance_valid(lbl_save_playtime):
		lbl_save_playtime.text = _format_playtime(Database.current_save_playtime_seconds) \
			if Database.has_active_save else Database.tr_text("PLAYTIME_NO_SAVE")
	if is_instance_valid(lbl_total_playtime):
		lbl_total_playtime.text = _format_playtime(Database.total_playtime_seconds)

func _format_playtime(seconds: float) -> String:
	var total_seconds := maxi(0, int(seconds))
	var hours := int(total_seconds / 3600)
	var minutes := int((total_seconds % 3600) / 60)
	var remaining_seconds := total_seconds % 60
	return Database.tr_text("PLAYTIME_FORMAT") % [hours, minutes, remaining_seconds]

# --- MODAL DE CRÉDITOS ---

func _show_credits_modal() -> void:
	_close_credits_modal()

	credits_modal = ColorRect.new()
	credits_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits_modal.color = Color(0, 0, 0, 0.85)
	add_child(credits_modal)

	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits_modal.add_child(center)

	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(420, 260)

	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.11, 0.16, 0.98)
	style.border_width_top = 3
	style.border_color = Color("#ef4444")
	style.set_corner_radius_all(6)
	card.add_theme_stylebox_override("panel", style)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 20)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)

	var lbl_title = Label.new()
	lbl_title.text = Database.tr_text("CREDITS_TITLE")
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.add_theme_font_size_override("font_size", 15)
	lbl_title.add_theme_color_override("font_color", Color("#ef4444"))
	vbox.add_child(lbl_title)

	var lbl_body = Label.new()
	lbl_body.text = Database.tr_text("CREDITS_TEXT")
	lbl_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_body.add_theme_font_size_override("font_size", 12)
	lbl_body.add_theme_color_override("font_color", Color("#cbd5e1"))
	vbox.add_child(lbl_body)

	var btn_close = Button.new()
	btn_close.text = Database.tr_text("CLOSE")
	btn_close.custom_minimum_size.y = 35
	btn_close.pressed.connect(_close_credits_modal)
	vbox.add_child(btn_close)

	margin.add_child(vbox)
	card.add_child(margin)
	center.add_child(card)

func _close_credits_modal() -> void:
	if is_instance_valid(credits_modal):
		credits_modal.queue_free()
		credits_modal = null

# --- SALVAMENTO E RETORNO ---

func _save_and_close() -> void:
	# 1. Aplica o Modo de Exibição
	Database.window_mode_index = temp_window_mode
	match temp_window_mode:
		0:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)

	# 2. Aplica a Resolução
	if temp_resolution_idx >= 0 and temp_resolution_idx < resolutions.size():
		var res = resolutions[temp_resolution_idx]
		DisplayServer.window_set_size(res)
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
			var screen_center = DisplayServer.screen_get_position() + (DisplayServer.screen_get_size() / 2)
			DisplayServer.window_set_position(screen_center - (res / 2))

	# 3. Aplica a Escala de UI
	Database.ui_scale = temp_ui_scale
	get_tree().root.content_scale_factor = temp_ui_scale

	# 4. Aplica as novas Opções (Safety Car e Idioma)
	Database.set_language(temp_language)
	Database.save_audio_settings(temp_music_volume, temp_button_sound_volume, temp_reduce_sc)
	MusicManager.set_music_volume(temp_music_volume)
	MusicManager.set_button_sound_volume(temp_button_sound_volume)

	_close_options()

func _close_options() -> void:
	MusicManager.set_music_volume(Database.music_volume)
	MusicManager.set_button_sound_volume(Database.button_sound_volume)
	if get_parent() != null and get_parent() != get_tree().root:
		queue_free()
		return

	if previous_view == "dashboard" or Database.current_view == "dashboard":
		get_tree().change_scene_to_file("res://views/dashboard_view.tscn")
	else:
		get_tree().change_scene_to_file("res://views/main_menu_view.tscn")

const WISHLIST_CARD_PATH := "res://assets/icons/Wishlist_card.png"
const WISHLIST_TEXT_KEY := "WISHLIST_CTA"

var wishlist_label: Label = null

func _update_wishlist_label_language(_lang_code: String = "") -> void:
	if is_instance_valid(wishlist_label):
		wishlist_label.text = Database.tr_text(WISHLIST_TEXT_KEY)

func _add_wishlist_card_bottom_right(parent_control: Control = self) -> TextureRect:
	var tex := load(WISHLIST_CARD_PATH) as Texture2D
	if tex == null:
		push_warning("Wishlist_card não encontrado em: " + WISHLIST_CARD_PATH)
		return null

	var card := TextureRect.new()
	card.name = "WishlistCardBottomRight"
	card.texture = tex

	# Mantém a proporção da arte sem distorcer dentro da caixa definida
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	# Ancora todos os lados no canto inferior direito (x = 1.0, y = 1.0)
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0

	# Dimensões visíveis dentro da tela (ajuste conforme sua resolução)
	var card_size := Vector2(2100.0, 750.0)

	# Margens positivas mantêm o card DENTRO do canto inferior direito
	var margin_right := -700.0
	var margin_bottom := -480.0

	card.offset_left = -margin_right - card_size.x
	card.offset_right = -margin_right
	card.offset_top = -margin_bottom - card_size.y
	card.offset_bottom = -margin_bottom

	# Evita bloquear cliques nos controles do menu
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE

	parent_control.add_child(card)

	var lbl := Label.new()
	lbl.name = "WishlistLabel"
	lbl.text = Database.tr_text(WISHLIST_TEXT_KEY)
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 100

	# Posição do texto a partir do centro da tela (0, 0 = meio exato)
	# Aumente X para ir para a direita / diminua para ir para a esquerda
	# Aumente Y para ir para baixo / diminua para ir para cima
	var text_offset := Vector2(560.0, 420.0)
	lbl.offset_left = text_offset.x
	lbl.offset_right = text_offset.x
	lbl.offset_top = text_offset.y
	lbl.offset_bottom = text_offset.y

	# Estilo para garantir leitura sobre a arte do banner
	lbl.add_theme_font_size_override("font_size", 40)
	lbl.add_theme_color_override("font_color", Color("#ffffff"))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)

	parent_control.add_child(lbl)
	wishlist_label = lbl

	return card
