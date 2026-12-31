extends Control

const GameState = preload("res://scripts/game_state.gd")
const Catalog = preload("res://scripts/unit_catalog.gd")
const GRID_SIZE = 7
const MOVE_IDS = ["up", "down", "left", "right", "stay"]
const ACTION_IDS = ["attack", "defend", "remove_wreck"]
const COMMANDER_IDS = ["none", "recon", "reinforcement", "airstrike"]
const MOVE_NAMES = {
    "up": "Вверх",
    "down": "Вниз",
    "left": "Влево",
    "right": "Вправо",
    "stay": "На месте"
}
const ACTION_NAMES = {
    "attack": "Атаковать",
    "defend": "Защита",
    "remove_wreck": "Убрать завал"
}
const COMMANDER_NAMES = {
    "none": "Без способности",
    "recon": "Разведка (1 ОК)",
    "reinforcement": "Подкрепление (2 ОК)",
    "airstrike": "Авиаудар (2 ОК)"
}
const PHASE_NAMES = {
    "commander": "Командир и приказы",
    "maneuver": "Перемещение",
    "attack": "Атака",
    "round_end": "Конец раунда"
}
const PHASE_IDS = ["commander", "maneuver", "attack", "round_end"]
const PHASE_STEP_NAMES = ["Командир", "Перемещение", "Атака", "Конец раунда"]
const SQUADS_PATH = "user://mvp_squads.json"

var game_state
var screen = "menu"
var current_faction = "steel"
var current_squad: Array = []
var squad_unit_ids: Array = []
var saved_squads: Array = []
var editing_squad_index = -1
var deployment_positions: Dictionary = {}
var deployment_selected_index = 0
var player_orders: Dictionary = {}
var enemy_orders: Array = []
var player_unit_ids: Array = []
var enemy_unit_ids: Array = []
var battle_weapon_ids: Array = []
var selected_unit_id = ""
var selected_commander = "none"
var selected_target_id = ""
var updating_ui = false
var log_text = ""
var known_unit_names: Dictionary = {}
var content: VBoxContainer
var screens: Dictionary = {}
var menu_saved_option: OptionButton
var menu_load_button: Button
var faction_option: OptionButton
var squad_faction_label: Label
var squad_budget_label: Label
var squad_list_label: Label
var squad_name_edit: LineEdit
var squad_unit_option: OptionButton
var squad_status_label: Label
var squad_saved_option: OptionButton
var squad_load_button: Button
var squad_continue_button: Button
var squad_save_button: Button
var deployment_faction_label: Label
var deployment_grid: GridContainer
var deployment_cells: Array = []
var deployment_unit_option: OptionButton
var deployment_info_label: Label
var deployment_status_label: Label
var deployment_start_button: Button
var battle_round_label: Label
var battle_stats_label: Label
var battle_factions_label: Label
var battle_phase_label: Label
var battle_phase_hint_label: Label
var battle_phase_labels: Array = []
var battle_phase_button: Button
var battle_result_label: Label
var battle_orders_panel
var battle_field_panel
var battle_actions_panel
var battle_map_panel
var battle_log_panel
var battle_orders_summary_label: Label
var battle_minimap_label: Label
var battle_panels: Dictionary = {}
var battle_panel_toggles: Dictionary = {}
var battle_grid: GridContainer
var battle_cells: Array = []
var battle_unit_option: OptionButton
var battle_move_option: OptionButton
var battle_action_option: OptionButton
var battle_weapon_option: OptionButton
var battle_target_option: OptionButton
var battle_commander_option: OptionButton
var battle_ability_button: Button
var battle_intel_label: Label
var battle_pending_label: Label
var battle_execute_button: Button
var battle_log: TextEdit

func _ready() -> void:
    _load_saved_squads()
    _build_ui()
    _show_screen("menu")

func _build_ui() -> void:
    var margin := MarginContainer.new()
    add_child(margin)
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 16)
    margin.add_theme_constant_override("margin_top", 16)
    margin.add_theme_constant_override("margin_right", 16)
    margin.add_theme_constant_override("margin_bottom", 16)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    margin.add_child(scroll)
    content = VBoxContainer.new()
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.add_theme_constant_override("separation", 12)
    scroll.add_child(content)
    _build_menu()
    _build_squad()
    _build_deployment()
    _build_battle()

func _make_screen(screen_id: String) -> VBoxContainer:
    var box := VBoxContainer.new()
    if screen_id == "battle":
        box.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_theme_constant_override("separation", 10)
    screens[screen_id] = box
    content.add_child(box)
    return box

func _make_label(text: String, font_size: int = 16) -> Label:
    var label := Label.new()
    label.text = text
    label.add_theme_font_size_override("font_size", font_size)
    return label

func _add_control_row(box: VBoxContainer, label_text: String, control: Control) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    row.add_child(_make_label(label_text))
    control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(control)
    box.add_child(row)

func _build_menu() -> void:
    var box := _make_screen("menu")
    box.add_child(_make_label("WARGAME: базовый MVP", 26))
    var description := _make_label("Пошаговая тактика с скрытыми приказами и одновременным выполнением. Две фракции с уникальными юнитами, одна карта и игра против ИИ.", 16)
    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(description)
    box.add_child(_make_label("Доступны фракции: Стальной союз и Пепельный легион"))
    var new_button := Button.new()
    new_button.text = "Новая игра"
    new_button.pressed.connect(_on_new_game_pressed)
    box.add_child(new_button)
    box.add_child(_make_label("Сохранённые отряды"))
    menu_saved_option = OptionButton.new()
    box.add_child(menu_saved_option)
    menu_load_button = Button.new()
    menu_load_button.text = "Загрузить выбранный отряд"
    menu_load_button.pressed.connect(_on_menu_load_saved)
    box.add_child(menu_load_button)

func _build_squad() -> void:
    var box := _make_screen("squad")
    box.add_child(_make_label("Создание отряда", 24))
    faction_option = OptionButton.new()
    for faction_id in Catalog.FACTION_IDS:
        faction_option.add_item(Catalog.faction_name(faction_id))
    faction_option.item_selected.connect(_on_faction_selected)
    _add_control_row(box, "Фракция:", faction_option)
    squad_faction_label = _make_label("")
    box.add_child(squad_faction_label)
    squad_budget_label = _make_label("")
    box.add_child(squad_budget_label)
    squad_unit_option = OptionButton.new()
    _add_control_row(box, "Юнит:", squad_unit_option)
    var add_button := Button.new()
    add_button.text = "Добавить в отряд"
    add_button.pressed.connect(_on_add_unit_pressed)
    box.add_child(add_button)
    squad_list_label = _make_label("")
    squad_list_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(squad_list_label)
    var edit_buttons := HBoxContainer.new()
    edit_buttons.add_theme_constant_override("separation", 8)
    var remove_button := Button.new()
    remove_button.text = "Удалить последнего"
    remove_button.pressed.connect(_on_remove_unit_pressed)
    edit_buttons.add_child(remove_button)
    var clear_button := Button.new()
    clear_button.text = "Очистить"
    clear_button.pressed.connect(_on_clear_squad_pressed)
    edit_buttons.add_child(clear_button)
    box.add_child(edit_buttons)
    squad_name_edit = LineEdit.new()
    squad_name_edit.placeholder_text = "Название отряда"
    _add_control_row(box, "Название:", squad_name_edit)
    squad_save_button = Button.new()
    squad_save_button.text = "Сохранить / обновить отряд"
    squad_save_button.pressed.connect(_on_save_squad_pressed)
    box.add_child(squad_save_button)
    squad_status_label = _make_label("")
    squad_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(squad_status_label)
    squad_saved_option = OptionButton.new()
    _add_control_row(box, "Сохранённые:", squad_saved_option)
    squad_load_button = Button.new()
    squad_load_button.text = "Загрузить для редактирования"
    squad_load_button.pressed.connect(_on_squad_load_pressed)
    box.add_child(squad_load_button)
    var navigation := HBoxContainer.new()
    navigation.add_theme_constant_override("separation", 8)
    squad_continue_button = Button.new()
    squad_continue_button.text = "Продолжить к развёртыванию"
    squad_continue_button.pressed.connect(_on_squad_continue_pressed)
    navigation.add_child(squad_continue_button)
    var back_button := Button.new()
    back_button.text = "Назад"
    back_button.pressed.connect(_on_back_to_menu_pressed)
    navigation.add_child(back_button)
    box.add_child(navigation)

