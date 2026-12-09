extends Node

var current_year: int = 2026
var current_gp: int = 1
var current_view: String = "dashboard"
var race_finished: bool = false
var game_mode: String = "manager"
var developer_debug_mode: bool = false
var manager_difficulty: String = "normal"
var active_engine: RaceEngine = null
var active_engine_state: Dictionary = {}
var consecutive_debt_races: int = 0
var capital_warning_last_year: int = -1
var capital_warning_last_gp: int = -1
var bankruptcy_alert_emitted: bool = false
var has_completed_season: bool = false
var constructors_points_history: Array = [] # Estrutura: [{"gp": 1, "points": {"McLaren": 25, "Ferrari": 18, ...}}]
# Armazena os interesses/sondagens ativas das equipes sobre pilotos
var driver_market_interests: Array = []
signal language_changed
signal manager_capital_injection_suggested(team_name: String, cash_millions: float)
signal manager_bankruptcy_declared(team_name: String, cash_millions: float)
var current_language: String = "pt"
var available_sponsors: Array = []
var current_session: String = "preseason"
var tutorial_enabled: bool = false
var tutorial_completed_screens: Dictionary = {}
var current_save_playtime_seconds: float = 0.0
var total_playtime_seconds: float = 0.0
var has_active_save: bool = false
var active_save_path: String = ""
var _playtime_save_elapsed: float = 0.0

# Fornecedores de Motor (Potência e Confiabilidade)
const ENGINE_DATA: Dictionary = {
	"Mercedes - AMG": {"potencia": 89, "confiabilidade": 90, "preco": 22, "equipes": ["Mercedes", "McLaren", "Williams"]},
	"Ferrari": {"potencia": 90, "confiabilidade": 87, "preco": 23, "equipes": ["Ferrari", "Haas", "Cadillac"]},
	"Honda": {"potencia": 88, "confiabilidade": 88, "preco": 20, "equipes": ["Aston Martin"]},
	"Red Bull / Ford": {"potencia": 86, "confiabilidade": 82, "preco": 18, "equipes": ["Red Bull Racing", "Racing Bulls"]},
	"Audi": {"potencia": 81, "confiabilidade": 78, "preco": 15, "equipes": ["Audi"]}
}

# Fornecedores de Chassi com a nova hierarquia (Próprio > Dallara > BMW > Aston Martin > Caterham)
const CHASSIS_DATA: Dictionary = {
	"Dallara": {"chassi": 83, "aero": 82, "confiabilidade": 84, "preco": 20},
	"BMW": {"chassi": 80, "aero": 79, "confiabilidade": 81, "preco": 17},
	"Aston Martin": {"chassi": 77, "aero": 76, "confiabilidade": 78, "preco": 15},
	"Caterham": {"chassi": 72, "aero": 70, "confiabilidade": 73, "preco": 12}
}

# =============================================================
# GERAÇÃO DINÂMICA DE PATROCINADORES A CADA NOVO SAVE
# =============================================================

const SPONSOR_PREFIXES = ["Apex", "Quantum", "Veloce", "Aero", "Hyper", "Global", "Nexus", "Titan", "Starlight", "Petro", "Cyber", "Horizon", "Kinetic", "Alpha"]
const SPONSOR_SUFFIXES = ["Tech", "Energy", "Dynamics", "Telecom", "Motors", "Logistics", "AI", "Petroleum", "Capital", "Pharma", "Industries", "Networks"]
const SPONSOR_CATEGORIES = ["Tecnologia", "Energia & Combustível", "Finanças & Cripto", "Telecomunicações", "Automotivo", "Aeroespacial"]

func generate_dynamic_sponsors_for_new_save() -> Array:
	randomize()
	var generated_sponsors = []
	
	# Tipos de slots disponíveis na liga
	var types = ["Master", "Principal", "Principal", "Secundário", "Secundário", "Secundário", "Secundário"]
	
	var used_names = []
	var id_counter = 1
	
	for tier_type in types:
		# Gera um nome aleatório inédito
		var name = ""
		while name == "" or name in used_names:
			var prefix = SPONSOR_PREFIXES[randi() % SPONSOR_PREFIXES.size()]
			var suffix = SPONSOR_SUFFIXES[randi() % SPONSOR_SUFFIXES.size()]
			name = prefix + " " + suffix
		used_names.append(name)
		
		var category = SPONSOR_CATEGORIES[randi() % SPONSOR_CATEGORIES.size()]
		var item = {
			"id": "sp_%d_%d" % [id_counter, randi() % 9999],
			"nome": name,
			"categoria": category,
			"tipo": tier_type, # "Master", "Principal" ou "Secundário"
			"satisfacao": 100, # 0 a 100%
			"contrato_anos": randi_range(1, 3),
			"anos_restantes": 0
		}
		
		# Define os valores com variação aleatória de +/- 20%
		var mult = randf_range(0.8, 1.2)
		
		match tier_type:
			"Master":
				item["valor_temporada"] = snapped(randf_range(25.0, 45.0) * mult, 0.1) # Adiantado no caixa
				item["valor_corrida"] = snapped(randf_range(1.0, 2.5) * mult, 0.1)     # Bônus por GP
				item["valor_ponto"] = snapped(randf_range(0.3, 0.6) * mult, 0.05)     # Bônus por ponto
				item["meta_gp"] = "Pódio ou Top 5 no GP"
				item["multa_rescisao"] = snapped(item["valor_temporada"] * 0.4, 0.1)
				item["reputacao_minima"] = 70
				item["desc"] = "Patrocinador Master (Title Sponsor). Exige alto desempenho da equipe."
				
			"Principal":
				item["valor_temporada"] = snapped(randf_range(10.0, 20.0) * mult, 0.1)
				item["valor_corrida"] = snapped(randf_range(0.5, 1.2) * mult, 0.1)
				item["valor_ponto"] = snapped(randf_range(0.15, 0.35) * mult, 0.05)
				item["meta_gp"] = "Terminar no Top 10"
				item["multa_rescisao"] = snapped(item["valor_temporada"] * 0.3, 0.1)
				item["reputacao_minima"] = 40
				item["desc"] = "Patrocinador Principal. Garante renda estável e bônus por pontos."
				
			"Secundário":
				item["valor_temporada"] = snapped(randf_range(2.0, 8.0) * mult, 0.1)
				item["valor_corrida"] = snapped(randf_range(0.2, 0.6) * mult, 0.05)
				item["valor_ponto"] = snapped(randf_range(0.05, 0.15) * mult, 0.01)
				item["meta_gp"] = "Pontuar no GP"
				item["multa_rescisao"] = snapped(item["valor_temporada"] * 0.2, 0.1)
				item["reputacao_minima"] = 0
				item["desc"] = "Patrocinador Secundário/Regional. Fácil aceitação e menor exigência."
				
		generated_sponsors.append(item)
		id_counter += 1
		
	return generated_sponsors

func get_driver_interests() -> Array:
	return driver_market_interests
	
# Variáveis Globais de Configuração
var ui_scale: float = 1.0
var aspect_index: int = 0
var window_mode_index: int = 1
var music_volume: float = 0.7
var button_sound_volume: float = 1.0

# --- VARIÁVEIS DO MODO MANAGER ---
var is_custom_team: bool = false
var selected_manager_team: Dictionary = {}
var custom_team_data: Dictionary = {
	"nome": "",
	"cor": Color.WHITE,
	"chefe": "",
	"pais": ""
}

# --- TETO ORÇAMENTÁRIO (COST CAP) ---
const COST_CAP_LIMIT: float = 135_000_000.0 # $135 Milhões base por temporada
const UPGRADE_COST: float = 8_500_000.0       # Custo por pacote de evolução (+1 Power Index)
const PLAYER_RD_COST: float = 8_500_000.0
const MIN_UPGRADE_RESERVE: float = 3_000_000.0
const MAX_UPGRADE_RESERVE: float = 15_000_000.0

# Estrutura da equipe do usuário
var user_team = {
	"nome": "Apex Grand Prix",
	"aero": 85,
	"potencia": 88,
	"confiabilidade": 85,
	"peso": 778.0, # Peso em kg registrado
	"orcamento": 100.0,
	"pontos_pd": 1500
}

# Função auxiliar para atualizar o peso via P&D ou Chassi
func update_team_weight(weight_delta: float) -> void:
	# Garante que o peso nunca fique abaixo do limite mínimo regulamentar de 768.0 kg
	user_team["peso"] = max(768.0, user_team["peso"] + weight_delta)

var team_season_expenses: Dictionary = {}
var team_budget_caps: Dictionary = {}
var team_upgrade_reserves: Dictionary = {}
var team_car_construction_years: Dictionary = {}
var last_financial_settlement_year: int = -1

# --- SISTEMA DE MÚLTIPLOS SLOTS DE SAVE ---
const MAX_SAVE_SLOTS: int = 4
var current_slot: int = MAX_SAVE_SLOTS
var auto_save_uses_default_slot: bool = true

@warning_ignore("shadowed_global_identifier")
const TracksData = preload("res://data/tracks_data.gd")
@warning_ignore("shadowed_global_identifier")
const TeamsData = preload("res://data/teams_data.gd")

var tracks: Array = []
var teams: Array = []
var drivers: Array = []
var news_feed: Array = []
var race_history: Array = [] 
var champions_history: Array = [] 
var full_season_archive: Dictionary = {}

var player_finances: Dictionary = {
	"budget": 45000000.0,
	"budget_cap_used": 82500000.0,
	"budget_cap_limit": 135000000.0,
	"projected_prize": 32000000.0
}

var dashboard_layout: Dictionary = {
	"drivers_panel": {"pos": Vector2(20, 80), "size": Vector2(430, 480)},
	"news_panel": {"pos": Vector2(20, 570), "size": Vector2(710, 140)},
	"teams_panel": {"pos": Vector2(460, 80), "size": Vector2(280, 270)},
	"market_panel": {"pos": Vector2(460, 360), "size": Vector2(280, 200)},
	"cal_panel": {"pos": Vector2(750, 80), "size": Vector2(300, 150)},
	"track_info_panel": {"pos": Vector2(750, 240), "size": Vector2(300, 150)},
	"tech_power_panel": {"pos": Vector2(750, 400), "size": Vector2(300, 310)}
}

var transfer_history: Array = [
	{"temporada": "2026", "detalhe": "Lewis Hamilton assina com a Ferrari por 3 anos.", "tipo": "Transferência", "nome": "Lewis Hamilton", "idade": 41, "anos": 3, "equipe": "Ferrari"},
	{"temporada": "2026", "detalhe": "Carlos Sainz fecha acordo com a Williams.", "tipo": "Transferência", "nome": "Carlos Sainz", "idade": 32, "anos": 2, "equipe": "Williams"},
	{"temporada": "2026", "detalhe": "Gabriel Bortoleto promovido a titular na Audi.", "tipo": "Estreia", "nome": "Gabriel Bortoleto", "idade": 21, "anos": 1, "equipe": "Audi"}
]

const F1_POINTS = [25, 18, 15, 12, 10, 8, 6, 4, 2, 1]

func _ready() -> void:
	_load_total_playtime()
	_load_audio_settings()
	load_drivers_from_json()
	init_season_budget_cap()
	if tracks.is_empty():
		tracks = TracksData.get_initial_tracks()
	if teams.is_empty():
		teams = TeamsData.get_initial_teams()
	ensure_full_grid()

func _process(delta: float) -> void:
	total_playtime_seconds += delta
	check_manager_bankruptcy()
	if has_active_save:
		current_save_playtime_seconds += delta
	_playtime_save_elapsed += delta
	if _playtime_save_elapsed >= 15.0:
		_playtime_save_elapsed = 0.0
		_save_total_playtime()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_save_total_playtime()
		_persist_active_save_playtime()

func _load_total_playtime() -> void:
	var config := ConfigFile.new()
	var error := config.load("user://player_stats.cfg")
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("Não foi possível carregar o tempo total de jogo. Erro: %d" % error)
		return
	total_playtime_seconds = maxf(0.0, float(config.get_value("playtime", "total_seconds", 0.0)))