func _build_deployment() -> void:
    var box := _make_screen("deployment")
    box.add_child(_make_label("Развёртывание", 24))
    var description := _make_label("Общая стартовая зона — две левые колонки. Выберите юнит и нажмите на свободную клетку зоны. Все типы юнитов используют одну зону.", 16)
    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(description)
    deployment_faction_label = _make_label("")
    box.add_child(deployment_faction_label)
    deployment_grid = GridContainer.new()
    deployment_grid.columns = GRID_SIZE
    deployment_grid.add_theme_constant_override("h_separation", 4)
    deployment_grid.add_theme_constant_override("v_separation", 4)
    box.add_child(deployment_grid)
    for index in range(GRID_SIZE * GRID_SIZE):
        var button := Button.new()
        button.custom_minimum_size = Vector2(68, 52)
        button.pressed.connect(_on_deployment_cell_pressed.bind(index))
        deployment_grid.add_child(button)
        deployment_cells.append(button)
    deployment_unit_option = OptionButton.new()
    deployment_unit_option.item_selected.connect(_on_deployment_unit_selected)
    _add_control_row(box, "Размещаемый юнит:", deployment_unit_option)
    deployment_info_label = _make_label("")
    deployment_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(deployment_info_label)
    deployment_status_label = _make_label("")
    deployment_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(deployment_status_label)
    var buttons := HBoxContainer.new()
    buttons.add_theme_constant_override("separation", 8)
    var auto_button := Button.new()
    auto_button.text = "Авторазстановка"
    auto_button.pressed.connect(_on_deployment_auto_pressed)
    buttons.add_child(auto_button)
    deployment_start_button = Button.new()
    deployment_start_button.text = "Начать бой"
    deployment_start_button.pressed.connect(_on_deployment_start_pressed)
    buttons.add_child(deployment_start_button)
    var back_button := Button.new()
    back_button.text = "Назад к отряду"
    back_button.pressed.connect(_on_deployment_back_pressed)
    buttons.add_child(back_button)
    box.add_child(buttons)

func _build_battle() -> void:
    var box := _make_screen("battle")
    box.add_child(_make_label("Бой", 24))
    var stats := HBoxContainer.new()
    stats.add_theme_constant_override("separation", 16)
    battle_round_label = _make_label("")
    battle_stats_label = _make_label("")
    battle_factions_label = _make_label("")
    battle_phase_label = _make_label("")
    battle_phase_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    stats.add_child(battle_round_label)
    stats.add_child(battle_stats_label)
    stats.add_child(battle_factions_label)
    box.add_child(stats)
    box.add_child(battle_phase_label)
    var phase_steps := HBoxContainer.new()
    phase_steps.add_theme_constant_override("separation", 6)
    for index in range(PHASE_IDS.size()):
        var phase_label := _make_label("", 14)
        battle_phase_labels.append(phase_label)
        phase_steps.add_child(phase_label)
        if index < PHASE_IDS.size() - 1:
            phase_steps.add_child(_make_label("→", 14))
    box.add_child(phase_steps)
    battle_phase_hint_label = _make_label("")
    battle_phase_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(battle_phase_hint_label)
    battle_result_label = _make_label("")
    box.add_child(battle_result_label)
    var top_buttons := HBoxContainer.new()
    top_buttons.add_theme_constant_override("separation", 8)
    battle_phase_button = Button.new()
    battle_phase_button.pressed.connect(_on_battle_phase_pressed)
    top_buttons.add_child(battle_phase_button)
    battle_execute_button = Button.new()
    battle_execute_button.text = "Выполнить раунд"
    battle_execute_button.pressed.connect(_on_battle_execute_pressed)
    top_buttons.add_child(battle_execute_button)
    var menu_button := Button.new()
    menu_button.text = "В главное меню"
    menu_button.pressed.connect(_on_back_to_menu_pressed)
    top_buttons.add_child(menu_button)
    box.add_child(top_buttons)
    var toggles_row := HBoxContainer.new()
    toggles_row.add_theme_constant_override("separation", 6)
    toggles_row.add_child(_make_label("Панели:"))
    box.add_child(toggles_row)

    var main_row := HBoxContainer.new()
    main_row.add_theme_constant_override("separation", 8)
    main_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_child(main_row)

    var orders_data := _make_panel("Приказы и список юнитов", Vector2(220, 0))
    battle_orders_panel = orders_data["panel"]
    var orders_box = orders_data["box"]
    main_row.add_child(battle_orders_panel)
    battle_unit_option = OptionButton.new()
    battle_unit_option.item_selected.connect(_on_battle_unit_selected)
    _add_control_row(orders_box, "Юнит:", battle_unit_option)
    battle_orders_summary_label = _make_label("")
    battle_orders_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    orders_box.add_child(battle_orders_summary_label)
    battle_intel_label = _make_label("")
    battle_intel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    orders_box.add_child(battle_intel_label)
    battle_pending_label = _make_label("")
    battle_pending_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    orders_box.add_child(battle_pending_label)

    var center_box := VBoxContainer.new()
    center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    center_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
    center_box.add_theme_constant_override("separation", 8)
    main_row.add_child(center_box)
    var field_data := _make_panel("Поле боя", Vector2(420, 360))
    battle_field_panel = field_data["panel"]
    battle_field_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var field_box = field_data["box"]
    center_box.add_child(battle_field_panel)
    battle_grid = GridContainer.new()
    battle_grid.columns = GRID_SIZE
    battle_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    battle_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
    battle_grid.add_theme_constant_override("h_separation", 4)
    battle_grid.add_theme_constant_override("v_separation", 4)
    field_box.add_child(battle_grid)
    for index in range(GRID_SIZE * GRID_SIZE):
        var button := Button.new()
        button.custom_minimum_size = Vector2(64, 56)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.size_flags_vertical = Control.SIZE_EXPAND_FILL
        button.pressed.connect(_on_battle_cell_pressed.bind(index))
        battle_grid.add_child(button)
        battle_cells.append(button)

    var actions_data := _make_panel("Действия и способности выбранного юнита", Vector2(420, 150))
    battle_actions_panel = actions_data["panel"]
    var actions_box = actions_data["box"]
    center_box.add_child(battle_actions_panel)
    var actions_grid := GridContainer.new()
    actions_grid.columns = 2
    actions_grid.add_theme_constant_override("h_separation", 8)
    actions_grid.add_theme_constant_override("v_separation", 6)
    actions_box.add_child(actions_grid)
    battle_move_option = OptionButton.new()
    for move_id in MOVE_IDS:
        battle_move_option.add_item(MOVE_NAMES[move_id])
    battle_move_option.item_selected.connect(_on_battle_move_selected)
    _add_grid_control(actions_grid, "Перемещение:", battle_move_option)
    battle_action_option = OptionButton.new()
    for action_id in ACTION_IDS:
        battle_action_option.add_item(ACTION_NAMES[action_id])
    battle_action_option.item_selected.connect(_on_battle_action_selected)
    _add_grid_control(actions_grid, "Действие:", battle_action_option)
    battle_weapon_option = OptionButton.new()
    battle_weapon_option.item_selected.connect(_on_battle_weapon_selected)
    _add_grid_control(actions_grid, "Оружие:", battle_weapon_option)
    battle_target_option = OptionButton.new()
    battle_target_option.item_selected.connect(_on_battle_target_selected)
    _add_grid_control(actions_grid, "Цель атаки / авиаудара:", battle_target_option)
    var commander_row := HBoxContainer.new()
    commander_row.add_theme_constant_override("separation", 8)
    commander_row.add_child(_make_label("Командир:"))
    battle_commander_option = OptionButton.new()
    battle_commander_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    for commander_id in COMMANDER_IDS:
        battle_commander_option.add_item(COMMANDER_NAMES[commander_id])
    battle_commander_option.item_selected.connect(_on_battle_commander_selected)
    commander_row.add_child(battle_commander_option)
    battle_ability_button = Button.new()
    battle_ability_button.text = "Применить"
    battle_ability_button.pressed.connect(_on_battle_ability_pressed)
    commander_row.add_child(battle_ability_button)
    actions_box.add_child(commander_row)

    var right_box := VBoxContainer.new()
    right_box.custom_minimum_size = Vector2(330, 0)
    right_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
    right_box.add_theme_constant_override("separation", 8)
    main_row.add_child(right_box)
    var map_data := _make_panel("Карта", Vector2(330, 220))
    battle_map_panel = map_data["panel"]
    var map_box = map_data["box"]
    right_box.add_child(battle_map_panel)
    battle_minimap_label = _make_label("", 14)
    map_box.add_child(battle_minimap_label)
    var log_data := _make_panel("Журнал", Vector2(330, 260))
    battle_log_panel = log_data["panel"]
    battle_log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    var log_box = log_data["box"]
    right_box.add_child(battle_log_panel)
    battle_log = TextEdit.new()
    battle_log.editable = false
    battle_log.custom_minimum_size = Vector2(0, 220)
    battle_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
    log_box.add_child(battle_log)

    _register_battle_panel(toggles_row, battle_orders_panel, "orders", "Приказы")
    _register_battle_panel(toggles_row, battle_field_panel, "field", "Поле")
    _register_battle_panel(toggles_row, battle_map_panel, "map", "Карта")
    _register_battle_panel(toggles_row, battle_log_panel, "log", "Журнал")
    _register_battle_panel(toggles_row, battle_actions_panel, "actions", "Действия")
    var show_all_button := Button.new()
    show_all_button.text = "Показать все"
    show_all_button.pressed.connect(_on_show_all_panels)
    toggles_row.add_child(show_all_button)

func _make_panel(title_text: String, min_size: Vector2) -> Dictionary:
    var panel := PanelContainer.new()
    panel.custom_minimum_size = min_size
    _style_panel(panel)
    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 8)
    margin.add_theme_constant_override("margin_top", 8)
    margin.add_theme_constant_override("margin_right", 8)
    margin.add_theme_constant_override("margin_bottom", 8)
    panel.add_child(margin)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 6)
    margin.add_child(box)
    if title_text != "":
        box.add_child(_make_label(title_text, 18))
    return {"panel": panel, "box": box}

func _style_panel(panel: PanelContainer) -> void:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.075, 0.10, 0.14)
    style.border_color = Color(0.35, 0.42, 0.52)
    style.border_width_left = 1
    style.border_width_top = 1
    style.border_width_right = 1
    style.border_width_bottom = 1
    style.corner_radius_top_left = 4
    style.corner_radius_top_right = 4
    style.corner_radius_bottom_left = 4
    style.corner_radius_bottom_right = 4
    panel.add_theme_stylebox_override("panel", style)

func _add_grid_control(grid: GridContainer, label_text: String, control: Control) -> void:
    var box := VBoxContainer.new()
    box.add_child(_make_label(label_text, 14))
    control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    box.add_child(control)
    grid.add_child(box)

func _register_battle_panel(parent: HBoxContainer, panel: PanelContainer, panel_id: String, label_text: String) -> void:
    var toggle := CheckBox.new()
    toggle.text = label_text
    toggle.button_pressed = true
    toggle.toggled.connect(_on_battle_panel_toggled.bind(panel_id))
    parent.add_child(toggle)
    battle_panels[panel_id] = panel
    battle_panel_toggles[panel_id] = toggle

func _on_battle_panel_toggled(pressed: bool, panel_id: String) -> void:
    if updating_ui or not battle_panels.has(panel_id):
        return
    battle_panels[panel_id].visible = pressed

func _on_show_all_panels() -> void:
    updating_ui = true
    for panel_id in battle_panels:
        battle_panels[panel_id].visible = true
        if battle_panel_toggles.has(panel_id):
            battle_panel_toggles[panel_id].button_pressed = true
    updating_ui = false

func _show_screen(screen_id: String) -> void:
    screen = screen_id
    for key in screens:
        screens[key].visible = str(key) == screen_id
    match screen_id:
        "menu":
            _refresh_saved_options()
        "squad":
            _refresh_squad()
        "deployment":
            _refresh_deployment()
        "battle":
            _render_battle()

func _on_new_game_pressed() -> void:
    current_faction = "steel"
    current_squad.clear()
    editing_squad_index = -1
    squad_name_edit.text = "Мой отряд"
    squad_status_label.text = ""
    _show_screen("squad")

func _on_back_to_menu_pressed() -> void:
    _show_screen("menu")

func _refresh_saved_options() -> void:
    updating_ui = true
    menu_saved_option.clear()
    squad_saved_option.clear()
    for index in range(saved_squads.size()):
        var entry: Dictionary = saved_squads[index]
        var faction_id = str(entry.get("faction", "steel"))
        var text = "%d. %s — %s" % [index + 1, entry["name"], Catalog.faction_name(faction_id)]
        menu_saved_option.add_item(text)
        squad_saved_option.add_item(text)
    if saved_squads.is_empty():
        menu_saved_option.add_item("Нет сохранённых отрядов")
        squad_saved_option.add_item("Нет сохранённых отрядов")
    menu_load_button.disabled = saved_squads.is_empty()
    squad_load_button.disabled = saved_squads.is_empty()
    updating_ui = false

func _on_menu_load_saved() -> void:
    _load_squad_at(menu_saved_option.selected)

func _on_squad_load_pressed() -> void:
    _load_squad_at(squad_saved_option.selected)

func _load_squad_at(index: int) -> void:
    if index < 0 or index >= saved_squads.size():
        return
    var entry: Dictionary = saved_squads[index]
    current_faction = str(entry.get("faction", "steel"))
    if not Catalog.has_faction(current_faction):
        current_faction = "steel"
    current_squad = entry["units"].duplicate()
    editing_squad_index = index
    squad_name_edit.text = str(entry["name"])
    squad_status_label.text = "Отряд загружен для редактирования."
    _refresh_faction_controls()
    _show_screen("squad")