func _load_audio_settings() -> void:
	var config := ConfigFile.new()
	var error := config.load("user://settings.cfg")
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("Não foi possível carregar as configurações de áudio. Erro: %d" % error)
		return
	music_volume = clampf(float(config.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	button_sound_volume = clampf(float(config.get_value("audio", "button_sound_volume", button_sound_volume)), 0.0, 1.0)
	reduce_speed_on_sc = bool(config.get_value("race", "reduce_speed_on_sc", reduce_speed_on_sc))

func save_audio_settings(music: float, button_sound: float, reduce_sc_speed: bool) -> void:
	music_volume = clampf(music, 0.0, 1.0)
	button_sound_volume = clampf(button_sound, 0.0, 1.0)
	reduce_speed_on_sc = reduce_sc_speed
	var config := ConfigFile.new()
	var load_error := config.load("user://settings.cfg")
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		push_error("Não foi possível abrir as configurações de áudio. Erro: %d" % load_error)
		return
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "button_sound_volume", button_sound_volume)
	config.set_value("race", "reduce_speed_on_sc", reduce_speed_on_sc)
	var save_error := config.save("user://settings.cfg")
	if save_error != OK:
		push_error("Não foi possível salvar as configurações de áudio. Erro: %d" % save_error)

func _save_total_playtime() -> void:
	var config := ConfigFile.new()
	var load_error := config.load("user://player_stats.cfg")
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		push_error("Não foi possível abrir as estatísticas de jogo. Erro: %d" % load_error)
		return
	config.set_value("playtime", "total_seconds", total_playtime_seconds)
	var save_error := config.save("user://player_stats.cfg")
	if save_error != OK:
		push_error("Não foi possível salvar o tempo total de jogo. Erro: %d" % save_error)

func _persist_active_save_playtime() -> void:
	if not has_active_save or active_save_path.is_empty() or not FileAccess.file_exists(active_save_path):
		return
	var read_file := FileAccess.open(active_save_path, FileAccess.READ)
	if read_file == null:
		push_error("Não foi possível abrir o save para atualizar o tempo de jogo.")
		return
	var json := JSON.new()
	var parse_error := json.parse(read_file.get_as_text())
	read_file.close()
	if parse_error != OK or not json.get_data() is Dictionary:
		push_error("Não foi possível atualizar o tempo: o arquivo de save está inválido.")
		return
	var save_data: Dictionary = json.get_data()
	save_data["current_save_playtime_seconds"] = current_save_playtime_seconds
	var write_file := FileAccess.open(active_save_path, FileAccess.WRITE)
	if write_file == null:
		push_error("Não foi possível gravar o tempo de jogo no save.")
		return
	write_file.store_string(JSON.stringify(save_data, "\t"))
	write_file.close()

func init_season_budget_cap() -> void:
	team_season_expenses.clear()
	for team in teams:
		var team_name = str(team.get("Nome", team.get("nome", "")))
		team_season_expenses[team_name] = 0.0
		team_upgrade_reserves.erase(team_name)
		team_budget_caps[team_name] = COST_CAP_LIMIT

func get_team_budget_cap(team_name: String) -> float:
	return COST_CAP_LIMIT

func get_team_season_expense(team_name: String) -> float:
	var normalized_name := team_name.strip_edges().to_lower()
	for stored_name in team_season_expenses.keys():
		if str(stored_name).strip_edges().to_lower() == normalized_name:
			return float(team_season_expenses[stored_name])
	return 0.0

func record_team_season_expense(team_name: String, amount: float) -> void:
	var canonical_name := team_name.strip_edges()
	for team in teams:
		var stored_name := str(team.get("Nome", team.get("nome", ""))).strip_edges()
		if stored_name.to_lower() == canonical_name.to_lower():
			canonical_name = stored_name
			break
	if canonical_name.is_empty():
		return
	team_season_expenses[canonical_name] = get_team_season_expense(canonical_name) + maxf(0.0, amount)

func get_manager_difficulty_modifier(effect: String) -> float:
	match effect:
		"cost_cap_penalty":
			return {"easy": 0.5, "normal": 1.0, "hard": 1.5, "extreme": 2.0}.get(manager_difficulty, 1.0)
		"dnf_cost":
			return {"easy": 0.25, "normal": 1.0, "hard": 1.3, "extreme": 1.45}.get(manager_difficulty, 1.0)
		"upgrade_cost":
			return {"easy": 0.5, "normal": 1.0, "hard": 1.25, "extreme": 1.33}.get(manager_difficulty, 1.0)
		"upgrade_gain":
			return 1.1 if manager_difficulty == "easy" else 1.0
		"manufacturing_cost":
			return {"easy": 0.7, "normal": 1.0, "hard": 1.2, "extreme": 1.33}.get(manager_difficulty, 1.0)
		"driver_acceptance":
			return {"easy": 0.1, "normal": 0.0, "hard": -0.15, "extreme": -0.3}.get(manager_difficulty, 0.0)
		"dnf_chance":
			return {"easy": -0.1, "normal": 0.0, "hard": 0.015, "extreme": 0.03}.get(manager_difficulty, 0.0)
		"sponsor_payout":
			return {"easy": 1.15, "normal": 1.0, "hard": 0.95, "extreme": 0.9}.get(manager_difficulty, 1.0)
	return 1.0

func is_player_team(team_name: String) -> bool:
	if game_mode != "manager":
		return false
	var player_team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
	if player_team_name.is_empty():
		player_team_name = str(selected_manager_team.get("Nome", selected_manager_team.get("nome", ""))).strip_edges()
	return not player_team_name.is_empty() and team_name.strip_edges().to_lower() == player_team_name.to_lower()

func get_player_rd_cost() -> float:
	return PLAYER_RD_COST * get_manager_difficulty_modifier("upgrade_cost")

func get_player_manufacturing_cost(base_cost: float) -> float:
	return base_cost * get_manager_difficulty_modifier("manufacturing_cost")

func apply_player_sponsor_payout_modifier(sponsor: Dictionary) -> void:
	var multiplier := get_manager_difficulty_modifier("sponsor_payout")
	for key in ["valor_temporada", "valor_corrida", "valor_ponto"]:
		if sponsor.has(key):
			sponsor[key] = float(sponsor[key]) * multiplier

func record_season_car_construction_expenses() -> void:
	var player_team_name := ""
	if game_mode == "manager":
		player_team_name = str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
		if player_team_name.is_empty():
			player_team_name = str(selected_manager_team.get("Nome", selected_manager_team.get("nome", ""))).strip_edges()

	for team in teams:
		var team_name := str(team.get("Nome", team.get("nome", ""))).strip_edges()
		if team_name.is_empty() or team_name.to_lower() == player_team_name.to_lower():
			continue
		if int(team_car_construction_years.get(team_name, -1)) == current_year:
			continue

		var power_index := clampf(float(get_team_power_index(team)["overall"]), 75.0, 99.0)
		var construction_cost := lerpf(12_000_000.0, 32_000_000.0, (power_index - 75.0) / 24.0)
		record_team_season_expense(team_name, construction_cost)
		team_car_construction_years[team_name] = current_year

func get_team_upgrade_reserve(team_name: String) -> float:
	if not team_upgrade_reserves.has(team_name):
		team_upgrade_reserves[team_name] = randf_range(MIN_UPGRADE_RESERVE, MAX_UPGRADE_RESERVE)
	return float(team_upgrade_reserves[team_name])

func purchase_team_upgrade(team_name: String) -> bool:
	var current_expense := get_team_season_expense(team_name)
	var max_cap: float = get_team_budget_cap(team_name)
	var remaining: float = max_cap - current_expense
	var upgrade_cost: float = UPGRADE_COST
	if is_player_team(team_name):
		upgrade_cost *= get_manager_difficulty_modifier("upgrade_cost")
	
	if remaining < upgrade_cost or remaining - upgrade_cost < get_team_upgrade_reserve(team_name):
		return false
		
	record_team_season_expense(team_name, upgrade_cost)
	
	var team = _get_team_by_name(team_name)
	var last_rank = int(team.get("LastSeasonRank", 5))
	var gain = randi_range(1, 2) if last_rank <= 3 else randi_range(3, 4)
	
	team["PowerIndex"] = team.get("PowerIndex", 75.0) + float(gain)
	return true

func process_ai_team_upgrades() -> void:
	# Dicionário temporário para agrupar as melhorias deste GP por tipo de componente
	# Ex: {"Unidade de Potência": ["Audi (+0.90)", "Williams (+0.82)"], "Chassi": ["Ferrari (+0.64)"]}
	var gp_upgrades_by_type: Dictionary = {
		"Unidade de Potência": [],
		"Aerodinâmica": [],
		"Chassi": [],
		"Confiabilidade": [],
		"Peso": []
	}
	
	var total_upgrades_in_gp = 0

	for t in teams:
		if not bool(t.get("Ativa", true)): 
			continue
		
		var team_name = str(t.get("Nome", ""))
		if game_mode == "manager" and not user_team.is_empty():
			var player_team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
			if team_name.strip_edges().to_lower() == player_team_name.to_lower():
				continue
		var current_expense = get_team_season_expense(team_name)
		var max_cap = get_team_budget_cap(team_name)
		var remaining = max_cap - current_expense
		
		if max_cap <= 0.0 or remaining < UPGRADE_COST \
		or remaining - UPGRADE_COST < get_team_upgrade_reserve(team_name):
			continue
			
		# Chance dinâmica de compra por GP
		var gp_progress = float(current_gp) / float(max(1, tracks.size()))
		var budget_ratio = remaining / max_cap
		var buy_chance = 0.50 if budget_ratio > (1.0 - gp_progress) else 0.30
		
		if randf() > buy_chance:
			continue
			
		# As equipes priorizam confiabilidade, sem deixar de desenvolver os demais componentes.
		var motor_val := float(t.get("Motor", t.get("potencia", 80.0)))
		var aero_val := float(t.get("Aero", t.get("aero", 80.0)))
		var chassis_value: Variant = t.get("Chassi", t.get("chassi", 80.0))
		if chassis_value is Dictionary:
			chassis_value = chassis_value.get("chassi", chassis_value.get("qualidade", 88.0))
		var chassi_val := float(chassis_value)
		var reliability_val := float(t.get("Confiabilidade", t.get("confiabilidade", 80.0)))
		var weight_val := float(t.get("peso", t.get("Peso", 778.0)))
		var uses_legacy_motor: bool = not t.has("Motor")
		var uses_legacy_aero: bool = not t.has("Aero")
		var uses_legacy_reliability: bool = not t.has("Confiabilidade")
		var gain := randf_range(0.5, 1.5)
			
		var available_focuses = []
		if motor_val < 99.0: available_focuses.append(0)
		if aero_val < 99.0: available_focuses.append(1)
		if chassi_val < 99.0: available_focuses.append(2)
		if reliability_val < 99.0: available_focuses.append(3)
		if weight_val > 768.0: available_focuses.append(4)
		
		if available_focuses.size() > 0:
			var focus: int
			if available_focuses.has(3) and randf() < 0.45:
				focus = 3
			elif available_focuses.has(4) and randf() < 0.30:
				focus = 4
			else:
				var other_focuses: Array = available_focuses.filter(func(item): return item != 3 and item != 4)
				if not other_focuses.is_empty():
					focus = other_focuses[randi() % other_focuses.size()]
				elif available_focuses.has(4):
					focus = 4
				else:
					focus = 3
			var component_name = ""
			var weight_reduction := 0.0
			
			if focus == 0:
				t["Motor"] = min(99.0, motor_val + gain)
				if uses_legacy_motor:
					t["potencia"] = t["Motor"]
				component_name = "Unidade de Potência"
			elif focus == 1:
				t["Aero"] = min(99.0, aero_val + gain)
				if uses_legacy_aero:
					t["aero"] = t["Aero"]
				component_name = "Aerodinâmica"
			elif focus == 2:
				t["Chassi"] = min(99.0, chassi_val + gain)
				component_name = "Chassi"
			elif focus == 3:
				t["Confiabilidade"] = min(99.0, reliability_val + gain)
				if uses_legacy_reliability:
					t["confiabilidade"] = t["Confiabilidade"]
				component_name = "Confiabilidade"
			elif focus == 4:
				weight_reduction = minf(randf_range(0.05, 0.6), weight_val - 768.0)
				if weight_reduction > 0.0:
					t["peso"] = maxf(768.0, weight_val - weight_reduction)
					component_name = "Peso"

			if not component_name.is_empty():
				record_team_season_expense(team_name, UPGRADE_COST)
				total_upgrades_in_gp += 1
				
				# Formata o trecho individual (ex: "Audi (+0.90)")
				var entry_str := "%s (-%.2f kg)" % [team_name, weight_reduction] if component_name == "Peso" else "%s (+%.2f)" % [team_name, gain]
				gp_upgrades_by_type[component_name].append(entry_str)
	# MONTA E EXIBE A MENSAGEM AGRUPADA APENAS SE HOUVER UPGRADES NO GP
	if total_upgrades_in_gp > 0:
		var summary_parts: Array = []
		
		for comp in ["Unidade de Potência", "Aerodinâmica", "Chassi", "Confiabilidade", "Peso"]:
			var team_list: Array = gp_upgrades_by_type[comp]
			if team_list.size() > 0:
				var teams_formatted = ""
				if team_list.size() == 1:
					teams_formatted = team_list[0]
				elif team_list.size() == 2:
					teams_formatted = team_list[0] + " e " + team_list[1]
				else:
					var all_except_last = team_list.slice(0, team_list.size() - 1)
					teams_formatted = ", ".join(all_except_last) + " e " + team_list.back()
				
				if comp == "Peso":
					summary_parts.append("%s reduzem o peso dos carros" % teams_formatted)
				else:
					var action_verb = "Atualizam a" if comp == "Unidade de Potência" else "Atualizam"
					summary_parts.append("%s %s %s" % [teams_formatted, action_verb, comp])

		var final_msg = "🛠️ UPGRADES: " + ". ".join(summary_parts) + "."
		add_news(final_msg)

func _recalculate_team_handicaps_and_reset_caps() -> void:
	var sorted_teams = teams.duplicate()
	sorted_teams.sort_custom(func(a, b): return int(a.get("Pontos", 0)) > int(b.get("Pontos", 0)))
	
	var total_teams = sorted_teams.size()
	
	for i in range(total_teams):
		var team_name = str(sorted_teams[i].get("Nome", ""))
		var rank = i + 1
		
		var real_team = _get_team_by_name(team_name)
		if not real_team.is_empty():
			real_team["LastSeasonRank"] = rank
			var player_team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
			if not player_team_name.is_empty() and player_team_name.to_lower() == team_name.strip_edges().to_lower():
				user_team["LastSeasonRank"] = rank
		
		team_budget_caps[team_name] = COST_CAP_LIMIT
		
	team_season_expenses.clear()
	team_upgrade_reserves.clear()
	for t in teams:
		team_season_expenses[t["Nome"]] = 0.0

func record_gp_salary_expenses(results: Array) -> void:
	var race_count := maxi(1, tracks.size())
	for result_value in results:
		if not result_value is Dictionary:
			continue
		var result: Dictionary = result_value
		var team_name := str(result.get("Equipe", result.get("equipe", ""))).strip_edges()
		if team_name.is_empty():
			continue
		var salary_millions := float(result.get("salario", 0.0))
		if salary_millions <= 0.0:
			var driver := _get_driver_by_name(str(result.get("Nome", result.get("nome", ""))))
			salary_millions = float(driver.get("salario", 0.0))
		record_team_season_expense(team_name, maxf(0.0, salary_millions) * 1_000_000.0 / float(race_count))

func get_team_cost_cap_penalty(team_name: String) -> int:
	var cap := get_team_budget_cap(team_name)
	if cap <= 0.0:
		return 0
	var excess := get_team_season_expense(team_name) - cap
	if excess <= 0.0:
		return 0
	var excess_percent := int(floor((excess / cap) * 100.0 + 0.000001))
	var available_points := maxi(0, int(_get_team_by_name(team_name).get("Pontos", 0)))
	var penalty_multiplier := get_manager_difficulty_modifier("cost_cap_penalty") if is_player_team(team_name) else 1.0
	return mini(available_points, int(floor(float(excess_percent * 2) * penalty_multiplier)))

func get_team_championship_points(team_name: String) -> int:
	var team := _get_team_by_name(team_name)
	if team.is_empty():
		return 0
	return maxi(0, int(team.get("Pontos", 0)) - get_team_cost_cap_penalty(team_name))

func apply_race_points(standings: Array) -> void:
	for i in range(min(10, standings.size())):
		var driver_data = standings[i]
		if driver_data.get("dnf", false) or driver_data.get("abandonou", false):
			continue
			
		var pts = F1_POINTS[i]
		var driver_name = str(driver_data.get("Nome", ""))
		var team_name = str(driver_data.get("Equipe", ""))
		
		for d in drivers:
			if str(d.get("Nome", "")).strip_edges().to_lower() == driver_name.strip_edges().to_lower():
				d["Pontos"] = int(d.get("Pontos", 0)) + pts
				break
				
		for t in teams:
			if str(t.get("Nome", "")).strip_edges().to_lower() == team_name.strip_edges().to_lower():
				t["Pontos"] = int(t.get("Pontos", 0)) + pts
				var player_team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
				if not player_team_name.is_empty() and player_team_name.to_lower() == team_name.strip_edges().to_lower():
					user_team["Pontos"] = int(t["Pontos"])
				break

func load_drivers_from_json() -> void:
	var path = "res://drivers_data.json"
	if FileAccess.file_exists(path):
		var file = FileAccess.open(path, FileAccess.READ)
		if file:
			var content = file.get_as_text()
			file.close()
			var json = JSON.new()
			if json.parse(content) == OK:
				drivers.clear()
				var loaded_data = json.get_data()
				if loaded_data is Array:
					drivers = loaded_data
				sanitize_unique_drivers()
				return
	print_debug("Aviso: drivers_data.json não encontrado ou inválido!")
	# Ao carregar ou sanitizar os pilotos no início da carreira
	for d in drivers:
		if not d.has("races_with_team"):
			# Pilotos titulares do grid inicial já têm histórico longo com suas equipes
			d["races_with_team"] = 24

func sanitize_unique_drivers() -> void:
	if drivers == null or drivers.size() == 0:
		return
		
	var unique_list: Array = []
	var seen_names: Dictionary = {}
	
	for d in drivers:
		var d_name = str(d.get("Nome", d.get("nome", ""))).strip_edges()
		if d_name.is_empty():
			continue
			
		var key = d_name.to_lower()
		if not seen_names.has(key):
			seen_names[key] = true
			unique_list.append(d)
			
	drivers = unique_list

func ensure_full_grid() -> void:
	for t in teams:
		var t_name = str(t.get("Nome", ""))
		if _is_manager_offseason_team(t_name):
			continue
		var t_drivers = get_team_drivers(t_name)
		while t_drivers.size() < 2:
			_auto_fill_team_seat(t_name)
			t_drivers = get_team_drivers(t_name)

func _is_manager_offseason_team(team_name: String) -> bool:
	if game_mode != "manager" or current_session != "manager_offseason":
		return false
	var player_team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
	return not player_team_name.is_empty() and team_name.strip_edges().to_lower() == player_team_name.to_lower()

# Calcula o Power Index garantindo a escala 0-100 para todas as equipes
func get_team_power_index(team_input) -> Dictionary:
	var team_dict: Dictionary = {}
	
	if typeof(team_input) == TYPE_STRING:
		var t_name = str(team_input)
		if not user_team.is_empty() and str(user_team.get("nome", user_team.get("Nome", ""))) == t_name:
			team_dict = user_team
		elif "teams" in self and teams != null:
			for t in teams:
				if str(t.get("nome", t.get("Nome", t.get("team_name", "")))) == t_name:
					team_dict = t
					break
	elif typeof(team_input) == TYPE_DICTIONARY:
		team_dict = team_input

	if team_dict.is_empty():
		return {"overall": 75.0}

	# Converte valores da escala 0.0-1.0 para 0.0-100.0 se necessário
	var _get_normalized_val = func(d: Dictionary, keys: Array, default_val: float) -> float:
		for k in keys:
			if d.has(k) and d[k] != null:
				var v = d[k]
				var num: float = 0.0
				if typeof(v) == TYPE_DICTIONARY:
					var nested_value: Variant = v.get("qualidade", v.get("potencia", v.get("level", v.get("value", null))))
					if not (nested_value is int or nested_value is float):
						continue
					num = float(nested_value)
				elif v is int or v is float:
					num = float(v)
				elif v is String and str(v).is_valid_float():
					num = float(v)
				else:
					continue
				if num > 0.0 and num <= 1.0:
					num = num * 100.0
				return num
		return default_val

	var motor_val = _get_normalized_val.call(team_dict, ["potencia", "Potencia", "Motor", "motor", "engine", "Engine"], 75.0)
	var aero_val = _get_normalized_val.call(team_dict, ["aero", "Aero", "aerodinamica", "Aerodinamica"], 75.0)
	var chassis_val = _get_normalized_val.call(team_dict, ["chassi", "Chassi", "chassis", "Chassis"], 75.0)
	var rel_val = _get_normalized_val.call(team_dict, ["confiabilidade", "Confiabilidade", "reliability"], 75.0)

	var min_weight: float = 768.0
	var current_weight: float = min_weight
	for weight_key in ["peso", "Peso", "weight", "Weight"]:
		var weight_value: Variant = team_dict.get(weight_key)
		if weight_value is int or weight_value is float:
			current_weight = float(weight_value)
			break
		if weight_value is String and str(weight_value).is_valid_float():
			current_weight = float(weight_value)
			break
	if current_weight > 5000.0:
		current_weight = current_weight / 1000.0
	if current_weight <= 0.0:
		current_weight = min_weight

	var weight_percentage = clampf((min_weight / current_weight) * 100.0, 0.0, 100.0)
	var final_power_index = (motor_val + aero_val + chassis_val + rel_val + weight_percentage) / 5.0

	return {
		"overall": snapped(final_power_index, 0.1)
	}

func add_news(msg: String) -> void:
	news_feed.push_front("[" + str(current_year) + " - GP " + str(current_gp) + "] " + msg)
	if news_feed.size() > 15:
		news_feed.pop_back()

func add_news_event(text: String) -> void:
	add_news(text)

func _check_is_dnf(res: Dictionary) -> bool:
	if bool(res.get("dnf", false)) or bool(res.get("is_dnf", false)) or bool(res.get("abandonou", false)) or bool(res.get("retired", false)):
		return true
	if res.has("is_active") and not bool(res.get("is_active", true)):
		return true
	if res.has("active") and not bool(res.get("active", true)):
		return true

	var status_str = str(res.get("Status", res.get("status", ""))).to_lower().strip_edges()
	if status_str.is_empty():
		return false

	var dnf_keywords = [
		"abandonou", "dnf", "retired", "out", "quebra", "batida", 
		"colisao", "colisão", "acidente", "motor", "cambio", "câmbio", 
		"freio", "suspensao", "suspensão", "rodou", "dano", "desclassific", "disqualif"
	]

	for kw in dnf_keywords:
		if status_str.contains(kw):
			return true

	return false

func process_post_race_morale_and_respect(standings: Array) -> void:
	for d in standings:
		var driver_name = str(d.get("Nome", d.get("nome", "")))
		var pos = int(d.get("pos", 22))
		var is_dnf := _check_is_dnf(d)
		var result_team_name := str(d.get("Equipe", d.get("equipe", ""))).strip_edges()
		if is_dnf:
			_apply_dnf_financial_penalty(result_team_name)
		
		var real_driver = _get_driver_by_name(driver_name)
		if real_driver.is_empty():
			continue
			
		var current_morale = float(real_driver.get("Moral", 75.0))
		var morale_change = 0.0
		var team_name = str(real_driver.get("Equipe", ""))
		
		if is_dnf:
			morale_change -= 3.0
			real_driver["corridas_sem_dnf_ajuda"] = 0
			real_driver["corridas_sem_abandonar"] = 0
		else:
			var streak_ajuda = int(real_driver.get("corridas_sem_dnf_ajuda", 0)) + 1
			real_driver["corridas_sem_dnf_ajuda"] = streak_ajuda
			
			if current_morale <= 30.0 or bool(real_driver.get("ajuda_ativa", false)):
				real_driver["ajuda_ativa"] = true
				
				if streak_ajuda >= 2:
					morale_change += 8.0
					real_driver["bonus_temporario_laps"] = 2
					real_driver["ajuda_ativa"] = false
					real_driver["corridas_sem_dnf_ajuda"] = 0
					add_news_event("💪 SUPERAÇÃO: %s superou a fase ruim com 2 corridas limpas e ganhou um impulso de confiança!" % driver_name)

		var temp_bonus = int(real_driver.get("bonus_temporario_laps", 0))
		if temp_bonus > 0:
			real_driver["bonus_temporario_laps"] = temp_bonus - 1
		
		var final_morale = clampf(current_morale + morale_change, 0.0, 100.0)
		real_driver["Moral"] = final_morale
		
		if final_morale <= 0.0 and team_name != "Free Agent" and team_name != "Aposentado":
			fire_driver(team_name, driver_name)
			continue
			
		if not is_dnf:
			var target_max_pos = _get_team_target_position(team_name)
			if pos <= target_max_pos - 2:
				morale_change += 3.0
			elif pos <= target_max_pos:
				morale_change += 1.0
			elif pos > target_max_pos + 3:
				morale_change -= 2.0
				
		var teammate_pos = _get_teammate_finish_position(standings, team_name, driver_name)
		if teammate_pos < 99:
			if pos < teammate_pos:
				morale_change += 1.0
			elif pos > teammate_pos:
				morale_change -= 1.0
				
		var new_morale = clampf(current_morale + morale_change, 0.0, 100.0)
		real_driver["Moral"] = new_morale

func _get_team_target_position(team_name: String) -> int:
	var team = _get_team_by_name(team_name)
	var overall = float(team.get("Motor", 80) + team.get("Aero", 80) + team.get("Chassi", 80)) / 3.0
	
	if overall >= 88.0: return 6
	elif overall >= 80.0: return 12
	return 18

func _get_teammate_finish_position(standings: Array, team_name: String, driver_name: String) -> int:
	for d in standings:
		var t = str(d.get("Equipe", d.get("equipe", "")))
		var n = str(d.get("Nome", d.get("nome", "")))
		if t.strip_edges().to_lower() == team_name.strip_edges().to_lower() and n.strip_edges().to_lower() != driver_name.strip_edges().to_lower():
			return int(d.get("pos", 99))
	return 99

func _update_driver_stats_after_race(driver: Dictionary, grid_start_pos: int, race_finish_pos: int, is_dnf: bool) -> void:
	var pos_diff := grid_start_pos - race_finish_pos
	if pos_diff > 0:
		driver["PosicoesGanhaAno"] = int(driver.get("PosicoesGanhaAno", 0)) + pos_diff
	elif pos_diff < 0:
		driver["PosicoesPerdidasAno"] = int(driver.get("PosicoesPerdidasAno", 0)) + abs(pos_diff)

	if is_dnf:
		driver["DNFsAno"] = int(driver.get("DNFsAno", 0)) + 1
		driver["SequenciaPontos"] = 0
	else:
		if race_finish_pos <= 10:
			driver["SequenciaPontos"] = int(driver.get("SequenciaPontos", 0)) + 1
		else:
			driver["SequenciaPontos"] = 0

func record_completed_race(results: Array, track_name: String = "") -> void:
	if race_finished or results.is_empty():
		return

	record_gp_salary_expenses(results)
	var podium: Array = []
	var podium_teams: Array = []
	var winner_team := ""
	for i in range(results.size()):
		var result: Dictionary = results[i]
		var driver_name := str(result.get("Nome", result.get("nome", "")))
		var is_dnf := _check_is_dnf(result)
		result["pos"] = i + 1
		result["dnf"] = is_dnf
		result["abandonou"] = is_dnf
		var podium_position := 0
		if not is_dnf and podium.size() < 3:
			podium.append(driver_name)
			var podium_team := str(result.get("Equipe", result.get("equipe", "")))
			podium_teams.append(podium_team)
			podium_position = podium.size()
			if podium_position == 1:
				winner_team = podium_team

		var grid_position := int(result.get("grid_start_pos", result.get("grid_pos", i + 1)))
		result["grid_pos"] = grid_position
		var db_driver := _get_driver_by_name(driver_name)
		if not db_driver.is_empty():
			_update_driver_stats_after_race(db_driver, grid_position, i + 1, is_dnf)
			if podium_position > 0:
				if podium_position == 1:
					db_driver["VitoriasAno"] = int(db_driver.get("VitoriasAno", 0)) + 1
				db_driver["PodiosAno"] = int(db_driver.get("PodiosAno", 0)) + 1
			var team_name := str(db_driver.get("Equipe", ""))
			if team_name != "Free Agent" and team_name != "Aposentado" and not team_name.is_empty():
				db_driver["races_with_team"] = int(db_driver.get("races_with_team", 0)) + 1

	apply_race_points(results)
	_process_race_sponsor_payments(results)
	_sync_user_team_driver_season_stats()
	record_standings_history_after_gp()
	record_gp_constructors_snapshot()

	if track_name.is_empty() and current_gp > 0 and current_gp <= tracks.size():
		track_name = str(tracks[current_gp - 1].get("Nome", "GP"))
	var winner := str(podium[0]) if podium.size() > 0 else "-"
	var track_index := current_gp - 1
	if podium.size() > 0 and track_index >= 0 and track_index < tracks.size():
		record_gp_winner(track_index, winner, winner_team)
	race_history.append({
		"year": current_year,
		"gp_num": current_gp,
		"gp_index": current_gp,
		"track": track_name,
		"winner": winner,
		"winner_team": winner_team,
		"second": str(podium[1]) if podium.size() > 1 else "-",
		"third": str(podium[2]) if podium.size() > 2 else "-",
		"podium": podium.duplicate(),
		"podium_teams": podium_teams.duplicate()
	})
	race_finished = true
	_update_manager_debt_race_streak()

func _update_manager_debt_race_streak() -> void:
	if game_mode != "manager" or user_team.is_empty():
		consecutive_debt_races = 0
		return

	var cash := float(user_team.get("orcamento", user_team.get("budget", 0.0)))
	if cash <= -50.0:
		check_manager_bankruptcy()
		return
	if cash <= -15.0:
		consecutive_debt_races += 1
	else:
		consecutive_debt_races = 0

	if consecutive_debt_races > 3 and can_inject_team_capital() \
	and (capital_warning_last_year != current_year or capital_warning_last_gp != current_gp):
		capital_warning_last_year = current_year
		capital_warning_last_gp = current_gp
		manager_capital_injection_suggested.emit(
			str(user_team.get("nome", user_team.get("Nome", "Equipe"))),
			cash
		)

func check_manager_bankruptcy(force_emit: bool = false) -> void:
	if (bankruptcy_alert_emitted and not force_emit) or game_mode != "manager" or user_team.is_empty():
		return
	var cash := float(user_team.get("orcamento", user_team.get("budget", 0.0)))
	if cash <= -50.0:
		bankruptcy_alert_emitted = true
		manager_bankruptcy_declared.emit(
			str(user_team.get("nome", user_team.get("Nome", "Equipe"))),
			cash
		)

func _process_race_sponsor_payments(results: Array) -> void:
	if game_mode != "manager" or user_team.is_empty():
		return

	var team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
	if team_name.is_empty():
		return

	var team_points := 0
	for index in range(mini(F1_POINTS.size(), results.size())):
		var result: Dictionary = results[index]
		var result_team := str(result.get("Equipe", result.get("equipe", ""))).strip_edges()
		if result_team.to_lower() == team_name.to_lower() and not _check_is_dnf(result):
			team_points += F1_POINTS[index]

	var race_income := 0.0
	for sponsor_value in user_team.get("patrocinadores", []):
		if not sponsor_value is Dictionary:
			continue
		var sponsor: Dictionary = sponsor_value
		race_income += maxf(0.0, float(sponsor.get("valor_corrida", 0.0)))
		race_income += maxf(0.0, float(sponsor.get("valor_ponto", 0.0))) * team_points

	if race_income <= 0.0:
		return

	var current_cash := float(user_team.get("orcamento", user_team.get("budget", 0.0)))
	user_team["orcamento"] = current_cash + race_income
	register_financial_transaction("patrocinios_acumulados", race_income)

func _sync_user_team_driver_season_stats() -> void:
	if user_team.is_empty():
		return

	var roster: Array = user_team.get("pilotos", [])
	for roster_value in roster:
		if not roster_value is Dictionary:
			continue
		var roster_driver: Dictionary = roster_value
		var driver_name := str(roster_driver.get("Nome", roster_driver.get("nome", "")))
		var season_driver := _get_driver_by_name(driver_name)
		if season_driver.is_empty():
			continue

		for stat in ["Pontos", "VitoriasAno", "PodiosAno", "DNFsAno", "PosicoesGanhaAno", "PosicoesPerdidasAno"]:
			roster_driver[stat] = int(season_driver.get(stat, 0))
		roster_driver["pontos"] = int(season_driver.get("Pontos", 0))
		roster_driver["vitorias"] = int(season_driver.get("VitoriasAno", 0))
		roster_driver["podios"] = int(season_driver.get("PodiosAno", 0))
		roster_driver["AnosContrato"] = int(season_driver.get("AnosContrato", 0))
		roster_driver["contrato_anos"] = int(season_driver.get("AnosContrato", 0))

# =============================================================
# VARIÁVEIS DE CONTROLE DE SIMULAÇÃO EM LOTE
# =============================================================
var is_batch_simulating: bool = false
var remaining_seasons_to_simulate: int = 0

# =============================================================
# SIMULAÇÃO EM LOTE DE TEMPORADAS (SEM RECURSÃO / SEM STACK OVERFLOW)
# =============================================================

func run_season_batch_simulation(seasons_count: int) -> void:
	if seasons_count <= 0:
		return
		
	is_batch_simulating = true
	remaining_seasons_to_simulate = seasons_count
	
	# Laço iterativo seguro que roda sem estourar a pilha de memória (Stack Overflow)
	while remaining_seasons_to_simulate > 0 and is_batch_simulating:
		remaining_seasons_to_simulate -= 1
		
		# 1. Simula todos os GPs da temporada atual até o fim do calendário
		while current_gp <= tracks.size():
			simulate_current_gp_fast()
			if current_gp <= 0:
				break
	
	# Finalizou o lote inteiro de temporadas
	is_batch_simulating = false
	print("🏁 Simulação em lote concluída com sucesso! Ano atual: %d" % current_year)
	
	# Atualiza a interface do jogo para o ano atual
	if current_view == "dashboard":
		var main_tree = get_tree()
		if main_tree and main_tree.current_scene:
			if main_tree.current_scene.has_method("build_ui"):
				main_tree.current_scene.call("build_ui")

# 3. Função para exibir aviso/resumo quando o lote terminar
func _show_batch_simulation_completed() -> void:
	print("🏁 Simulação em lote concluída! Ano atual: %d" % current_year)
	# Se existir a função de exibir modal/resumo no seu projeto, chame-a aqui:
	if has_method("open_season_summary_dialog"):
		call("open_season_summary_dialog")

# =============================================================
# SIMULAÇÃO RÁPIDA DE UM ÚNICO GP (CÓDIGO ORIGINAL MANTIDO)
# =============================================================
func simulate_current_gp_fast(end_season_if_final: bool = true) -> void:
	ensure_full_grid()
	if current_gp > tracks.size():
		return
	process_due_user_team_upgrades()
		
	var engine = RaceEngine.new()
	var current_track = tracks[current_gp - 1]
	
	if engine.has_method("setup_race"):
		engine.setup_race(current_track)
	
	if engine.has_method("skip_practice_sessions_for_fast_simulation"):
		engine.skip_practice_sessions_for_fast_simulation()
	while engine.has_method("skip_to_end_of_quali_session") \
	and not engine.is_quali_done():
		var phase_before_skip := str(engine.quali_phase)
		engine.skip_to_end_of_quali_session()
		if str(engine.quali_phase) == phase_before_skip:
			break

	for driver in engine.race_drivers:
		if bool(driver.get("manager_controlled", false)):
			driver["pre_race_strategy_confirmed"] = true
			driver["red_flag_strategy_confirmed"] = true
	
	var grid_positions: Dictionary = {}
	if engine.get("race_drivers") != null and engine.race_drivers is Array:
		for idx in range(engine.race_drivers.size()):
			var d_name = engine.race_drivers[idx].get("Nome", engine.race_drivers[idx].get("nome", ""))
			grid_positions[d_name] = idx + 1
	
	var total_laps = int(current_track.get("Voltas", 70))
	var safety_counter = 0
	var max_iterations = total_laps + 10
	
	while not _is_engine_done(engine) and safety_counter < max_iterations:
		if engine.has_method("process_lap"):
			var lap_result: Dictionary = engine.process_lap()
			if lap_result.get("awaiting_manager_pit", false):
				for driver in engine.race_drivers:
					if bool(driver.get("manager_controlled", false)) and str(driver.get("Status", "")) == "Na Pista":
						var compound := str(driver.get("tire_compound", "Medium"))
						if engine._get_ideal_compound_for_water(engine.water_level) not in ["Wet", "Inter"]:
							compound = engine._select_next_dry_compound(driver, engine.total_laps - engine.current_lap)
						driver["pit_requested"] = true
						driver["pit_requested_tire"] = compound
						driver["planned_pit_tire"] = compound
			if lap_result.get("red_flag", false):
				for driver in engine.race_drivers:
					if bool(driver.get("manager_controlled", false)) and str(driver.get("Status", "")) == "Na Pista":
						driver["red_flag_tire_compound"] = str(driver.get("tire_compound", "Medium"))
						driver["red_flag_strategy_confirmed"] = true
				engine.resolve_red_flag_restart()
			if engine.current_lap >= engine.total_laps and not engine.pending_red_flag_modal:
				engine.finish_race()
		safety_counter += 1
		
	var results: Array = engine.race_drivers if engine.get("race_drivers") != null else []
	for i in range(results.size()):
		var d_name = results[i].get("Nome", results[i].get("nome", ""))
		results[i]["grid_pos"] = grid_positions.get(d_name, i + 1)
		
		var is_dnf = _check_is_dnf(results[i])
		results[i]["dnf"] = is_dnf
		results[i]["abandonou"] = is_dnf

	if results.size() > 0:
		var track_name := str(current_track.get("Nome", "GP"))
		record_completed_race(results, track_name)
		process_post_race_morale_and_respect(results)
		process_ai_team_upgrades()
		process_mid_season_renewals()

	if current_gp >= tracks.size():
		if end_season_if_final:
			end_season_and_advance_year()
		else:
			current_gp = tracks.size() + 1
			race_finished = false
	else:
		current_gp += 1
		race_finished = false

func record_gp_constructors_snapshot() -> void:
	var snapshot: Dictionary = {}
	for t in teams:
		var team_name := str(t.get("Nome", t.get("nome", "")))
		snapshot[team_name] = get_team_championship_points(team_name)
		
	constructors_points_history.append({
		"gp": current_gp,
		"points": snapshot
	})

func _is_engine_done(engine) -> bool:
	if engine == null: return true
	if engine.has_method("is_finished"): return engine.is_finished()
	return str(engine.get("race_state")).to_upper() == "FINISHED" or str(engine.get("race_state")).to_upper() == "RED_FLAG"

func can_team_sign_driver(team_name: String, driver_power_index: float) -> bool:
	var team = _get_team_by_name(team_name)
	var respect = team.get("Respeito", 50)
	if driver_power_index >= 90.0 and respect < 75: return false
	if driver_power_index >= 80.0 and respect < 50: return false
	return true

func is_driver_interested_in_team(driver_name: String, target_team_name: String) -> bool:
	var driver = _get_driver_by_name(driver_name)
	var morale = driver.get("Moral", 50)
	var target_power = get_team_power_index(target_team_name)["overall"]
	if morale > 80 and target_power < 75.0: return false
	return true

const MAX_CONTRACT_YEARS: int = 10

# Determina a duração do contrato (1 a 10 anos no máximo)
func calculate_contract_offer_years(driver_name: String, team_name: String) -> int:
	var driver = _get_driver_by_name(driver_name)
	var morale = float(driver.get("Moral", 75.0))
	var team = _get_team_by_name(team_name)
	var respect = float(team.get("Respeito", 50))
	
	var offer_years: int = 0
	
	if morale >= 85.0 and respect >= 65.0:
		offer_years = randi_range(6, 10) # Oferta máxima permitida (até 10 anos)
	elif morale >= 75.0:
		offer_years = randi_range(4, 6)
	elif morale >= 55.0:
		offer_years = randi_range(2, 4)
	elif morale >= 25.0:
		offer_years = 1
	else:
		offer_years = 0
		
	return clampi(offer_years, 0, MAX_CONTRACT_YEARS)

func fire_driver(team_name: String, driver_name: String) -> void:
	var driver = _get_driver_by_name(driver_name)
	if not driver.is_empty():
		driver["Equipe"] = "Free Agent"
		driver["AnosContrato"] = 0
		driver["Moral"] = 50.0
		
		var fired_by: Array = driver.get("demitido_por_equipes", [])
		if not fired_by.has(team_name):
			fired_by.append(team_name)
		driver["demitido_por_equipes"] = fired_by
		
		log_transfer_event("🚨 DEMISSÃO: " + driver_name + " foi demitido da " + team_name + " por baixo desempenho!", "Demissão", driver_name, team_name, int(driver.get("Idade", 25)))

	_auto_fill_team_seat(team_name)

func driver_resigns(driver_name: String) -> void:
	var driver = _get_driver_by_name(driver_name)
	if not driver.is_empty():
		var team_name = str(driver.get("Equipe", ""))
		if team_name != "Free Agent" and team_name != "Aposentado":
			driver["Equipe"] = "Free Agent"
			driver["AnosContrato"] = 0
			driver["Moral"] = 40.0
			
			log_transfer_event("🚨 RESCISÃO: " + driver_name + " pediu demissão da " + team_name + " por insatisfação com a equipe!", "Rescisão", driver_name, team_name, int(driver.get("Idade", 25)))
			
			_auto_fill_team_seat(team_name)

func _auto_fill_team_seat(team_name: String) -> void:
	if _is_manager_offseason_team(team_name):
		return
	var current_drivers = get_team_drivers(team_name)
	if current_drivers.size() >= 2:
		return

	var free_agents: Array = []
	for d in drivers:
		if str(d.get("Equipe", "")).strip_edges().to_lower() == "free agent":
			var fired_by: Array = d.get("demitido_por_equipes", [])
			if not fired_by.has(team_name):
				free_agents.append(d)
				
	free_agents.sort_custom(func(a, b): return int(a.get("Overall", 0)) > int(b.get("Overall", 0)))
	
	if free_agents.size() > 0:
		var candidate = free_agents[0]
		candidate["Equipe"] = team_name
		candidate["races_with_team"] = 0
		candidate["AnosContrato"] = randi_range(2, 3)
		candidate["Moral"] = 75.0
		candidate["seasons_without_contract"] = 0
		
		# Se o piloto nunca correu na temporada atual, garante estatísticas zeradas
		if not candidate.has("CorridasAno"): candidate["CorridasAno"] = 0
		
		log_transfer_event("✍️ REPOSIÇÃO: " + team_name + " contratou " + str(candidate["Nome"]) + " por " + str(candidate["AnosContrato"]) + " ano(s)!", "Contratação", str(candidate["Nome"]), team_name, int(candidate.get("Idade", 25)), int(candidate["AnosContrato"]))
		
		_auto_fill_team_seat(team_name)
		candidate["races_with_team"] = 0
		return

	var rookie_name = "Novato " + team_name.substr(0, 3).to_upper() + " " + str(randi_range(10, 99))
	var ovr = randi_range(68, 75)
	add_new_driver(rookie_name, randi_range(18, 21), ovr, ovr, ovr, ovr, ovr, ovr, team_name)
	
	# Reseta o tempo de casa do novo piloto promovido
	var new_rookie = _get_driver_by_name(rookie_name)
	if not new_rookie.is_empty():
		new_rookie["races_with_team"] = 0

func get_team_drivers(team_name: String) -> Array:
	var list: Array = []
	var target = team_name.strip_edges().to_lower()
	for d in drivers:
		var eq = str(d.get("Equipe", "")).strip_edges().to_lower()
		if eq == target:
			list.append(d)
	return list

# Retorna todos os pilotos únicos que estão em uma equipe ou que já participaram da temporada
func get_season_drivers() -> Array:
	var season_drivers: Array = []
	var seen_names: Dictionary = {}
	
	for d in drivers:
		var d_name = str(d.get("Nome", d.get("nome", ""))).strip_edges().to_lower()
		if d_name.is_empty() or seen_names.has(d_name):
			continue
			
		var eq = str(d.get("Equipe", "Free Agent")).strip_edges()
		var pts = int(d.get("Pontos", 0))
		var vits = int(d.get("VitoriasAno", 0))
		var pods = int(d.get("PodiosAno", 0))
		var dnfs = int(d.get("DNFsAno", 0))
		var gps = int(d.get("CorridasAno", d.get("gps_disputados", 0)))
		var has_hist = d.has("HistoricoPosicoes") and (d["HistoricoPosicoes"] is Array) and d["HistoricoPosicoes"].size() > 0
		
		var is_active_team = (eq != "Free Agent" and eq != "Aposentado" and not eq.is_empty())
		var has_participated = (pts > 0 or vits > 0 or pods > 0 or dnfs > 0 or gps > 0 or has_hist)
		
		if is_active_team or has_participated:
			seen_names[d_name] = true
			season_drivers.append(d)
			
	return season_drivers

func log_transfer_event(detail: String, type_str: String = "Transferência", driver_name: String = "", team_name: String = "", driver_age: int = 25, contract_years: int = 1) -> void:
	var entry = {
		"ano": current_year,
		"gp_num": current_gp,
		"temporada": str(current_year),
		"detalhe": detail,
		"tipo": type_str
	}
	if not driver_name.is_empty():
		entry["nome"] = driver_name
		entry["equipe"] = team_name
		entry["idade"] = driver_age
		entry["anos"] = contract_years
	
	if "transfer_history" in self:
		transfer_history.push_front(entry)
		
	add_news("[%d - GP %d] %s" % [current_year, current_gp, detail])

func get_season_summary() -> Dictionary:
	# Se estiver em simulação rápida em lote, não abre a interface e retorna um Dicionário vazio
	if is_batch_simulating:
		return {}

	var season_drivers := get_season_drivers().duplicate(true)
	season_drivers.sort_custom(func(a, b):
		var points_a := int(a.get("Pontos", 0))
		var points_b := int(b.get("Pontos", 0))
		if points_a != points_b:
			return points_a > points_b
		var wins_a := int(a.get("VitoriasAno", 0))
		var wins_b := int(b.get("VitoriasAno", 0))
		if wins_a != wins_b:
			return wins_a > wins_b
		var podiums_a := int(a.get("PodiosAno", 0))
		var podiums_b := int(b.get("PodiosAno", 0))
		if podiums_a != podiums_b:
			return podiums_a > podiums_b
		return str(a.get("Nome", "")) < str(b.get("Nome", ""))
	)

	var constructor_tiebreak: Dictionary = {}
	for race in race_history:
		var race_podium_teams: Array = race.get("podium_teams", [])
		if race_podium_teams.is_empty() and not str(race.get("winner_team", "")).is_empty():
			race_podium_teams = [str(race.get("winner_team", ""))]
		for position in range(min(3, race_podium_teams.size())):
			var team_name := str(race_podium_teams[position])
			if team_name.is_empty():
				continue
			if not constructor_tiebreak.has(team_name):
				constructor_tiebreak[team_name] = {"wins": 0, "seconds": 0, "thirds": 0}
			var team_stats: Dictionary = constructor_tiebreak[team_name]
			var stat_key: String = ["wins", "seconds", "thirds"][position]
			team_stats[stat_key] = int(team_stats.get(stat_key, 0)) + 1

	var constructor_standings := teams.duplicate(true)
	for team in constructor_standings:
		var team_name := str(team.get("Nome", team.get("nome", "")))
		team["Pontos"] = get_team_championship_points(team_name)
	constructor_standings.sort_custom(func(a, b):
		var points_a := int(a.get("Pontos", 0))
		var points_b := int(b.get("Pontos", 0))
		if points_a != points_b:
			return points_a > points_b
		var stats_a: Dictionary = constructor_tiebreak.get(str(a.get("Nome", "")), {})
		var stats_b: Dictionary = constructor_tiebreak.get(str(b.get("Nome", "")), {})
		for stat_key in ["wins", "seconds", "thirds"]:
			var stat_a := int(stats_a.get(stat_key, 0))
			var stat_b := int(stats_b.get(stat_key, 0))
			if stat_a != stat_b:
				return stat_a > stat_b
		return str(a.get("Nome", "")) < str(b.get("Nome", ""))
	)

	var manager_team := str(user_team.get("nome", user_team.get("Nome", "")))
	if manager_team.is_empty():
		manager_team = str(selected_manager_team.get("Nome", selected_manager_team.get("nome", "")))
	var manager_drivers: Array = []
	if game_mode == "manager" and not manager_team.is_empty():
		for driver in season_drivers:
			if str(driver.get("Equipe", "")).strip_edges().to_lower() == manager_team.strip_edges().to_lower():
				manager_drivers.append(driver)
	
	var wins_leader: Dictionary = {}
	var dnfs_leader: Dictionary = {}
	var positions_leader: Dictionary = {}
	for driver in season_drivers:
		if wins_leader.is_empty() or int(driver.get("VitoriasAno", 0)) > int(wins_leader.get("VitoriasAno", 0)):
			wins_leader = driver
		if dnfs_leader.is_empty() or int(driver.get("DNFsAno", 0)) > int(dnfs_leader.get("DNFsAno", 0)):
			dnfs_leader = driver
		if positions_leader.is_empty() or int(driver.get("PosicoesGanhaAno", 0)) > int(positions_leader.get("PosicoesGanhaAno", 0)):
			positions_leader = driver

	return {
		"year": current_year,
		"driver_champion": season_drivers[0] if not season_drivers.is_empty() else {},
		"constructor_champion": constructor_standings[0] if not constructor_standings.is_empty() else {},
		"driver_standings": season_drivers.slice(0, min(5, season_drivers.size())),
		"manager_team": manager_team,
		"manager_drivers": manager_drivers,
		"wins_leader": wins_leader,
		"dnfs_leader": dnfs_leader,
		"positions_leader": positions_leader
	}

# Processa tentativas proativas de renovação em qualquer GP para pilotos próximos do fim de contrato (<= 2 anos)
func process_mid_season_renewals() -> void:
	for d in drivers:
		var eq = str(d.get("Equipe", ""))
		if eq == "Free Agent" or eq == "Aposentado" or eq.is_empty():
			continue
			
		var yrs = int(d.get("AnosContrato", 1))
		var morale = float(d.get("Moral", 75.0))
		var races_run = int(d.get("races_with_team", 24))
		
		# REGRA CORRIGIDA:
		# 1. Trava de 12 GPs para recém-contratados
		# 2. Só tenta renovação antecipada se o contrato estiver em seu ÚLTIMO ANO (yrs <= 1)
		if races_run < 12 or yrs > 1:
			continue
			
		# Chance de renovação baseada na moral do piloto
		var renewal_chance = 0.40 if morale >= 75.0 else (0.20 if morale >= 60.0 else 0.05)
		
		if randf() < renewal_chance:
			var driver_name = str(d.get("Nome", ""))
			var new_years = calculate_contract_offer_years(driver_name, eq)
			
			if new_years > 0:
				var final_contract = min(MAX_CONTRACT_YEARS, yrs + new_years)
				var added_years = final_contract - yrs
				
				if added_years > 0:
					d["AnosContrato"] = final_contract
					var msg = tr_text("NEWS_RENEWAL") % [driver_name, eq, added_years]
					log_transfer_event(msg, "Renovação", driver_name, eq, int(d.get("Idade", 25)), added_years)

func end_season_and_advance_year() -> void:
	process_end_of_season_finances(teams)
	full_season_archive[current_year] = race_history.duplicate(true)
	sanitize_unique_drivers()
	
	var sorted_d = drivers.duplicate()
	sorted_d.sort_custom(func(a, b):
		var points_a := int(a.get("Pontos", 0))
		var points_b := int(b.get("Pontos", 0))
		if points_a != points_b:
			return points_a > points_b
		var wins_a := int(a.get("VitoriasAno", 0))
		var wins_b := int(b.get("VitoriasAno", 0))
		if wins_a != wins_b:
			return wins_a > wins_b
		var podiums_a := int(a.get("PodiosAno", 0))
		var podiums_b := int(b.get("PodiosAno", 0))
		if podiums_a != podiums_b:
			return podiums_a > podiums_b
		return str(a.get("Nome", "")) < str(b.get("Nome", ""))
	)
	
	if sorted_d.size() > 0:
		var champ = sorted_d[0]
		champ["Titulos"] = champ.get("Titulos", 0) + 1
		
		champions_history.append({
			"ano": current_year,
			"piloto": champ.get("Nome", "Piloto"),
			"equipe": champ.get("Equipe", "Equipe"),
			"pontos": champ.get("Pontos", 0)
		})
	
	current_year += 1
	current_gp = 1
	has_completed_season = true
	current_session = "manager_offseason" if game_mode == "manager" and not is_batch_simulating else "regular_season"
	race_finished = false
	race_history.clear()
	constructors_points_history.clear()
	
	if "transfer_history" in self:
		transfer_history.clear()
	
	_recalculate_team_handicaps_and_reset_caps()
	
	_process_driver_evolution()
	
	for d in drivers:
		var eq = str(d.get("Equipe", ""))
		if eq != "Free Agent" and eq != "Aposentado":
			var yrs = int(d.get("AnosContrato", 1))
			d["AnosContrato"] = max(0, yrs - 1)

		d["Pontos"] = 0
		d["VitoriasAno"] = 0
		d["PodiosAno"] = 0
		d["DNFsAno"] = 0
		d["SequenciaPontos"] = 0
		d["PosicoesGanhaAno"] = 0
		d["PosicoesPerdidasAno"] = 0
		d["HistoricoPosicoes"] = []
		if d.has("demitido_por_equipes"):
			d["demitido_por_equipes"].clear()
		
	for t in teams:
		t["Pontos"] = 0
		var team_name := str(t.get("Nome", t.get("nome", ""))).strip_edges()
		var player_team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
		if not player_team_name.is_empty() and team_name.to_lower() == player_team_name.to_lower():
			user_team["Pontos"] = 0
			user_team["pts"] = 0

	_sync_user_team_driver_season_stats()
		
	_process_ai_transfer_market()
	ensure_full_grid()
	
	var last_champ_name = champions_history.back()["piloto"] if champions_history.size() > 0 else "Campeão"
	add_news_event("🏆 TEMPORADA %d INICIADA! As equipes chegam para o novo ano após o título de %s!" % [current_year, last_champ_name])

func _process_driver_evolution() -> void:
	for d in drivers:
		var current_team = str(d.get("Equipe", ""))
		
		if current_team == "Aposentado" or bool(d.get("Aposentado", false)):
			continue
			
		var age = int(d.get("Idade", 20)) + 1
		d["Idade"] = age
		var team_name = str(d.get("Equipe", "Free Agent"))
		var ovr = int(d.get("Overall", 75))
		
		var retirement_chance: float = 0.02
		if age > 30:
			retirement_chance += (age - 31) * 0.05
			
		if team_name == "Free Agent" and age >= 35:
			retirement_chance += 0.20
			
		if (randf() < retirement_chance and age >= 30) or age >= 45:
			d["Equipe"] = "Aposentado"
			d["Aposentado"] = true
			d["AnosContrato"] = 0
			log_transfer_event("🏁 APOSENTADORIA: %s anunciou sua aposentadoria aos %d anos!" % [d["Nome"], age], "Aposentadoria", str(d["Nome"]), "", age)
			
			if team_name != "Free Agent" and team_name != "Aposentado" and not team_name.is_empty():
				_auto_fill_team_seat(team_name)
			continue
			
		if age <= 24:
			d["Overall"] = min(99, ovr + randi_range(1, 3))
		elif age >= 36:
			var drop = randi_range(2, 4)
			d["Overall"] = max(50, ovr - drop)

func _process_ai_transfer_market() -> void:
	for t in teams:
		t["Ativa"] = true
	
	driver_market_interests.clear()

	# 1. FASE DE RESCISÃO DE CONTRATOS EXPIRADOS (AnosContrato <= 0)
	for d in drivers:
		var team_name = str(d.get("Equipe", ""))
		if team_name != "Free Agent" and team_name != "Aposentado" and not team_name.is_empty():
			if _is_manager_offseason_team(team_name):
				continue
			if int(d.get("AnosContrato", 0)) <= 0:
				d["Equipe"] = "Free Agent"
				var fired_by: Array = d.get("demitido_por_equipes", [])
				if not fired_by.has(team_name):
					fired_by.append(team_name)
				d["demitido_por_equipes"] = fired_by
				log_transfer_event("🚨 FIM DE CONTRATO: " + str(d.get("Nome", "")) + " não renovou com a " + team_name + "!", "Demissão", str(d.get("Nome", "")), team_name, int(d.get("Idade", 25)))

	# 2. FASE DE ROUBO DE PILOTOS (Poaching / Compra de Contratos por Interesses de Mercado)
	# Equipes do topo (P1 a P11) tentam tirar destaques de equipes menores
	var sorted_teams = teams.duplicate()
	sorted_teams.sort_custom(func(a, b): return int(a.get("LastSeasonRank", 99)) < int(b.get("LastSeasonRank", 99)))

	for buyer in sorted_teams:
		var buyer_name = str(buyer.get("Nome", ""))
		if _is_manager_offseason_team(buyer_name):
			continue
		var buyer_drivers = get_team_drivers(buyer_name)
		
		# Se a equipe de topo tem vaga ou quer trocar um piloto fraco
		if buyer_drivers.size() < 2:
			_try_poach_driver_from_rival(buyer_name)

	# 3. DANÇA DAS CADEIRAS (Preenche vagas restantes com Free Agents ou Promovidos)
	for t in sorted_teams:
		var team_name = str(t.get("Nome", ""))
		if _is_manager_offseason_team(team_name):
			continue
		var active_team_drivers = get_team_drivers(team_name)
		
		while active_team_drivers.size() < 2:
			# Tenta primeiro 'roubar' um piloto elegível de equipe menor
			if _try_poach_driver_from_rival(team_name):
				active_team_drivers = get_team_drivers(team_name)
				continue
				
			# Se não conseguir roubar, contrata o melhor Free Agent
			var best_candidate = null
			var highest_overall = -1
			
			for d in drivers:
				if str(d.get("Equipe", "")).strip_edges().to_lower() == "free agent":
					var fired_by: Array = d.get("demitido_por_equipes", [])
					if not fired_by.has(team_name):
						var ovr = int(d.get("Overall", 0))
						if ovr > highest_overall:
							highest_overall = ovr
							best_candidate = d
							
			if best_candidate != null:
				best_candidate["Equipe"] = team_name
				best_candidate["AnosContrato"] = randi_range(2, 3)
				best_candidate["Moral"] = 75.0
				log_transfer_event("✍️ REPOSIÇÃO: " + team_name + " contratou o agente livre " + str(best_candidate.get("Nome", "")) + " por " + str(best_candidate["AnosContrato"]) + " ano(s)!", "Contratação", str(best_candidate.get("Nome", "")), team_name, int(best_candidate.get("Idade", 25)), int(best_candidate["AnosContrato"]))
				active_team_drivers.append(best_candidate)
			else:
				var new_promoted_name = "Novato " + team_name.substr(0, 3).to_upper() + " " + str(randi_range(10, 99))
				var rookie_age := randi_range(18, 22)
				var ovr_tmp = randi_range(68, 75)
				add_new_driver(new_promoted_name, rookie_age, ovr_tmp, ovr_tmp, ovr_tmp, ovr_tmp, ovr_tmp, ovr_tmp, team_name)
				log_transfer_event("🌟 PROMOÇÃO: " + team_name + " promoveu o jovem " + new_promoted_name + " da base!", "Promoção", new_promoted_name, team_name, rookie_age, 1)
				active_team_drivers = get_team_drivers(team_name)

	ensure_full_grid()

# Função que realiza a compra de contrato ("roubo") de um piloto sob contrato em outra equipe
func _try_poach_driver_from_rival(buyer_team_name: String) -> bool:
	var buyer_team = _get_team_by_name(buyer_team_name)
	var buyer_power = get_team_power_index(buyer_team_name)["overall"]
	
	var best_target = null
	var highest_target_score = -1.0
	
	for d in drivers:
		var current_team_name = str(d.get("Equipe", ""))
		if current_team_name == "Free Agent" or current_team_name == "Aposentado" or current_team_name == buyer_team_name or current_team_name.is_empty():
			continue
		if _is_manager_offseason_team(current_team_name):
			continue
			
		var seller_power = get_team_power_index(current_team_name)["overall"]
		var ovr = int(d.get("Overall", 70))
		var morale = float(d.get("Moral", 75.0))
		
		# Critério de Agressividade: A equipe compradora é ligeiramente superior (>1.0 Pt) OU o piloto está insatisfeito (Moral < 60)
		var is_attracked = (buyer_power >= seller_power + 1.0) or (morale < 60.0)
		
		if is_attracked and can_team_sign_driver(buyer_team_name, ovr):
			# Registra o interesse na aba de Interesses
			driver_market_interests.append({
				"piloto": str(d.get("Nome", "")),
				"equipe_atual": current_team_name,
				"equipe_interessada": buyer_team_name,
				"overall": ovr,
				"status": "Proposta de Compra"
			})
			
			if ovr > highest_target_score:
				highest_target_score = float(ovr)
				best_target = d
				
	# 70% de chance de concretizar o roubo caso encontre um candidato viável
	if best_target != null and randf() < 0.70:
		var poached_name = str(best_target.get("Nome", ""))
		var seller_team = str(best_target.get("Equipe", ""))
		
		best_target["Equipe"] = buyer_team_name
		best_target["AnosContrato"] = randi_range(2, 4)
		best_target["Moral"] = 85.0
		best_target["races_with_team"] = 0 # RESETA A TRAVA DAS 12 CORRIDAS
		
		var msg = Database.tr_text("NEWS_TRANSFER") % [buyer_team_name, poached_name, seller_team]
		log_transfer_event(msg, "Transferência", poached_name, buyer_team_name, int(best_target.get("Idade", 25)), int(best_target.get("AnosContrato", 1)))

		# Efeito em cadeia: A equipe rival lesada repõe a vaga
		_auto_fill_team_seat(seller_team)
		return true
		
	return false

func _get_driver_by_name(p_name: String) -> Dictionary:
	var clean_input = p_name.strip_edges().to_lower()
	if clean_input.is_empty(): return {}

	for d in drivers:
		var d_name = str(d.get("Nome", d.get("nome", d.get("name", "")))).strip_edges().to_lower()
		if d_name == clean_input:
			return d

	for d in drivers:
		var d_name = str(d.get("Nome", d.get("nome", d.get("name", "")))).strip_edges().to_lower()
		if clean_input.contains(d_name) or d_name.contains(clean_input):
			return d
			
		var parts_input = clean_input.split(" ")
		var parts_driver = d_name.split(" ")
		if parts_input.size() > 0 and parts_driver.size() > 0:
			if parts_input[-1] == parts_driver[-1] and parts_input[-1].length() > 2:
				return d

	return {}

func _get_team_by_name(t_name: String) -> Dictionary:
	var clean_t_name = t_name.strip_edges().to_lower()
	for t in teams:
		var name_str = str(t.get("Nome", t.get("nome", ""))).strip_edges().to_lower()
		if name_str == clean_t_name:
			return t
	return {}

func get_driver_moral_label(driver: Dictionary) -> String:
	var moral_val = int(driver.get("Moral", 75))
	if moral_val >= 85: return "Excelente (" + str(moral_val) + "%)"
	elif moral_val >= 70: return "Alta (" + str(moral_val) + "%)"
	elif moral_val >= 50: return "Média (" + str(moral_val) + "%)"
	elif moral_val >= 30: return "Baixa (" + str(moral_val) + "%)"
	else: return "Crítica (" + str(moral_val) + "%)"

func _normalize_game_mode(mode: String) -> String:
	return "observer" if mode.to_lower() == "observer" else "manager"

func get_save_path(slot_index: int, mode: String = "") -> String:
	var slot: int = clampi(slot_index, 1, MAX_SAVE_SLOTS)
	if slot == MAX_SAVE_SLOTS:
		return "user://savegame_autosave.json"
	return "user://savegame_slot_%d.json" % slot

func get_all_slots_info() -> Array:
	var slots_info: Array = []
	for i in range(1, MAX_SAVE_SLOTS + 1):
		var path := get_save_path(i)
		var empty_name := "Slot %d (%s)" % [
			i, tr_text("SAVE_SLOT_EMPTY") if has_method("tr_text") else "Vazio"
		]
		var slot_info := {
			"slot": i,
			"mode": game_mode,
			"exists": false,
			"name": empty_name,
			"year": 2026,
			"is_autosave": i == MAX_SAVE_SLOTS
		}
		if i == MAX_SAVE_SLOTS:
			slot_info["name"] = tr_text("SAVE_SLOT_AUTOSAVE") if has_method("tr_text") else "🔄 AutoSave"

		if FileAccess.file_exists(path):
			var file := FileAccess.open(path, FileAccess.READ)
			if file:
				var content := file.get_as_text()
				file.close()
				var json := JSON.new()
				if json.parse(content) == OK and json.get_data() is Dictionary:
					var data: Dictionary = json.get_data()
					slot_info["exists"] = true
					slot_info["name"] = tr_text("SAVE_SLOT_AUTOSAVE") if i == MAX_SAVE_SLOTS and has_method("tr_text") else ("🔄 AutoSave" if i == MAX_SAVE_SLOTS else str(data.get("save_name", empty_name)))
					slot_info["year"] = int(data.get("current_year", 2026))
					slot_info["mode"] = str(data.get("game_mode", game_mode))
		elif i < MAX_SAVE_SLOTS:
			for legacy_mode in ["manager", "observer"]:
				var legacy_path := "user://savegame_%s_slot_%d.json" % [
					"" if legacy_mode == "manager" else "observer_", i
				]
				if legacy_mode == "manager":
					legacy_path = "user://savegame_slot_%d.json" % i
				else:
					legacy_path = "user://savegame_observer_slot_%d.json" % i
				if FileAccess.file_exists(legacy_path):
					var legacy_file := FileAccess.open(legacy_path, FileAccess.READ)
					if legacy_file:
						var legacy_json := JSON.new()
						if legacy_json.parse(legacy_file.get_as_text()) == OK and legacy_json.get_data() is Dictionary:
							var legacy_data: Dictionary = legacy_json.get_data()
							slot_info["exists"] = true
							slot_info["name"] = str(legacy_data.get("save_name", empty_name))
							slot_info["year"] = int(legacy_data.get("current_year", 2026))
							slot_info["mode"] = str(legacy_data.get("game_mode", legacy_mode))
						legacy_file.close()
					break
		slots_info.append(slot_info)
	return slots_info

func delete_save_slot(slot_index: int, mode: String = "") -> bool:
	slot_index = clampi(slot_index, 1, MAX_SAVE_SLOTS)
	var path := get_save_path(slot_index)
	var deleted := false
	if FileAccess.file_exists(path):
		var dir = DirAccess.open("user://")
		if dir:
			var filename := "savegame_autosave.json" if slot_index == MAX_SAVE_SLOTS else "savegame_slot_%d.json" % slot_index
			var err = dir.remove(filename)
			if err == OK:
				deleted = true
	if slot_index < MAX_SAVE_SLOTS:
		var dir = DirAccess.open("user://")
		if dir:
			dir.remove("savegame_slot_%d.json" % slot_index)
			dir.remove("savegame_observer_slot_%d.json" % slot_index)
			deleted = true
	if deleted:
		return true
	return false

func rename_save_slot(slot_index: int, new_name: String, mode: String = "") -> bool:
	if slot_index < 1 or slot_index >= MAX_SAVE_SLOTS:
		push_error("Apenas slots manuais podem ser renomeados.")
		return false
	var trimmed_name := new_name.strip_edges()
	if trimmed_name.is_empty():
		push_error("O nome do save não pode ficar vazio.")
		return false

	var save_path := get_save_path(slot_index)
	if not FileAccess.file_exists(save_path):
		var legacy_mode := _normalize_game_mode(mode if not mode.is_empty() else game_mode)
		save_path = "user://savegame_observer_slot_%d.json" % slot_index if legacy_mode == "observer" else "user://savegame_slot_%d.json" % slot_index
	if not FileAccess.file_exists(save_path):
		push_error("Não foi possível renomear o save: o slot está vazio.")
		return false

	var read_file := FileAccess.open(save_path, FileAccess.READ)
	if read_file == null:
		push_error("Não foi possível abrir o save para renomeá-lo.")
		return false
	var json := JSON.new()
	var parse_result := json.parse(read_file.get_as_text())
	read_file.close()
	if parse_result != OK or not json.get_data() is Dictionary:
		push_error("Não foi possível renomear o save: arquivo inválido.")
		return false

	var save_data: Dictionary = json.get_data()
	save_data["save_name"] = trimmed_name
	var write_file := FileAccess.open(save_path, FileAccess.WRITE)
	if write_file == null:
		push_error("Não foi possível abrir o save para gravar o novo nome.")
		return false
	write_file.store_string(JSON.stringify(save_data, "\t"))
	write_file.close()
	return true

func save_game_slot(slot_index: int, custom_name: String = "", mode: String = "", is_auto_save: bool = false) -> bool:
	slot_index = clampi(slot_index, 1, MAX_SAVE_SLOTS)
	var save_mode := _normalize_game_mode(game_mode)
	if slot_index == MAX_SAVE_SLOTS:
		is_auto_save = true
	
	var datetime = Time.get_datetime_dict_from_system()
	var formatted_date = "%02d/%02d/%04d %02d:%02d" % [datetime.day, datetime.month, datetime.year, datetime.hour, datetime.minute]
	
	var save_name = custom_name.strip_edges()
	if save_name.is_empty():
		var existing_name := "Carreira %s" % str(user_team.get("nome", user_team.get("Nome", save_mode)))
		for slot in get_all_slots_info():
			if int(slot["slot"]) == slot_index:
				if bool(slot["exists"]):
					existing_name = str(slot["name"])
				break
		save_name = existing_name

	var save_data = {
		"save_name": save_name,
		"save_date": formatted_date,
		"game_mode": save_mode,
		"manager_difficulty": manager_difficulty,
		"current_year": current_year,
		"has_completed_season": has_completed_season,
		"current_gp": current_gp,
		"user_team": user_team,
		"drivers": drivers,
		"teams": teams,
		"tracks": tracks,
		"champions_history": champions_history,
		"race_history": race_history,
		"news_feed": news_feed,
		"available_sponsors": available_sponsors,
		"selected_manager_team": selected_manager_team,
		"is_custom_team": is_custom_team,
		"custom_team_data": custom_team_data,
		"player_finances": player_finances,
		"team_budget_caps": team_budget_caps,
		"team_upgrade_reserves": team_upgrade_reserves,
		"current_session": current_session,
		"race_finished": race_finished,
		"consecutive_debt_races": consecutive_debt_races,
		"capital_warning_last_year": capital_warning_last_year,
		"capital_warning_last_gp": capital_warning_last_gp,
		"active_engine_state": active_engine_state if active_engine == null else (
			active_engine.serialize_state() if active_engine.has_method("serialize_state") else {}
		),
		"current_save_playtime_seconds": current_save_playtime_seconds,
		"driver_market_interests": driver_market_interests,
		"constructors_points_history": constructors_points_history,
		"transfer_history": transfer_history,
		"dashboard_layout": dashboard_layout,
		"team_season_expenses": team_season_expenses,
		"team_car_construction_years": team_car_construction_years,
		"last_financial_settlement_year": last_financial_settlement_year,
		"full_season_archive": full_season_archive,
		"autosave_target_slot": slot_index,
		"tutorial_enabled": tutorial_enabled,
		"tutorial_completed_screens": tutorial_completed_screens
	}
	
	var safe_save_data = _make_json_safe(save_data)
	var json_string = JSON.stringify(safe_save_data, "\t")
	
	if json_string.is_empty():
		print_debug("Erro de serialização JSON!")
		return false
		
	var file = FileAccess.open(get_save_path(slot_index), FileAccess.WRITE)
	if file:
		file.store_string(json_string)
		file.close()
		current_slot = slot_index
		has_active_save = true
		active_save_path = get_save_path(slot_index)
		if not is_auto_save:
			auto_save_uses_default_slot = false
			add_news_event("💾 Jogo salvo com sucesso no Slot %d!" % slot_index)
		elif slot_index == MAX_SAVE_SLOTS:
			auto_save_uses_default_slot = true
		return true
		
	return false

func _make_json_safe(value):
	var t = typeof(value)
	match t:
		TYPE_DICTIONARY:
			var clean_dict: Dictionary = {}
			for key in value.keys():
				clean_dict[str(key)] = _make_json_safe(value[key])
			return clean_dict
		TYPE_ARRAY:
			var clean_array: Array = []
			for item in value:
				clean_array.append(_make_json_safe(item))
			return clean_array
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return [value.x, value.y]
		TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_BOOL:
			return value
		TYPE_NIL:
			return null
		_:
			if t == TYPE_OBJECT:
				return null
			return str(value)

func load_game_slot(slot_index: int, mode: String = "") -> bool:
	slot_index = clampi(slot_index, 1, MAX_SAVE_SLOTS)
	var path := get_save_path(slot_index)
	if not FileAccess.file_exists(path) and slot_index < MAX_SAVE_SLOTS:
		for legacy_mode in ["manager", "observer"]:
			var legacy_path := "user://savegame_slot_%d.json" % slot_index
			if legacy_mode == "observer":
				legacy_path = "user://savegame_observer_slot_%d.json" % slot_index
			if FileAccess.file_exists(legacy_path):
				path = legacy_path
				break
	
	if not FileAccess.file_exists(path):
		return false
		
	var file = FileAccess.open(path, FileAccess.READ)
	if file:
		var content = file.get_as_text()
		file.close()
		
		var json = JSON.new()
		if json.parse(content) == OK and json.get_data() is Dictionary:
			var data: Dictionary = json.get_data()
			var stored_mode := _normalize_game_mode(str(data.get("game_mode", game_mode)))
			current_slot = slot_index
			auto_save_uses_default_slot = slot_index == MAX_SAVE_SLOTS
			active_save_path = path
			current_save_playtime_seconds = maxf(0.0, float(data.get("current_save_playtime_seconds", 0.0)))
			has_active_save = true
			game_mode = stored_mode
			manager_difficulty = str(data.get("manager_difficulty", "normal"))
			current_year = data.get("current_year", 2026)
			has_completed_season = bool(data.get("has_completed_season", int(current_year) > 2026))
			current_gp = data.get("current_gp", 1)
			user_team = data.get("user_team", {})
			drivers = data.get("drivers", drivers)
			teams = data.get("teams", teams)
			tracks = data.get("tracks", tracks)
			champions_history = data.get("champions_history", champions_history)
			race_history = data.get("race_history", race_history)
			news_feed = data.get("news_feed", news_feed)
			available_sponsors = data.get("available_sponsors", available_sponsors)
			selected_manager_team = data.get("selected_manager_team", {})
			is_custom_team = bool(data.get("is_custom_team", false))
			custom_team_data = data.get("custom_team_data", custom_team_data)
			player_finances = data.get("player_finances", player_finances)
			team_budget_caps = data.get("team_budget_caps", team_budget_caps)
			team_upgrade_reserves = data.get("team_upgrade_reserves", {})
			current_session = str(data.get("current_session", "preseason"))
			race_finished = bool(data.get("race_finished", false))
			consecutive_debt_races = maxi(0, int(data.get("consecutive_debt_races", 0)))
			capital_warning_last_year = int(data.get("capital_warning_last_year", -1))
			capital_warning_last_gp = int(data.get("capital_warning_last_gp", -1))
			bankruptcy_alert_emitted = false
			active_engine_state = data.get("active_engine_state", {}).duplicate(true) if data.get("active_engine_state", {}) is Dictionary else {}
			driver_market_interests = data.get("driver_market_interests", driver_market_interests)
			constructors_points_history = data.get("constructors_points_history", constructors_points_history)
			transfer_history = data.get("transfer_history", transfer_history)
			dashboard_layout = data.get("dashboard_layout", dashboard_layout)
			team_season_expenses = data.get("team_season_expenses", team_season_expenses)
			team_car_construction_years = data.get("team_car_construction_years", {})
			last_financial_settlement_year = int(data.get("last_financial_settlement_year", -1))
			full_season_archive = data.get("full_season_archive", full_season_archive)
			tutorial_enabled = bool(data.get("tutorial_enabled", false))
			tutorial_completed_screens = data.get("tutorial_completed_screens", {})
			for team in teams:
				var team_name := str(team.get("Nome", team.get("nome", ""))).strip_edges()
				if not team_name.is_empty():
					team_budget_caps[team_name] = COST_CAP_LIMIT
			if not user_team.is_empty() and not user_team.get("development_upgrades", {}).is_empty():
				_sync_user_team_development_stats()
			active_engine = null
			sanitize_unique_drivers()
			ensure_full_grid()
			return true
	return false

func has_any_save() -> bool:
	for i in range(1, MAX_SAVE_SLOTS + 1):
		if FileAccess.file_exists(get_save_path(i)):
			return true
	for i in range(1, MAX_SAVE_SLOTS):
		if FileAccess.file_exists("user://savegame_slot_%d.json" % i):
			return true
		if FileAccess.file_exists("user://savegame_observer_slot_%d.json" % i):
			return true
	return false

func reset_database(mode: String = "") -> void:
	if not mode.is_empty():
		game_mode = _normalize_game_mode(mode)
	current_save_playtime_seconds = 0.0
	has_active_save = true
	active_save_path = ""
	current_slot = MAX_SAVE_SLOTS
	auto_save_uses_default_slot = true
	tutorial_completed_screens.clear()
	manager_difficulty = "normal"
	current_year = 2026
	current_gp = 1
	has_completed_season = false
	current_view = "dashboard"
	current_session = "preseason"
	race_finished = false
	active_engine = null
	active_engine_state = {}
	consecutive_debt_races = 0
	capital_warning_last_year = -1
	capital_warning_last_gp = -1
	bankruptcy_alert_emitted = false
	user_team = {}
	selected_manager_team = {}
	is_custom_team = false
	custom_team_data = {"nome": "", "cor": Color.WHITE, "chefe": "", "pais": ""}
	tracks = TracksData.get_initial_tracks()
	teams = TeamsData.get_initial_teams()
	drivers.clear()
	news_feed.clear()
	race_history.clear()
	champions_history.clear()
	full_season_archive.clear()
	transfer_history.clear()
	available_sponsors = generate_dynamic_sponsors_for_new_save()
	driver_market_interests.clear()
	constructors_points_history.clear()
	player_finances = {
		"budget": 45000000.0,
		"budget_cap_used": 82500000.0,
		"budget_cap_limit": 135000000.0,
		"projected_prize": 32000000.0
	}
	team_budget_caps.clear()
	team_season_expenses.clear()
	team_upgrade_reserves.clear()
	team_car_construction_years.clear()
	last_financial_settlement_year = -1
	init_season_budget_cap()
	load_drivers_from_json()
	ensure_full_grid()

func record_gp_winner(track_index: int, winner_driver_name: String, winner_team_name: String) -> void:
	if track_index >= 0 and track_index < tracks.size():
		tracks[track_index]["UltimoVencedorPiloto"] = winner_driver_name
		tracks[track_index]["UltimoVencedorEquipe"] = winner_team_name

func save_game() -> bool:
	return save_game_slot(current_slot)

func save_auto_save() -> bool:
	return save_game_slot(current_slot, "", game_mode, true)

func add_new_team(team_name: String, respeto: int = 50, aero: int = 75, motor: int = 75, chassi: int = 75) -> void:
	if not _get_team_by_name(team_name).is_empty():
		return
		
	var new_rank = teams.size() + 1
	var new_team = {
		"Nome": team_name,
		"Orcamento": 100,
		"Motor": motor,
		"Aero": aero,
		"Chassi": chassi,
		"Confiabilidade": 80,
		"Respeito": respeto,
		"Pontos": 0,
		"LastSeasonRank": new_rank,
		"Ativa": false
	}
	teams.append(new_team)
	
	team_season_expenses[team_name] = 0.0
	team_budget_caps[team_name] = COST_CAP_LIMIT
	
	add_news("📋 REGISTRO DE EQUIPE: %s foi cadastrada e fará sua estreia na próxima temporada!" % team_name)

func add_new_driver(driver_name: String, age: int = 20, overall: int = 75, pace: int = 75, tire: int = 75, rain_skill: int = 75, overtake_skill: int = 75, defense_skill: int = 75, team_name: String = "Free Agent") -> void:
	var new_driver = {
		"Nome": driver_name,
		"Idade": age,
		"Overall": overall,
		"Grau": overall,
		"Corrida": pace,
		"Pace": pace,
		"Pneus": tire,
		"HabilidadeChuva": clamp(rain_skill, 0, 99),
		"Ultrapassagem": clamp(overtake_skill, 0, 99),
		"Defesa": clamp(defense_skill, 0, 99),
		"Equipe": team_name,
		"Moral": 75.0,
		"AnosContrato": 1 if team_name != "Free Agent" else 0,
		"Pontos": 0,
		"VitoriasAno": 0,
		"PodiosAno": 0,
		"DNFsAno": 0,
		"SequenciaPontos": 0,
		"PosicoesGanhaAno": 0,
		"PosicoesPerdidasAno": 0
	}
	drivers.append(new_driver)

func _ensure_driver_attributes(driver: Dictionary) -> void:
	var ovr = int(driver.get("Overall", 75))
	if not driver.has("HabilidadeChuva"):
		driver["HabilidadeChuva"] = driver.get("Pneus", ovr)
	if not driver.has("Ultrapassagem"):
		driver["Ultrapassagem"] = driver.get("Corrida", ovr)
	if not driver.has("Defesa"):
		driver["Defesa"] = driver.get("Grau", ovr)

func run_automated_test_season_and_export_telemetry(file_name: String = "telemetry_report.json") -> void:
	var test_report: Dictionary = {
		"test_date": Time.get_datetime_string_from_system(),
		"total_seasons_simulated": 10,
		"start_year": current_year,
		"seasons": []
	}
	
	print("🚀 Iniciando simulação em lote de 10 temporadas...")
	
	for s in range(10):
		var season_year = current_year
		var season_data: Dictionary = {
			"year": season_year,
			"champions": {},
			"drivers_standings": [],
			"team_expenses": {},
			"transfers": []
		}
		
		var remaining_gps = tracks.size() - current_gp + 1
		for g in range(remaining_gps):
			simulate_current_gp_fast(false)
			
		var sorted_drivers = drivers.duplicate()
		sorted_drivers.sort_custom(func(a, b): return int(a.get("Pontos", 0)) > int(b.get("Pontos", 0)))
		
		for d in sorted_drivers:
			season_data["drivers_standings"].append({
				"nome": str(d.get("Nome", "")),
				"equipe": str(d.get("Equipe", "")),
				"idade": int(d.get("Idade", 20)),
				"overall": int(d.get("Overall", 0)),
				"pontos": int(d.get("Pontos", 0)),
				"vitorias": int(d.get("VitoriasAno", 0)),
				"podios": int(d.get("PodiosAno", 0)),
				"dnfs": int(d.get("DNFsAno", 0)),
				"moral": float(d.get("Moral", 75.0))
			})
			
		if sorted_drivers.size() > 0:
			season_data["champions"]["driver"] = sorted_drivers[0].get("Nome", "")
			season_data["champions"]["team"] = sorted_drivers[0].get("Equipe", "")
			
		for team_name in team_season_expenses.keys():
			var spent = int(team_season_expenses[team_name])
			var cap = int(get_team_budget_cap(team_name)) if has_method("get_team_budget_cap") else 215000000
			season_data["team_expenses"][team_name] = {
				"spent_usd": spent,
				"cap_usd": cap
			}
			
		if has_node("/root/Database") and "transfer_history" in Database:
			season_data["transfers"] = Database.transfer_history.duplicate()
			
		test_report["seasons"].append(season_data)
		print("✅ Temporada %d (%d/10) concluída!" % [season_year, s + 1])
		
		if has_method("end_season_and_advance_year"):
			end_season_and_advance_year()

	var safe_data = _make_json_safe(test_report)
	var json_str = JSON.stringify(safe_data, "\t")
	var file = FileAccess.open("user://" + file_name, FileAccess.WRITE)
	if file:
		file.store_string(json_str)
		file.close()
		print("📊 AUDITORIA DE 10 TEMPORADAS EXPORTADA COM SUCESSO EM: user://", file_name)

func _apply_dnf_financial_penalty(team_name: String) -> void:
	if team_name.strip_edges().is_empty():
		return

	var repair_cost: int = randi_range(1000000, 10000000)
	if is_player_team(team_name):
		repair_cost = roundi(float(repair_cost) * get_manager_difficulty_modifier("dnf_cost"))
	record_team_season_expense(team_name, repair_cost)

	if game_mode != "manager":
		return
	var player_team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
	if player_team_name.to_lower() != team_name.strip_edges().to_lower():
		return

	var repair_cost_millions := float(repair_cost) / 1_000_000.0
	var available_cash := float(user_team.get("orcamento", user_team.get("budget", 0.0)))
	user_team["orcamento"] = maxf(0.0, available_cash - repair_cost_millions)
	register_financial_transaction("gastos_dnf", repair_cost_millions)

func reset_incorrect_history() -> void:
	for d in drivers:
		d["HistoricoPosicoes"] = []

# --- REGISTRO OFICIAL E ISOLADO DO HISTÓRICO NO CAMPEONATO ---
func record_standings_history_after_gp() -> void:
	var standings_to_record: Array = []
	
	# 1. Filtra apenas os pilotos com equipe ativa no campeonato
	for d in drivers:
		var eq = str(d.get("Equipe", ""))
		if eq != "Free Agent" and eq != "Aposentado" and not eq.is_empty():
			standings_to_record.append(d)

	# 2. Ordena estritamente pelos critérios oficiais da F1 (Pontos > Vitórias > Pódios)
	standings_to_record.sort_custom(func(a, b):
		var p_a = int(a.get("Pontos", 0))
		var p_b = int(b.get("Pontos", 0))
		if p_a != p_b: return p_a > p_b
		var v_a = int(a.get("VitoriasAno", 0))
		var v_b = int(b.get("VitoriasAno", 0))
		if v_a != v_b: return v_a > v_b
		var pod_a = int(a.get("PodiosAno", 0))
		var pod_b = int(b.get("PodiosAno", 0))
		if pod_a != pod_b: return pod_a > pod_b
		return str(a.get("Nome", "")) < str(b.get("Nome", ""))
	)

	# 3. Anexa a posição em uma lista 100% EXCLUSIVA para cada piloto
	var pos_rank = 1
	for d in standings_to_record:
		if not d.has("HistoricoPosicoes") or not (d["HistoricoPosicoes"] is Array):
			d["HistoricoPosicoes"] = []
		else:
			# .duplicate() garante que o Array deste piloto seja único e isolado em memória
			var current_arr: Array = d["HistoricoPosicoes"]
			d["HistoricoPosicoes"] = current_arr.duplicate()

		d["HistoricoPosicoes"].append(pos_rank)
		pos_rank += 1

# --- NOVAS OPÇÕES DE JOGO ---
var reduce_speed_on_sc: bool = true   # Ativado por padrão (força 1x no Safety Car se true)

# Função auxiliar para buscar o texto traduzido conforme o idioma selecionado
func tr_text(key: String) -> String:
	var lang = current_language if current_language in Translations.dict else "pt"
	if key in Translations.dict[lang]:
		return Translations.dict[lang][key]
	# Fallback para o português caso a chave não exista no idioma selecionado
	if key in Translations.dict["pt"]:
		return Translations.dict["pt"][key]
	return key

# Altera o idioma e notifica o jogo inteiro
func set_language(new_lang: String) -> void:
	if Translations.dict.has(new_lang) and current_language != new_lang:
		current_language = new_lang
		if has_signal("language_changed"):
			language_changed.emit()

static func calculate_team_dev_stats(team: Dictionary) -> Dictionary:
	var engine_name = team.get("motor", "Próprio")
	var chassis_name = team.get("chassi", "Próprio")
	
	# Obtém os dados base do motor e do chassi
	var e_info: Dictionary
	if engine_name is Dictionary:
		e_info = engine_name
	else:
		e_info = ENGINE_DATA.get(engine_name, {
			"potencia": team.get("potencia", team.get("Motor", 80)),
			"confiabilidade": team.get("Confiabilidade", team.get("confiabilidade", 80))
		})
	var c_info: Dictionary
	if chassis_name is Dictionary:
		c_info = chassis_name
	else:
		c_info = CHASSIS_DATA.get(chassis_name, {
			"chassi": team.get("Chassi", 80),
			"aero": team.get("Aero", 80),
			"confiabilidade": 80
		})
	var upgrades: Dictionary = team.get("development_upgrades", {})

	var motor_base := float(team.get("Motor", team.get("potencia", e_info.get("potencia", 80.0))))
	var calculated_motor := clampf(motor_base + float(upgrades.get("Motor", 0.0)), 50.0, 99.0)

	var chassis_data: Dictionary = chassis_name if chassis_name is Dictionary else c_info
	var chassis_base_value: Variant = team.get("Chassi", chassis_data.get("chassi", chassis_data.get("qualidade", 80.0)))
	if chassis_base_value is Dictionary:
		chassis_base_value = chassis_base_value.get("chassi", chassis_base_value.get("qualidade", 80.0))
	var aero_base_value: Variant = team.get("Aero", team.get("aero", chassis_data.get("aero", chassis_data.get("desempenho", 80.0))))
	var reliability_default := (float(e_info.get("confiabilidade", 80.0)) + float(chassis_data.get("confiabilidade", 80.0))) / 2.0
	var reliability_base := float(team.get("Confiabilidade", team.get("confiabilidade", reliability_default)))

	var calculated_chassis := clampf(float(chassis_base_value) + float(upgrades.get("Chassi", 0.0)), 50.0, 99.0)
	var calculated_aero := clampf(float(aero_base_value) + float(upgrades.get("Aero", 0.0)), 50.0, 99.0)
	var calculated_rel := clampf(reliability_base + float(upgrades.get("Confiabilidade", 0.0)), 50.0, 99.0)
	
	# -------------------------------------------------------------
	# NOVO: LEITURA DO PESO INDIVIDUAL DA EQUIPE (KG)
	# -------------------------------------------------------------
	var calculated_weight: float = 778.0
	
	if team.has("peso"):
		calculated_weight = float(team.get("peso", 778.0))
	elif typeof(team.get("chassi")) == TYPE_DICTIONARY and team["chassi"].has("peso"):
		calculated_weight = float(team["chassi"].get("peso", 778.0))
	
	return {
		"Motor": calculated_motor,
		"Aero": calculated_aero,
		"Chassi": calculated_chassis,
		"Confiabilidade": calculated_rel,
		"Peso": calculated_weight # Retorno do peso adicionado!
	}

func ensure_user_team_rd_slots() -> Array:
	var slots: Array = user_team.get("rd_slots", [])
	while slots.size() < 3:
		slots.append({})
	user_team["rd_slots"] = slots.slice(0, 3)
	return user_team["rd_slots"]

func schedule_user_team_upgrade(attribute: String, amount: float, delivery_races: int = 3) -> bool:
	if game_mode != "manager" or user_team.is_empty():
		return false
	if attribute == "Peso":
		if not is_equal_approx(amount, 0.3):
			return false
	elif ["Motor", "Aero", "Chassi", "Confiabilidade"].has(attribute):
		if amount < 0.5 or amount > 1.5:
			return false
	else:
		return false
	var current_stats := calculate_team_dev_stats(user_team)
	if attribute == "Peso" and float(current_stats.get("Peso", 778.0)) <= 768.0:
		return false
	if attribute != "Peso" and int(current_stats.get(attribute, 80)) >= 99:
		return false
	var slots := ensure_user_team_rd_slots()
	var free_slot := -1
	for index in range(slots.size()):
		if not slots[index] is Dictionary or slots[index].is_empty():
			free_slot = index
			break
	if free_slot < 0:
		return false

	var upgrade_cost := get_player_rd_cost()
	var cost_m := upgrade_cost / 1_000_000.0
	var player_team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
	if player_team_name.is_empty():
		return false
	var team_cap := get_team_budget_cap(player_team_name)
	var spent := get_team_season_expense(player_team_name)
	if team_cap - spent < upgrade_cost \
	or team_cap - spent - upgrade_cost < get_team_upgrade_reserve(player_team_name):
		return false

	var tracks_per_season := maxi(1, tracks.size())
	var duration := clampi(delivery_races, 1, 7)
	var ready_absolute_gp := current_gp + duration
	var ready_year := current_year + int((ready_absolute_gp - 1) / tracks_per_season)
	var ready_gp := ((ready_absolute_gp - 1) % tracks_per_season) + 1
	var year_offset := current_year * tracks_per_season + current_gp

	user_team["orcamento"] = float(user_team.get("orcamento", 0.0)) - cost_m
	var team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
	if not team_name.is_empty():
		record_team_season_expense(team_name, upgrade_cost)
	register_financial_transaction("gastos_pd", cost_m)
	if attribute != "Peso":
		amount *= get_manager_difficulty_modifier("upgrade_gain")
	slots[free_slot] = {
		"atributo": attribute,
		"valor": amount,
		"custo": cost_m,
		"inicio_offset": year_offset,
		"pronta_ano": ready_year,
		"pronta_etapa": ready_gp,
		"duracao": duration,
		"progresso": 0.0
	}
	user_team["rd_slots"] = slots
	add_news_event("🛠️ Desenvolvimento iniciado: %s para sua equipe. Conclusão na etapa %d de %d." % [attribute, ready_gp, ready_year])
	return true

func calculate_sponsor_termination_cost(sponsor: Dictionary) -> float:
	var cancellation_fee := maxf(0.0, float(sponsor.get("multa_rescisao", 0.0)))
	var signing_advance := maxf(
		0.0,
		float(sponsor.get("valor_adiantado", sponsor.get("valor_temporada", 0.0)))
	)
	return cancellation_fee + signing_advance

func process_due_user_team_upgrades() -> void:
	if game_mode != "manager" or user_team.is_empty():
		return
	var slots := ensure_user_team_rd_slots()
	var tracks_per_season := maxi(1, tracks.size())
	var current_offset := current_year * tracks_per_season + current_gp
	var upgrades: Dictionary = user_team.get("development_upgrades", {})
	var completed: Array[String] = []
	for index in range(slots.size()):
		if not slots[index] is Dictionary or slots[index].is_empty():
			continue
		var upgrade: Dictionary = slots[index]
		var ready_year := int(upgrade.get("pronta_ano", current_year))
		var ready_gp := int(upgrade.get("pronta_etapa", current_gp))
		var due_offset := ready_year * tracks_per_season + ready_gp
		var start_offset := int(upgrade.get("inicio_offset", current_offset))
		upgrade["progresso"] = clampf(float(current_offset - start_offset) / float(maxi(1, due_offset - start_offset)), 0.0, 1.0) * 100.0
		if current_year < ready_year or (current_year == ready_year and current_gp < ready_gp):
			continue

		var attribute := str(upgrade.get("atributo", ""))
		var amount := float(upgrade.get("valor", 0.0))
		if attribute == "Peso":
			update_team_weight(-amount)
			completed.append("Peso -%.2f kg" % amount)
		elif ["Motor", "Aero", "Chassi", "Confiabilidade"].has(attribute):
			upgrades[attribute] = float(upgrades.get(attribute, 0.0)) + amount
			completed.append("%s +%.1f" % [attribute, amount])
		slots[index] = {}

	if not completed.is_empty():
		user_team["development_upgrades"] = upgrades
		user_team["rd_slots"] = slots
		_sync_user_team_development_stats()
		add_news_event("✅ Melhoria concluída para %s: %s." % [str(user_team.get("nome", "Sua equipe")), ", ".join(completed)])

func _sync_user_team_development_stats() -> void:
	var stats := calculate_team_dev_stats(user_team)
	for attribute in ["Motor", "Aero", "Chassi", "Confiabilidade"]:
		user_team[attribute] = stats[attribute]
	user_team["development_upgrades"] = {}
	var team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges().to_lower()
	user_team["peso"] = float(stats.get("Peso", user_team.get("peso", 778.0)))
	for team in teams:
		var stored_name := str(team.get("Nome", team.get("nome", ""))).strip_edges().to_lower()
		if stored_name == team_name:
			for attribute in ["Motor", "Aero", "Chassi", "Confiabilidade", "peso"]:
				team[attribute] = user_team[attribute] if attribute != "peso" else user_team.get("peso", 778.0)
			break

func can_inject_team_capital() -> bool:
	if game_mode != "manager" or user_team.is_empty():
		return false
	if not user_team.has("injecao_capital_ano"):
		return true
	return current_year - int(user_team.get("injecao_capital_ano", current_year)) >= 3

func inject_team_capital(amount_millions: float) -> bool:
	if game_mode != "manager" or not can_inject_team_capital():
		return false
	if amount_millions < 10.0 or amount_millions > 50.0:
		return false
	user_team["orcamento"] = float(user_team.get("orcamento", 0.0)) + amount_millions
	user_team["injecao_capital_ano"] = current_year
	consecutive_debt_races = 0 if float(user_team["orcamento"]) > -15.0 else consecutive_debt_races
	capital_warning_last_year = -1
	capital_warning_last_gp = -1
	add_news_event("💰 Injeção de capital de $%.1fM realizada na equipe." % amount_millions)
	return true

# Função para calcular a premiação de fim de temporada com base no ranking dos Construtores
func calculate_season_prize_money(rank_position: int) -> float:
	var pos := clampi(rank_position, 1, 12)
	return 140.0 - ((pos - 1) * 9.0)

# Processa os lucros e reinicia os gastos no Fim da Temporada
func process_end_of_season_finances(constructors_standings: Array) -> void:
	if last_financial_settlement_year == current_year:
		return

	var standings := constructors_standings.duplicate()
	if standings.is_empty():
		standings = teams.duplicate()

	for team_value in standings:
		if not team_value is Dictionary:
			continue
		var team: Dictionary = team_value
		var team_name := str(team.get("Nome", team.get("nome", ""))).strip_edges()
		team["Pontos"] = get_team_championship_points(team_name)

	standings.sort_custom(func(a, b):
		return int(a.get("Pontos", 0)) > int(b.get("Pontos", 0))
	)

	for idx in range(standings.size()):
		if not standings[idx] is Dictionary:
			continue
		var team: Dictionary = standings[idx]
		var pos = idx + 1
		
		# 1. Calcula a Premiação de Construtores ($100M a $45M)
		var prize_money = calculate_season_prize_money(pos)
		
		# 2. Calcula o Patrocínio das IAs (com base na performance)
		var sponsor_income = 40.0 # Base
		if pos <= 3:
			sponsor_income = 100.0 # Top Teams
		elif pos <= 7:
			sponsor_income = 70.0  # Midfield
		
		# Se for a equipe do jogador, adiciona a receita de patrocínios contratados
		var team_name := str(team.get("Nome", team.get("nome", ""))).strip_edges()
		var player_team_name := str(user_team.get("nome", user_team.get("Nome", ""))).strip_edges()
		var is_player_team := not player_team_name.is_empty() and team_name.to_lower() == player_team_name.to_lower()
		if is_player_team:
			sponsor_income = 0.0
			for sponsor in user_team.get("patrocinadores", []):
				if sponsor is Dictionary:
					sponsor_income += float(sponsor.get("valor_temporada", 0.0))
		
		# Adiciona o dinheiro novo ao Caixa Fixo da Equipe
		var current_cash := float(user_team.get("orcamento", 50.0)) if is_player_team else float(team.get("orcamento", team.get("Orcamento", 50.0)))
		team["orcamento"] = current_cash + prize_money + sponsor_income
		if is_player_team:
			user_team["orcamento"] = team["orcamento"]
		
		# Zera os gastos da temporada passada para o novo Teto de Gastos de $135M
		team_season_expenses[team_name] = 0.0

	last_financial_settlement_year = current_year

# Salva as melhorias desenvolvidas na pré-temporada e avança para a temporada regular
func end_preseason() -> void:
	active_engine = null
	active_engine_state.clear()
	if not user_team.is_empty() and user_team.has("preseason_developments"):
		var dev = user_team["preseason_developments"]
		var current_power := float(user_team.get("Motor", user_team.get("potencia", 75.0)))
		var current_aero := float(user_team.get("Aero", user_team.get("aero", 75.0)))
		var current_chassis := float(user_team.get("Chassi", 75.0))
		var chassis_data: Variant = user_team.get("chassi", {})
		if chassis_data is Dictionary:
			current_chassis = maxf(current_chassis, float(chassis_data.get("chassi", chassis_data.get("qualidade", current_chassis))))
		var current_reliability := float(user_team.get("Confiabilidade", user_team.get("confiabilidade", 75.0)))
		user_team["Motor"] = maxf(current_power, current_power + float(dev.get("potencia", 0.0)))
		user_team["Aero"] = maxf(current_aero, current_aero + float(dev.get("aero", 0.0)))
		user_team["Chassi"] = maxf(current_chassis, current_chassis + float(dev.get("chassi", 0.0)))
		user_team["Confiabilidade"] = maxf(current_reliability, current_reliability + float(dev.get("confiabilidade", 0.0)))
		user_team["potencia"] = user_team["Motor"]
		user_team["aero"] = user_team["Aero"]
		user_team["confiabilidade"] = user_team["Confiabilidade"]
		user_team["peso"] = max(768.0, float(user_team.get("peso", 778.0)) - float(dev.get("peso_reduction", 0.0)))
	
	current_session = "regular_season"
	current_view = "dashboard"
	var team_name := str(user_team.get("nome", user_team.get("Nome", "")))
	if not team_name.is_empty():
		for i in range(teams.size()):
			var stored_team_name := str(teams[i].get("Nome", teams[i].get("nome", ""))).strip_edges()
			if stored_team_name.to_lower() == team_name.strip_edges().to_lower():
				teams[i] = user_team.duplicate(true)
				break
	record_season_car_construction_expenses()
	ensure_full_grid()

# Retorna ou inicializa a estrutura de finanças da temporada da equipe do jogador
func get_user_finances_history() -> Dictionary:
	var finances: Dictionary = user_team.get("financas_detalhadas", {})
	if int(finances.get("ano", -1)) != current_year:
		user_team["financas_detalhadas"] = {
			"ano": current_year,
			"patrocinios_acumulados": 0.0,
			"gastos_pd": 0.0,
			"gastos_dnf": 0.0,
			"gastos_salarios": 0.0,
			"multas_patrocinio": 0.0
		}
	return user_team["financas_detalhadas"]

# Registra uma transação no histórico financeiro da equipe
func register_financial_transaction(category: String, amount: float) -> void:
	var fin := get_user_finances_history()
	if fin.has(category):
		fin[category] += amount