func _on_faction_selected(index: int) -> void:
    if updating_ui or index < 0 or index >= Catalog.FACTION_IDS.size():
        return
    var new_faction = str(Catalog.FACTION_IDS[index])
    if new_faction == current_faction:
        return
    current_faction = new_faction
    current_squad.clear()
    editing_squad_index = -1
    squad_name_edit.text = "Мой отряд"
    squad_status_label.text = "Фракция изменена. Добавьте юнитов нового отряда."
    _refresh_squad()

func _refresh_faction_controls() -> void:
    updating_ui = true
    var faction_index = Catalog.FACTION_IDS.find(current_faction)
    if faction_index < 0:
        current_faction = "steel"
        faction_index = 0
    faction_option.select(faction_index)
    var previous_unit_index = squad_unit_option.selected
    squad_unit_option.clear()
    squad_unit_ids = Catalog.unit_ids(current_faction)
    for unit_type in squad_unit_ids:
        var unit_template: Dictionary = Catalog.template(str(unit_type), current_faction)
        squad_unit_option.add_item("%s — %d очков" % [unit_template["name"], int(unit_template["cost"])])
    if previous_unit_index >= 0 and previous_unit_index < squad_unit_ids.size():
        squad_unit_option.select(previous_unit_index)
    elif not squad_unit_ids.is_empty():
        squad_unit_option.select(0)
    squad_faction_label.text = "Фракция: %s | Противник: %s" % [
        Catalog.faction_name(current_faction), Catalog.faction_name(Catalog.other_faction(current_faction))
    ]
    updating_ui = false

func _refresh_squad() -> void:
    _refresh_faction_controls()
    var cost: int = Catalog.squad_cost(current_squad, current_faction)
    squad_budget_label.text = "Бюджет: %d / %d очков" % [cost, Catalog.SQUAD_BUDGET]
    if current_squad.is_empty():
        squad_list_label.text = "Отряд пуст. Добавьте хотя бы один юнит."
    else:
        var lines: Array = []
        for index in range(current_squad.size()):
            var unit_template: Dictionary = Catalog.template(str(current_squad[index]), current_faction)
            lines.append("%d. %s — %d" % [index + 1, unit_template["name"], int(unit_template["cost"])])
        squad_list_label.text = "\n".join(lines)
    var valid: bool = Catalog.valid_squad(current_squad, current_faction)
    squad_continue_button.disabled = not valid
    squad_save_button.disabled = not valid

func _on_add_unit_pressed() -> void:
    if squad_unit_option.selected < 0 or squad_unit_option.selected >= squad_unit_ids.size():
        return
    var unit_type: String = str(squad_unit_ids[squad_unit_option.selected])
    var unit_template: Dictionary = Catalog.template(unit_type, current_faction)
    if Catalog.squad_cost(current_squad, current_faction) + int(unit_template["cost"]) > Catalog.SQUAD_BUDGET:
        squad_status_label.text = "Недостаточно очков для этого юнита."
        return
    current_squad.append(unit_type)
    squad_status_label.text = ""
    _refresh_squad()

func _on_remove_unit_pressed() -> void:
    if not current_squad.is_empty():
        current_squad.pop_back()
    _refresh_squad()

func _on_clear_squad_pressed() -> void:
    current_squad.clear()
    editing_squad_index = -1
    _refresh_squad()

func _on_save_squad_pressed() -> void:
    if not Catalog.valid_squad(current_squad, current_faction):
        squad_status_label.text = "Нельзя сохранить пустой отряд, отряд сверх бюджета или чужой юнит."
        return
    var squad_name = squad_name_edit.text.strip_edges()
    if squad_name == "":
        squad_status_label.text = "Введите название отряда."
        return
    var normalized = squad_name.to_lower()
    for index in range(saved_squads.size()):
        var entry: Dictionary = saved_squads[index]
        if index != editing_squad_index and str(entry["name"]).to_lower() == normalized:
            squad_status_label.text = "Название должно быть уникальным."
            return
    if editing_squad_index < 0 and saved_squads.size() >= Catalog.MAX_SAVED_SQUADS:
        squad_status_label.text = "Можно сохранить не более 20 отрядов."
        return
    var entry = {"name": squad_name, "units": current_squad.duplicate(), "faction": current_faction}
    if editing_squad_index >= 0:
        saved_squads[editing_squad_index] = entry
    else:
        saved_squads.append(entry)
        editing_squad_index = saved_squads.size() - 1
    _persist_squads()
    _refresh_saved_options()
    squad_status_label.text = "Отряд сохранён."

func _on_squad_continue_pressed() -> void:
    if not Catalog.valid_squad(current_squad, current_faction):
        return
    _enter_deployment()

func _enter_deployment() -> void:
    deployment_positions.clear()
    _auto_deploy()
    deployment_selected_index = 0
    deployment_status_label.text = ""
    _show_screen("deployment")

func _auto_deploy() -> void:
    deployment_positions.clear()
    var used: Array = []
    var cells: Array = []
    for x in range(0, 2):
        for y in range(GRID_SIZE):
            cells.append(Vector2i(x, y))
    for index in range(current_squad.size()):
        for cell in cells:
            var candidate: Vector2i = cell
            if not used.has(candidate):
                deployment_positions[index] = candidate
                used.append(candidate)
                break

func _refresh_deployment() -> void:
    deployment_faction_label.text = "Вы: %s | Противник: %s" % [
        Catalog.faction_name(current_faction), Catalog.faction_name(Catalog.other_faction(current_faction))
    ]
    updating_ui = true
    deployment_unit_option.clear()
    for index in range(current_squad.size()):
        var unit_template: Dictionary = Catalog.template(str(current_squad[index]), current_faction)
        var place = "не размещён"
        if deployment_positions.has(index):
            var cell: Vector2i = deployment_positions[index]
            place = "(%d, %d)" % [cell.x, cell.y]
        deployment_unit_option.add_item("%d. %s — %s" % [index + 1, unit_template["name"], place])
    if not current_squad.is_empty():
        deployment_selected_index = clampi(deployment_selected_index, 0, current_squad.size() - 1)
        deployment_unit_option.select(deployment_selected_index)
    updating_ui = false
    for index in range(deployment_cells.size()):
        var cell = Vector2i(index % GRID_SIZE, int(index / GRID_SIZE))
        var button: Button = deployment_cells[index]
        var parts: Array = []
        for unit_index in range(current_squad.size()):
            if deployment_positions.has(unit_index) and deployment_positions[unit_index] == cell:
                var unit_template: Dictionary = Catalog.template(str(current_squad[unit_index]), current_faction)
                parts.append("%d:%s" % [unit_index + 1, unit_template["short"]])
        button.text = " ".join(parts)
        var color = Color(0.106, 0.141, 0.188)
        if cell.x < 2:
            color = Color(0.10, 0.23, 0.20)
        if not parts.is_empty():
            color = Color(0.09, 0.30, 0.23)
        _style_cell(button, color)
    if current_squad.is_empty():
        deployment_info_label.text = "Отряд пуст."
    else:
        var selected_template: Dictionary = Catalog.template(str(current_squad[deployment_selected_index]), current_faction)
        deployment_info_label.text = "Выбран: %s, стоимость %d. HP %d, скорость %d, обзор %d." % [
            selected_template["name"],
            int(selected_template["cost"]),
            int(selected_template["hp"]),
            int(selected_template["speed"]),
            int(selected_template["vision"])
        ]
    deployment_start_button.disabled = not _deployment_valid()

func _deployment_valid() -> bool:
    if current_squad.is_empty() or deployment_positions.size() != current_squad.size():
        return false
    var used: Array = []
    for index in range(current_squad.size()):
        if not deployment_positions.has(index):
            return false
        var cell: Vector2i = deployment_positions[index]
        if cell.x < 0 or cell.x >= 2 or cell.y < 0 or cell.y >= GRID_SIZE or used.has(cell):
            return false
        used.append(cell)
    return true

func _on_deployment_unit_selected(index: int) -> void:
    if updating_ui:
        return
    deployment_selected_index = index
    _refresh_deployment()

func _on_deployment_cell_pressed(index: int) -> void:
    if deployment_selected_index < 0 or deployment_selected_index >= current_squad.size():
        return
    var cell = Vector2i(index % GRID_SIZE, int(index / GRID_SIZE))
    if cell.x >= 2:
        deployment_status_label.text = "Юнит можно разместить только в левых двух колонках."
        return
    for other_index in deployment_positions:
        if int(other_index) != deployment_selected_index and deployment_positions[other_index] == cell:
            deployment_status_label.text = "Эта клетка уже занята."
            return
    deployment_positions[deployment_selected_index] = cell
    deployment_status_label.text = ""
    _refresh_deployment()

func _on_deployment_auto_pressed() -> void:
    _auto_deploy()
    deployment_status_label.text = ""
    _refresh_deployment()

func _on_deployment_start_pressed() -> void:
    if not _deployment_valid():
        deployment_status_label.text = "Разместите все юниты в стартовой зоне."
        return
    var positions: Array = []
    for index in range(current_squad.size()):
        positions.append(deployment_positions[index])
    game_state = GameState.new()
    var enemy_faction = Catalog.other_faction(current_faction)
    var enemy_squad = Catalog.default_squad(enemy_faction)
    var result: Dictionary = game_state.start_battle(current_squad, enemy_squad, positions, [], current_faction, enemy_faction)
    if str(result.get("type", "")) == "error":
        deployment_status_label.text = str(result.get("message", "Не удалось начать бой"))
        return
    player_orders.clear()
    enemy_orders.clear()
    selected_unit_id = ""
    selected_target_id = ""
    selected_commander = "none"
    log_text = ""
    known_unit_names.clear()
    battle_log.text = ""
    _show_screen("battle")
    _sync_player_orders()
    _prepare_enemy_turn()
    _render_battle()
    _add_log("Бой начался. Приказы противника скрыты; туман войны ограничивает видимые цели.")

func _on_deployment_back_pressed() -> void:
    _show_screen("squad")

func _sync_player_orders() -> void:
    if game_state == null:
        return
    var state: Dictionary = game_state.get_state()
    var visible: Array = game_state.get_visible_units("player")
    var default_target = ""
    if not visible.is_empty():
        default_target = str(visible[0]["id"])
    var new_orders: Dictionary = {}
    for unit in state["units"]["player"]:
        var id = str(unit["id"])
        var order: Dictionary = player_orders.get(id, {})
        if order.is_empty():
            order = {"unit_id": id, "move": "stay", "action": "attack", "target_id": default_target, "weapon_id": str(unit["weapon_id"])}
        if str(order.get("target_id", "")) == "" and default_target != "":
            order["target_id"] = default_target
        if str(order.get("weapon_id", "")) == "":
            order["weapon_id"] = str(unit["weapon_id"])
        new_orders[id] = order
    player_orders = new_orders
    var ids: Array = []
    for unit in state["units"]["player"]:
        ids.append(str(unit["id"]))
    if ids.is_empty():
        selected_unit_id = ""
    elif not ids.has(selected_unit_id):
        selected_unit_id = str(ids[0])
    _refresh_battle_unit_options()
    _refresh_battle_target_options()
    _update_order_controls()

func _refresh_battle_unit_options() -> void:
    updating_ui = true
    battle_unit_option.clear()
    player_unit_ids.clear()
    if game_state != null:
        var state: Dictionary = game_state.get_state()
        var index = 0
        for unit in state["units"]["player"]:
            var id = str(unit["id"])
            player_unit_ids.append(id)
            battle_unit_option.add_item("%s %s | HP %d | бойцов %d/%d" % [
                unit["name"], id, int(unit["hp"]), game_state.alive_fighters(unit), int(unit["max_fighters"])
            ])
            if id == selected_unit_id:
                battle_unit_option.select(index)
            index += 1
    updating_ui = false
    _refresh_weapon_options()

func _refresh_battle_target_options() -> void:
    updating_ui = true
    battle_target_option.clear()
    enemy_unit_ids.clear()
    if game_state != null:
        var visible: Array = game_state.get_visible_units("player")
        var index = 0
        for unit in visible:
            var id = str(unit["id"])
            enemy_unit_ids.append(id)
            battle_target_option.add_item("%s %s | HP %d" % [unit["name"], id, int(unit["hp"])])
            if id == selected_target_id:
                battle_target_option.select(index)
            index += 1
        if enemy_unit_ids.is_empty():
            selected_target_id = ""
        elif not enemy_unit_ids.has(selected_target_id):
            selected_target_id = str(enemy_unit_ids[0])
            battle_target_option.select(0)
    updating_ui = false
    if player_orders.has(selected_unit_id) and selected_target_id != "":
        var order: Dictionary = player_orders[selected_unit_id]
        if str(order["action"]) == "attack":
            order["target_id"] = selected_target_id
            player_orders[selected_unit_id] = order
    _refresh_orders_summary()

func _refresh_weapon_options() -> void:
    updating_ui = true
    battle_weapon_option.clear()
    battle_weapon_ids.clear()
    if game_state != null and selected_unit_id != "":
        var state: Dictionary = game_state.get_state()
        var unit = game_state.get_unit_by_id(state["units"]["player"], selected_unit_id)
        if not unit.is_empty():
            var selected_weapon = ""
            if player_orders.has(selected_unit_id):
                selected_weapon = str(player_orders[selected_unit_id].get("weapon_id", ""))
            var index = 0
            for weapon in unit["weapons"]:
                battle_weapon_ids.append(str(weapon["id"]))
                battle_weapon_option.add_item("%s | урон %d | дальность %d" % [weapon["name"], int(weapon["damage"]), int(weapon["range"])])
                if str(weapon["id"]) == selected_weapon:
                    battle_weapon_option.select(index)
                index += 1
    updating_ui = false

func _update_order_controls() -> void:
    updating_ui = true
    var has_unit = selected_unit_id != "" and player_orders.has(selected_unit_id)
    battle_unit_option.disabled = player_unit_ids.is_empty()
    if has_unit:
        var order: Dictionary = player_orders[selected_unit_id]
        var move_index = MOVE_IDS.find(str(order["move"]))
        var action_index = ACTION_IDS.find(str(order["action"]))
        if move_index >= 0:
            battle_move_option.select(move_index)
        if action_index >= 0:
            battle_action_option.select(action_index)
    updating_ui = false
    _refresh_weapon_options()
    _update_phase_controls()
    _refresh_orders_summary()

func _prepare_enemy_turn() -> void:
    if game_state == null or str(game_state.get_state()["winner"]) != "":
        enemy_orders.clear()
        return
    enemy_orders = game_state.choose_ai_orders()
    var action: Dictionary = game_state.choose_ai_commander_ability()
    if not action.is_empty():
        game_state.use_commander_ability("enemy", str(action["ability"]), str(action.get("target_id", "")))

func _update_phase_indicator(phase: String) -> void:
    var current_index = PHASE_IDS.find(phase)
    if current_index < 0:
        current_index = 0
    battle_phase_label.text = "Фаза %d/4: %s" % [current_index + 1, PHASE_NAMES.get(phase, phase)]
    for index in range(battle_phase_labels.size()):
        var label: Label = battle_phase_labels[index]
        label.text = "%d. %s" % [index + 1, PHASE_STEP_NAMES[index]]
        var color = Color(0.65, 0.69, 0.75)
        if index == current_index:
            color = Color(1.0, 0.84, 0.35)
        elif index < current_index:
            color = Color(0.55, 0.78, 0.62)
        label.add_theme_color_override("font_color", color)
    match phase:
        "commander":
            battle_phase_hint_label.text = "Фаза командира: примените способность при необходимости, затем перейдите к перемещению."
        "maneuver":
            battle_phase_hint_label.text = "Фаза перемещения: кликните своего юнита, затем подсвеченную клетку. Повторный клик по юниту оставит его на месте."
        "attack":
            battle_phase_hint_label.text = "Фаза атаки: кликните своего юнита, затем вражеский юнит или его клетку. Оружие и действие можно выбрать ниже."
        "round_end":
            battle_phase_hint_label.text = "Приказы готовы. Проверьте их в левой панели и нажмите «Выполнить раунд»."
        _:
            battle_phase_hint_label.text = ""

func _update_phase_controls() -> void:
    if game_state == null:
        return
    var state: Dictionary = game_state.get_state()
    var phase = str(state["phase"])
    var finished = str(state["winner"]) != ""
    var has_unit = selected_unit_id != "" and player_orders.has(selected_unit_id)
    battle_unit_option.disabled = player_unit_ids.is_empty() or finished
    battle_move_option.disabled = not has_unit or phase != "maneuver" or finished
    battle_action_option.disabled = not has_unit or phase != "attack" or finished
    battle_weapon_option.disabled = not has_unit or phase != "attack" or finished
    var commander_target = phase == "commander" and selected_commander == "airstrike"
    var attack_target = phase == "attack" and has_unit
    battle_target_option.disabled = enemy_unit_ids.is_empty() or finished or not (commander_target or attack_target)
    battle_commander_option.disabled = bool(state["commander_used"]["player"]) or finished or phase != "commander"
    battle_ability_button.disabled = selected_commander == "none" or bool(state["commander_used"]["player"]) or finished or phase != "commander"
    battle_phase_button.disabled = finished or phase == "round_end"
    battle_execute_button.disabled = finished or phase != "round_end"
    match phase:
        "commander":
            battle_phase_button.text = "К перемещению"
        "maneuver":
            battle_phase_button.text = "К атаке"
        "attack":
            battle_phase_button.text = "К концу раунда"
        _:
            battle_phase_button.text = "Раунд готов"

func _on_battle_phase_pressed() -> void:
    if game_state == null:
        return
    var result: Dictionary = game_state.advance_phase()
    if str(result.get("type", "")) == "error":
        _add_log(str(result.get("message", "Нельзя перейти к следующей фазе")))
        return
    selected_commander = "none"
    updating_ui = true
    battle_commander_option.select(0)
    updating_ui = false
    _add_log("Фаза: %s" % PHASE_NAMES.get(str(game_state.get_state()["phase"]), str(game_state.get_state()["phase"])))
    _render_battle()

func _render_battle() -> void:
    if game_state == null:
        return
    var state: Dictionary = game_state.get_state()
    _remember_unit_names()
    battle_round_label.text = "Раунд: %d" % int(state["round"])
    var visible: Array = game_state.get_visible_units("player")
    battle_stats_label.text = "Ваши войска: %d, HP %d | Видимые враги: %d | ОК: %d" % [
        state["units"]["player"].size(), _total_hp(state["units"]["player"]), visible.size(), int(state["command_points"]["player"])
    ]
    battle_factions_label.text = "Вы: %s | ИИ: %s" % [
        Catalog.faction_name(str(state["factions"]["player"])), Catalog.faction_name(str(state["factions"]["enemy"]))
    ]
    _update_phase_indicator(str(state["phase"]))
    if str(state["winner"]) == "player":
        battle_result_label.text = "Победа!"
    elif str(state["winner"]) == "enemy":
        battle_result_label.text = "Поражение."
    elif str(state["winner"]) == "draw":
        battle_result_label.text = "Ничья."
    else:
        battle_result_label.text = ""
    _update_phase_controls()
    if bool(state["recon"]["player"]):
        battle_intel_label.text = "Разведка: видны все враги. Их приказы по-прежнему скрыты."
    else:
        battle_intel_label.text = "Туман войны: видны только враги в зоне обзора ваших юнитов."
    var pending_text = ""
    for ability in state["pending_abilities"]:
        if str(ability["side"]) == "player":
            if pending_text != "":
                pending_text += "; "
            pending_text += "%s (раунд %d)" % [COMMANDER_NAMES[ability["ability"]], int(ability["execute_round"])]
    battle_pending_label.text = "Отложенные способности: " + ("нет" if pending_text == "" else pending_text)
    _refresh_orders_summary()
    _render_minimap(state, visible)
    _render_battle_grid(state, visible)

func _refresh_orders_summary() -> void:
    if battle_orders_summary_label == null:
        return
    if selected_unit_id == "" or not player_orders.has(selected_unit_id):
        battle_orders_summary_label.text = "Выберите юнита, чтобы увидеть его приказы."
        return
    var order: Dictionary = player_orders[selected_unit_id]
    var target_id = str(order.get("target_id", ""))
    var target_text = "не выбрана"
    if target_id != "":
        target_text = _unit_name(target_id)
    battle_orders_summary_label.text = "Выбран: %s\nДвижение: %s\nДействие: %s\nЦель: %s" % [
        _unit_name(selected_unit_id),
        MOVE_NAMES.get(str(order.get("move", "stay")), str(order.get("move", "stay"))),
        ACTION_NAMES.get(str(order.get("action", "defend")), str(order.get("action", "defend"))),
        target_text
    ]

func _render_minimap(state: Dictionary, visible: Array) -> void:
    if battle_minimap_label == null:
        return
    var rows: Array = []
    for y in range(GRID_SIZE):
        var parts: Array = []
        for x in range(GRID_SIZE):
            var cell = Vector2i(x, y)
            var marker = "."
            for unit in state["units"]["player"]:
                if Vector2i(int(unit["x"]), int(unit["y"])) == cell:
                    marker = str(unit["short"])
            for unit in visible:
                if Vector2i(int(unit["x"]), int(unit["y"])) == cell:
                    marker = str(unit["short"])
            for wreck in state["wrecks"]:
                if Vector2i(int(wreck["x"]), int(wreck["y"])) == cell:
                    marker = "X"
            parts.append(marker)
        rows.append(" ".join(parts))
    battle_minimap_label.text = "\n".join(rows)

func _render_battle_grid(state: Dictionary, visible: Array) -> void:
    var movement_targets: Array = []
    if str(state["phase"]) == "maneuver" and selected_unit_id != "":
        var selected_unit = game_state.get_unit_by_id(state["units"]["player"], selected_unit_id)
        if not selected_unit.is_empty():
            movement_targets = game_state.get_movement_targets(selected_unit)
    for index in range(battle_cells.size()):
        var cell = Vector2i(index % GRID_SIZE, int(index / GRID_SIZE))
        var button: Button = battle_cells[index]
        var parts: Array = []
        var player_here = false
        var enemy_here = false
        for unit in state["units"]["player"]:
            if Vector2i(int(unit["x"]), int(unit["y"])) == cell:
                player_here = true
                parts.append(_unit_marker(unit))
        for unit in visible:
            if Vector2i(int(unit["x"]), int(unit["y"])) == cell:
                enemy_here = true
                parts.append(_unit_marker(unit))
        for wreck in state["wrecks"]:
            if Vector2i(int(wreck["x"]), int(wreck["y"])) == cell:
                parts.append("X")
        button.text = " ".join(parts)
        var color = Color(0.106, 0.141, 0.188)
        if cell.x < 2 or cell.x >= GRID_SIZE - 2:
            color = Color(0.12, 0.18, 0.22)
        if not state["wrecks"].is_empty():
            for wreck in state["wrecks"]:
                if Vector2i(int(wreck["x"]), int(wreck["y"])) == cell:
                    color = Color(0.30, 0.25, 0.12)
        if movement_targets.has(cell):
            color = Color(0.12, 0.32, 0.42)
        if player_here:
            color = Color(0.09, 0.30, 0.23)
        if enemy_here:
            color = Color(0.35, 0.14, 0.19)
        _style_cell(button, color)

func _unit_marker(unit: Dictionary) -> String:
    if int(unit["max_fighters"]) > 1:
        return "%s%d(%d/%d)" % [unit["short"], int(unit["hp"]), game_state.alive_fighters(unit), int(unit["max_fighters"])]
    return "%s%d" % [unit["short"], int(unit["hp"])]

func _total_hp(units: Array) -> int:
    var total = 0
    for unit in units:
        total += int(unit["hp"])
    return total

func _style_cell(button: Button, color: Color) -> void:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.border_color = Color(0.20, 0.25, 0.33)
    style.border_width_left = 1
    style.border_width_top = 1
    style.border_width_right = 1
    style.border_width_bottom = 1
    style.corner_radius_top_left = 4
    style.corner_radius_top_right = 4
    style.corner_radius_bottom_left = 4
    style.corner_radius_bottom_right = 4
    button.add_theme_stylebox_override("normal", style)
    button.add_theme_stylebox_override("hover", style)
    button.add_theme_stylebox_override("pressed", style)
    button.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))

func _on_battle_unit_selected(index: int) -> void:
    if updating_ui or index < 0 or index >= player_unit_ids.size():
        return
    selected_unit_id = str(player_unit_ids[index])
    _update_order_controls()

func _on_battle_move_selected(index: int) -> void:
    if updating_ui or selected_unit_id == "" or not player_orders.has(selected_unit_id):
        return
    var order: Dictionary = player_orders[selected_unit_id]
    order["move"] = MOVE_IDS[index]
    order.erase("move_to")
    player_orders[selected_unit_id] = order
    _refresh_orders_summary()

func _on_battle_action_selected(index: int) -> void:
    if updating_ui or selected_unit_id == "" or not player_orders.has(selected_unit_id):
        return
    var order: Dictionary = player_orders[selected_unit_id]
    order["action"] = ACTION_IDS[index]
    if str(order["action"]) == "attack" and selected_target_id != "":
        order["target_id"] = selected_target_id
    player_orders[selected_unit_id] = order
    _refresh_orders_summary()

func _on_battle_weapon_selected(index: int) -> void:
    if updating_ui or selected_unit_id == "" or index < 0 or index >= battle_weapon_ids.size():
        return
    var order: Dictionary = player_orders[selected_unit_id]
    order["weapon_id"] = str(battle_weapon_ids[index])
    player_orders[selected_unit_id] = order
    _refresh_orders_summary()

func _on_battle_target_selected(index: int) -> void:
    if updating_ui or index < 0 or index >= enemy_unit_ids.size() or game_state == null:
        return
    var phase = str(game_state.get_state()["phase"])
    if phase != "attack" and not (phase == "commander" and selected_commander == "airstrike"):
        return
    selected_target_id = str(enemy_unit_ids[index])
    if phase == "attack" and player_orders.has(selected_unit_id):
        var order: Dictionary = player_orders[selected_unit_id]
        if str(order["action"]) == "attack":
            order["target_id"] = selected_target_id
            player_orders[selected_unit_id] = order
    _refresh_orders_summary()

func _on_battle_commander_selected(index: int) -> void:
    if updating_ui or index < 0 or index >= COMMANDER_IDS.size():
        return
    selected_commander = COMMANDER_IDS[index]
    _render_battle()

func _on_battle_cell_pressed(index: int) -> void:
    if game_state == null:
        return
    var cell = Vector2i(index % GRID_SIZE, int(index / GRID_SIZE))
    var state: Dictionary = game_state.get_state()
    var phase = str(state["phase"])
    for unit in state["units"]["player"]:
        if Vector2i(int(unit["x"]), int(unit["y"])) == cell:
            var unit_id = str(unit["id"])
            if phase == "maneuver" and selected_unit_id == unit_id:
                _set_player_move("stay")
            else:
                selected_unit_id = unit_id
                _update_order_controls()
                _render_battle()
            return
    if phase == "maneuver":
        _handle_maneuver_cell(cell)
        return
    for unit in game_state.get_visible_units("player"):
        if Vector2i(int(unit["x"]), int(unit["y"])) == cell:
            if phase == "attack":
                if selected_unit_id == "" or not player_orders.has(selected_unit_id):
                    _add_log("Сначала выберите своего юнита.")
                    return
                selected_target_id = str(unit["id"])
                var order: Dictionary = player_orders[selected_unit_id]
                order["action"] = "attack"
                order["target_id"] = selected_target_id
                player_orders[selected_unit_id] = order
                _refresh_battle_target_options()
                _update_order_controls()
                _render_battle()
                return
            if phase == "commander" and selected_commander == "airstrike":
                selected_target_id = str(unit["id"])
                _refresh_battle_target_options()
                _render_battle()
                return
            _add_log("В этой фазе клик по врагу не назначает действие.")
            return
    if phase == "attack":
        _add_log("Для атаки кликните по видимому вражескому юниту.")

func _handle_maneuver_cell(cell: Vector2i) -> void:
    if selected_unit_id == "" or not player_orders.has(selected_unit_id):
        _add_log("Сначала выберите своего юнита.")
        return
    var state: Dictionary = game_state.get_state()
    var unit = game_state.get_unit_by_id(state["units"]["player"], selected_unit_id)
    if unit.is_empty():
        return
    if not game_state.get_movement_targets(unit).has(cell):
        _add_log("Эта клетка недоступна. Выберите подсвеченную клетку в пределах скорости и по прямой.")
        return
    var direction = _direction_between_cells(game_state.position_of(unit), cell)
    if direction == "":
        _add_log("Движение доступно только по горизонтали или вертикали.")
        return
    _set_player_move(direction, cell)

func _direction_between_cells(from: Vector2i, to: Vector2i) -> String:
    if from == to:
        return "stay"
    if from.y == to.y:
        if to.x > from.x:
            return "right"
        if to.x < from.x:
            return "left"
    if from.x == to.x:
        if to.y > from.y:
            return "down"
        if to.y < from.y:
            return "up"
    return ""

func _set_player_move(move: String, target_cell = null) -> void:
    if selected_unit_id == "" or not player_orders.has(selected_unit_id):
        return
    var order: Dictionary = player_orders[selected_unit_id]
    order["move"] = move
    if target_cell == null:
        order.erase("move_to")
    else:
        order["move_to"] = target_cell
    player_orders[selected_unit_id] = order
    _update_order_controls()
    _render_battle()

func _on_battle_ability_pressed() -> void:
    if selected_commander == "none":
        return
    var result: Dictionary = game_state.use_commander_ability("player", selected_commander, selected_target_id)
    if str(result.get("type", "")) == "error":
        _add_log(str(result.get("message", "Не удалось применить способность")))
    else:
        if selected_commander == "recon":
            _add_log("Разведка активна на этот раунд.")
        elif selected_commander == "reinforcement":
            _add_log("Подкрепление прибудет в следующем раунде.")
        elif selected_commander == "airstrike":
            _add_log("Авиаудар назначен на следующий раунд.")
        selected_commander = "none"
        updating_ui = true
        battle_commander_option.select(0)
        updating_ui = false
        _refresh_battle_target_options()
    _render_battle()

func _on_battle_execute_pressed() -> void:
    if game_state == null:
        return
    var state: Dictionary = game_state.get_state()
    if str(state["winner"]) != "":
        return
    if str(state["phase"]) != "round_end":
        _add_log("Сначала пройдите фазы командира, перемещения и атаки.")
        _render_battle()
        return
    var orders: Array = []
    for unit in state["units"]["player"]:
        var id = str(unit["id"])
        var order: Dictionary = player_orders.get(id, {})
        var battle_order: Dictionary = {
            "unit_id": id,
            "move": str(order.get("move", "stay")),
            "action": str(order.get("action", "defend")),
            "target_id": str(order.get("target_id", "")),
            "weapon_id": str(order.get("weapon_id", unit["weapon_id"]))
        }
        if order.has("move_to"):
            battle_order["move_to"] = order["move_to"]
        orders.append(battle_order)
    var previous_round = int(state["round"])
    var events: Array = game_state.execute_round(orders, enemy_orders)
    if events.is_empty():
        _add_log("Не удалось выполнить раунд: проверьте приказы.")
        return
    _add_log("Раунд %d. Ваши приказы: %s" % [previous_round, _format_orders(orders)])
    for event in events:
        _log_event(event)
    player_orders.clear()
    _sync_player_orders()
    if str(game_state.get_state()["winner"]) == "":
        _prepare_enemy_turn()
    else:
        enemy_orders.clear()
    _render_battle()

func _format_orders(orders: Array) -> String:
    if orders.is_empty():
        return "нет"
    var text = ""
    for order in orders:
        if text != "":
            text += "; "
        var id = str(order.get("unit_id", ""))
        var move = str(order.get("move", "stay"))
        var action = str(order.get("action", "defend"))
        text += "%s: %s, %s" % [_unit_name(id), MOVE_NAMES.get(move, move), ACTION_NAMES.get(action, action)]
    return text

func _log_event(event: Dictionary) -> void:
    var event_type = str(event.get("type", ""))
    if event_type == "movement":
        if bool(event.get("collision", false)):
            _add_log("Столкновение: часть юнитов осталась на исходных клетках.")
        else:
            _add_log("Перемещение выполнено одновременно.")
    elif event_type == "crush":
        for attack in event["attacks"]:
            _add_log("%s давит %s: урон %d." % [attack["attacker_name"], attack["target_name"], int(attack["damage"])])
    elif event_type == "combat":
        var attacks: Array = event["attacks"]
        if attacks.is_empty():
            _add_log("В фазе боя атак не было: цели нет в зоне досягаемости.")
        for attack in attacks:
            if int(attack["damage"]) == 0:
                _add_log("%s атакует %s, но защита сработала." % [attack["attacker_name"], attack["target_name"]])
            else:
                _add_log("%s (%s) атакует %s: урон %d." % [attack["attacker_name"], attack["weapon_name"], attack["target_name"], int(attack["damage"])])
    elif event_type == "ability":
        if not bool(event.get("success", false)):
            _add_log("Отложенная способность не сработала: цель или клетка недоступна.")
        elif str(event["ability"]) == "reinforcement":
            _add_log("Подкрепление прибыло: %s." % event["unit_name"])
        elif str(event["ability"]) == "airstrike":
            _add_log("Авиаудар по %s: урон %d." % [event["target_name"], int(event["damage"])])
    elif event_type == "wreck":
        _add_log("%s уничтожена. На клетке остаётся завал." % event["unit_name"])
    elif event_type == "wreck_removed":
        if bool(event.get("success", true)):
            _add_log("Завал убран юнитом %s." % _unit_name(str(event["unit_id"])))
        else:
            _add_log("Юнит %s не нашёл завал рядом." % _unit_name(str(event["unit_id"])))

func _remember_unit_names() -> void:
    if game_state == null:
        return
    var state: Dictionary = game_state.get_state()
    for side in ["player", "enemy"]:
        for unit in state["units"][side]:
            known_unit_names[str(unit["id"])] = str(unit["name"])

func _unit_name(id: String) -> String:
    if game_state != null:
        var state: Dictionary = game_state.get_state()
        for side in ["player", "enemy"]:
            for unit in state["units"][side]:
                if str(unit["id"]) == id:
                    return str(unit["name"])
    if known_unit_names.has(id):
        return str(known_unit_names[id])
    return id

func _add_log(message: String) -> void:
    if log_text != "":
        log_text += "\n"
    log_text += message
    if battle_log != null:
        battle_log.text = log_text

func _load_saved_squads() -> void:
    saved_squads.clear()
    if not FileAccess.file_exists(SQUADS_PATH):
        return
    var file = FileAccess.open(SQUADS_PATH, FileAccess.READ)
    if file == null:
        return
    var parsed = JSON.parse_string(file.get_as_text())
    if typeof(parsed) != TYPE_ARRAY:
        return
    for entry in parsed:
        if saved_squads.size() >= Catalog.MAX_SAVED_SQUADS:
            break
        if typeof(entry) != TYPE_DICTIONARY or not entry.has("name") or not entry.has("units"):
            continue
        if typeof(entry["units"]) != TYPE_ARRAY:
            continue
        var faction_id = str(entry.get("faction", "steel"))
        if not Catalog.has_faction(faction_id):
            continue
        var units: Array = []
        var valid_units = true
        for unit_type in entry["units"]:
            if Catalog.template(str(unit_type), faction_id).is_empty():
                valid_units = false
                break
            units.append(str(unit_type))
        if not valid_units or not Catalog.valid_squad(units, faction_id):
            continue
        var duplicate_name = false
        for saved in saved_squads:
            if str(saved["name"]).to_lower() == str(entry["name"]).to_lower():
                duplicate_name = true
                break
        if not duplicate_name:
            saved_squads.append({"name": str(entry["name"]), "units": units, "faction": faction_id})

func _persist_squads() -> void:
    var file = FileAccess.open(SQUADS_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("Could not save squads")
        return
    file.store_string(JSON.stringify(saved_squads))
